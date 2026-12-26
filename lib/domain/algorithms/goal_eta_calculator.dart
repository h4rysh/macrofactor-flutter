import 'dart:math' as math;

/// 3-Band Probabilistic Goal ETA projection with Recomp & Singularity guards.
class GoalEtaProjection {
  const GoalEtaProjection({
    this.optimisticWeeks,
    this.expectedWeeks,
    this.conservativeWeeks,
    this.optimisticDate,
    this.expectedDate,
    this.conservativeDate,
    this.isRecompMode = false,
    this.recompSummary,
    this.atGoal = false,
    this.velocityKgPerWeek = 0.0,
  });

  final int? optimisticWeeks;
  final int? expectedWeeks;
  final int? conservativeWeeks;
  final DateTime? optimisticDate;
  final DateTime? expectedDate;
  final DateTime? conservativeDate;
  final bool isRecompMode;
  final String? recompSummary;
  final bool atGoal;
  final double velocityKgPerWeek;

  String get headlineLabel {
    if (atGoal) return 'At goal weight';
    if (isRecompMode && recompSummary != null) return recompSummary!;
    if (expectedWeeks == null) return 'Maintain';
    return '~$expectedWeeks wks';
  }
}

/// Result of a deterministic linear pace-based Goal ETA estimate (for previews
/// and interactive simulators).
class LinearEtaEstimate {
  const LinearEtaEstimate({
    required this.atGoal,
    required this.weeks,
    required this.weeklyKgDelta,
    required this.dailyKcalDelta,
    this.estimatedDate,
  });

  final bool atGoal;
  final int? weeks;
  final double weeklyKgDelta;
  final int dailyKcalDelta;
  final DateTime? estimatedDate;
}

/// Computes a singularity-guarded 3-band Goal ETA projection as well as
/// linear pace-based previews.
class GoalEtaCalculator {
  const GoalEtaCalculator._();

  /// Computes a deterministic linear ETA estimate from current/target weight
  /// and target weekly rate (% of body weight per week).
  static LinearEtaEstimate estimateLinear({
    required double currentWeightKg,
    required double targetWeightKg,
    required double weeklyRatePct,
    DateTime? now,
    double atGoalThresholdKg = 0.25,
    double minWeeklyKgDelta = 0.01,
    double? clampMinWeeklyKg,
    double? clampMaxWeeklyKg,
    int maxWeeks = 260,
  }) {
    if (!currentWeightKg.isFinite ||
        !targetWeightKg.isFinite ||
        currentWeightKg <= 0 ||
        targetWeightKg <= 0) {
      return const LinearEtaEstimate(
        atGoal: false,
        weeks: null,
        weeklyKgDelta: 0.0,
        dailyKcalDelta: 0,
      );
    }

    final diffKg = (currentWeightKg - targetWeightKg).abs();
    final absRatePct = weeklyRatePct.abs();
    var weeklyKg = currentWeightKg * (absRatePct / 100.0);
    if (clampMinWeeklyKg != null && clampMaxWeeklyKg != null) {
      weeklyKg = weeklyKg.clamp(clampMinWeeklyKg, clampMaxWeeklyKg);
    }
    final dailyKcalDelta = (weeklyKg * 7700.0 / 7.0).round();

    if (diffKg < atGoalThresholdKg) {
      return LinearEtaEstimate(
        atGoal: true,
        weeks: 0,
        weeklyKgDelta: weeklyKg,
        dailyKcalDelta: dailyKcalDelta,
        estimatedDate: now,
      );
    }

    if (weeklyKg < minWeeklyKgDelta) {
      return LinearEtaEstimate(
        atGoal: false,
        weeks: null,
        weeklyKgDelta: weeklyKg,
        dailyKcalDelta: dailyKcalDelta,
      );
    }

    final weeks = (diffKg / weeklyKg).ceil().clamp(1, maxWeeks);
    final baseDate = now ?? DateTime.now();
    final etaDate = DateTime(
      baseDate.year,
      baseDate.month,
      baseDate.day + (weeks * 7),
    );
    return LinearEtaEstimate(
      atGoal: false,
      weeks: weeks,
      weeklyKgDelta: weeklyKg,
      dailyKcalDelta: dailyKcalDelta,
      estimatedDate: etaDate,
    );
  }

