import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import '../helpers/expenditure_replay_runner.dart';

double _nextGaussian(math.Random rng) {
  final u1 = math.max(1e-12, rng.nextDouble());
  final u2 = rng.nextDouble();
  return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
}

List<ReplayDailyRecord> _generatePureNoiseStepsRun({
  required int seed,
  int totalDays = 60,
}) {
  final rng = math.Random(seed);
  final start = DateTime(2026, 1, 1);
  final trueTdee = 2250.0 + (rng.nextDouble() - 0.5) * 300.0;
  final dailyIntake = trueTdee - 250.0;
  var trueWeight = 76.0 + (rng.nextDouble() - 0.5) * 10.0;
  final baselineSteps = 6500 + rng.nextInt(3000);

  final records = <ReplayDailyRecord>[];
  for (var i = 0; i < totalDays; i++) {
    if (i > 0) {
      trueWeight += (dailyIntake - trueTdee) / 7700.0;
    }
    final scaleNoise = _nextGaussian(rng) * 0.25;
    final stepNoise = ((rng.nextDouble() * 2.0 - 1.0) * 3000.0).round();
    final steps = math.max(0, baselineSteps + stepNoise);

    records.add(
      ReplayDailyRecord(
        date: start.add(Duration(days: i)),
        scaleWeightKg: trueWeight + scaleNoise,
        intakeKcal: dailyIntake + _nextGaussian(rng) * 40.0,
        steps: steps,
        stepSource: 'health_connect',
        trueTdeeKcal: trueTdee,
      ),
    );
  }
  return records;
}

List<ReplayDailyRecord> _generateInformativeStepShiftRun({
  required int seed,
  int baselineDays = 21,
  int shiftedDays = 28,
}) {
  final rng = math.Random(seed);
  final start = DateTime(2026, 2, 1);
  final baseTdee = 2200.0 + (rng.nextDouble() - 0.5) * 200.0;
  final dailyIntake = baseTdee;
  var trueWeight = 75.0 + (rng.nextDouble() - 0.5) * 6.0;
  final baseSteps = 6000 + rng.nextInt(1500);

  final totalDays = baselineDays + shiftedDays;
  final records = <ReplayDailyRecord>[];
  for (var i = 0; i < totalDays; i++) {
    final isShifted = i >= baselineDays;
    final trueTdee = isShifted ? baseTdee + 150.0 : baseTdee;
    if (i > 0) {
      trueWeight += (dailyIntake - trueTdee) / 7700.0;
    }
    final scaleNoise = _nextGaussian(rng) * 0.20;
    final stepJitter = ((rng.nextDouble() * 2.0 - 1.0) * 400.0).round();
    final steps = (isShifted ? baseSteps + 5000 : baseSteps) + stepJitter;

    records.add(
      ReplayDailyRecord(
        date: start.add(Duration(days: i)),
        scaleWeightKg: trueWeight + scaleNoise,
        intakeKcal: dailyIntake,
        steps: math.max(0, steps),
        stepSource: 'health_connect',
        trueTdeeKcal: trueTdee,
      ),
    );
  }
  return records;
}

