import 'package:meta/meta.dart';

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Autonomous daily food-logging classification used to guard Kalman TDEE
/// updates against partial-log distortion while honoring fasts and wildcards.
enum DayIntakeClassification {
  completeLogged,
  partialLogSuspect,
  intentionalFast,
  wildcardChallengeDay,
  unlogged,
}

/// Excluded partial-log day surfaced in [ExpenditureDriverSummary] for 1-tap
/// user override (`day_completions[t] = 1`).
@immutable
class ExcludedDayRecord {
  const ExcludedDayRecord({
    required this.date,
    required this.loggedKcal,
    required this.mealCount,
    required this.reason,
    this.classification = DayIntakeClassification.partialLogSuspect,
  });

  final String date;
  final double loggedKcal;
  final int mealCount;
  final String reason;
  final DayIntakeClassification classification;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExcludedDayRecord &&
          runtimeType == other.runtimeType &&
          date == other.date &&
          loggedKcal == other.loggedKcal &&
          mealCount == other.mealCount &&
          reason == other.reason &&
          classification == other.classification;

  @override
  int get hashCode =>
      Object.hash(date, loggedKcal, mealCount, reason, classification);
}

/// Transparent driver summary explaining which days fed Kalman TDEE updates
/// and which partial-log days were excluded (zero sleep/water/fatigue metrics).
@immutable
class ExpenditureDriverSummary {
  const ExpenditureDriverSummary({
    this.excludedPartialDays = const [],
    this.totalLoggedDays = 0,
    this.completeLoggedDays = 0,
    this.intentionalFastDays = 0,
    this.wildcardChallengeDays = 0,
    this.unloggedDays = 0,
    this.meanLoggedIntakeKcal = 0.0,
    this.intakeDeltaTrendKcal,
    this.expenditureDeltaTrendKcal,
    this.weightDeltaTrendKg,
  });

  const ExpenditureDriverSummary.empty() : this();

  final List<ExcludedDayRecord> excludedPartialDays;
  final int totalLoggedDays;
  final int completeLoggedDays;
  final int intentionalFastDays;
  final int wildcardChallengeDays;
  final int unloggedDays;
  final double meanLoggedIntakeKcal;
  final double? intakeDeltaTrendKcal;
  final double? expenditureDeltaTrendKcal;
  final double? weightDeltaTrendKg;

  int get partialSuspectDaysCount => excludedPartialDays.length;

  int get activeCalibratedDays =>
      completeLoggedDays + intentionalFastDays + wildcardChallengeDays;

  String get excludedDaysLabel => excludedPartialDays.length == 1
      ? '1 day excluded'
      : '${excludedPartialDays.length} days excluded';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenditureDriverSummary &&
          runtimeType == other.runtimeType &&
          _listEquals(excludedPartialDays, other.excludedPartialDays) &&
          totalLoggedDays == other.totalLoggedDays &&
          completeLoggedDays == other.completeLoggedDays &&
          intentionalFastDays == other.intentionalFastDays &&
          wildcardChallengeDays == other.wildcardChallengeDays &&
          unloggedDays == other.unloggedDays &&
          meanLoggedIntakeKcal == other.meanLoggedIntakeKcal &&
          intakeDeltaTrendKcal == other.intakeDeltaTrendKcal &&
          expenditureDeltaTrendKcal == other.expenditureDeltaTrendKcal &&
          weightDeltaTrendKg == other.weightDeltaTrendKg;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(excludedPartialDays),
        totalLoggedDays,
        completeLoggedDays,
        intentionalFastDays,
        wildcardChallengeDays,
        unloggedDays,
        meanLoggedIntakeKcal,
        intakeDeltaTrendKcal,
        expenditureDeltaTrendKcal,
        weightDeltaTrendKg,
      );
}

/// Pure deterministic classifier separating genuine full-log, intentional fast,
/// and wildcard challenge days from incomplete partial logs.
class DayIntakeClassifier {
  const DayIntakeClassifier._();

  static const double completeBaselineRatio = 0.50;
  static const double partialBaselineRatio = 0.45;
  static const double singleMealCompleteMinKcal = 800.0;
  static const double wildcardMinKcal = 250.0;
  static const double wildcardUpperToleranceKcal = 150.0;
  static const double defaultWildcardCapKcal = 800.0;
  static const double minExtendedFastHours = 18.0;
  static const double coldStartPartialThresholdKcal = 400.0;

  /// Computes trailing 14-day mean intake from prior complete-logged days.
  static double? computeTrailingBaselineKcal(List<double> recentIntakes) {
    final valid = recentIntakes.where((v) => v.isFinite && v > 0).toList();
    if (valid.isEmpty) return null;
    final window = valid.length > 14 ? valid.sublist(valid.length - 14) : valid;
    final sum = window.reduce((a, b) => a + b);
    return sum / window.length;
  }

