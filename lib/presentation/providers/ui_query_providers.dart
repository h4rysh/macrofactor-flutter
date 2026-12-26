import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/dao/biometrics_dao.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/data/local/dao/nutrient_explorer_dao.dart';
import 'package:sique/domain/algorithms/week_rebalance_helper.dart';
import 'package:sique/domain/algorithms/whole_food_hint_service.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

/// Bumped whenever strategy settings (such as `strategy_program_finalized`)
/// change so UI banners reactively rebuild.
final strategySettingsRevisionProvider =
    NotifierProvider<CounterRevisionNotifier, int>(CounterRevisionNotifier.new);

/// Reactive flag indicating whether the user has finalized their Strategy Hub
/// program setup.
final strategyFinalizedProvider = Provider<bool>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(strategySettingsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.getSetting('strategy_program_finalized', 'false') == 'true';
});

/// Memoized food logs for an arbitrary YYYY-MM-DD date (e.g. yesterday).
final foodLogsForDateProvider = Provider.family<List<FoodLogEntry>, String>((
  ref,
  dateStr,
) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.getFoodLogsForDate(dateStr);
});

/// Memoized map of date -> total logged calories across all logged dates.
final dailyCalorieTotalsProvider = Provider<Map<String, double>>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.foodDao.getDailyCalorieTotals();
});

/// Memoized preference controlling whether empty timeline hours are shown.
final showEmptyHoursSettingProvider = Provider<bool>((ref) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogSettingsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.getSetting('show_empty_hours', 'false') == 'true';
});

/// Memoized daily step biometrics over `[start, end]` inclusive.
final stepsRangeProvider =
    Provider.family<List<DailyBiometricsEntry>, ({String start, String end})>((
      ref,
      range,
    ) {
      ref.watch(userDataEpochProvider);
      ref.watch(biometricsRevisionProvider);
      final db = ref.watch(databaseProvider);
      return db.biometricsDao.getStepsRange(range.start, range.end);
    });

/// Memoized list of recent fasting sessions up to [limit].
final recentFastsProvider = Provider.family<List<FastingSession>, int>((
  ref,
  limit,
) {
  ref.watch(userDataEpochProvider);
  ref.watch(fastingSessionProvider);
  final db = ref.watch(databaseProvider);
  return db.fastingDao.getRecentFasts(limit: limit);
});

/// Memoized whole-food suggestion chips for a single challenge card.
final challengeWholeFoodHintsProvider =
    Provider.family<List<({String name, String badge})>, WeeklyChallengeModel>((
      ref,
      challenge,
    ) {
      ref.watch(userDataEpochProvider);
      final db = ref.watch(databaseProvider);
      final profile = ref.watch(userProfileProvider);
      if (challenge.isWildcard ||
          challenge.hintFoodIds == null ||
          challenge.hintFoodIds!.isEmpty) {
        return const [];
      }
      return WholeFoodHintService.suggestFixingFoods(
        db,
        challenge,
        dietType: profile.dietType,
        userAllergies: profile.allergies,
      ).take(3).toList();
    });

/// Memoized 7-day completion dots for a single challenge card.
final challengeCompletionDotsProvider =
    Provider.family<List<bool>, WeeklyChallengeModel>((ref, challenge) {
      ref.watch(userDataEpochProvider);
      ref.watch(foodLogsRevisionProvider);
      ref.watch(biometricsRevisionProvider);
      ref.watch(weightLogsProvider);
      ref.watch(workoutSessionsProvider);
      final db = ref.watch(databaseProvider);
      final profile = ref.watch(userProfileProvider);
      final pTarget =
          profile.proteinPreference.gramsPerKg *
          (profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0);
      return db.challengesDao.getDailyCompletionDots(
        challenge,
        proteinTargetG: pTarget,
      );
    });

