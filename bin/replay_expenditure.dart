import 'dart:io';

import 'package:sique/domain/algorithms/expenditure_replay_runner.dart';

const String _usage = '''
Usage:
  dart run bin/replay_expenditure.dart --input <path-to-export.json>
  dart run bin/replay_expenditure.dart <path-to-export.json>

Replays an exported Sique JSON backup (or lightweight {weightEntries, foodLogs,
dailyBiometrics, userProfile} JSON) through ExpenditureKalmanV5 with
enableStepPrior=false vs enableStepPrior=true and prints 14-day out-of-sample
weight-change MAE and RMSE.
''';

String? _extractInputPath(List<String> args) {
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--help' || arg == '-h') {
      return null;
    }
    if (arg == '--input' || arg == '-i') {
      if (i + 1 < args.length && !args[i + 1].startsWith('-')) {
        return args[i + 1];
      }
      return '';
    }
    if (arg.startsWith('--input=')) {
      return arg.substring('--input='.length);
    }
    if (!arg.startsWith('-')) {
      return arg;
    }
  }
  return '';
}

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.write(_usage);
    exit(0);
  }

  final inputPath = _extractInputPath(args);
  if (inputPath == null || inputPath.trim().isEmpty) {
    stderr.writeln('Error: missing input JSON path.');
    stderr.write(_usage);
    exit(64);
  }

  final file = File(inputPath);
  if (!await file.exists()) {
    stderr.writeln('Error: file not found: $inputPath');
    exit(66);
  }

  try {
    final rawJson = await file.readAsString();
    final report = ExpenditureReplayRunner.replayJsonString(rawJson);
    stdout.writeln(report.formatSummary());
  } on FormatException catch (e) {
    stderr.writeln('Error: invalid replay JSON in "$inputPath": ${e.message}');
    exit(65);
  } on Object catch (e) {
    stderr.writeln('Error: failed to replay "$inputPath": $e');
    exit(1);
  }
}