  /// Computes a singularity-guarded 3-band Goal ETA projection with adaptive
  /// thermogenesis decay and silent recomposition handling.
  static GoalEtaProjection compute({
    required DateTime now,
    required double trendWeightKg,
    required double goalWeightKg,
    required String goalType,
    required double targetRatePctPerWeek,
    required double observedVelocityKgPerWeek,
    required double expenditureKcal,
    required double expenditureVariance,
    bool isSilentRecomp = false,
    double? currentWaistCm,
    double? waistDelta14Cm,
    double? heightCm,
  }) {
    if (goalType == 'maintain' ||
        !trendWeightKg.isFinite ||
        !goalWeightKg.isFinite ||
        !observedVelocityKgPerWeek.isFinite ||
        !expenditureKcal.isFinite ||
        !expenditureVariance.isFinite ||
        !targetRatePctPerWeek.isFinite ||
        trendWeightKg <= 0 ||
        goalWeightKg <= 0) {
      return const GoalEtaProjection();
    }

    final diffKg = trendWeightKg - goalWeightKg;
    if ((goalType == 'lose' && diffKg <= 0.2) ||
        (goalType == 'gain' && diffKg >= -0.2) ||
        diffKg.abs() <= 0.2) {
      return const GoalEtaProjection(atGoal: true);
    }

    final remainingKg = diffKg.abs();
    final targetRateKgWk = (trendWeightKg * targetRatePctPerWeek.abs() / 100.0)
        .clamp(0.10, 1.50);

    final directedVelocity = goalType == 'lose'
        ? -observedVelocityKgPerWeek
        : observedVelocityKgPerWeek;

    if (isSilentRecomp || directedVelocity <= 0.05) {
      String? recompLabel;
      int? waistWeeks;
      if (heightCm != null &&
          heightCm > 0 &&
          currentWaistCm != null &&
          waistDelta14Cm != null &&
          waistDelta14Cm < -0.1) {
        final targetWaist = 0.50 * heightCm;
        if (currentWaistCm > targetWaist) {
          final weeklyWaistDrop = (-waistDelta14Cm / 2.0).clamp(0.05, 5.0);
          waistWeeks = ((currentWaistCm - targetWaist) / weeklyWaistDrop)
              .ceil()
              .clamp(1, 104);
          recompLabel = 'Recomp Mode — ~$waistWeeks wks to <0.50 WHtR';
        }
      }
      recompLabel ??= 'Recomp Mode — Hold & Track Waist';

      final rawOptWks = (remainingKg / targetRateKgWk).ceil().clamp(1, 260);
      final safeWks = (remainingKg / math.max(directedVelocity, 0.10))
          .ceil()
          .clamp(1, 260);
      final expWks = (waistWeeks ?? safeWks).clamp(1, 260);
      final optWks = math.min(rawOptWks, expWks);
      final sigmaE = math.sqrt(math.max(expenditureVariance, 1.0));
      final uncFactor =
          (1.0 + (sigmaE / math.max(expenditureKcal, 1200.0)) * 2.0).clamp(
            1.1,
            1.6,
          );
      final consWks = (math.max(safeWks, expWks) * uncFactor).ceil().clamp(
        expWks,
        260,
      );

      return GoalEtaProjection(
        optimisticWeeks: optWks,
        expectedWeeks: expWks,
        conservativeWeeks: consWks,
        optimisticDate: now.add(Duration(days: optWks * 7)),
        expectedDate: now.add(Duration(days: expWks * 7)),
        conservativeDate: now.add(Duration(days: consWks * 7)),
        isRecompMode: true,
        recompSummary: recompLabel,
        velocityKgPerWeek: directedVelocity,
      );
    }

    final adaptationPenaltyFactor =
        (1.0 - math.min(0.18, (remainingKg * 12.0) / 1400.0)).clamp(0.82, 1.0);
    final effectiveExpectedRate = math.max(
      directedVelocity * adaptationPenaltyFactor,
      0.10,
    );

    final optRate = math.max(targetRateKgWk, effectiveExpectedRate);
    final optWks = (remainingKg / optRate).ceil().clamp(1, 260);
    final expWks = (remainingKg / effectiveExpectedRate).ceil().clamp(
      optWks,
      260,
    );

    final sigmaE = math.sqrt(math.max(expenditureVariance, 1.0));
    final sigmaFactor =
        (1.0 + (sigmaE / math.max(expenditureKcal, 1200.0)) * 2.2).clamp(
          1.10,
          1.65,
        );
    final consWks = (expWks * sigmaFactor).ceil().clamp(expWks, 260);

    return GoalEtaProjection(
      optimisticWeeks: optWks,
      expectedWeeks: expWks,
      conservativeWeeks: consWks,
      optimisticDate: now.add(Duration(days: optWks * 7)),
      expectedDate: now.add(Duration(days: expWks * 7)),
      conservativeDate: now.add(Duration(days: consWks * 7)),
      velocityKgPerWeek: directedVelocity,
    );
  }
}
