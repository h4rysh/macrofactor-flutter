import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/models/all_data_snapshot.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/expenditure_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';

/// Lifecycle status of a weekly metabolic calorie adjustment.
enum AdjustmentStatus { adjusted, clamped, deadbandHold, silentRecompHold }

/// Result payload of flux-damped metabolic adjustments.
@immutable
class DampedAdjustmentResult {
  const DampedAdjustmentResult({
    required this.recommendedCalories,
    required this.appliedDelta,
    required this.rawDelta,
    required this.status,
    required this.reason,
    this.wasClamped = false,
  });

  final double recommendedCalories;
  final double appliedDelta;
  final double rawDelta;
  final AdjustmentStatus status;
  final String reason;
  final bool wasClamped;
}

/// Recommendation payload generated during a coaching check-in.
@immutable
class CheckInRecommendation {
  const CheckInRecommendation({
    required this.isDue,
    required this.daysUntilNextCheckIn,
    required this.currentExpenditureKcal,
    required this.previousAverageCalories,
    required this.recommendedAverageCalories,
    required this.calorieDelta,
    required this.metabolicInsight,
    required this.suggestedProgram,
    this.rawCalorieDelta,
    this.dampedCalorieDelta,
    this.wasClamped = false,
    this.silentRecompDetected = false,
  });

  final bool isDue;
  final int daysUntilNextCheckIn;
  final double currentExpenditureKcal;
  final double previousAverageCalories;
  final double recommendedAverageCalories;
  final double calorieDelta;
  final String metabolicInsight;
  final WeeklyMacroProgram suggestedProgram;
  final double? rawCalorieDelta;
  final double? dampedCalorieDelta;
  final bool wasClamped;
  final bool silentRecompDetected;
}

/// Evaluation result for protein protection and rapid-fat-loss rate guardrails.
typedef ProteinRateProtectionResult = ({
  bool deficitSoftened,
  bool rateFloorGuardTriggered,
  String? disagreementNotice,
  double? softenedRatePct,
  double? softenedCalories,
  ProteinPreference? adaptedProteinPref,
  String? proteinInsight,
});

/// Supporting helpers for [WeeklyCheckInEngine]: protein/rate protection
/// evaluation and transparent driver signal summary construction.
class WeeklyCheckInHelpers {
  const WeeklyCheckInHelpers._();

  static String resolveBaseInsight({
    required UserProfile profile,
    required DampedAdjustmentResult damped,
  }) {
    if (profile.isInDietBreak) {
      return 'Diet Break active — maintenance calories '
          '(${damped.recommendedCalories.round()} kcal/day) help restore '
          'hormonal & training recovery.';
    }
    if (profile.reverseDietPacing != 'none' && damped.appliedDelta > 0) {
      return 'Reverse Diet (${profile.reverseDietPacing}) ramping intake by '
          '+${damped.appliedDelta.round()} kcal/day toward estimated expenditure.';
    }
    return damped.reason;
  }

  static bool isWithin14Days(DateTime currentDay, DateTime? since) {
    if (since == null) return false;
    final sinceDay = DateTime(since.year, since.month, since.day);
    final days = currentDay.difference(sinceDay).inDays;
    return days >= 0 && days < 14;
  }

  static bool sameIntSet(Set<int> a, Set<int> b) {
    if (a.length != b.length) return false;
    for (final v in a) {
      if (!b.contains(v)) return false;
    }
    return true;
  }

  static ProteinPreference stepUpProteinPreference(ProteinPreference current) {
    return switch (current) {
      ProteinPreference.moderate => ProteinPreference.high,
      ProteinPreference.high => ProteinPreference.extraHigh,
      ProteinPreference.extraHigh => ProteinPreference.extraHigh,
    };
  }