void main() {
  group('ExpenditureReplayRunner 100+ Seeded Simulations & 14d Replay', () {
    test('pure_noise_steps_do_not_degrade_tdee_100_runs', () {
      const numRuns = 120;
      var sumTdeeMaeOff = 0.0;
      var sumTdeeMaeOn = 0.0;
      var sumTdeeRmseOff = 0.0;
      var sumTdeeRmseOn = 0.0;
      var sumWeightMaeOff = 0.0;
      var sumWeightMaeOn = 0.0;
      var sumWeightRmseOff = 0.0;
      var sumWeightRmseOn = 0.0;

      for (var run = 0; run < numRuns; run++) {
        final records = _generatePureNoiseStepsRun(seed: 1000 + run);
        final report = ExpenditureReplayRunner.evaluate(
          records,
          initialExpenditureKcal: records.first.trueTdeeKcal!,
          qE: 35.0,
          warmupDays: 14,
        );

        expect(report.withoutStepPrior.evaluatedWindows, greaterThan(0));
        expect(
          report.withStepPrior.evaluatedWindows,
          equals(report.withoutStepPrior.evaluatedWindows),
        );

        sumTdeeMaeOff += report.withoutStepPrior.tdeeMaeKcal!;
        sumTdeeMaeOn += report.withStepPrior.tdeeMaeKcal!;
        sumTdeeRmseOff += report.withoutStepPrior.tdeeRmseKcal!;
        sumTdeeRmseOn += report.withStepPrior.tdeeRmseKcal!;
        sumWeightMaeOff += report.withoutStepPrior.mae14dKg;
        sumWeightMaeOn += report.withStepPrior.mae14dKg;
        sumWeightRmseOff += report.withoutStepPrior.rmse14dKg;
        sumWeightRmseOn += report.withStepPrior.rmse14dKg;
      }

      final meanTdeeMaeOff = sumTdeeMaeOff / numRuns;
      final meanTdeeMaeOn = sumTdeeMaeOn / numRuns;
      final meanTdeeRmseOff = sumTdeeRmseOff / numRuns;
      final meanTdeeRmseOn = sumTdeeRmseOn / numRuns;
      final meanWeightMaeOff = sumWeightMaeOff / numRuns;
      final meanWeightMaeOn = sumWeightMaeOn / numRuns;
      final meanWeightRmseOff = sumWeightRmseOff / numRuns;
      final meanWeightRmseOn = sumWeightRmseOn / numRuns;

      // Pure ±3000 step noise must not degrade TDEE or 14d out-of-sample weight error
      expect(meanTdeeMaeOn, lessThanOrEqualTo(meanTdeeMaeOff + 3.0));
      expect(meanTdeeRmseOn, lessThanOrEqualTo(meanTdeeRmseOff + 3.0));
      expect(meanWeightMaeOn, lessThanOrEqualTo(meanWeightMaeOff + 0.01));
      expect(meanWeightRmseOn, lessThanOrEqualTo(meanWeightRmseOff + 0.01));
    });

    test('informative_step_shift_converges_faster_100_runs', () {
      const numRuns = 120;
      const baselineDays = 21;
      const shiftedDays = 28;
      var sumPostShiftErrOff = 0.0;
      var sumPostShiftErrOn = 0.0;
      var sumDaysTo50Off = 0;
      var sumDaysTo50On = 0;
      var sumWeightMaeOff = 0.0;
      var sumWeightMaeOn = 0.0;

      for (var run = 0; run < numRuns; run++) {
        final records = _generateInformativeStepShiftRun(
          seed: 5000 + run,
          baselineDays: baselineDays,
          shiftedDays: shiftedDays,
        );
        final report = ExpenditureReplayRunner.evaluate(
          records,
          initialExpenditureKcal: records.first.trueTdeeKcal!,
          qE: 35.0,
          warmupDays: 14,
        );

        final offStates = report.withoutStepPrior.dailyStates;
        final onStates = report.withStepPrior.dailyStates;
        final targetTdee = records.last.trueTdeeKcal!;

        // Measure post-shift TDEE error at day 10 after step increase
        const probeIdx = baselineDays + 10;
        sumPostShiftErrOff += (offStates[probeIdx].expenditureKcal - targetTdee)
            .abs();
        sumPostShiftErrOn += (onStates[probeIdx].expenditureKcal - targetTdee)
            .abs();

        // Measure days from shift start until within 50 kcal of new true TDEE
        int daysTo50Off = shiftedDays;
        int daysTo50On = shiftedDays;
        for (var d = 0; d < shiftedDays; d++) {
          final idx = baselineDays + d;
          if (daysTo50Off == shiftedDays &&
              (offStates[idx].expenditureKcal - targetTdee).abs() <= 50.0) {
            daysTo50Off = d;
          }
          if (daysTo50On == shiftedDays &&
              (onStates[idx].expenditureKcal - targetTdee).abs() <= 50.0) {
            daysTo50On = d;
          }
        }
        sumDaysTo50Off += daysTo50Off;
        sumDaysTo50On += daysTo50On;
        sumWeightMaeOff += report.withoutStepPrior.mae14dKg;
        sumWeightMaeOn += report.withStepPrior.mae14dKg;
      }

      final meanErrOff = sumPostShiftErrOff / numRuns;
      final meanErrOn = sumPostShiftErrOn / numRuns;
      final meanDaysOff = sumDaysTo50Off / numRuns;
      final meanDaysOn = sumDaysTo50On / numRuns;
      final meanWeightMaeOff = sumWeightMaeOff / numRuns;
      final meanWeightMaeOn = sumWeightMaeOn / numRuns;

      expect(meanErrOn, lessThan(meanErrOff - 10.0));
      expect(meanDaysOn, lessThan(meanDaysOff));
      expect(meanWeightMaeOn, lessThanOrEqualTo(meanWeightMaeOff));
    });

    test('synthetic_14d_out_of_sample_weight_replay', () async {
      // 1. Lightweight clean JSON format
      final start = DateTime(2026, 4, 1);
      final weightEntries = <Map<String, dynamic>>[];
      final foodLogs = <Map<String, dynamic>>[];
      final dailyBiometrics = <Map<String, dynamic>>[];

      var weight = 78.0;
      for (var i = 0; i < 42; i++) {
        final d = start.add(Duration(days: i));
        final dStr =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        final tdee = i < 21 ? 2200.0 : 2380.0;
        if (i > 0) {
          weight += (2200.0 - tdee) / 7700.0;
        }
        weightEntries.add({'date': dStr, 'weightKg': weight});
        foodLogs.add({
          'date': dStr,
          'mealType': 'breakfast',
          'calories': 1100.0,
        });
        foodLogs.add({'date': dStr, 'mealType': 'dinner', 'calories': 1100.0});
        dailyBiometrics.add({
          'date': dStr,
          'steps': i < 21 ? 6000 : 12000,
          'stepSource': 'health_connect',
        });
      }

      final lightweightPayload = jsonEncode({
        'userProfile': {
          'baselineExpenditureKcal': 2200.0,
          'currentWeightKg': 78.0,
          'heightCm': 176.0,
          'age': 30,
          'isMale': true,
        },
        'weightEntries': weightEntries,
        'foodLogs': foodLogs,
        'dailyBiometrics': dailyBiometrics,
      });

      final lightweightReport = ExpenditureReplayRunner.replayJsonString(
        lightweightPayload,
      );
      expect(
        lightweightReport.withoutStepPrior.evaluatedWindows,
        greaterThan(10),
      );
      expect(
        lightweightReport.withStepPrior.evaluatedWindows,
        equals(lightweightReport.withoutStepPrior.evaluatedWindows),
      );
      expect(
        lightweightReport.withStepPrior.mae14dKg,
        lessThan(lightweightReport.withoutStepPrior.mae14dKg),
      );
      expect(
        lightweightReport.withStepPrior.rmse14dKg,
        lessThan(lightweightReport.withoutStepPrior.rmse14dKg),
      );

      // 2. BackupCodec export structure
      final backupPayload = jsonEncode({
        'app': 'Sique',
        'schemaVersion': 8,
        'profile': {
          'baseline_expenditure_kcal': 2200.0,
          'current_weight_kg': 78.0,
          'height_cm': 176.0,
          'age': 30,
          'is_male': 1,
          'recent_weight_trend': 'stable',
        },
        'weightLogs': weightEntries,
        'foodLogs': foodLogs,
        'dailyBiometrics': [
          for (final b in dailyBiometrics)
            {
              'date': b['date'],
              'steps': b['steps'],
              'step_source': b['stepSource'],
            },
        ],
      });

      final backupReport = ExpenditureReplayRunner.replayJsonString(
        backupPayload,
      );
      expect(
        backupReport.withStepPrior.mae14dKg,
        closeTo(lightweightReport.withStepPrior.mae14dKg, 1e-6),
      );
      expect(
        backupReport.withoutStepPrior.rmse14dKg,
        closeTo(lightweightReport.withoutStepPrior.rmse14dKg, 1e-6),
      );

      // 3. CLI verification: missing arg/file exits non-zero; valid JSON fixture exits 0
      final missingResult = await Process.run('dart', [
        'run',
        'bin/replay_expenditure.dart',
      ]);
      expect(missingResult.exitCode, isNot(0));

      final notFoundResult = await Process.run('dart', [
        'run',
        'bin/replay_expenditure.dart',
        '--input',
        'nonexistent_replay_fixture.json',
      ]);
      expect(notFoundResult.exitCode, isNot(0));

      final tempDir = await Directory.systemTemp.createTemp('sique_replay_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final fixtureFile = File('${tempDir.path}/synthetic_export.json');
      await fixtureFile.writeAsString(lightweightPayload);

      final cliResult = await Process.run('dart', [
        'run',
        'bin/replay_expenditure.dart',
        '--input',
        fixtureFile.path,
      ]);
      expect(cliResult.exitCode, equals(0), reason: '${cliResult.stderr}');
      final stdoutText = cliResult.stdout.toString();
      expect(stdoutText, contains('14d Out-of-Sample'));
      expect(stdoutText, contains('MAE'));
      expect(stdoutText, contains('RMSE'));
    });
  });
}
