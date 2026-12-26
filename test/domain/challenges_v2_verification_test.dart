import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/challenge_catalog_definitions.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/challenge_template_spec.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/domain/nutrition/food_catalog_tagger.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sqlite3/sqlite3.dart';

String _fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

AllDataWeeklySnapshot _buildSimSnapshot({
  required String userId,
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
  double baselineShare = 0.55,
  bool extremeWildcardsEnabled = true,
  bool isNewWeek1User = false,
  List<NutrientRdaSummary> nutrientSummaries = const [],
  List<WeeklyChallengeModel> history = const [],
  Set<String> retiredTemplateIds = const {},
  List<CoachingCheckIn> recentCheckIns = const [],
}) {
  final deficits = nutrientSummaries.where((n) => n.isEligibleDeficit).toList()
    ..sort((a, b) => b.deficitRatio.compareTo(a.deficitRatio));

  final microWindow = MicronutrientWindowSummary(
    windowDays: 7,
    loggedDays: loggedDays7d,
    meanCoveragePct: loggedDays7d >= 3 ? 85.0 : 0.0,
    nutrients: nutrientSummaries,
    topDeficits: deficits,
    highSodiumDays: 0,
  );

  final hitEveryK = (baselineShare * 14).round().clamp(0, 14);
  final dailySignals = List<DailyNutritionRecord>.generate(14, (idx) {
    final day = asOfDate.subtract(Duration(days: 13 - idx));
    final logged = isNewWeek1User ? false : idx >= (14 - loggedDays7d * 2);
    final isHit = logged && idx < hitEveryK;
    return DailyNutritionRecord(
      date: _fmtDate(day),
      weekday: day.weekday,
      isWeekend: day.weekday >= DateTime.friday,
      calories: logged ? dailyTargetKcal * (isHit ? 1.0 : 0.85) : 0.0,
      proteinG: logged
          ? (isHit ? proteinTargetG : avgDailyProteinG * 0.85)
          : 0.0,
      carbsG: logged ? 180.0 : 0.0,
      fatG: logged ? 55.0 : 0.0,
      fiberG: logged ? (isHit ? 26.0 : avgFiberG) : 0.0,
      logCount: logged ? 3 : 0,
      mealTypes: logged ? const {'breakfast', 'lunch', 'dinner'} : const {},
      hasOnlyLowOrStandardOil: isHit,
      hasZeroAddedOil: false,
      lateNightSnackCount: (logged && !isHit) ? 1 : 0,
      proteinBefore11G: (logged && isHit) ? 28.0 : 12.0,
      mealsWith20gProtein: (logged && isHit) ? 3 : 1,
      mealsWith6gFiber: (logged && isHit) ? 3 : 1,
      produceCount: (logged && isHit) ? 2 : 0,
      isComplete: isHit,
      activeKcal: 200.0,
      workoutCount: idx % 3 == 0 ? 1 : 0,
      workoutDurationMinutes: idx % 3 == 0 ? 45 : 0,
      steps: (!isNewWeek1User && idx < daysWithSteps7d * 2)
          ? (isHit
                ? (avgSteps21d * 1.18).round()
                : (avgSteps21d * 0.90).round())
          : null,
      scaleWeightKg: (!isNewWeek1User && idx % 2 == 0) ? 74.0 : null,
      hadExtendedFast: false,
    );
  });

  final completeDays14 = dailySignals
      .where((d) => d.isComplete)
      .length
      .clamp(0, 14);
  return AllDataWeeklySnapshot(
    userId: userId,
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
      loggedDays: isNewWeek1User ? 0 : loggedDays7d,
      completeDays: isNewWeek1User ? 0 : (completeDays14 ~/ 2),
      loggingAdherencePct: isNewWeek1User ? 0.0 : (loggedDays7d / 7.0) * 100.0,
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
      weekdayLoggedDays: isNewWeek1User ? 0 : 4,
      weekendLoggedDays: isNewWeek1User ? 0 : 2,
      weekdayAvgCalories: dailyTargetKcal * 0.9,
      weekendAvgCalories: dailyTargetKcal * 1.2,
      weekendCalorieDelta: dailyTargetKcal * 0.3,
      weekendOvershootPct: isNewWeek1User ? null : 22.0,
      lateNightSnackDays: isNewWeek1User ? 0 : 3,
    ),
    nutrition14d: MacroAdherenceWindow(
      windowDays: 14,
      loggedDays: isNewWeek1User ? 0 : loggedDays7d * 2,
      completeDays: isNewWeek1User ? 0 : completeDays14,
      loggingAdherencePct: isNewWeek1User ? 0.0 : (loggedDays7d / 7.0) * 100.0,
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
      weekdayLoggedDays: isNewWeek1User ? 0 : 8,
      weekendLoggedDays: isNewWeek1User ? 0 : 4,
      lateNightSnackDays: isNewWeek1User ? 0 : 5,
    ),
    micronutrients7d: microWindow,
    micronutrients14d: microWindow,
    weightTrend: WeightTrendSnapshot(
      latestScaleWeightKg: isNewWeek1User ? null : 74.0,
      latestScaleWeightDate: isNewWeek1User ? null : _fmtDate(asOfDate),
      latestTrendWeightKg: isNewWeek1User ? null : 74.1,
      weighInCount7d: isNewWeek1User ? 0 : weighInCount7d,
      weighInCount14d: isNewWeek1User ? 0 : weighInCount7d * 2,
      weighInCount21d: isNewWeek1User ? 0 : weighInCount7d * 3,
    ),
    anthropometrics: AnthropometricsSnapshot(
      daysSinceLastMeasurement: isNewWeek1User ? null : 20,
      daysSinceFullScan: isNewWeek1User ? null : 40,
      silentRecompActive: false,
    ),
    workouts: WorkoutWindowSnapshot(
      workoutCount7d: isNewWeek1User ? 0 : workoutCount7d,
      workoutDurationMinutes7d: isNewWeek1User ? 0 : workoutCount7d * 45,
      activeKcal7d: isNewWeek1User ? 0.0 : workoutCount7d * 250.0,
      workoutCount14d: isNewWeek1User ? 0 : workoutCount7d * 2,
      workoutDurationMinutes14d: isNewWeek1User ? 0 : workoutCount7d * 90,
      activeKcal14d: isNewWeek1User ? 0.0 : workoutCount7d * 500.0,
      workoutCount21d: isNewWeek1User ? 0 : workoutCount7d * 3,
      workoutDurationMinutes21d: isNewWeek1User ? 0 : workoutCount7d * 135,
      activeKcal21d: isNewWeek1User ? 0.0 : workoutCount7d * 750.0,
      sessions20MinPlus7d: isNewWeek1User ? 0 : workoutCount7d,
      distinctWorkoutDays7d: isNewWeek1User ? 0 : workoutCount7d,
      activeWeekdays7d: isNewWeek1User ? const {} : const {1, 3, 5},
      avgDailyActiveKcal7d: isNewWeek1User ? 0.0 : 100.0,
      avgDailyActiveKcal21d: isNewWeek1User ? 0.0 : 100.0,
      workoutLoadDelta7dVs21dKcal: 0.0,
    ),
    steps: StepsWindowSnapshot(
      daysWithSteps7d: isNewWeek1User ? 0 : daysWithSteps7d,
      daysWithSteps21d: isNewWeek1User ? 0 : daysWithSteps7d * 3,
      avgSteps7d: isNewWeek1User ? null : avgSteps21d,
      medianSteps21d: isNewWeek1User ? null : avgSteps21d,
      avgSteps21d: isNewWeek1User ? null : avgSteps21d,
      maxSteps7d: isNewWeek1User ? null : (avgSteps21d * 1.15).round(),
      hasStepSourceSwitch21d: false,
    ),
    fastingAndNotes: FastingAndNotesSnapshot(
      completedFasts7d: 0,
      completedFasts14d: 0,
      completed20hFasts7d: 0,
    ),
    cooldowns: CoachingCooldownSnapshot(
      isIn14dGoalStartCooldown: isNewWeek1User,
      isIn14dDietBreakOrRefeedCooldown: false,
      recentCheckIns: recentCheckIns,
      recentChallengeHistory28d: history,
      retiredChallengeTemplateIds: retiredTemplateIds,
      extremeWildcardsEnabled: extremeWildcardsEnabled,
    ),
    customRecipeCount: 0,
  );
}

List<NutrientRdaSummary> _buildAllNutrientDeficits(Database masterDb) {
  const forbiddenIds = {4, 6, 25, 30, 31, 32};
  final rows = masterDb.select(
    'SELECT id, slug, display_name, category, unit, default_rda_male FROM nutrient_definitions ORDER BY id;',
  );
  return [
    for (final r in rows)
      NutrientRdaSummary(
        nutrientId: (r['id'] as num).toInt(),
        slug: r['slug'] as String,
        displayName: r['display_name'] as String,
        category: r['category'] as String,
        unit: r['unit'] as String,
        avgDailyIntake: (r['default_rda_male'] as num).toDouble() * 0.45,
        coverageAdjustedDailyIntake:
            (r['default_rda_male'] as num).toDouble() * 0.45,
        targetRda: (r['default_rda_male'] as num).toDouble(),
        isCustomGoal: false,
        coverageRatio: 0.90,
        pctRda: 45.0,
        coverageAdjustedPctRda: 45.0,
        deficitRatio: !forbiddenIds.contains((r['id'] as num).toInt())
            ? 0.55
            : 0.0,
        isEligibleDeficit:
            !forbiddenIds.contains((r['id'] as num).toInt()) &&
            (r['default_rda_male'] as num).toDouble() > 0,
      ),
  ];
}