  static ProteinRateProtectionResult evaluateProteinAndRateProtection({
    required UserProfile profile,
    required WeeklyMacroProgram currentProgram,
    required AllDataWeeklySnapshot snapshot,
    required double expenditureKcal,
    required bool isCoached,
    required bool inAny14dCooldown,
    required bool isRapidFatLoss,
    required double lossVelocity14dPct,
  }) {
    final currentRateAbs = profile.weeklyRateOfChangePct.abs();
    if (isRapidFatLoss) {
      if (currentRateAbs > 0.5) {
        final softenedAbs = math.max(0.25, currentRateAbs - 0.25);
        final softenedRatePct = profile.weeklyRateOfChangePct <= 0
            ? -softenedAbs
            : softenedAbs;
        final nextProtein = stepUpProteinPreference(profile.proteinPreference);
        final softenedProfile = profile.copyWith(
          weeklyRateOfChangePct: softenedRatePct,
          proteinPreference: nextProtein,
        );
        final rawSoftenedCals =
            MacroAllocationService.calculateDailyAverageCalories(
              profile: softenedProfile,
              expenditureKcal: expenditureKcal,
              previousAvgCalories: currentProgram.dailyAverageCalories,
            );
        final upperBound = math.max(
          profile.calorieFloor,
          expenditureKcal.roundToDouble(),
        );
        final softenedCalories = rawSoftenedCals
            .clamp(profile.calorieFloor, upperBound)
            .roundToDouble();
        final insight =
            '14-day weight loss '
            '(${lossVelocity14dPct.toStringAsFixed(2)}%/wk) exceeded 1.0%/wk. '
            'Deficit softened by 0.25%/wk to '
            '${softenedAbs.toStringAsFixed(2)}%/wk '
            '(${softenedCalories.round()} kcal/day) with '
            '${nextProtein.displayName} protein protection.';
        return (
          deficitSoftened: true,
          rateFloorGuardTriggered: false,
          disagreementNotice: null,
          softenedRatePct: softenedRatePct,
          softenedCalories: softenedCalories,
          adaptedProteinPref: nextProtein != profile.proteinPreference
              ? nextProtein
              : null,
          proteinInsight: insight,
        );
      }

      final notice =
          'Intake and weight trend disagree: 14-day trend loss '
          '(${lossVelocity14dPct.toStringAsFixed(2)}%/wk) exceeds your '
          '${currentRateAbs.toStringAsFixed(2)}%/wk target. Rate and calories '
          'were left unchanged — verify food log completeness and weigh-in '
          'consistency.';
      final bumpedProtein = profile.proteinPreference.gramsPerKg < 2.0
          ? ProteinPreference.high
          : null;
      return (
        deficitSoftened: false,
        rateFloorGuardTriggered: true,
        disagreementNotice: notice,
        softenedRatePct: null,
        softenedCalories: null,
        adaptedProteinPref: bumpedProtein,
        proteinInsight: bumpedProtein != null ? notice : null,
      );
    }

    if (isCoached && !inAny14dCooldown) {
      final proteinPct = snapshot.nutrition7d.proteinCompliancePct;
      final lowProteinCompliance =
          snapshot.nutrition7d.loggedDays >= 3 &&
          proteinPct != null &&
          proteinPct < 85.0;
      final bicepsDip =
          snapshot.anthropometrics.bicepsDeltaCm != null &&
          snapshot.anthropometrics.bicepsDeltaCm! <= -0.3;
      final thighDip =
          snapshot.anthropometrics.thighDeltaCm != null &&
          snapshot.anthropometrics.thighDeltaCm! <= -0.5;

      if ((lowProteinCompliance || bicepsDip || thighDip) &&
          profile.proteinPreference != ProteinPreference.extraHigh) {
        final nextProtein = stepUpProteinPreference(profile.proteinPreference);
        final insight = lowProteinCompliance
            ? '7-day protein compliance (${proteinPct.round()}%) was below '
                  '85%; stepping protein target to ${nextProtein.displayName}.'
            : 'Limb circumference dip detected; stepping protein target to '
                  '${nextProtein.displayName} to protect lean mass.';
        return (
          deficitSoftened: false,
          rateFloorGuardTriggered: false,
          disagreementNotice: null,
          softenedRatePct: null,
          softenedCalories: null,
          adaptedProteinPref: nextProtein,
          proteinInsight: insight,
        );
      }
    }

    return (
      deficitSoftened: false,
      rateFloorGuardTriggered: false,
      disagreementNotice: null,
      softenedRatePct: null,
      softenedCalories: null,
      adaptedProteinPref: null,
      proteinInsight: null,
    );
  }