/// Memoized 36-biomarker nutrient window for [NutrientExplorerScreen].
final nutrientWindowProvider =
    Provider.family<({double coveragePct, List<BiomarkerSummary> items}), int>((
      ref,
      windowDays,
    ) {
      ref.watch(userDataEpochProvider);
      ref.watch(foodLogsRevisionProvider);
      final db = ref.watch(databaseProvider);
      final profile = ref.watch(userProfileProvider);
      final now = ref.watch(clockProvider)();
      return db.loadNutrientWindow(
        windowDays: windowDays,
        isFemale: !profile.isMale,
        referenceDate: now,
      );
    });

/// Memoized 7-day calorie distribution and rebalance summary for Strategy Hub.
final sevenDayDistributionSummaryProvider = Provider<WeekRebalanceSummary>((
  ref,
) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  ref.watch(strategySettingsRevisionProvider);
  final program = ref.watch(weeklyMacroProgramProvider);
  final db = ref.watch(databaseProvider);
  final now = ref.watch(clockProvider)();
  final dayCompletions = ref.watch(dayCompletionsProvider);
  final challenges = ref.watch(weeklyChallengesProvider);

  final weekMonday = WeekRebalanceHelper.mondayOfWeek(now);
  final weekEnd = DateTime(
    weekMonday.year,
    weekMonday.month,
    weekMonday.day + 6,
  );
  final dailySummaries = db.getDailyFoodLogSummariesInRange(
    WeekRebalanceHelper.formatDate(weekMonday),
    WeekRebalanceHelper.formatDate(weekEnd),
  );
  final loggedByDate = <String, double>{
    for (final entry in dailySummaries.entries) entry.key: entry.value.calories,
  };
  final wildcardDates = WeekRebalanceHelper.findCompletedLowCalWildcardDates(
    db,
    challenges,
    weekMonday: weekMonday,
    loggedCaloriesByDate: loggedByDate,
  );
  final lastRebalancedSignature = db.getSetting(
    'last_rebalance_week_signature',
    '',
  );
  final baselineRaw = double.tryParse(
    db.getSetting('rebalance_week_baseline_kcal', ''),
  );
  final baselineDailyCalories =
      (baselineRaw != null && baselineRaw.isFinite && baselineRaw > 0)
      ? baselineRaw
      : null;
  return WeekRebalanceHelper.compute(
    program: program,
    currentDate: now,
    loggedCaloriesByDate: loggedByDate,
    dayCompletions: dayCompletions,
    completedLowCalWildcardDates: wildcardDates,
    lastRebalancedSignature: lastRebalancedSignature,
    baselineDailyCalories: baselineDailyCalories,
  );
});

/// Memoized day note string for a YYYY-MM-DD date.
final dayNoteProvider = Provider.family<String?, String>((ref, dateStr) {
  ref.watch(userDataEpochProvider);
  ref.watch(foodLogsRevisionProvider);
  final db = ref.watch(databaseProvider);
  return db.diaryToolsDao.getDayNote(dateStr);
});

/// Memoized pending repeat items for a YYYY-MM-DD date.
final pendingRepeatItemsProvider =
    Provider.family<List<RepeatItemRecord>, String>((ref, dateStr) {
      ref.watch(userDataEpochProvider);
      ref.watch(foodLogsRevisionProvider);
      final db = ref.watch(databaseProvider);
      final parsed = DateTime.tryParse(dateStr) ?? ref.watch(clockProvider)();
      return db.diaryToolsDao.getPendingRepeatItemsForDate(parsed);
    });

/// Memoized onboarding completion & resume step state.
final onboardingStateProvider = Provider<({bool isCompleted, int savedStep})>((
  ref,
) {
  ref.watch(userDataEpochProvider);
  ref.watch(authNotifierProvider);
  final db = ref.watch(databaseProvider);
  final isCompleted =
      db.getSetting('onboarding_completed', 'false').toLowerCase() == 'true';
  final savedStep = int.tryParse(db.getSetting('onboarding_step', '0')) ?? 0;
  return (isCompleted: isCompleted, savedStep: savedStep);
});
