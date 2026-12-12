/// Canonical BMR (Mifflin-St Jeor / Katch-McArdle) and Baseline TDEE estimators.
///
/// Single source of truth used across onboarding, strategy setup, and Kalman V5.
class BmrCalculator {
  const BmrCalculator._();

  /// Computes resting Basal Metabolic Rate using the Mifflin-St Jeor equation.
  static double mifflinStJeor({
    required double weightKg,
    required double heightCm,
    required int age,
    required bool isMale,
  }) {
    return (10.0 * weightKg) +
        (6.25 * heightCm) -
        (5.0 * age) +
        (isMale ? 5.0 : -161.0);
  }

  /// Computes resting Basal Metabolic Rate using the Katch-McArdle equation
  /// from lean body mass.
  static double katchMcArdle({
    required double weightKg,
    required double bodyFatPct,
  }) {
    final leanMassKg = weightKg * (1.0 - bodyFatPct / 100.0);
    return 370.0 + (21.6 * leanMassKg);
  }

  /// Computes a 50/50 blended Katch-McArdle + Mifflin-St Jeor BMR when valid
  /// body fat percentage is known, falling back to Mifflin-St Jeor otherwise.
  static double? blended({
    required double weightKg,
    required double heightCm,
    required int age,
    required bool isMale,
    double? bodyFatPct,
  }) {
    if (weightKg <= 0) return null;
    final double? mifflin = (heightCm > 0 && age > 0)
        ? mifflinStJeor(
            weightKg: weightKg,
            heightCm: heightCm,
            age: age,
            isMale: isMale,
          )
        : null;
    if (bodyFatPct != null && bodyFatPct > 2.0 && bodyFatPct < 65.0) {
      final katch = katchMcArdle(weightKg: weightKg, bodyFatPct: bodyFatPct);
      if (mifflin != null) {
        return 0.5 * mifflin + 0.5 * katch;
      }
      return katch;
    }
    return mifflin;
  }
}

/// Canonical baseline TDEE estimator matching the active 7-card onboarding formula:
/// `Mifflin-St Jeor * activityMultiplier + weeklyWorkoutBoost`.
class BaselineTdeeEstimator {
  const BaselineTdeeEstimator._();

  /// Returns the daily activity multiplier for the given activity level slug.
  static double activityMultiplierFor(String dailyActivity) {
    return switch (dailyActivity) {
      'sedentary' => 1.20,
      'light' => 1.35,
      'moderate' => 1.50,
      'very_active' => 1.70,
      _ => 1.35,
    };
  }

  /// Returns the daily exercise energy boost (kcal) from weekly workout count.
  static double exerciseBoostFor(int weeklyWorkoutDays) {
    if (weeklyWorkoutDays <= 0) return 0.0;
    if (weeklyWorkoutDays <= 3) return 100.0;
    if (weeklyWorkoutDays <= 6) return 220.0;
    return 350.0;
  }

  /// Estimates baseline Total Daily Energy Expenditure in kcal/day.
  static double estimate({
    required double weightKg,
    required double heightCm,
    required int age,
    required bool isMale,
    String dailyActivity = 'light',
    int weeklyWorkoutDays = 0,
    double? customOverrideKcal,
  }) {
    if (customOverrideKcal != null && customOverrideKcal > 0) {
      return customOverrideKcal;
    }
    final bmr = BmrCalculator.mifflinStJeor(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      isMale: isMale,
    );
    final activityMult = activityMultiplierFor(dailyActivity);
    final exerciseBoost = exerciseBoostFor(weeklyWorkoutDays);
    return (bmr * activityMult + exerciseBoost).roundToDouble();
  }
}