  static CheckInSignalSummary buildSignalSummary({
    required AllDataWeeklySnapshot snapshot,
    required ExpenditureState expenditureState,
    required int excludedPartialDaysCount,
    required bool inGoalStartCooldown,
    required bool inDietBreakOrRefeedCooldown,
    required bool proteinProtectionTriggered,
    required bool deficitSoftened,
    required bool rateFloorGuardTriggered,
  }) {
    final drivers = <CheckInDriverSignal>[
      CheckInDriverSignal(
        key: 'expenditure',
        title: 'Estimated Expenditure',
        valueLabel: '${expenditureState.expenditureKcal.round()} kcal',
        detail:
            'Confidence ${(expenditureState.confidence * 100).round()}% from '
            'energy balance.',
        isPositive: expenditureState.confidence >= 0.70,
      ),
      if (snapshot.weightTrend.weeklyTrendVelocity14dPct != null)
        CheckInDriverSignal(
          key: 'trend_14d',
          title: '14-Day Weight Trend',
          valueLabel:
              '${snapshot.weightTrend.weeklyTrendVelocity14dPct!.toStringAsFixed(2)}%/wk',
          detail:
              '${snapshot.weightTrend.weighInCount14d} weigh-ins in trailing 14d.',
          isWarning: snapshot.weightTrend.weeklyTrendVelocity14dPct! < -1.0,
        ),
      if (snapshot.nutrition7d.proteinCompliancePct != null)
        CheckInDriverSignal(
          key: 'protein_compliance',
          title: 'Protein Compliance (7d)',
          valueLabel: '${snapshot.nutrition7d.proteinCompliancePct!.round()}%',
          detail: '${snapshot.nutrition7d.avgProteinG.round()}g/day average.',
          isWarning: snapshot.nutrition7d.proteinCompliancePct! < 85.0,
          isPositive: snapshot.nutrition7d.proteinCompliancePct! >= 95.0,
        ),
      if (excludedPartialDaysCount > 0)
        CheckInDriverSignal(
          key: 'excluded_days',
          title: 'Excluded Partial Days',
          valueLabel: excludedPartialDaysCount == 1
              ? '1 day excluded'
              : '$excludedPartialDaysCount days excluded',
          detail: 'Partial logs masked from TDEE updates.',
          isWarning: true,
        ),
      if (snapshot.workouts.workoutCount7d > 0)
        CheckInDriverSignal(
          key: 'workouts',
          title: 'Training (7d)',
          valueLabel: '${snapshot.workouts.workoutCount7d} sessions',
          detail:
              '${snapshot.workouts.activeKcal7d.round()} active kcal logged.',
          isPositive: true,
        ),
      if (snapshot.steps.avgSteps7d != null)
        CheckInDriverSignal(
          key: 'steps',
          title: 'Daily Steps (7d)',
          valueLabel: '${snapshot.steps.avgSteps7d!.round()} avg',
          detail: snapshot.steps.avgSteps21d != null
              ? '21d baseline ${snapshot.steps.avgSteps21d!.round()} steps/day.'
              : 'Tracking daily NEAT step cadence.',
        ),
    ];

    return CheckInSignalSummary(
      asOfDateStr: snapshot.asOfDateStr,
      expenditureKcal: expenditureState.expenditureKcal,
      expenditureConfidence: expenditureState.confidence,
      trendWeightKg:
          snapshot.weightTrend.latestTrendWeightKg ??
          expenditureState.trendWeightKg,
      weeklyTrendVelocity14dPct: snapshot.weightTrend.weeklyTrendVelocity14dPct,
      weighInCount7d: snapshot.weightTrend.weighInCount7d,
      weighInCount14d: snapshot.weightTrend.weighInCount14d,
      loggingAdherencePct7d: snapshot.nutrition7d.loggingAdherencePct,
      completeDays7d: snapshot.nutrition7d.completeDays,
      completeDays14d: snapshot.nutrition14d.completeDays,
      excludedPartialDaysCount: excludedPartialDaysCount,
      avgCalories7d: snapshot.nutrition7d.avgCalories,
      avgCalories14d: snapshot.nutrition14d.avgCalories,
      avgProteinG7d: snapshot.nutrition7d.avgProteinG,
      proteinCompliancePct7d: snapshot.nutrition7d.proteinCompliancePct,
      avgFiberG7d: snapshot.nutrition7d.avgFiberG,
      weekendCalorieDelta: snapshot.nutrition7d.weekendCalorieDelta,
      weekendOvershootPct: snapshot.nutrition7d.weekendOvershootPct,
      silentRecompActive: snapshot.anthropometrics.silentRecompActive,
      waistDelta14dCm: snapshot.anthropometrics.waistDelta14dCm,
      bicepsDeltaCm: snapshot.anthropometrics.bicepsDeltaCm,
      thighDeltaCm: snapshot.anthropometrics.thighDeltaCm,
      workoutCount7d: snapshot.workouts.workoutCount7d,
      activeWeekdays7d: snapshot.workouts.activeWeekdays7d,
      workoutLoadDelta7dVs21dKcal:
          snapshot.workouts.workoutLoadDelta7dVs21dKcal,
      avgSteps7d: snapshot.steps.avgSteps7d,
      avgSteps21d: snapshot.steps.avgSteps21d,
      completedFasts7d: snapshot.fastingAndNotes.completedFasts7d,
      noteContextTags14d: snapshot.fastingAndNotes.noteContextTags14d,
      isIn14dGoalStartCooldown: inGoalStartCooldown,
      isIn14dDietBreakOrRefeedCooldown: inDietBreakOrRefeedCooldown,
      proteinProtectionTriggered: proteinProtectionTriggered,
      deficitSoftened: deficitSoftened,
      rateFloorGuardTriggered: rateFloorGuardTriggered,
      drivers: drivers,
    );
  }
}
