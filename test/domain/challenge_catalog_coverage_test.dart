import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/algorithms/whole_food_hint_classifier.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/nutrition/food_catalog_tagger.dart';
import 'package:sqlite3/sqlite3.dart';

String _fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

AllDataWeeklySnapshot _buildSyntheticSnapshot({
  required DateTime asOfDate,
  required GoalType goalType,
  required String dietType,
  Set<String> allergies = const {},
  double proteinTargetG = 140.0,
  double avgDailyProteinG = 100.0,
  double avgFiberG = 16.0,
  double dailyTargetKcal = 1800.0,
  int loggedDays7d = 6,
  int weighInCount7d = 3,
  int workoutCount7d = 2,
  int daysWithSteps7d = 6,
  double avgSteps21d = 7200.0,
  bool extremeWildcardsEnabled = true,
  List<NutrientRdaSummary> nutrientSummaries = const [],
  List<WeeklyChallengeModel> history = const [],
  Set<String> retiredTemplateIds = const {},
}) {
  final deficits = nutrientSummaries.where((n) => n.isEligibleDeficit).toList()
    ..sort((a, b) => b.deficitRatio.compareTo(a.deficitRatio));

  final microWindow = MicronutrientWindowSummary(
    windowDays: 7,
    loggedDays: loggedDays7d,
    meanCoveragePct: 85.0,
    nutrients: nutrientSummaries,
    topDeficits: deficits,
    highSodiumDays: 0,
  );

  final dailySignals = List<DailyNutritionRecord>.generate(14, (idx) {
    final day = asOfDate.subtract(Duration(days: 13 - idx));
    final logged = idx >= (14 - loggedDays7d * 2);
    return DailyNutritionRecord(
      date: _fmtDate(day),
      weekday: day.weekday,
      isWeekend: day.weekday >= DateTime.friday,
      calories: logged ? dailyTargetKcal * 0.95 : 0.0,
      proteinG: logged ? avgDailyProteinG : 0.0,
      carbsG: logged ? 180.0 : 0.0,
      fatG: logged ? 55.0 : 0.0,
      fiberG: logged ? avgFiberG : 0.0,
      logCount: logged ? 3 : 0,
      mealTypes: logged ? const {'breakfast', 'lunch', 'dinner'} : const {},
      hasOnlyLowOrStandardOil: logged,
      hasZeroAddedOil: false,
      lateNightSnackCount: idx % 3 == 0 ? 1 : 0,
      proteinBefore11G: logged ? 18.0 : 0.0,
      mealsWith20gProtein: logged ? 2 : 0,
      mealsWith6gFiber: logged ? 1 : 0,
      produceCount: logged ? 1 : 0,
      isComplete: logged,
      activeKcal: 200.0,
      workoutCount: idx % 3 == 0 ? 1 : 0,
      workoutDurationMinutes: idx % 3 == 0 ? 45 : 0,
      steps: idx < daysWithSteps7d * 2 ? avgSteps21d.round() : null,
      scaleWeightKg: idx % 2 == 0 ? 74.0 : null,
      hadExtendedFast: false,
    );
  });

  return AllDataWeeklySnapshot(
    userId: 'coverage_tester',
    asOfDate: asOfDate,
    asOfDateStr: _fmtDate(asOfDate),
    hasProfile: true,
    dietType: dietType,
    allergies: allergies,
    goalType: goalType,
    programMode: ProgramMode.coached,
    isMale: true,
    heightCm: 175.0,
    currentWeightKg: 74.0,
    targetWeightKg: goalType == GoalType.fatLoss ? 69.0 : 78.0,
    weeklyRateOfChangePct: goalType == GoalType.fatLoss ? 0.75 : 0.25,
    proteinPreference: ProteinPreference.high,
    distributionMode: 'even',
    isInDietBreak: false,
    reverseDietPacing: 'none',
    dailyAverageTargetKcal: dailyTargetKcal,
    proteinTargetG: proteinTargetG,
    dailySignals21d: dailySignals,
    nutrition7d: MacroAdherenceWindow(
      windowDays: 7,
      loggedDays: loggedDays7d,
      completeDays: loggedDays7d,
      loggingAdherencePct: (loggedDays7d / 7.0) * 100.0,
      totalCalories: dailyTargetKcal * loggedDays7d,
      totalProteinG: avgDailyProteinG * loggedDays7d,
      totalCarbsG: 180.0 * loggedDays7d,
      totalFatG: 55.0 * loggedDays7d,
      totalFiberG: avgFiberG * loggedDays7d,
      avgCalories: dailyTargetKcal,
      avgProteinG: avgDailyProteinG,
      avgCarbsG: 180.0,
      avgFatG: 55.0,
      avgFiberG: avgFiberG,
      proteinCompliancePct: (avgDailyProteinG / proteinTargetG) * 100.0,
      weekdayLoggedDays: 4,
      weekendLoggedDays: 2,
      weekdayAvgCalories: dailyTargetKcal * 0.9,
      weekendAvgCalories: dailyTargetKcal * 1.2,
      weekendCalorieDelta: dailyTargetKcal * 0.3,
      weekendOvershootPct: 22.0,
      lateNightSnackDays: 3,
    ),
    nutrition14d: MacroAdherenceWindow(
      windowDays: 14,
      loggedDays: loggedDays7d * 2,
      completeDays: loggedDays7d * 2,
      loggingAdherencePct: (loggedDays7d / 7.0) * 100.0,
      totalCalories: dailyTargetKcal * loggedDays7d * 2,
      totalProteinG: avgDailyProteinG * loggedDays7d * 2,
      totalCarbsG: 180.0 * loggedDays7d * 2,
      totalFatG: 55.0 * loggedDays7d * 2,
      totalFiberG: avgFiberG * loggedDays7d * 2,
      avgCalories: dailyTargetKcal,
      avgProteinG: avgDailyProteinG,
      avgCarbsG: 180.0,
      avgFatG: 55.0,
      avgFiberG: avgFiberG,
      proteinCompliancePct: (avgDailyProteinG / proteinTargetG) * 100.0,
      weekdayLoggedDays: 8,
      weekendLoggedDays: 4,
      lateNightSnackDays: 5,
    ),
    micronutrients7d: microWindow,
    micronutrients14d: microWindow,
    weightTrend: WeightTrendSnapshot(
      latestScaleWeightKg: 74.0,
      latestScaleWeightDate: _fmtDate(asOfDate),
      latestTrendWeightKg: 74.1,
      weighInCount7d: weighInCount7d,
      weighInCount14d: weighInCount7d * 2,
      weighInCount21d: weighInCount7d * 3,
    ),
    anthropometrics: const AnthropometricsSnapshot(
      daysSinceLastMeasurement: 20,
      daysSinceFullScan: 40,
      silentRecompActive: false,
    ),
    workouts: WorkoutWindowSnapshot(
      workoutCount7d: workoutCount7d,
      workoutDurationMinutes7d: workoutCount7d * 45,
      activeKcal7d: workoutCount7d * 250.0,
      workoutCount14d: workoutCount7d * 2,
      workoutDurationMinutes14d: workoutCount7d * 90,
      activeKcal14d: workoutCount7d * 500.0,
      workoutCount21d: workoutCount7d * 3,
      workoutDurationMinutes21d: workoutCount7d * 135,
      activeKcal21d: workoutCount7d * 750.0,
      sessions20MinPlus7d: workoutCount7d,
      distinctWorkoutDays7d: workoutCount7d,
      activeWeekdays7d: const {1, 3, 5},
      avgDailyActiveKcal7d: 100.0,
      avgDailyActiveKcal21d: 100.0,
      workoutLoadDelta7dVs21dKcal: 0.0,
    ),
    steps: StepsWindowSnapshot(
      daysWithSteps7d: daysWithSteps7d,
      daysWithSteps21d: daysWithSteps7d * 3,
      avgSteps7d: avgSteps21d,
      medianSteps21d: avgSteps21d,
      avgSteps21d: avgSteps21d,
      maxSteps7d: (avgSteps21d * 1.15).round(),
      hasStepSourceSwitch21d: false,
    ),
    fastingAndNotes: FastingAndNotesSnapshot(
      completedFasts7d: 0,
      completedFasts14d: 0,
      completed20hFasts7d: 0,
    ),
    cooldowns: CoachingCooldownSnapshot(
      isIn14dGoalStartCooldown: false,
      isIn14dDietBreakOrRefeedCooldown: false,
      recentChallengeHistory28d: history,
      retiredChallengeTemplateIds: retiredTemplateIds,
      extremeWildcardsEnabled: extremeWildcardsEnabled,
    ),
    customRecipeCount: 0,
  );
}