  /// Classifies a single calendar day deterministically per Spec §7.1.
  static DayIntakeClassification classifyDay({
    required double loggedCalories,
    int mealSlotCount = 0,
    int foodEntryCount = 0,
    double? trailingBaselineKcal,
    bool? explicitDayComplete,
    bool isToday = false,
    double? overlappingFastHours,
    bool hasExtendedFastOverlap = false,
    bool isFastCompleted = true,
    bool hasWildcardLowCalChallenge = false,
    double? wildcardCalorieCap,
    bool hasWildcardFastChallenge = false,
  }) {
    final safeCalories = (loggedCalories.isFinite && loggedCalories > 0.0)
        ? loggedCalories
        : 0.0;
    final hasQualifyingFast = isFastCompleted &&
        (hasExtendedFastOverlap ||
            (overlappingFastHours != null &&
                overlappingFastHours >= minExtendedFastHours));

    // Today stays unlogged/open unless explicitly marked complete by the user.
    if (isToday && explicitDayComplete != true) {
      return DayIntakeClassification.unlogged;
    }

    // Explicit incomplete toggle always prevents full-day / fast promotion.
    if (explicitDayComplete == false) {
      return safeCalories > 0.0
          ? DayIntakeClassification.partialLogSuspect
          : DayIntakeClassification.unlogged;
    }

    // 1. Wildcard challenge day (low-calorie spike day or qualifying fast wildcard).
    if (hasWildcardLowCalChallenge || wildcardCalorieCap != null) {
      final cap = wildcardCalorieCap ?? defaultWildcardCapKcal;
      if (safeCalories >= wildcardMinKcal &&
          safeCalories <= cap + wildcardUpperToleranceKcal) {
        return DayIntakeClassification.wildcardChallengeDay;
      }
    }
    if (hasWildcardFastChallenge && safeCalories == 0.0 && hasQualifyingFast) {
      return DayIntakeClassification.wildcardChallengeDay;
    }

    // 2. Intentional extended fast (>=18h completed fast with 0 intake).
    if (safeCalories == 0.0 && hasQualifyingFast) {
      return DayIntakeClassification.intentionalFast;
    }

    // 3a. Explicit user override (`day_completions[t] == true`).
    if (explicitDayComplete == true) {
      return DayIntakeClassification.completeLogged;
    }

    // 5. Zero intake without qualifying fast or explicit override.
    if (safeCalories == 0.0) {
      return DayIntakeClassification.unlogged;
    }

    // 3b & 4. Past logged day heuristic against trailing intake baseline.
    final effectiveMeals =
        mealSlotCount > 0 ? mealSlotCount : (foodEntryCount > 0 ? 1 : 0);
    final baseline = (trailingBaselineKcal != null &&
            trailingBaselineKcal.isFinite &&
            trailingBaselineKcal > 0.0)
        ? trailingBaselineKcal
        : null;

    if (baseline != null) {
      if (safeCalories < partialBaselineRatio * baseline &&
          effectiveMeals <= 1) {
        return DayIntakeClassification.partialLogSuspect;
      }
      if (safeCalories < wildcardMinKcal) {
        return DayIntakeClassification.partialLogSuspect;
      }
      if (safeCalories >= completeBaselineRatio * baseline &&
          (effectiveMeals >= 2 || safeCalories >= singleMealCompleteMinKcal)) {
        return DayIntakeClassification.completeLogged;
      }
      if (effectiveMeals <= 1 &&
          safeCalories < singleMealCompleteMinKcal &&
          safeCalories < completeBaselineRatio * baseline) {
        return DayIntakeClassification.partialLogSuspect;
      }
      return DayIntakeClassification.completeLogged;
    }

    // Cold-start fallback when no trailing baseline exists yet.
    if (safeCalories < coldStartPartialThresholdKcal && effectiveMeals <= 1) {
      return DayIntakeClassification.partialLogSuspect;
    }
    return DayIntakeClassification.completeLogged;
  }

  /// Generates a concise, non-shaming explanation for an excluded partial day.
  static String buildExclusionReason({
    required double loggedCalories,
    required int mealCount,
    double? trailingBaselineKcal,
    bool? explicitDayComplete,
  }) {
    if (explicitDayComplete == false) {
      return 'Marked incomplete (${loggedCalories.round()} kcal)';
    }
    final mealLabel = mealCount == 1 ? '1 meal' : '$mealCount meals';
    if (trailingBaselineKcal != null && trailingBaselineKcal > 0) {
      return 'Logged ${loggedCalories.round()} kcal ($mealLabel) vs ~${trailingBaselineKcal.round()} kcal avg';
    }
    return 'Logged ${loggedCalories.round()} kcal ($mealLabel)';
  }
}