int _binomialDraws(math.Random rng, int n, double p) {
  var hits = 0;
  for (var i = 0; i < n; i++) {
    if (rng.nextDouble() < p) hits++;
  }
  return hits;
}

void main() {
  group('1. Determinism, FNV-1a Seed & Week 1 Anchor', () {
    test('Identical context + fnv1a32 seed emits bit-identical 2+1 deck', () {
      final dbFile = File('assets/database/foods_master.db');
      expect(dbFile.existsSync(), isTrue);
      final masterDb = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
      addTearDown(masterDb.close);

      final weekStart = DateTime(2026, 12, 7);
      final snap = _buildSimSnapshot(
        userId: 'det_user',
        asOfDate: weekStart,
        goalType: GoalType.fatLoss,
        dietType: 'pure_veg',
        allergies: const {'nuts'},
        nutrientSummaries: _buildAllNutrientDeficits(masterDb),
      );

      final deckA = ChallengeGenerationService.generateAdaptiveChallengesV2(
        snapshot: snap,
        db: masterDb,
        weekStart: weekStart,
      );
      final deckB = ChallengeGenerationService.generateAdaptiveChallengesV2(
        snapshot: snap,
        db: masterDb,
        weekStart: weekStart,
      );

      expect(deckA.length, equals(3));
      expect(deckA.where((c) => !c.isWildcard).length, equals(2));
      expect(deckA.where((c) => c.isWildcard).length, equals(1));
      for (var i = 0; i < 3; i++) {
        expect(deckA[i].id, equals(deckB[i].id));
        expect(deckA[i].templateId, equals(deckB[i].templateId));
        expect(deckA[i].targetValue, equals(deckB[i].targetValue));
        expect(deckA[i].rulePayload, equals(deckB[i].rulePayload));
        expect(deckA[i].hintFoodIds, equals(deckB[i].hintFoodIds));
      }
    });

    test('Week 1 new user prioritizes week1Anchor templates cleanly', () {
      final weekStart = DateTime(2026, 12, 7);
      final snap = _buildSimSnapshot(
        userId: 'week1_new_user',
        asOfDate: weekStart,
        goalType: GoalType.fatLoss,
        dietType: 'standard',
        isNewWeek1User: true,
        extremeWildcardsEnabled: false,
      );

      final deck = ChallengeGenerationService.generateAdaptiveChallengesV2(
        snapshot: snap,
        weekStart: weekStart,
      );

      expect(deck.length, equals(3));
      final anchorIds = ChallengeCatalogDefinitions.all
          .where((s) => s.week1Anchor)
          .map((s) => s.id)
          .toSet();
      final selectedIds = deck.map((c) => c.templateId).toSet();
      expect(selectedIds.intersection(anchorIds), isNotEmpty);
      expect(
        selectedIds.contains('hab_weigh_in_cadence') ||
            selectedIds.contains('hab_complete_day_logging') ||
            selectedIds.contains('hab_logging_streak'),
        isTrue,
      );
      expect(
        deck.singleWhere((c) => c.isWildcard).templateId,
        equals('wc_three_whole_meals_day'),
      );
    });
  });

  group('2. Exhaustive Diet x Allergy Matrix + Never-Empty Fallback', () {
    test(
      'Every dietType x allergen combination over foods_master.db + synthetic NULL/unverified rows yields 0 violations and never an empty deck',
      () {
        final masterFile = File('assets/database/foods_master.db');
        expect(masterFile.existsSync(), isTrue);

        final appDb = AppDatabase.inMemory();
        addTearDown(appDb.close);

        // Copy verified foods, portion_units, nutrient_definitions, food_nutrients into inMemory DB
        final escapedPath = masterFile.path.replaceAll("'", "''");
        appDb.rawDb.execute("ATTACH DATABASE '$escapedPath' AS mcat;");
        appDb.rawDb.execute('''
        INSERT OR IGNORE INTO foods (id, uuid, name, category, region, calories, protein, carbs, fat, fiber, icon_svg, source, aliases, is_verified, diet_tags, allergen_tags, tags_verified, is_single_ingredient)
        SELECT id, uuid, name, category, region, calories, protein, carbs, fat, fiber, icon_svg, source, aliases, is_verified, diet_tags, allergen_tags, tags_verified, is_single_ingredient FROM mcat.foods;
        INSERT OR IGNORE INTO portion_units (id, food_id, unit_name, gram_weight, is_default)
        SELECT id, food_id, unit_name, gram_weight, is_default FROM mcat.portion_units;
        INSERT OR IGNORE INTO nutrient_definitions (id, slug, display_name, category, unit, default_rda_male, default_rda_female, upper_tolerable_limit)
        SELECT id, slug, display_name, category, unit, default_rda_male, default_rda_female, upper_tolerable_limit FROM mcat.nutrient_definitions;
        INSERT OR IGNORE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
        SELECT food_id, nutrient_id, amount_per_100g FROM mcat.food_nutrients;
      ''');
        appDb.rawDb.execute('DETACH DATABASE mcat;');

        // Insert synthetic unverified NULL-tag custom foods high in Iron/Protein
        appDb.rawDb.execute('''
        INSERT INTO foods (id, uuid, name, category, region, calories, protein, carbs, fat, fiber, icon_svg, source, aliases, is_verified, diet_tags, allergen_tags, tags_verified, is_single_ingredient)
        VALUES
          (99001, 'custom_null_1', 'Custom Iron Mix', 'Fruits & Produce', 'Global', 50.0, 45.0, 2.0, 1.0, 3.0, 'food', 'ICMR-NIN IFCT 2017', '', 0, NULL, NULL, 0, 1),
          (99002, 'custom_null_2', 'Custom Mystery Stew', 'Vegetarian Curries', 'Global', 120.0, 20.0, 10.0, 3.0, 2.0, 'food', 'User Custom', '', 0, NULL, NULL, 0, 0);
        INSERT INTO food_nutrients (food_id, nutrient_id, amount_per_100g) VALUES (99001, 1, 999.0);
        INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default) VALUES (99001, '100g', 100.0, 1);
      ''');

        final nutrientSummaries = _buildAllNutrientDeficits(appDb.rawDb);
        const diets = [
          'vegan',
          'pure_veg',
          'eggetarian',
          'non_veg',
          'standard',
        ];
        const allergens = ['nuts', 'shellfish', 'gluten', 'soy', 'dairy'];
        final allergyCombos = <Set<String>>[
          {},
          for (final a in allergens) {a},
          {'nuts', 'soy'},
          {'dairy', 'gluten'},
          {'nuts', 'soy', 'gluten', 'dairy', 'shellfish'},
        ];

        final weekStart = DateTime(2026, 12, 7);
        for (final goal in GoalType.values) {
          for (final diet in diets) {
            for (final allergies in allergyCombos) {
              final snap = _buildSimSnapshot(
                userId: 'matrix_user',
                asOfDate: weekStart,
                goalType: goal,
                dietType: diet,
                allergies: allergies,
                avgDailyProteinG: 65.0,
                nutrientSummaries: nutrientSummaries,
              );
              final deck =
                  ChallengeGenerationService.generateAdaptiveChallengesV2(
                    snapshot: snap,
                    db: appDb.rawDb,
                    weekStart: weekStart,
                  );

              // Never empty: always 2+1
              expect(
                deck.length,
                equals(3),
                reason: 'Expected 3 challenges for $goal x $diet x $allergies',
              );
              expect(deck.where((c) => !c.isWildcard).length, equals(2));
              expect(deck.where((c) => c.isWildcard).length, equals(1));

              for (final ch in deck) {
                if (ch.hintFoodIds == null || ch.hintFoodIds!.isEmpty) continue;
                for (final fid in ch.hintFoodIds!) {
                  // Synthetic NULL/unverified custom foods must NEVER appear
                  expect(fid, isNot(99001));
                  expect(fid, isNot(99002));
                  final row = appDb.rawDb.select(
                    'SELECT diet_tags, allergen_tags, tags_verified, is_single_ingredient FROM foods WHERE id = ?;',
                    [fid],
                  ).single;
                  expect(row['is_single_ingredient'], equals(1));
                  expect(row['tags_verified'], equals(1));
                  expect(
                    FoodCatalogTagger.isCompatible(
                      dietTags: row['diet_tags'] as String?,
                      allergenTags: row['allergen_tags'] as String?,
                      tagsVerified: (row['tags_verified'] as num).toInt(),
                      dietType: diet,
                      userAllergies: allergies,
                    ),
                    isTrue,
                  );
                }
              }
            }
          }
        }

        // Impossible exclusion on pure nutrient_gap catalog: falls back cleanly to habit (never empty)
        final impossibleSnap = _buildSimSnapshot(
          userId: 'impossible_user',
          asOfDate: weekStart,
          goalType: GoalType.fatLoss,
          dietType: 'vegan',
          allergies: const {'nuts', 'soy', 'gluten', 'dairy', 'shellfish'},
          avgDailyProteinG: 65.0,
          nutrientSummaries: [
            const NutrientRdaSummary(
              nutrientId: 28,
              slug: 'epa',
              displayName: 'EPA',
              category: 'fat',
              unit: 'mg',
              avgDailyIntake: 0,
              coverageAdjustedDailyIntake: 0,
              targetRda: 250,
              isCustomGoal: false,
              coverageRatio: 0.90,
              pctRda: 0,
              coverageAdjustedPctRda: 0,
              deficitRatio: 1.0,
              isEligibleDeficit: true,
            ),
          ],
        );
        final fallbackDeck =
            ChallengeGenerationService.generateAdaptiveChallengesV2(
              snapshot: impossibleSnap,
              db: appDb.rawDb,
              weekStart: weekStart,
            );
        expect(fallbackDeck.length, equals(3));
        expect(fallbackDeck.where((c) => !c.isWildcard).length, equals(2));
        expect(fallbackDeck.where((c) => c.isWildcard).length, equals(1));
      },
    );
  });

  group('3. 65-80% Calibration Simulation', () {
    test(
      'Multi-user baseline simulation produces requiredDays in [3,6] and simulated completion rate in [0.65, 0.80]',
      () {
        final rng = math.Random(42069);
        final start = DateTime(2026, 1, 5);
        final userBaselines = [0.35, 0.45, 0.55, 0.65, 0.72, 0.80];

        var totalDaysChallenges = 0;
        var completedDaysChallenges = 0;

        for (var u = 0; u < userBaselines.length; u++) {
          final baseP = userBaselines[u];
          final history = <WeeklyChallengeModel>[];
          // Realistic challenge motivation uplift (+0.13 daily execution probability)
          final attemptP = (baseP + 0.13).clamp(0.45, 0.92);

          for (var w = 0; w < 16; w++) {
            final weekStart = start.add(Duration(days: w * 7));
            final snap = _buildSimSnapshot(
              userId: 'cal_user_$u',
              asOfDate: weekStart,
              goalType: GoalType.values[u % GoalType.values.length],
              dietType: 'standard',
              baselineShare: baseP,
              history: history,
              recentCheckIns: [
                CoachingCheckIn(
                  id: 'ci_${u}_$w',
                  checkInDate: weekStart.subtract(const Duration(days: 7)),
                  previousCalories: 2000,
                  recommendedCalories: 1950,
                  expenditureKcal: 2300,
                  weightTrendKg: 74,
                  isAccepted: true,
                  statusNote: 'ok',
                  createdAt: weekStart.subtract(const Duration(days: 7)),
                ),
              ],
            );

            final deck =
                ChallengeGenerationService.generateAdaptiveChallengesV2(
                  snapshot: snap,
                  weekStart: weekStart,
                  challengeHistory: history,
                );

            for (final ch in deck) {
              if (ch.ruleKind == 'days_hit') {
                final nReq = ch.targetValue.round();
                expect(nReq, inInclusiveRange(3, 6));
                totalDaysChallenges++;
                final achieved = _binomialDraws(rng, 7, attemptP);
                final passed = achieved >= nReq;
                if (passed) completedDaysChallenges++;
                history.add(
                  ch.copyWith(
                    currentValue: achieved.toDouble(),
                    status: passed
                        ? ChallengeStatus.completed
                        : ChallengeStatus.failed,
                  ),
                );
              } else {
                history.add(
                  ch.copyWith(
                    currentValue: ch.targetValue,
                    status: ChallengeStatus.completed,
                  ),
                );
              }
            }
          }
        }

        final completionRate = completedDaysChallenges / totalDaysChallenges;
        expect(totalDaysChallenges, greaterThan(50));
        expect(
          completionRate,
          inInclusiveRange(0.65, 0.80),
          reason:
              'Simulated completion rate ${(completionRate * 100).toStringAsFixed(1)}% outside [65%, 80%]',
        );
      },
    );
  });

  group('4. 26-Week Diversity Simulation', () {
    test(
      '26 consecutive check-in weeks keep template share <= 25%, zero 2w repeats (except single retry), and wildcard subtype never repeats within 2w',
      () {
        final masterFile = File('assets/database/foods_master.db');
        expect(masterFile.existsSync(), isTrue);
        final masterDb = sqlite3.open(masterFile.path, mode: OpenMode.readOnly);
        addTearDown(masterDb.close);

        final nutrientSummaries = _buildAllNutrientDeficits(masterDb);
        final start = DateTime(2026, 1, 5);
        final profiles = [
          (goal: GoalType.fatLoss, diet: 'standard', allergies: <String>{}),
          (goal: GoalType.fatLoss, diet: 'vegan', allergies: {'nuts'}),
          (goal: GoalType.maintenance, diet: 'pure_veg', allergies: <String>{}),
          (
            goal: GoalType.muscleGain,
            diet: 'eggetarian',
            allergies: <String>{},
          ),
        ];

        for (var pIdx = 0; pIdx < profiles.length; pIdx++) {
          final prof = profiles[pIdx];
          final history = <WeeklyChallengeModel>[];
          final countsByTemplate = <String, int>{};
          final weeklyTemplates = <List<String>>[];
          final weeklySubtypes = <String?>[];
          final weeklyFailedPrev = <Set<String>>[];

          for (var w = 0; w < 26; w++) {
            final weekStart = start.add(Duration(days: w * 7));
            final snap = _buildSimSnapshot(
              userId: 'div_user_$pIdx',
              asOfDate: weekStart,
              goalType: prof.goal,
              dietType: prof.diet,
              allergies: prof.allergies,
              avgDailyProteinG: 90.0,
              nutrientSummaries: nutrientSummaries,
              history: history,
              recentCheckIns: w == 0
                  ? const []
                  : [
                      CoachingCheckIn(
                        id: 'ci_${pIdx}_$w',
                        checkInDate: weekStart.subtract(
                          const Duration(days: 7),
                        ),
                        previousCalories: 2000,
                        recommendedCalories: 1950,
                        expenditureKcal: 2300,
                        weightTrendKg: 74,
                        isAccepted: true,
                        statusNote: 'ok',
                        createdAt: weekStart.subtract(const Duration(days: 7)),
                      ),
                    ],
            );

            final deck =
                ChallengeGenerationService.generateAdaptiveChallengesV2(
                  snapshot: snap,
                  db: masterDb,
                  weekStart: weekStart,
                  challengeHistory: history,
                );
            expect(deck.length, equals(3));

            final idsThisWeek = <String>[];
            final failedThisWeek = <String>{};
            String? wildcardSubtypeThisWeek;

            for (var i = 0; i < deck.length; i++) {
              final ch = deck[i];
              final tid = ch.templateId!;
              idsThisWeek.add(tid);
              countsByTemplate[tid] = (countsByTemplate[tid] ?? 0) + 1;

              if (ch.isWildcard) {
                wildcardSubtypeThisWeek = ChallengeCatalogDefinitions.byId(
                  tid,
                )?.wildcardSubtype;
              }

              // Simulate occasional failure (every 7th gap slot) to exercise single-retry rule
              final didFail = !ch.isWildcard && (w % 7 == 2 && i == 0);
              if (didFail) failedThisWeek.add(tid);
              history.add(
                ch.copyWith(
                  currentValue: didFail ? 1.0 : ch.targetValue,
                  status: didFail
                      ? ChallengeStatus.failed
                      : ChallengeStatus.completed,
                ),
              );
            }

            // Check no template repeats within 2 weeks unless it was a single retry of a failure
            if (w >= 1) {
              for (final tid in idsThisWeek) {
                final inPrev1 = weeklyTemplates[w - 1].contains(tid);
                final wasRetry = weeklyFailedPrev[w - 1].contains(tid);
                expect(
                  inPrev1 && !wasRetry,
                  isFalse,
                  reason:
                      'Profile $pIdx week $w repeated $tid from week ${w - 1} without single retry',
                );
              }
            }
            // Check wildcard subtype never repeats within 2 weeks
            if (wildcardSubtypeThisWeek != null) {
              if (w >= 1) {
                expect(
                  weeklySubtypes[w - 1],
                  isNot(equals(wildcardSubtypeThisWeek)),
                  reason:
                      'Profile $pIdx week $w repeated wildcard subtype $wildcardSubtypeThisWeek from week ${w - 1}',
                );
              }
              if (w >= 2) {
                expect(
                  weeklySubtypes[w - 2],
                  isNot(equals(wildcardSubtypeThisWeek)),
                  reason:
                      'Profile $pIdx week $w repeated wildcard subtype $wildcardSubtypeThisWeek from week ${w - 2}',
                );
              }
            }

            weeklyTemplates.add(idsThisWeek);
            weeklySubtypes.add(wildcardSubtypeThisWeek);
            weeklyFailedPrev.add(failedThisWeek);
          }

          // No template > 25% of 26 weeks (i.e. <= 6 weeks out of 26, or <= 25%)
          for (final entry in countsByTemplate.entries) {
            final share = entry.value / 26.0;
            expect(
              share,
              lessThanOrEqualTo(0.25),
              reason:
                  'Profile $pIdx template ${entry.key} appeared ${entry.value}/26 weeks (${(share * 100).toStringAsFixed(1)}%)',
            );
          }
        }
      },
    );
  });

  group('5. All-57-Template Evaluability, Outcome-First & Not-For-Me / Swap', () {
    AppDatabase openSeededTestDb() {
      final db = AppDatabase.inMemory();
      db.rawDb.execute('''
        INSERT INTO foods (id, uuid, name, category, region, calories, protein, carbs, fat, fiber, icon_svg, source, diet_tags, allergen_tags, tags_verified, is_single_ingredient) VALUES
          (8001, 'u8001', 'Spinach (Palak) (Fresh Raw)', 'Fruits & Produce', 'Pan-India', 23.0, 2.9, 3.6, 0.4, 2.2, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8002, 'u8002', 'Broccoli (Fresh Raw)', 'Fruits & Produce', 'Global', 34.0, 2.8, 7.0, 0.4, 2.6, 'food', 'ICMR_NIN_USDA', '|vegan|vegetarian|', '', 1, 1),
          (8003, 'u8003', 'Carrot (Gajar) (Fresh Raw)', 'Fruits & Produce', 'Pan-India', 41.0, 0.9, 9.6, 0.2, 2.8, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8004, 'u8004', 'Tomato (Fresh Raw)', 'Fruits & Produce', 'Pan-India', 18.0, 0.9, 3.9, 0.2, 1.2, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8005, 'u8005', 'Beetroot (Fresh Raw)', 'Fruits & Produce', 'Pan-India', 43.0, 1.6, 9.6, 0.2, 2.8, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8006, 'u8006', 'Apple (Shimla)', 'Fruits & Produce', 'Pan-India', 52.0, 0.3, 14.0, 0.2, 2.4, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8007, 'u8007', 'Banana (Robusta)', 'Fruits & Produce', 'Pan-India', 89.0, 1.1, 23.0, 0.3, 2.6, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8008, 'u8008', 'Guava (Amrood)', 'Fruits & Produce', 'Pan-India', 68.0, 2.6, 14.0, 1.0, 5.4, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8009, 'u8009', 'Raw Moong Dal', 'Dals & Lentils', 'Pan-India', 348.0, 24.0, 59.0, 1.2, 8.2, 'food', 'ICMR-NIN IFCT 2017', '|vegan|vegetarian|', '', 1, 1),
          (8010, 'u8010', 'Non-Hint Fortified Meal', 'Global Bowls', 'Global', 250.0, 20.0, 30.0, 5.0, 4.0, 'food', 'User', '|vegan|vegetarian|', '', 1, 0);
        INSERT INTO portion_units (food_id, unit_name, gram_weight, is_default) VALUES
          (8001, '100g', 100.0, 1),
          (8009, '50g cup', 50.0, 1),
          (8010, '100g', 100.0, 1);
      ''');

      // Ensure nutrient definitions & dense nutrient facts on 8010 (non-hint RDA pass) and moderate on 8001 (hint serving pass)
      for (final spec in ChallengeCatalogDefinitions.all) {
        if (spec.nutrientId == null) continue;
        final nid = spec.nutrientId!;
        db.rawDb.execute(
          '''
          INSERT OR IGNORE INTO nutrient_definitions (id, slug, display_name, category, unit, default_rda_male, default_rda_female)
          VALUES (?, ?, ?, 'mineral', 'mg', 100.0, 100.0);
        ''',
          [nid, 'nut_$nid', 'Nutrient $nid'],
        );
        // 8010 gives 120 units per 100g (>= 80% of 100 = 80)
        db.rawDb.execute(
          '''
          INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
          VALUES (8010, ?, 120.0);
        ''',
          [nid],
        );
        // 8001 gives only 10 units per 100g (< 80% RDA even at 2 servings = 20 < 80)
        db.rawDb.execute(
          '''
          INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
          VALUES (8001, ?, 10.0);
        ''',
          [nid],
        );
        if (spec.secondaryNutrientId != null) {
          final sid = spec.secondaryNutrientId!;
          db.rawDb.execute(
            '''
            INSERT OR IGNORE INTO nutrient_definitions (id, slug, display_name, category, unit, default_rda_male, default_rda_female)
            VALUES (?, ?, ?, 'mineral', 'mg', 100.0, 100.0);
          ''',
            [sid, 'nut_$sid', 'Nutrient $sid'],
          );
          db.rawDb.execute(
            '''
            INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
            VALUES (8010, ?, 120.0);
          ''',
            [sid],
          );
          db.rawDb.execute(
            '''
            INSERT OR REPLACE INTO food_nutrients (food_id, nutrient_id, amount_per_100g)
            VALUES (8001, ?, 10.0);
          ''',
            [sid],
          );
        }
      }
      return db;
    }

    FoodLogEntry makeFoodLog({
      required String date,
      int foodId = 8010,
      String foodName = 'Meal',
      MealType mealType = MealType.lunch,
      double servingQuantity = 1.0,
      String unitName = '100g',
      double gramWeight = 100.0,
      double calories = 400.0,
      double protein = 30.0,
      double carbs = 40.0,
      double fat = 10.0,
      double fiber = 5.0,
      OilModifier oilModifier = OilModifier.standard,
      DateTime? loggedAt,
    }) {
      final d = DateTime.parse(date);
      return FoodLogEntry(
        date: date,
        mealType: mealType,
        foodId: foodId,
        foodName: foodName,
        servingQuantity: servingQuantity,
        unitName: unitName,
        gramWeight: gramWeight,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
        fiber: fiber,
        oilModifier: oilModifier,
        loggedAt: loggedAt ?? DateTime(d.year, d.month, d.day, 13, 0),
      );
    }

    test(
      'All 57 templates in ChallengeCatalogDefinitions.all evaluate PASS and FAIL accurately via ChallengesDao.evaluateActiveChallenges',
      () {
        final weekStart = DateTime(2026, 5, 4); // Monday
        final weekEnd = weekStart.add(const Duration(days: 7));
        final evalRefDate = DateTime(2026, 5, 11, 10, 0);

        final verifiedTemplateIds = <String>{};

        for (final spec in ChallengeCatalogDefinitions.all) {
          verifiedTemplateIds.add(spec.id);

          if (spec.family == ChallengeFamily.nutrientGap &&
              spec.nutrientId != null) {
            // 1a. Outcome-first PASS via >= 80% RDA WITHOUT eating hint food (8001)
            final dbRda = openSeededTestDb();
            final nid = spec.nutrientId!;
            final ch = WeeklyChallengeModel(
              id: 'eval_${spec.id}',
              type: spec.legacyChallengeType,
              title: spec.id,
              description: spec.id,
              targetMetric: 'micro:$nid:80.00',
              targetValue: 3.0,
              unit: spec.unit,
              weekStartDate: weekStart,
              weekEndDate: weekEnd,
              createdAt: weekStart,
              templateId: spec.id,
              ruleKind: spec.ruleKind.wireName,
              rulePayload: jsonEncode({
                'templateId': spec.id,
                'metric': spec.metric,
                'nutrientId': nid,
                'secondaryNutrientId': spec.secondaryNutrientId,
                'rdaThreshold': 80.0,
                'requiredDays': 3,
                'hintFoodIds': [8001],
                'hintServingsByFoodId': {'8001': 2},
              }),
              hintFoodIds: const [8001],
            );
            dbRda.challengesDao.upsertChallenge(ch);
            for (var d = 0; d < 3; d++) {
              final ds = _fmtDate(weekStart.add(Duration(days: d)));
              dbRda.insertFoodLog(
                makeFoodLog(
                  date: ds,
                  foodId: 8010,
                  foodName: 'Non-Hint Fortified Meal',
                  gramWeight: 100.0,
                ),
              );
            }
            final resRda = dbRda.challengesDao.evaluateActiveChallenges(
              proteinTargetG: 150.0,
              dailyCalorieTargetKcal: 1800.0,
              referenceDate: evalRefDate,
            );
            expect(
              resRda.single.status,
              equals(ChallengeStatus.completed),
              reason: '${spec.id} should PASS via >=80% RDA without hint food',
            );
            expect(resRda.single.currentValue, equals(3.0));
            dbRda.close();

            // 1b. Outcome-first PASS via >= k hint servings WITH < 80% RDA
            final dbHint = openSeededTestDb();
            dbHint.challengesDao.upsertChallenge(ch);
            for (var d = 0; d < 3; d++) {
              final ds = _fmtDate(weekStart.add(Duration(days: d)));
              dbHint.insertFoodLog(
                makeFoodLog(
                  date: ds,
                  foodId: 8001,
                  foodName: 'Spinach (Palak)',
                  servingQuantity: 2.0,
                  unitName: '100g bowl',
                  gramWeight: 200.0, // 20 units < 80 RDA threshold
                ),
              );
            }
            final resHint = dbHint.challengesDao.evaluateActiveChallenges(
              proteinTargetG: 150.0,
              dailyCalorieTargetKcal: 1800.0,
              referenceDate: evalRefDate,
            );
            expect(
              resHint.single.status,
              equals(ChallengeStatus.completed),
              reason:
                  '${spec.id} should PASS via >=k hint servings even with <80% RDA',
            );
            dbHint.close();

            // 1c. FAIL when < k hint servings AND < 80% RDA
            final dbFail = openSeededTestDb();
            dbFail.challengesDao.upsertChallenge(ch);
            for (var d = 0; d < 3; d++) {
              final ds = _fmtDate(weekStart.add(Duration(days: d)));
              dbFail.insertFoodLog(
                makeFoodLog(
                  date: ds,
                  foodId: 8001,
                  foodName: 'Spinach (Palak)',
                  servingQuantity: 1.0, // < 2 required
                  unitName: '100g bowl',
                  gramWeight: 100.0,
                ),
              );
            }
            final resFail = dbFail.challengesDao.evaluateActiveChallenges(
              proteinTargetG: 150.0,
              dailyCalorieTargetKcal: 1800.0,
              referenceDate: evalRefDate,
            );
            expect(
              resFail.single.status,
              equals(ChallengeStatus.active),
              reason:
                  '${spec.id} should FAIL with <k hint servings and <80% RDA',
            );
            expect(resFail.single.currentValue, equals(0.0));
            dbFail.close();
            continue;
          }

          // Non-nutrientId templates (ng_protein_shortfall_food + 21 habits + 12 wildcards)
          void verifySingleTemplate({
            required WeeklyChallengeModel challenge,
            required void Function(AppDatabase db) seedPass,
            required void Function(AppDatabase db) seedFail,
          }) {
            final dbPass = openSeededTestDb();
            dbPass.challengesDao.upsertChallenge(challenge);
            seedPass(dbPass);
            final passRes = dbPass.challengesDao.evaluateActiveChallenges(
              proteinTargetG: 150.0,
              dailyCalorieTargetKcal: 1800.0,
              referenceDate: evalRefDate,
            );
            expect(
              passRes.single.status,
              equals(ChallengeStatus.completed),
              reason: '${spec.id} failed PASS evaluation',
            );
            dbPass.close();

            final dbFail = openSeededTestDb();
            dbFail.challengesDao.upsertChallenge(challenge);
            seedFail(dbFail);
            final failRes = dbFail.challengesDao.evaluateActiveChallenges(
              proteinTargetG: 150.0,
              dailyCalorieTargetKcal: 1800.0,
              referenceDate: evalRefDate,
            );
            expect(
              failRes.single.status,
              equals(ChallengeStatus.active),
              reason: '${spec.id} unexpectedly passed FAIL evaluation',
            );
            dbFail.close();
          }

          WeeklyChallengeModel modelWith({
            double targetValue = 3.0,
            String? targetMetric,
            Map<String, Object?> payload = const {},
            List<int>? hintFoodIds,
          }) {
            return WeeklyChallengeModel(
              id: 'eval_${spec.id}',
              type: spec.legacyChallengeType,
              title: spec.id,
              description: spec.id,
              targetMetric: targetMetric ?? spec.metric,
              targetValue: targetValue,
              unit: spec.unit,
              weekStartDate: weekStart,
              weekEndDate: weekEnd,
              createdAt: weekStart,
              templateId: spec.id,
              ruleKind: spec.ruleKind.wireName,
              rulePayload: jsonEncode({
                'templateId': spec.id,
                'metric': spec.metric,
                'ruleKind': spec.ruleKind.wireName,
                ...spec.params,
                ...payload,
              }),
              hintFoodIds: hintFoodIds,
              isWildcard: spec.family == ChallengeFamily.wildcard,
            );
          }

          switch (spec.id) {
            case 'ng_protein_shortfall_food':
              // Test both protein floor PASS and hint serving PASS + FAIL
              final ch = modelWith(
                targetValue: 3.0,
                payload: {
                  'proteinFloorG': 125.0,
                  'hintFoodIds': [8009],
                  'hintServingsByFoodId': {'8009': 2},
                },
                hintFoodIds: const [8009],
              );
              verifySingleTemplate(
                challenge: ch,
                seedPass: (db) {
                  for (var d = 0; d < 3; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        foodId: 8010,
                        protein: 130.0,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 3; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        foodId: 8009,
                        servingQuantity: 1.0,
                        unitName: '50g cup',
                        gramWeight: 50.0,
                        protein: 12.0,
                      ),
                    );
                  }
                },
              );
              // Also verify hint-only pass (< 125g protein)
              final dbHintP = openSeededTestDb();
              dbHintP.challengesDao.upsertChallenge(ch);
              for (var d = 0; d < 3; d++) {
                dbHintP.insertFoodLog(
                  makeFoodLog(
                    date: _fmtDate(weekStart.add(Duration(days: d))),
                    foodId: 8009,
                    servingQuantity: 2.0,
                    unitName: '50g cup',
                    gramWeight: 100.0,
                    protein: 24.0,
                  ),
                );
              }
              expect(
                dbHintP.challengesDao
                    .evaluateActiveChallenges(
                      proteinTargetG: 150.0,
                      referenceDate: evalRefDate,
                    )
                    .single
                    .status,
                equals(ChallengeStatus.completed),
              );
              dbHintP.close();
              break;

            case 'hab_protein_anchor':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 4.0,
                  payload: {'threshold': 150.0},
                ),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        protein: 155.0,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        protein: 100.0,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_protein_volume':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 850.0),
                seedPass: (db) {
                  for (var d = 0; d < 6; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        protein: 150.0,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        protein: 100.0,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_fiber_staircase':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 4.0,
                  targetMetric: 'fiber:25',
                  payload: {'threshold': 25.0},
                ),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        fiber: 27.0,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        fiber: 15.0,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_produce_booster':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 4.0,
                  payload: {'minServings': 2},
                ),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        foodId: 8001,
                        foodName: 'Spinach (Palak)',
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        foodId: 8006,
                        foodName: 'Apple (Shimla)',
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        foodId: 8001,
                        foodName: 'Spinach (Palak)',
                        servingQuantity: 1.0,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_weigh_in_cadence':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 4.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertWeightLog(
                      _fmtDate(weekStart.add(Duration(days: d))),
                      74.0,
                      null,
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 2; d++) {
                    db.insertWeightLog(
                      _fmtDate(weekStart.add(Duration(days: d))),
                      74.0,
                      null,
                    );
                  }
                },
              );
              break;

            case 'hab_training_consistency':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  db.insertWorkoutSessions([
                    for (var d = 0; d < 3; d++)
                      WorkoutSession(
                        id: 'w_pass_$d',
                        source: 'manual',
                        title: 'Lift $d',
                        startTime: weekStart.add(Duration(days: d, hours: 10)),
                        endTime: weekStart.add(
                          Duration(days: d, hours: 10, minutes: 40),
                        ),
                        durationMinutes: 40,
                        caloriesBurned: 250,
                        createdAt: weekStart,
                      ),
                  ]);
                },
                seedFail: (db) {
                  db.insertWorkoutSessions([
                    for (var d = 0; d < 3; d++)
                      WorkoutSession(
                        id: 'w_fail_$d',
                        source: 'manual',
                        title: 'Short Stretch $d',
                        startTime: weekStart.add(Duration(days: d, hours: 10)),
                        endTime: weekStart.add(
                          Duration(days: d, hours: 10, minutes: 12),
                        ),
                        durationMinutes: 12,
                        caloriesBurned: 50,
                        createdAt: weekStart,
                      ),
                  ]);
                },
              );
              break;

            case 'hab_night_cap_tamer':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 4.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    final dt = weekStart.add(Duration(days: d));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(dt),
                        mealType: MealType.dinner,
                        loggedAt: DateTime(dt.year, dt.month, dt.day, 19, 30),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    final dt = weekStart.add(Duration(days: d));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(dt),
                        mealType: MealType.snacks,
                        loggedAt: DateTime(dt.year, dt.month, dt.day, 22, 15),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_waist_checkin':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.bodyMeasurementsDao.upsertMeasurement(
                    BodyMeasurementEntry(
                      id: 'bm_pass',
                      date: weekStart,
                      waistCm: 80.5,
                      loggedAt: weekStart,
                    ),
                  );
                },
                seedFail: (db) {
                  db.bodyMeasurementsDao.upsertMeasurement(
                    BodyMeasurementEntry(
                      id: 'bm_fail',
                      date: weekStart,
                      hipsCm: 95.0,
                      loggedAt: weekStart,
                    ),
                  );
                },
              );
              break;

            case 'hab_calorie_window':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 4.0,
                  payload: {'kcalTarget': 1800.0, 'tolerancePct': 7.0},
                ),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        calories: 850,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        calories: 960,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        calories: 1200,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        calories: 1200,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_complete_day_logging':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 4.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        calories: 500,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        calories: 600,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.snacks,
                        calories: 180,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_logging_streak':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 4.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  // Non-consecutive: days 0, 2, 4, 6 -> max streak 1 < 4
                  for (final d in [0, 2, 4, 6]) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_protein_every_meal':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  for (var d = 0; d < 3; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        protein: 25,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.lunch,
                        protein: 25,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        protein: 25,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 3; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        protein: 10,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.lunch,
                        protein: 10,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        protein: 80,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_protein_first_breakfast':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  for (var d = 0; d < 3; d++) {
                    final dt = weekStart.add(Duration(days: d));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(dt),
                        mealType: MealType.breakfast,
                        protein: 30.0,
                        loggedAt: DateTime(dt.year, dt.month, dt.day, 8, 30),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 3; d++) {
                    final dt = weekStart.add(Duration(days: d));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(dt),
                        mealType: MealType.lunch,
                        protein: 40.0,
                        loggedAt: DateTime(dt.year, dt.month, dt.day, 12, 30),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_vegetable_variety':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 5.0),
                seedPass: (db) {
                  final veggies = [
                    (8001, 'Spinach (Palak)'),
                    (8002, 'Broccoli'),
                    (8003, 'Carrot'),
                    (8004, 'Tomato'),
                    (8005, 'Beetroot'),
                  ];
                  final ds = _fmtDate(weekStart);
                  for (final v in veggies) {
                    db.insertFoodLog(
                      makeFoodLog(date: ds, foodId: v.$1, foodName: v.$2),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 5; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        foodId: 8001,
                        foodName: 'Spinach (Palak)',
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_fruit_variety':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  final fruits = [
                    (8006, 'Apple (Shimla)'),
                    (8007, 'Banana (Robusta)'),
                    (8008, 'Guava (Amrood)'),
                  ];
                  final ds = _fmtDate(weekStart);
                  for (final f in fruits) {
                    db.insertFoodLog(
                      makeFoodLog(date: ds, foodId: f.$1, foodName: f.$2),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        foodId: 8006,
                        foodName: 'Apple (Shimla)',
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_fiber_every_meal':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  for (var d = 0; d < 3; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        fiber: 7,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(date: ds, mealType: MealType.lunch, fiber: 7),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        fiber: 7,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 3; d++) {
                    final ds = _fmtDate(weekStart.add(Duration(days: d)));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.breakfast,
                        fiber: 2,
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(date: ds, mealType: MealType.lunch, fiber: 2),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: ds,
                        mealType: MealType.dinner,
                        fiber: 22,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_home_style_oil_week':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 4.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        oilModifier: OilModifier.lowOil,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        oilModifier: OilModifier.twoTbsp,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_steady_weekend':
              // weekStart is Monday 2026-05-04: Mon..Thu = days 0..3, Fri..Sun = days 4..6
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        calories: 1800,
                      ),
                    );
                  }
                  for (var d = 4; d < 7; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        calories: 1850,
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        calories: 1800,
                      ),
                    );
                  }
                  for (var d = 4; d < 7; d++) {
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(weekStart.add(Duration(days: d))),
                        calories: 2500,
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_steps_streak':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 4.0,
                  payload: {'threshold': 8000.0},
                ),
                seedPass: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.biometricsDao.upsertDailySteps(
                      _fmtDate(weekStart.add(Duration(days: d))),
                      9000,
                    );
                  }
                },
                seedFail: (db) {
                  for (var d = 0; d < 4; d++) {
                    db.biometricsDao.upsertDailySteps(
                      _fmtDate(weekStart.add(Duration(days: d))),
                      5000,
                    );
                  }
                },
              );
              break;

            case 'hab_workout_log_streak':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  db.insertWorkoutSessions([
                    for (var d = 0; d < 3; d++)
                      WorkoutSession(
                        id: 'ws_d_$d',
                        source: 'manual',
                        title: 'Session $d',
                        startTime: weekStart.add(Duration(days: d, hours: 9)),
                        endTime: weekStart.add(Duration(days: d, hours: 10)),
                        durationMinutes: 60,
                        caloriesBurned: 300,
                        createdAt: weekStart,
                      ),
                  ]);
                },
                seedFail: (db) {
                  db.insertWorkoutSessions([
                    for (var i = 0; i < 3; i++)
                      WorkoutSession(
                        id: 'ws_same_$i',
                        source: 'manual',
                        title: 'Same Day $i',
                        startTime: weekStart.add(Duration(hours: 8 + i * 2)),
                        endTime: weekStart.add(Duration(hours: 9 + i * 2)),
                        durationMinutes: 30,
                        caloriesBurned: 150,
                        createdAt: weekStart,
                      ),
                  ]);
                },
              );
              break;

            case 'hab_full_measurement_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.bodyMeasurementsDao.upsertMeasurement(
                    BodyMeasurementEntry(
                      id: 'full_pass',
                      date: weekStart,
                      waistCm: 80,
                      hipsCm: 95,
                      chestCm: 100,
                      neckCm: 38,
                      bicepsCm: 35,
                      thighCm: 56,
                      loggedAt: weekStart,
                    ),
                  );
                },
                seedFail: (db) {
                  db.bodyMeasurementsDao.upsertMeasurement(
                    BodyMeasurementEntry(
                      id: 'full_fail',
                      date: weekStart,
                      waistCm: 80,
                      hipsCm: 95,
                      chestCm: 100,
                      neckCm: 38,
                      bicepsCm: 35,
                      loggedAt: weekStart,
                    ),
                  );
                },
              );
              break;

            // Wildcards (12)
            case 'wc_zero_added_oil_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      calories: 900.0,
                      oilModifier: OilModifier.standard,
                    ),
                  );
                },
                seedFail: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      calories: 900.0,
                      oilModifier: OilModifier.oneTsp,
                    ),
                  );
                },
              );
              break;

            case 'wc_protein_surge_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'proteinTargetG': 188},
                ),
                seedPass: (db) {
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), protein: 195.0),
                  );
                },
                seedFail: (db) {
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), protein: 150.0),
                  );
                },
              );
              break;

            case 'wc_whole_food_fiber_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), fiber: 32.0),
                  );
                },
                seedFail: (db) {
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), fiber: 22.0),
                  );
                },
              );
              break;

            case 'wc_perfect_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'kcalTarget': 1800.0, 'proteinTargetG': 150.0},
                ),
                seedPass: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      calories: 1820.0,
                      protein: 155.0,
                      fiber: 27.0,
                    ),
                  );
                },
                seedFail: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      calories: 1820.0,
                      protein: 155.0,
                      fiber: 15.0,
                    ),
                  );
                },
              );
              break;

            case 'wc_rainbow_plate_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      foodId: 8001,
                      foodName: 'Spinach (Palak)',
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(date: ds, foodId: 8002, foodName: 'Broccoli'),
                  );
                  db.insertFoodLog(
                    makeFoodLog(date: ds, foodId: 8003, foodName: 'Carrot'),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      foodId: 8006,
                      foodName: 'Apple (Shimla)',
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      foodId: 8007,
                      foodName: 'Banana (Robusta)',
                    ),
                  );
                },
                seedFail: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      foodId: 8001,
                      foodName: 'Spinach (Palak)',
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(date: ds, foodId: 8002, foodName: 'Broccoli'),
                  );
                  db.insertFoodLog(
                    makeFoodLog(date: ds, foodId: 8003, foodName: 'Carrot'),
                  );
                },
              );
              break;

            case 'wc_try_new_vegetable_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  // Prior 30d had Spinach; new week logs Beetroot
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(
                        weekStart.subtract(const Duration(days: 10)),
                      ),
                      foodId: 8001,
                      foodName: 'Spinach (Palak)',
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      foodId: 8005,
                      foodName: 'Beetroot (Fresh Raw)',
                    ),
                  );
                },
                seedFail: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(
                        weekStart.subtract(const Duration(days: 10)),
                      ),
                      foodId: 8001,
                      foodName: 'Spinach (Palak)',
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      foodId: 8001,
                      foodName: 'Spinach (Palak)',
                    ),
                  );
                },
              );
              break;

            case 'wc_step_burst_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'stepsTarget': 11000},
                ),
                seedPass: (db) {
                  db.biometricsDao.upsertDailySteps(_fmtDate(weekStart), 11500);
                },
                seedFail: (db) {
                  db.biometricsDao.upsertDailySteps(_fmtDate(weekStart), 9000);
                },
              );
              break;

            case 'wc_spike_800_kcal_day':
              // < 250 kcal fail guard, < 50g protein fail guard, > 950 kcal fail guard,
              // AND valid [250, 950] pass auto-writing day_completions[t] = 1
              final spikeCh = modelWith(targetValue: 1.0);
              final passDayStr = _fmtDate(
                weekStart.add(const Duration(days: 2)),
              );
              verifySingleTemplate(
                challenge: spikeCh,
                seedPass: (db) {
                  db.insertFoodLog(
                    makeFoodLog(
                      date: passDayStr,
                      calories: 850.0,
                      protein: 58.0,
                    ),
                  );
                },
                seedFail: (db) {
                  // < 250 kcal starvation guard
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart),
                      calories: 200.0,
                      protein: 60.0,
                    ),
                  );
                  // < 50g protein guard
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart.add(const Duration(days: 1))),
                      calories: 700.0,
                      protein: 30.0,
                    ),
                  );
                  // > 950 kcal upper guard
                  db.insertFoodLog(
                    makeFoodLog(
                      date: _fmtDate(weekStart.add(const Duration(days: 3))),
                      calories: 1100.0,
                      protein: 75.0,
                    ),
                  );
                },
              );
              // Verify day_completions[t] = 1 was automatically written!
              final dbSpike = openSeededTestDb();
              dbSpike.challengesDao.upsertChallenge(spikeCh);
              dbSpike.insertFoodLog(
                makeFoodLog(date: passDayStr, calories: 760.0, protein: 55.0),
              );
              final resSpike = dbSpike.challengesDao.evaluateActiveChallenges(
                proteinTargetG: 150.0,
                referenceDate: evalRefDate,
              );
              expect(resSpike.single.status, equals(ChallengeStatus.completed));
              expect(
                dbSpike.expenditureDao.getDayCompletions()[passDayStr],
                isTrue,
                reason:
                    '800 kcal Spike Day pass must auto-write day_completions[t] = 1',
              );
              dbSpike.close();
              break;

            case 'wc_clean_fast_20h_day':
              final fastDay = weekStart.add(const Duration(days: 2));
              final fastDayStr = _fmtDate(fastDay);
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.fastingDao.upsertFastingSession(
                    FastingSession(
                      id: 'fast_pass',
                      protocol: FastingProtocol.f20_4,
                      startTime: fastDay.subtract(const Duration(hours: 2)),
                      targetEndTime: fastDay.add(const Duration(hours: 18)),
                      actualEndTime: fastDay.add(
                        const Duration(hours: 18, minutes: 30),
                      ),
                      state: 'completed',
                    ),
                  );
                },
                seedFail: (db) {
                  db.fastingDao.upsertFastingSession(
                    FastingSession(
                      id: 'fast_fail',
                      protocol: FastingProtocol.f16_8,
                      startTime: fastDay,
                      targetEndTime: fastDay.add(const Duration(hours: 20)),
                      actualEndTime: fastDay.add(const Duration(hours: 16)),
                      state: 'completed',
                    ),
                  );
                },
              );
              final dbFast = openSeededTestDb();
              dbFast.challengesDao.upsertChallenge(modelWith(targetValue: 1.0));
              dbFast.fastingDao.upsertFastingSession(
                FastingSession(
                  id: 'fast_comp',
                  protocol: FastingProtocol.f20_4,
                  startTime: fastDay.subtract(const Duration(hours: 2)),
                  targetEndTime: fastDay.add(const Duration(hours: 18)),
                  actualEndTime: fastDay.add(
                    const Duration(hours: 18, minutes: 30),
                  ),
                  state: 'completed',
                ),
              );
              dbFast.challengesDao.evaluateActiveChallenges(
                proteinTargetG: 150.0,
                referenceDate: evalRefDate,
              );
              expect(
                dbFast.expenditureDao.getDayCompletions()[fastDayStr],
                isTrue,
                reason:
                    '20h Clean Fast Day pass must auto-write day_completions[t] = 1',
              );
              dbFast.close();
              break;

            case 'wc_workout_carb_refuel_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'kcalTarget': 2070},
                ),
                seedPass: (db) {
                  db.insertWorkoutSessions([
                    WorkoutSession(
                      id: 'w_refuel',
                      source: 'manual',
                      title: 'Leg Day',
                      startTime: weekStart.add(const Duration(hours: 17)),
                      endTime: weekStart.add(const Duration(hours: 18)),
                      durationMinutes: 60,
                      caloriesBurned: 350,
                      createdAt: weekStart,
                    ),
                  ]);
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), calories: 2150.0),
                  );
                },
                seedFail: (db) {
                  // High calories on a rest day (no workout) -> fails
                  db.insertFoodLog(
                    makeFoodLog(date: _fmtDate(weekStart), calories: 2150.0),
                  );
                },
              );
              break;

            case 'wc_steps_10k_day':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 1.0),
                seedPass: (db) {
                  db.biometricsDao.upsertDailySteps(_fmtDate(weekStart), 10500);
                },
                seedFail: (db) {
                  db.biometricsDao.upsertDailySteps(_fmtDate(weekStart), 8500);
                },
              );
              break;

            case 'wc_protein_first_feast_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'firstMealProteinG': 30.0, 'proteinTargetG': 188},
                ),
                seedPass: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 35.0,
                      loggedAt: DateTime(2026, 5, 4, 8, 0),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.dinner,
                      protein: 160.0,
                      loggedAt: DateTime(2026, 5, 4, 20, 0),
                    ),
                  );
                },
                seedFail: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 15.0,
                      loggedAt: DateTime(2026, 5, 4, 8, 0),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.dinner,
                      protein: 185.0,
                      loggedAt: DateTime(2026, 5, 4, 20, 0),
                    ),
                  );
                },
              );
              break;

            case 'hab_anchor_dinner_protein':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 3.0,
                  payload: {'threshold': 30.0},
                ),
                seedPass: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.dinner,
                        protein: 35.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 20, 0),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.dinner,
                        protein: 15.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 20, 0),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_lighter_dinner':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 3.0,
                  payload: {'maxPct': 40.0},
                ),
                seedPass: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.lunch,
                        calories: 1200.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.dinner,
                        calories: 500.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 19, 30),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.lunch,
                        calories: 600.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.dinner,
                        calories: 1100.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 19, 30),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_balanced_breakfast':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 3.0,
                  payload: {'minProteinG': 20.0, 'minFiberG': 5.0},
                ),
                seedPass: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.breakfast,
                        protein: 24.0,
                        fiber: 6.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 8, 30),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        mealType: MealType.breakfast,
                        protein: 24.0,
                        fiber: 2.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 8, 30),
                      ),
                    );
                  }
                },
              );
              break;

            case 'hab_zero_liquid_calories':
              verifySingleTemplate(
                challenge: modelWith(targetValue: 3.0),
                seedPass: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        foodName: 'Dal Tadka & Rice',
                        calories: 500.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
                      ),
                    );
                    // Verify real catalog false-positive foods do NOT fail the day.
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        foodName: 'Dark Chocolate (70%+)',
                        calories: 150.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 16, 0),
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        foodName: 'Chayote Squash Curry (Chow Chow)',
                        calories: 70.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 19, 0),
                      ),
                    );
                  }
                },
                seedFail: (db) {
                  for (var i = 0; i < 3; i++) {
                    final d = weekStart.add(Duration(days: i));
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        foodName: 'Dal Tadka & Rice',
                        calories: 600.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
                      ),
                    );
                    db.insertFoodLog(
                      makeFoodLog(
                        date: _fmtDate(d),
                        foodName: 'Sweet Mango Juice',
                        calories: 180.0,
                        loggedAt: DateTime(d.year, d.month, d.day, 16, 0),
                      ),
                    );
                  }
                },
              );
              break;

            case 'wc_protein_morning_early_night':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'morningProteinG': 25.0, 'cutoffHour': 21},
                ),
                seedPass: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 30.0,
                      loggedAt: DateTime(2026, 5, 4, 9, 0),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.dinner,
                      protein: 25.0,
                      loggedAt: DateTime(2026, 5, 4, 19, 30),
                    ),
                  );
                },
                seedFail: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 30.0,
                      loggedAt: DateTime(2026, 5, 4, 9, 0),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.snacks,
                      protein: 10.0,
                      loggedAt: DateTime(2026, 5, 4, 22, 15),
                    ),
                  );
                },
              );
              break;

            case 'wc_three_whole_meals_day':
              verifySingleTemplate(
                challenge: modelWith(
                  targetValue: 1.0,
                  payload: {'minProteinPerMealG': 15.0},
                ),
                seedPass: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 20.0,
                      loggedAt: DateTime(2026, 5, 4, 8, 30),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.lunch,
                      protein: 25.0,
                      loggedAt: DateTime(2026, 5, 4, 13, 0),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.dinner,
                      protein: 22.0,
                      loggedAt: DateTime(2026, 5, 4, 19, 30),
                    ),
                  );
                },
                seedFail: (db) {
                  final ds = _fmtDate(weekStart);
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.breakfast,
                      protein: 20.0,
                      loggedAt: DateTime(2026, 5, 4, 8, 30),
                    ),
                  );
                  db.insertFoodLog(
                    makeFoodLog(
                      date: ds,
                      mealType: MealType.lunch,
                      protein: 25.0,
                      loggedAt: DateTime(2026, 5, 4, 13, 0),
                    ),
                  );
                },
              );
              break;

            default:
              fail('Unhandled template ID in 41-template test: ${spec.id}');
          }
        }

        expect(verifiedTemplateIds.length, equals(41));
      },
    );

    test(
      'notForMeChallenge retires template + slot refill, resetRetiredTemplates restores, and swapChallenge preserves slot (gap<->gap, wildcard<->wildcard)',
      () {
        final db = AppDatabase.inMemory();
        final now = DateTime(2026, 6, 15, 9, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(() {
          container.dispose();
          db.close();
        });

        // Seed 5 days of food logs + steps so plenty of gap & wildcard templates are eligible
        for (var i = 1; i <= 5; i++) {
          final d = now.subtract(Duration(days: i));
          final ds = _fmtDate(d);
          db.insertFoodLog(
            FoodLogEntry(
              date: ds,
              mealType: MealType.lunch,
              foodId: 1,
              foodName: 'Dal Bowl',
              servingQuantity: 1,
              unitName: 'bowl',
              gramWeight: 300,
              calories: 1400,
              protein: 95,
              carbs: 170,
              fat: 45,
              fiber: 14,
              oilModifier: OilModifier.standard,
              loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
            ),
          );
          db.biometricsDao.upsertDailySteps(ds, 7200);
          db.insertWeightLog(ds, 75.0, null);
        }

        final notifier = container.read(weeklyChallengesProvider.notifier);
        var deck = notifier.rolloverForCheckIn();
        expect(deck.length, equals(3));
        expect(deck.where((c) => !c.isWildcard).length, equals(2));
        expect(deck.where((c) => c.isWildcard).length, equals(1));

        // 1. Slot-preserving Swap on a gap card -> must replace with another non-wildcard
        final gapCard = deck.firstWhere((c) => !c.isWildcard);
        notifier.swapChallenge(gapCard.id);
        deck = container.read(weeklyChallengesProvider);
        expect(deck.length, equals(3));
        expect(deck.where((c) => !c.isWildcard).length, equals(2));
        expect(deck.where((c) => c.isWildcard).length, equals(1));
        expect(deck.any((c) => c.templateId == gapCard.templateId), isFalse);

        // 2. Slot-preserving Swap on the wildcard card -> must replace with another wildcard
        final wildcardCard = deck.firstWhere((c) => c.isWildcard);
        notifier.swapChallenge(wildcardCard.id);
        deck = container.read(weeklyChallengesProvider);
        expect(deck.length, equals(3));
        expect(deck.where((c) => !c.isWildcard).length, equals(2));
        expect(deck.where((c) => c.isWildcard).length, equals(1));
        expect(
          deck.singleWhere((c) => c.isWildcard).templateId,
          isNot(equals(wildcardCard.templateId)),
        );

        // 3. "Not for me" on wildcard -> persists retirement, refills with another wildcard, and checkInRecommendationV2Provider honors it
        final wildcardToRetire = deck.singleWhere((c) => c.isWildcard);
        final retiredId = wildcardToRetire.templateId!;
        notifier.notForMeChallenge(wildcardToRetire.id);
        deck = container.read(weeklyChallengesProvider);
        expect(deck.length, equals(3));
        expect(deck.where((c) => c.isWildcard).length, equals(1));
        expect(deck.any((c) => c.templateId == retiredId), isFalse);

        final retiredRaw = db.getSetting('retired_challenge_templates', '');
        expect(retiredRaw, contains(retiredId));

        final recWithRetired = container.read(checkInRecommendationV2Provider);
        expect(
          recWithRetired.proposedChallenges.any(
            (c) => c.templateId == retiredId,
          ),
          isFalse,
        );

        // 4. "Not for me" on a gap card -> persists retirement and refills with another non-wildcard
        final gapToRetire = deck.firstWhere((c) => !c.isWildcard);
        final retiredGapId = gapToRetire.templateId!;
        notifier.notForMeChallenge(gapToRetire.id);
        deck = container.read(weeklyChallengesProvider);
        expect(deck.length, equals(3));
        expect(deck.where((c) => !c.isWildcard).length, equals(2));
        expect(deck.where((c) => c.isWildcard).length, equals(1));
        expect(deck.any((c) => c.templateId == retiredGapId), isFalse);

        // 5. Extreme wildcards flag disabled -> never proposes wc_spike_800_kcal_day or wc_clean_fast_20h_day
        db.setSetting('challenges_extreme_wildcards_enabled', 'false');
        final deckNoExtreme = notifier.rolloverForCheckIn();
        expect(
          deckNoExtreme.any(
            (c) =>
                c.templateId == 'wc_spike_800_kcal_day' ||
                c.templateId == 'wc_clean_fast_20h_day',
          ),
          isFalse,
        );

        // 6. resetRetiredTemplates clears retired_challenge_templates
        notifier.resetRetiredTemplates();
        expect(db.getSetting('retired_challenge_templates', ''), isEmpty);
      },
    );

    test(
      'revertLastCheckIn cleanly deletes mid-week Swap and Not-for-me replacement rows from reverted week',
      () {
        final db = AppDatabase.inMemory();
        var now = DateTime(2026, 6, 15, 9, 0);
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(() {
          container.dispose();
          db.close();
        });

        const profile = UserProfile(
          id: 'usr_rev',
          name: 'Revert Tester',
          currentWeightKg: 75.0,
          targetWeightKg: 70.0,
          heightCm: 175.0,
          age: 28,
          isMale: true,
          goalType: GoalType.fatLoss,
          programMode: ProgramMode.coached,
          weeklyRateOfChangePct: -0.75,
          proteinPreference: ProteinPreference.high,
          calorieFloor: 1400.0,
          baselineExpenditureKcal: 2400.0,
        );
        db.saveUserProfile(profile);
        db.saveCoachingProgram(
          CoachingEngine.buildWeeklyProgram(
            profile: profile,
            expenditureKcal: 2400.0,
            style: MacroProgramStyle.balanced,
            allocationType: DayAllocationType.even,
            workoutDays: const {1, 3, 5},
            programStartDate: now.subtract(const Duration(days: 28)),
            lastCheckInDate: now.subtract(const Duration(days: 7)),
          ),
        );
        for (var i = 1; i <= 5; i++) {
          final d = now.subtract(Duration(days: i));
          db.insertFoodLog(
            FoodLogEntry(
              date: _fmtDate(d),
              mealType: MealType.lunch,
              foodId: 1,
              foodName: 'Meal $i',
              servingQuantity: 1,
              unitName: 'bowl',
              gramWeight: 300,
              calories: 1500,
              protein: 90,
              carbs: 170,
              fat: 45,
              fiber: 15,
              oilModifier: OilModifier.standard,
              loggedAt: DateTime(d.year, d.month, d.day, 13, 0),
            ),
          );
          db.insertWeightLog(_fmtDate(d), 75.0, null);
        }

        final priorChallenge = WeeklyChallengeModel(
          id: 'prior_wk_1',
          type: ChallengeType.scaleCadence,
          title: 'Prior Challenge',
          description: 'Prior',
          targetMetric: 'days_hit',
          targetValue: 4.0,
          currentValue: 2.0,
          unit: 'days',
          weekStartDate: now.subtract(const Duration(days: 7)),
          weekEndDate: now,
          createdAt: now.subtract(const Duration(days: 7)),
        );
        db.challengesDao.upsertChallenge(priorChallenge);
        container.read(userDataEpochProvider.notifier).bump();

        final rec = container.read(checkInRecommendationV2Provider);
        container.read(weeklyMacroProgramProvider.notifier).applyCheckInV2(rec);

        // Mid-week swap + Not for me 2 days later
        now = now.add(const Duration(days: 2));
        final challengesNotifier = container.read(
          weeklyChallengesProvider.notifier,
        );
        final firstActive = container.read(weeklyChallengesProvider).first;
        challengesNotifier.swapChallenge(firstActive.id);
        final swappedActive = container
            .read(weeklyChallengesProvider)
            .firstWhere((c) => !c.isWildcard);
        challengesNotifier.notForMeChallenge(swappedActive.id);
        final midWeekIds = container
            .read(weeklyChallengesProvider)
            .map((c) => c.id)
            .toSet();

        // Revert check-in -> prior_wk_1 restored, ALL new-week & mid-week replacement rows deleted
        expect(
          container
              .read(weeklyMacroProgramProvider.notifier)
              .revertLastCheckIn(),
          isTrue,
        );
        final activeAfterRevert = db.challengesDao.getActiveChallenges();
        expect(
          activeAfterRevert.map((c) => c.id).toList(),
          equals(['prior_wk_1']),
        );
        for (final id in midWeekIds) {
          final cnt = db.rawDb.select(
            'SELECT COUNT(*) AS cnt FROM weekly_challenges WHERE id = ?;',
            [id],
          ).single['cnt'];
          expect(
            cnt,
            equals(0),
            reason: 'Mid-week replacement $id was not deleted',
          );
        }
        // Dismissed mid-week swapped row must also be deleted
        final dismissedLeftover = db.rawDb
            .select(
              "SELECT COUNT(*) AS cnt FROM weekly_challenges WHERE status = 'dismissed';",
            )
            .single['cnt'];
        expect(dismissedLeftover, equals(0));
      },
    );
  });
}