void main() {
  group('Challenge Catalog Definitions & Coverage Gate (Commit 5a)', () {
    test('Catalog defines 41 unique declarative templates across 3 families', () {
      final all = ChallengeCatalogDefinitions.all;
      expect(all.length, equals(41));
      expect(all.length, greaterThanOrEqualTo(40));

      final ids = all.map((t) => t.id).toSet();
      expect(ids.length, equals(41));

      final nutrientGapCount = all
          .where((t) => t.family == ChallengeFamily.nutrientGap)
          .length;
      final habitCount = all
          .where((t) => t.family == ChallengeFamily.habit)
          .length;
      final wildcardCount = all
          .where((t) => t.family == ChallengeFamily.wildcard)
          .length;

      expect(nutrientGapCount, equals(11));
      expect(habitCount, equals(20));
      expect(wildcardCount, equals(10));

      // Verify purged workout, circumference, and gimmick templates stay absent.
      const purgedIds = {
        'hab_training_consistency',
        'hab_workout_log_streak',
        'wc_workout_carb_refuel_day',
        'hab_steps_streak',
        'wc_step_burst_day',
        'wc_steps_10k_day',
        'hab_waist_checkin',
        'hab_full_measurement_day',
        'wc_try_new_vegetable_day',
      };
      expect(ids.intersection(purgedIds), isEmpty);
    });

    test('Every GoalType x dietType combination has >= 6 eligible templates', () {
      const diets = ['vegan', 'pure_veg', 'eggetarian', 'non_veg', 'standard'];
      for (final goal in GoalType.values) {
        for (final diet in diets) {
          final eligible = ChallengeCatalogDefinitions.eligibleFor(
            goal,
            diet,
            includeExtreme: false,
          );
          expect(
            eligible.length,
            greaterThanOrEqualTo(6),
            reason:
                'Expected >= 6 eligible non-extreme templates for $goal x $diet',
          );
        }
      }
    });

    test(
      'Enforces nutrient blacklists (no Vit D, Iodine, Sodium, SatFat, Cholesterol, Omega-6; B12 no vegan; EPA/DHA fish-only)',
      () {
        const forbiddenNutrientIds = {4, 6, 25, 30, 31, 32};
        for (final spec in ChallengeCatalogDefinitions.all) {
          if (spec.nutrientId != null) {
            expect(
              forbiddenNutrientIds.contains(spec.nutrientId),
              isFalse,
              reason: 'Forbidden nutrientId ${spec.nutrientId} in ${spec.id}',
            );
          }
          if (spec.secondaryNutrientId != null) {
            expect(
              forbiddenNutrientIds.contains(spec.secondaryNutrientId),
              isFalse,
            );
          }
        }

        final b12 = ChallengeCatalogDefinitions.byId('ng_vitamin_b12')!;
        expect(b12.eligibleDiets.contains('vegan'), isFalse);
        expect(
          b12.eligibleDiets,
          containsAll(['pure_veg', 'eggetarian', 'non_veg', 'standard']),
        );

        final epaDha = ChallengeCatalogDefinitions.byId('ng_omega3_epabha')!;
        expect(epaDha.eligibleDiets, equals({'non_veg', 'standard'}));
      },
    );

    test(
      'Hydration is completely removed from enum, catalog, and legacy decode',
      () {
        expect(
          ChallengeType.values.any((t) => t.name == 'hydrationHero'),
          isFalse,
        );

        for (final spec in ChallengeCatalogDefinitions.all) {
          final combined =
              '${spec.id} ${spec.titleTemplate} ${spec.descriptionTemplate}'
                  .toLowerCase();
          expect(combined.contains('hydration'), isFalse);
          expect(combined.contains('drink water'), isFalse);
          expect(combined.contains('2.5l'), isFalse);
        }

        // Legacy archived backup row with hydrationHero must decode cleanly
        final legacyMap = <String, dynamic>{
          'id': 'legacy_water_1',
          'user_id': 'default_user',
          'type': 'hydrationHero',
          'title': 'Hydration Baseline',
          'description': 'Drink 2.5L daily',
          'target_metric': 'hydration:2500',
          'target_value': 5.0,
          'current_value': 2.0,
          'unit': 'days',
          'status': 'completed',
          'week_start_date': '2026-04-01',
          'week_end_date': '2026-04-08',
          'created_at': '2026-04-01T08:00:00.000',
        };

        final decodedModel = WeeklyChallengeModel.fromMap(legacyMap);
        expect(decodedModel.type, isNotNull);
        expect(decodedModel.type.name, isNot(equals('hydrationHero')));
        expect(decodedModel.status, equals(ChallengeStatus.completed));

        final codecModel = BackupCodec.challengeFromMap(legacyMap);
        expect(codecModel.type.name, isNot(equals('hydrationHero')));

        // Also verify SQLite row decode via ChallengesDao
        final appDb = AppDatabase.inMemory();
        addTearDown(appDb.close);
        appDb.rawDb.execute('''
        INSERT INTO weekly_challenges (
          id, user_id, type, title, description, target_metric, target_value,
          current_value, unit, status, week_start_date, week_end_date, created_at
        ) VALUES (
          'legacy_sql_water', 'default_user', 'hydrationHero', 'Hydration Baseline',
          'Drink 2.5L daily', 'hydration:2500', 5.0, 2.0, 'days', 'completed',
          '2026-04-01', '2026-04-08', '2026-04-01T08:00:00.000'
        );
      ''');
        final history = appDb.challengesDao.getChallengeHistory();
        expect(history.any((c) => c.id == 'legacy_sql_water'), isTrue);
      },
    );

    test('All 41 templates use neutral, non-shaming wording', () {
      final shamingRx = RegExp(
        r'\b(cheat|guilt|guilty|lazy|failure|shame|punish|sinful|dirty|junk\s+food|bad\s+food|slacker)\b',
        caseSensitive: false,
      );
      for (final spec in ChallengeCatalogDefinitions.all) {
        expect(
          shamingRx.hasMatch(
            '${spec.titleTemplate} ${spec.descriptionTemplate}',
          ),
          isFalse,
          reason: 'Non-neutral wording found in ${spec.id}',
        );
      }
    });

    test(
      'Extreme wildcards are gated by challengesExtremeWildcardsEnabled flag',
      () {
        final spike = ChallengeCatalogDefinitions.byId(
          'wc_spike_800_kcal_day',
        )!;
        final fast20 = ChallengeCatalogDefinitions.byId(
          'wc_clean_fast_20h_day',
        )!;
        expect(spike.isExtreme, isTrue);
        expect(fast20.isExtreme, isTrue);

        final eligibleWithFlagOff = ChallengeCatalogDefinitions.eligibleFor(
          GoalType.fatLoss,
          'standard',
          includeExtreme: false,
        );
        expect(eligibleWithFlagOff.any((t) => t.isExtreme), isFalse);

        final snapshot = _buildSyntheticSnapshot(
          asOfDate: DateTime(2026, 12, 6),
          goalType: GoalType.fatLoss,
          dietType: 'standard',
          extremeWildcardsEnabled: false,
        );
        for (var w = 0; w < 12; w++) {
          final deck = ChallengeGenerationService.generateAdaptiveChallengesV2(
            snapshot: snapshot,
            weekStart: DateTime(2026, 12, 6).add(Duration(days: w * 7)),
          );
          expect(deck.length, equals(3));
          expect(
            deck.any(
              (c) =>
                  c.templateId == 'wc_spike_800_kcal_day' ||
                  c.templateId == 'wc_clean_fast_20h_day',
            ),
            isFalse,
          );
        }
      },
    );
  });

  group('6-Step Calibrated Pipeline & Real foods_master.db Hint Coverage', () {
    test(
      'Generates deterministic 2+1 deck across all GoalType x dietType x allergy combinations with verified single-ingredient hints',
      () {
        final dbFile = File('assets/database/foods_master.db');
        expect(dbFile.existsSync(), isTrue);
        final masterDb = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
        addTearDown(masterDb.close);

        // Build nutrient summaries with 40% deficit across all food-fixable nutrients
        final nutrientDefs = masterDb
            .select(
              'SELECT id, slug, display_name, category, unit, default_rda_male FROM nutrient_definitions ORDER BY id;',
            )
            .toList();

        const forbiddenIds = {4, 6, 25, 30, 31, 32};
        final summaries = <NutrientRdaSummary>[];
        for (final r in nutrientDefs) {
          final id = (r['id'] as num).toInt();
          final rda = (r['default_rda_male'] as num).toDouble();
          final isDeficit = !forbiddenIds.contains(id) && rda > 0;
          summaries.add(
            NutrientRdaSummary(
              nutrientId: id,
              slug: r['slug'] as String,
              displayName: r['display_name'] as String,
              category: r['category'] as String,
              unit: r['unit'] as String,
              avgDailyIntake: rda * 0.50,
              coverageAdjustedDailyIntake: rda * 0.50,
              targetRda: rda,
              isCustomGoal: false,
              coverageRatio: 0.90,
              pctRda: 50.0,
              coverageAdjustedPctRda: 50.0,
              deficitRatio: isDeficit ? 0.50 : 0.0,
              isEligibleDeficit: isDeficit,
            ),
          );
        }

        const diets = [
          'vegan',
          'pure_veg',
          'eggetarian',
          'non_veg',
          'standard',
        ];
        const allergySets = <Set<String>>[
          {},
          {'nuts'},
          {'shellfish'},
          {'dairy'},
          {'gluten'},
          {'soy'},
          {'nuts', 'dairy', 'soy', 'gluten', 'shellfish'},
        ];

        final weekStart = DateTime(2026, 12, 7);
        for (final goal in GoalType.values) {
          for (final diet in diets) {
            for (final allergies in allergySets) {
              final snap = _buildSyntheticSnapshot(
                asOfDate: weekStart,
                goalType: goal,
                dietType: diet,
                allergies: allergies,
                nutrientSummaries: summaries,
              );

              final deck1 =
                  ChallengeGenerationService.generateAdaptiveChallengesV2(
                    snapshot: snap,
                    db: masterDb,
                    weekStart: weekStart,
                  );
              final deck2 =
                  ChallengeGenerationService.generateAdaptiveChallengesV2(
                    snapshot: snap,
                    db: masterDb,
                    weekStart: weekStart,
                  );

              // Determinism + 2+1 shape
              expect(
                deck1.length,
                equals(3),
                reason: '$goal x $diet x $allergies',
              );
              expect(deck1.where((c) => !c.isWildcard).length, equals(2));
              expect(deck1.where((c) => c.isWildcard).length, equals(1));
              for (var i = 0; i < 3; i++) {
                expect(deck1[i].id, equals(deck2[i].id));
                expect(deck1[i].templateId, equals(deck2[i].templateId));
                expect(deck1[i].hintFoodIds, equals(deck2[i].hintFoodIds));
              }

              // Verify every attached hint food against FoodCatalogTagger & schema caps
              for (final ch in deck1) {
                if (ch.hintFoodIds != null && ch.hintFoodIds!.isNotEmpty) {
                  expect(ch.hintFoodIds!.length, lessThanOrEqualTo(3));
                  for (final fid in ch.hintFoodIds!) {
                    final foodRows = masterDb.select(
                      '''
                    SELECT id, name, source, diet_tags, allergen_tags, tags_verified, is_single_ingredient
                    FROM foods WHERE id = ?;
                  ''',
                      [fid],
                    );
                    expect(foodRows, isNotEmpty);
                    final f = foodRows.first;
                    expect(f['is_single_ingredient'], equals(1));
                    expect(f['tags_verified'], equals(1));
                    expect(
                      const {
                        'ICMR-NIN IFCT 2017',
                        'ICMR_NIN_USDA',
                      }.contains(f['source']),
                      isTrue,
                    );
                    expect(
                      FoodCatalogTagger.isCompatible(
                        dietTags: f['diet_tags'] as String?,
                        allergenTags: f['allergen_tags'] as String?,
                        tagsVerified: (f['tags_verified'] as num).toInt(),
                        dietType: diet,
                        userAllergies: allergies,
                      ),
                      isTrue,
                      reason:
                          'Incompatible hint food ${f['name']} for $diet / $allergies',
                    );
                  }
                }
              }
            }
          }
        }

        // Report verified diet x nutrient hint coverage from real foods_master.db
        final ngTemplates = ChallengeCatalogDefinitions.all
            .where(
              (t) =>
                  t.family == ChallengeFamily.nutrientGap &&
                  t.nutrientId != null,
            )
            .toList();
        final buffer = StringBuffer()
          ..writeln(
            '\n=== Real foods_master.db Diet x Nutrient Hint Coverage ===',
          );
        var coveredPairs = 0;
        var fallbackPairs = 0;
        for (final spec in ngTemplates) {
          final nid = spec.nutrientId!;
          final perDiet = <String>[];
          for (final diet in ['vegan', 'pure_veg', 'eggetarian', 'non_veg']) {
            if (!spec.isEligibleFor(GoalType.fatLoss, diet)) {
              perDiet.add('$diet:EXCLUDED');
              continue;
            }
            final hints =
                ChallengeGenerationService.findWholeFoodHintsForNutrient(
                  db: masterDb,
                  nutrientId: nid,
                  secondaryNutrientId: spec.secondaryNutrientId,
                  dietType: diet,
                  userAllergies: const {},
                  dailyCalorieTargetKcal: 1800.0,
                  gapAmount:
                      summaries
                          .firstWhere((s) => s.nutrientId == nid)
                          .targetRda *
                      0.40,
                  targetRda: summaries
                      .firstWhere((s) => s.nutrientId == nid)
                      .targetRda,
                );
            if (hints.isEmpty) {
              fallbackPairs++;
              perDiet.add('$diet:HABIT_FALLBACK');
            } else {
              coveredPairs++;
              perDiet.add(
                '$diet:${hints.length}(${hints.map((h) => '${h.name} x${h.servingsPerDay}').join(', ')})',
              );
            }
          }
          buffer.writeln('${spec.id} (nid=$nid): ${perDiet.join(' | ')}');
        }
        buffer.writeln(
          'Covered pairs: $coveredPairs, Habit-fallback pairs: $fallbackPairs',
        );
        debugPrint(buffer.toString());
        expect(coveredPairs, greaterThanOrEqualTo(30));
      },
    );

    test(
      'Custom data-only ChallengeTemplateSpec across all 3 families instantiates & renders cleanly without engine changes',
      () {
        final dbFile = File('assets/database/foods_master.db');
        expect(dbFile.existsSync(), isTrue);
        final masterDb = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
        addTearDown(masterDb.close);

        final weekStart = DateTime(2026, 12, 7);
        final snap = _buildSyntheticSnapshot(
          asOfDate: weekStart,
          goalType: GoalType.fatLoss,
          dietType: 'pure_veg',
          dailyTargetKcal: 1800.0,
          nutrientSummaries: [
            const NutrientRdaSummary(
              nutrientId: 1,
              slug: 'iron',
              displayName: 'Iron',
              category: 'mineral',
              unit: 'mg',
              avgDailyIntake: 5.0,
              coverageAdjustedDailyIntake: 5.0,
              targetRda: 19.0,
              isCustomGoal: false,
              coverageRatio: 0.90,
              pctRda: 26.3,
              coverageAdjustedPctRda: 26.3,
              deficitRatio: 0.74,
              isEligibleDeficit: true,
            ),
          ],
        );

        const customCatalog = [
          ChallengeTemplateSpec(
            id: 'custom_ng_iron_data_only',
            family: ChallengeFamily.nutrientGap,
            titleTemplate: 'Custom {nutrient} Boost ({n}d)',
            descriptionTemplate:
                'Hit {nutrient} >= {threshold} or log {hintServings} on {n} days.',
            ruleKind: ChallengeRuleKind.daysHit,
            metric: 'nutrient_rda',
            signalGroup: 'custom_iron',
            nutrientId: 1,
            params: {
              'nutrientLabel': 'Iron',
              'rdaThresholdPct': 80.0,
              'minDays': 3,
              'maxDays': 5,
            },
            dataNeeds: ChallengeDataNeeds(
              minLoggedDays: 3,
              minMicroCoverageRatio: 0.60,
            ),
            legacyChallengeType: ChallengeType.micronutrientFix,
          ),
          ChallengeTemplateSpec(
            id: 'custom_hab_fermented_foods',
            family: ChallengeFamily.habit,
            titleTemplate: 'Custom Fermented Foods ({n}d)',
            descriptionTemplate:
                'Log >= {target} fermented serving(s) on {n} days.',
            ruleKind: ChallengeRuleKind.daysHit,
            metric: 'custom_fermented_servings',
            signalGroup: 'custom_gut',
            params: {
              'defaultDays': 4,
              'minDays': 3,
              'maxDays': 6,
              'target': 2,
              'threshold': 2.0,
              'defaultSeverity': 0.70,
            },
            dataNeeds: ChallengeDataNeeds(minLoggedDays: 3),
            legacyChallengeType: ChallengeType.produceBooster,
          ),
          ChallengeTemplateSpec(
            id: 'custom_wc_screen_free_dinner',
            family: ChallengeFamily.wildcard,
            titleTemplate: 'Custom Mindful Meal ({n} {unit})',
            descriptionTemplate:
                'Enjoy {n} distraction-free dinner under {kcalTarget} kcal.',
            ruleKind: ChallengeRuleKind.singleDay,
            metric: 'custom_mindful_dinner_day',
            signalGroup: 'custom_wildcard_mindful',
            wildcardSubtype: 'mindful_dinner',
            params: {'minMinutes': 20},
            dataNeeds: ChallengeDataNeeds(minLoggedDays: 1),
            unit: 'day',
            legacyChallengeType: ChallengeType.produceBooster,
          ),
        ];

        final deck = ChallengeGenerationService.generateAdaptiveChallengesV2(
          snapshot: snap,
          db: masterDb,
          weekStart: weekStart,
          catalog: customCatalog,
        );

        expect(deck.length, equals(3));
        expect(
          deck.map((c) => c.templateId).toSet(),
          equals({
            'custom_ng_iron_data_only',
            'custom_hab_fermented_foods',
            'custom_wc_screen_free_dinner',
          }),
        );

        for (final ch in deck) {
          expect(
            ch.title.contains('{'),
            isFalse,
            reason: 'Unrendered placeholder in title: ${ch.title}',
          );
          expect(
            ch.description.contains('{'),
            isFalse,
            reason: 'Unrendered placeholder in desc: ${ch.description}',
          );
        }

        final ng = deck.firstWhere(
          (c) => c.templateId == 'custom_ng_iron_data_only',
        );
        expect(ng.title, startsWith('Custom Iron Boost ('));
        expect(ng.description, contains('15mg'));
        expect(ng.description, contains(' x '));
        final hab = deck.firstWhere(
          (c) => c.templateId == 'custom_hab_fermented_foods',
        );
        expect(hab.title, equals('Custom Fermented Foods (4d)'));
        expect(
          hab.description,
          equals('Log >= 2 fermented serving(s) on 4 days.'),
        );
        final wc = deck.firstWhere(
          (c) => c.templateId == 'custom_wc_screen_free_dinner',
        );
        expect(wc.title, equals('Custom Mindful Meal (1 day)'));
        expect(
          wc.description,
          equals('Enjoy 1 distraction-free dinner under 1800 kcal.'),
        );
      },
    );

    test(
      'Per-food hintServingsByFoodId strictly obeys calorie & class gram caps across every hintFoodId',
      () {
        final dbFile = File('assets/database/foods_master.db');
        expect(dbFile.existsSync(), isTrue);
        final masterDb = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
        addTearDown(masterDb.close);

        // Verify Soy Milk subgroup and Amaranth leafy_greens classification
        expect(
          WholeFoodHintClassifier.foodSubgroup(
            'Soy Milk (Unsweetened)',
            'Dairy & Beverages',
          ),
          equals('soy'),
        );
        expect(
          WholeFoodHintClassifier.foodSubgroup(
            'Amaranth Leaves (Chaulai/Keerai)',
            'Fruits & Produce',
          ),
          equals('leafy_greens'),
        );

        const targetCalories = 1800.0;
        const kcalCap = 216.0; // min(250, 0.12 * 1800)
        final weekStart = DateTime(2026, 12, 7);
        final unitsByFood = WholeFoodHintClassifier.loadPortionUnitsByFood(
          masterDb,
        );

        final nutrientDefs = masterDb
            .select(
              'SELECT id, slug, display_name, category, unit, default_rda_male FROM nutrient_definitions ORDER BY id;',
            )
            .toList();
        const forbiddenIds = {4, 6, 25, 30, 31, 32};
        final summaries = <NutrientRdaSummary>[
          for (final r in nutrientDefs)
            NutrientRdaSummary(
              nutrientId: (r['id'] as num).toInt(),
              slug: r['slug'] as String,
              displayName: r['display_name'] as String,
              category: r['category'] as String,
              unit: r['unit'] as String,
              avgDailyIntake: (r['default_rda_male'] as num).toDouble() * 0.40,
              coverageAdjustedDailyIntake:
                  (r['default_rda_male'] as num).toDouble() * 0.40,
              targetRda: (r['default_rda_male'] as num).toDouble(),
              isCustomGoal: false,
              coverageRatio: 0.90,
              pctRda: 40.0,
              coverageAdjustedPctRda: 40.0,
              deficitRatio: !forbiddenIds.contains((r['id'] as num).toInt())
                  ? 0.60
                  : 0.0,
              isEligibleDeficit:
                  !forbiddenIds.contains((r['id'] as num).toInt()) &&
                  (r['default_rda_male'] as num).toDouble() > 0,
            ),
        ];

        // Check every nutrient_gap template across all 4 diets
        final ngSpecs = ChallengeCatalogDefinitions.all
            .where((s) => s.family == ChallengeFamily.nutrientGap)
            .toList();
        for (final diet in ['vegan', 'pure_veg', 'eggetarian', 'non_veg']) {
          final snap = _buildSyntheticSnapshot(
            asOfDate: weekStart,
            goalType: GoalType.fatLoss,
            dietType: diet,
            avgDailyProteinG: 65.0,
            proteinTargetG: 150.0,
            dailyTargetKcal: targetCalories,
            nutrientSummaries: summaries,
          );
          final deck = ChallengeGenerationService.generateAdaptiveChallengesV2(
            snapshot: snap,
            db: masterDb,
            weekStart: weekStart,
            catalog: [
              ...ngSpecs,
              ...ChallengeCatalogDefinitions.all.where(
                (s) => s.family == ChallengeFamily.wildcard,
              ),
            ],
          );

          for (final ch in deck) {
            if (ch.hintFoodIds == null || ch.hintFoodIds!.isEmpty) continue;
            final payload = jsonDecode(ch.rulePayload!) as Map<String, dynamic>;
            final servingsMap = (payload['hintServingsByFoodId'] as Map)
                .cast<String, dynamic>();
            expect(payload.containsKey('kServings'), isFalse);

            for (final fid in ch.hintFoodIds!) {
              final servings = (servingsMap['$fid'] as num).toInt();
              expect(servings, greaterThanOrEqualTo(1));
              final f = masterDb.select(
                'SELECT name, category, calories FROM foods WHERE id = ?;',
                [fid],
              ).first;
              final name = f['name'] as String;
              final cat = f['category'] as String;
              final cal100 = (f['calories'] as num).toDouble();
              final serving = WholeFoodHintClassifier.pickServingUnit(
                foodName: name,
                category: cat,
                caloriesPer100g: cal100,
                kcalCap: kcalCap,
                units: unitsByFood[fid] ?? const [],
              )!;
              final totalKcal = servings * cal100 * (serving.grams / 100.0);
              final totalGrams = servings * serving.grams;
              final maxGrams = WholeFoodHintClassifier.classMaxGrams(name, cat);

              expect(
                totalKcal,
                lessThanOrEqualTo(kcalCap + 0.01),
                reason:
                    '$name ($servings x ${serving.name}) = $totalKcal kcal > $kcalCap',
              );
              expect(
                totalGrams,
                lessThanOrEqualTo(maxGrams + 0.01),
                reason: '$name ($servings x ${serving.grams}g) > $maxGrams g',
              );
              final shortName = WholeFoodHintClassifier.shortFoodName(name);
              expect(ch.description, contains('$servings x $shortName'));
            }
          }
        }
      },
    );
  });
}
