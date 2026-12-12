import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';

/// Computes a deterministic 32-bit FNV-1a hash over UTF-8 bytes of [input].
/// Never uses Dart's non-deterministic [Object.hashCode].
int fnv1a32(String input) {
  const int offsetBasis = 0x811c9dc5;
  const int prime = 0x01000193;
  var hash = offsetBasis;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    final lo = (hash & 0xffff) * prime;
    final hi = (((hash >> 16) & 0xffff) * prime) & 0xffff;
    hash = (lo + (hi << 16)) & 0xffffffff;
  }
  return hash;
}

/// Computes a deterministic 32-bit FNV-1a seed from ordered [parts].
int fnv1a32FromParts(Iterable<Object?> parts) {
  return fnv1a32(parts.map((p) => p?.toString() ?? '').join('|'));
}

/// Toggleable Coached adaptation chips inside a weekly check-in review.
enum CheckInModificationKind {
  proteinProtection('Protein Protection'),
  workoutSync('Workout-Day Sync'),
  weekendShift('Weekend Shift');

  const CheckInModificationKind(this.displayName);
  final String displayName;
}

/// Represents a single toggleable adaptation option on [CheckInRecommendationV2].
@immutable
class CheckInModificationOption {
  const CheckInModificationOption({
    required this.kind,
    required this.title,
    required this.description,
    required this.isEnabled,
    this.calorieEffectKcal = 0.0,
  });

  final CheckInModificationKind kind;
  final String title;
  final String description;
  final bool isEnabled;
  final double calorieEffectKcal;

  CheckInModificationOption copyWith({bool? isEnabled}) {
    return CheckInModificationOption(
      kind: kind,
      title: title,
      description: description,
      isEnabled: isEnabled ?? this.isEnabled,
      calorieEffectKcal: calorieEffectKcal,
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'title': title,
        'description': description,
        'isEnabled': isEnabled,
        'calorieEffectKcal': calorieEffectKcal,
      };
}

/// Individual multi-signal driver summary item surfaced during check-in review.
@immutable
class CheckInDriverSignal {
  const CheckInDriverSignal({
    required this.key,
    required this.title,
    required this.valueLabel,
    required this.detail,
    this.isWarning = false,
    this.isPositive = false,
  });

  final String key;
  final String title;
  final String valueLabel;
  final String detail;
  final bool isWarning;
  final bool isPositive;

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'valueLabel': valueLabel,
        'detail': detail,
        'isWarning': isWarning,
        'isPositive': isPositive,
      };
}

/// Snapshot of multi-signal inputs evaluated for a weekly check-in.
///
/// Explicitly excludes sleep, water, and fatigue metrics.
@immutable
class CheckInSignalSummary {
  CheckInSignalSummary({
    required this.asOfDateStr,
    required this.expenditureKcal,
    required this.expenditureConfidence,
    this.trendWeightKg,
    this.weeklyTrendVelocity14dPct,
    required this.weighInCount7d,
    required this.weighInCount14d,
    required this.loggingAdherencePct7d,
    required this.completeDays7d,
    this.completeDays14d,
    required this.excludedPartialDaysCount,
    required this.avgCalories7d,
    this.avgCalories14d,
    required this.avgProteinG7d,
    this.proteinCompliancePct7d,
    required this.avgFiberG7d,
    this.weekendCalorieDelta,
    this.weekendOvershootPct,
    required this.silentRecompActive,
    this.waistDelta14dCm,
    this.bicepsDeltaCm,
    this.thighDeltaCm,
    required this.workoutCount7d,
    Set<int> activeWeekdays7d = const {},
    required this.workoutLoadDelta7dVs21dKcal,
    this.avgSteps7d,
    this.avgSteps21d,
    required this.completedFasts7d,
    Set<String> noteContextTags14d = const {},
    required this.isIn14dGoalStartCooldown,
    required this.isIn14dDietBreakOrRefeedCooldown,
    required this.proteinProtectionTriggered,
    required this.deficitSoftened,
    required this.rateFloorGuardTriggered,
    List<CheckInDriverSignal> drivers = const [],
  })  : activeWeekdays7d = Set.unmodifiable(activeWeekdays7d),
        noteContextTags14d = Set.unmodifiable(noteContextTags14d),
        drivers = List.unmodifiable(drivers);

  final String asOfDateStr;
  final double expenditureKcal;
  final double expenditureConfidence;
  final double? trendWeightKg;
  final double? weeklyTrendVelocity14dPct;
  final int weighInCount7d;
  final int weighInCount14d;
  final double loggingAdherencePct7d;
  final int completeDays7d;
  final int? completeDays14d;
  final int excludedPartialDaysCount;
  final double avgCalories7d;
  final double? avgCalories14d;
  final double avgProteinG7d;
  final double? proteinCompliancePct7d;
  final double avgFiberG7d;
  final double? weekendCalorieDelta;
  final double? weekendOvershootPct;
  final bool silentRecompActive;
  final double? waistDelta14dCm;
  final double? bicepsDeltaCm;
  final double? thighDeltaCm;
  final int workoutCount7d;
  final Set<int> activeWeekdays7d;
  final double workoutLoadDelta7dVs21dKcal;
  final double? avgSteps7d;
  final double? avgSteps21d;
  final int completedFasts7d;
  final Set<String> noteContextTags14d;
  final bool isIn14dGoalStartCooldown;
  final bool isIn14dDietBreakOrRefeedCooldown;
  final bool proteinProtectionTriggered;
  final bool deficitSoftened;
  final bool rateFloorGuardTriggered;
  final List<CheckInDriverSignal> drivers;

  bool get isInAny14dCooldown =>
      isIn14dGoalStartCooldown || isIn14dDietBreakOrRefeedCooldown;

  Map<String, dynamic> toJson() => {
        'asOfDateStr': asOfDateStr,
        'expenditureKcal': expenditureKcal,
        'expenditureConfidence': expenditureConfidence,
        'trendWeightKg': trendWeightKg,
        'weeklyTrendVelocity14dPct': weeklyTrendVelocity14dPct,
        'weighInCount7d': weighInCount7d,
        'weighInCount14d': weighInCount14d,
        'loggingAdherencePct7d': loggingAdherencePct7d,
        'completeDays7d': completeDays7d,
        'completeDays14d': completeDays14d,
        'excludedPartialDaysCount': excludedPartialDaysCount,
        'avgCalories7d': avgCalories7d,
        'avgCalories14d': avgCalories14d,
        'avgProteinG7d': avgProteinG7d,
        'proteinCompliancePct7d': proteinCompliancePct7d,
        'avgFiberG7d': avgFiberG7d,
        'weekendCalorieDelta': weekendCalorieDelta,
        'weekendOvershootPct': weekendOvershootPct,
        'silentRecompActive': silentRecompActive,
        'waistDelta14dCm': waistDelta14dCm,
        'bicepsDeltaCm': bicepsDeltaCm,
        'thighDeltaCm': thighDeltaCm,
        'workoutCount7d': workoutCount7d,
        'activeWeekdays7d': activeWeekdays7d.toList()..sort(),
        'workoutLoadDelta7dVs21dKcal': workoutLoadDelta7dVs21dKcal,
        'avgSteps7d': avgSteps7d,
        'avgSteps21d': avgSteps21d,
        'completedFasts7d': completedFasts7d,
        'noteContextTags14d': noteContextTags14d.toList()..sort(),
        'isIn14dGoalStartCooldown': isIn14dGoalStartCooldown,
        'isIn14dDietBreakOrRefeedCooldown': isIn14dDietBreakOrRefeedCooldown,
        'proteinProtectionTriggered': proteinProtectionTriggered,
        'deficitSoftened': deficitSoftened,
        'rateFloorGuardTriggered': rateFloorGuardTriggered,
        'drivers': drivers.map((d) => d.toJson()).toList(),
      };
}

/// Immutable baseline captured at check-in evaluation time so chip toggles
/// recompute purely in-memory without re-reading DB, providers, or clocks.
@immutable
class CheckInFrozenBaseline {
  CheckInFrozenBaseline({
    required this.profile,
    required this.currentProgram,
    required this.evaluationDate,
    required this.expenditureKcal,
    required this.kalmanConfidence,
    required this.silentRecompActive,
    required this.baseRecommendedAverageCalories,
    this.softenedRecommendedAverageCalories,
    required this.baseProteinPreference,
    this.adaptedProteinPreference,
    required this.baseWeeklyRateOfChangePct,
    this.softenedWeeklyRateOfChangePct,
    required this.baseAllocationType,
    Set<int> baseWorkoutDays = const {},
    Set<int>? syncedWorkoutDays,
    required this.rateFloorGuardTriggered,
    required this.baseRawCalorieDelta,
    required this.baseDampedCalorieDelta,
    required this.baseWasClamped,
    required this.frozenProgramId,
    required this.baseMetabolicInsight,
    this.proteinProtectionInsight,
  })  : baseWorkoutDays = Set.unmodifiable(baseWorkoutDays),
        syncedWorkoutDays = syncedWorkoutDays == null
            ? null
            : Set.unmodifiable(syncedWorkoutDays);

  final UserProfile profile;
  final WeeklyMacroProgram currentProgram;
  final DateTime evaluationDate;
  final double expenditureKcal;
  final double kalmanConfidence;
  final bool silentRecompActive;
  final double baseRecommendedAverageCalories;
  final double? softenedRecommendedAverageCalories;
  final ProteinPreference baseProteinPreference;
  final ProteinPreference? adaptedProteinPreference;
  final double baseWeeklyRateOfChangePct;
  final double? softenedWeeklyRateOfChangePct;
  final DayAllocationType baseAllocationType;
  final Set<int> baseWorkoutDays;
  final Set<int>? syncedWorkoutDays;
  final bool rateFloorGuardTriggered;
  final double baseRawCalorieDelta;
  final double baseDampedCalorieDelta;
  final bool baseWasClamped;
  final String frozenProgramId;
  final String baseMetabolicInsight;
  final String? proteinProtectionInsight;
}

/// Multi-signal weekly check-in recommendation with frozen branch recomputation.
@immutable
class CheckInRecommendationV2 {
  CheckInRecommendationV2({
    required this.isDue,
    required this.daysUntilNextCheckIn,
    required this.programMode,
    required this.currentExpenditureKcal,
    required this.previousAverageCalories,
    required this.recommendedAverageCalories,
    required this.calorieDelta,
    required this.rawCalorieDelta,
    required this.dampedCalorieDelta,
    required this.wasClamped,
    required this.silentRecompDetected,
    required this.metabolicInsight,
    required this.suggestedProgram,
    required this.suggestedProfile,
    required this.signalSummary,
    List<CheckInModificationOption> availableModifications = const [],
    required this.proteinProtectionEnabled,
    required this.workoutSyncEnabled,
    required this.weekendShiftEnabled,
    required this.deficitSoftened,
    required this.rateFloorGuardTriggered,
    this.intakeWeightDisagreementNotice,
    required this.excludedPartialDaysCount,
    List<WeeklyChallengeModel> proposedChallenges = const [],
    required this.challengeSeed,
    required this.frozenBaseline,
  })  : availableModifications = List.unmodifiable(availableModifications),
        proposedChallenges = List.unmodifiable(proposedChallenges);

  final bool isDue;
  final int daysUntilNextCheckIn;
  final ProgramMode programMode;
  final double currentExpenditureKcal;
  final double previousAverageCalories;
  final double recommendedAverageCalories;
  final double calorieDelta;
  final double rawCalorieDelta;
  final double dampedCalorieDelta;
  final bool wasClamped;
  final bool silentRecompDetected;
  final String metabolicInsight;
  final WeeklyMacroProgram suggestedProgram;
  final UserProfile suggestedProfile;
  final CheckInSignalSummary signalSummary;
  final List<CheckInModificationOption> availableModifications;
  final bool proteinProtectionEnabled;
  final bool workoutSyncEnabled;
  final bool weekendShiftEnabled;
  final bool deficitSoftened;
  final bool rateFloorGuardTriggered;
  final String? intakeWeightDisagreementNotice;
  final int excludedPartialDaysCount;
  final List<WeeklyChallengeModel> proposedChallenges;
  final int challengeSeed;
  final CheckInFrozenBaseline frozenBaseline;

  bool get isManualMode => programMode == ProgramMode.manual;

  bool get hasIntakeWeightDisagreement =>
      intakeWeightDisagreementNotice != null &&
      intakeWeightDisagreementNotice!.isNotEmpty;

  bool hasModification(CheckInModificationKind kind) {
    return availableModifications.any((m) => m.kind == kind);
  }

  CheckInModificationOption? modificationFor(CheckInModificationKind kind) {
    for (final m in availableModifications) {
      if (m.kind == kind) return m;
    }
    return null;
  }

  /// Keys describing all active adaptations and periodization states for audit JSON.
  List<String> get appliedModificationKeys {
    final keys = <String>[];
    if (proteinProtectionEnabled &&
        hasModification(CheckInModificationKind.proteinProtection)) {
      keys.add('proteinProtection');
    }
    if (deficitSoftened) {
      keys.add('deficitReduction');
    }
    if (workoutSyncEnabled &&
        hasModification(CheckInModificationKind.workoutSync)) {
      keys.add('workoutSync');
    }
    if (weekendShiftEnabled &&
        hasModification(CheckInModificationKind.weekendShift)) {
      keys.add('weekendShift');
    }
    if (rateFloorGuardTriggered) {
      keys.add('rateFloorGuard');
    }
    if (suggestedProfile.isInDietBreak) {
      keys.add('dietBreak');
    }
    if (suggestedProfile.reverseDietPacing != 'none') {
      keys.add('reverseDiet');
    }
    return List.unmodifiable(keys);
  }

  /// Purely recomputes calories, macros, protein tier, and day distribution
  /// from [frozenBaseline] when Coached adaptation chips are toggled.
  CheckInRecommendationV2 withModifications({
    bool? proteinProtectionEnabled,
    bool? workoutSyncEnabled,
    bool? weekendShiftEnabled,
  }) {
    if (isManualMode) return this;

    final useProtein =
        (proteinProtectionEnabled ?? this.proteinProtectionEnabled) &&
            hasModification(CheckInModificationKind.proteinProtection);
    final useWorkout = (workoutSyncEnabled ?? this.workoutSyncEnabled) &&
        hasModification(CheckInModificationKind.workoutSync);
    final useWeekend = (weekendShiftEnabled ?? this.weekendShiftEnabled) &&
        hasModification(CheckInModificationKind.weekendShift);

    final effectiveProteinPref =
        useProtein && frozenBaseline.adaptedProteinPreference != null
            ? frozenBaseline.adaptedProteinPreference!
            : frozenBaseline.baseProteinPreference;

    final canSoftenDeficit = !frozenBaseline.rateFloorGuardTriggered &&
        frozenBaseline.softenedWeeklyRateOfChangePct != null &&
        frozenBaseline.softenedRecommendedAverageCalories != null;
    final effectiveDeficitSoftened = useProtein && canSoftenDeficit;

    final effectiveRatePct = effectiveDeficitSoftened
        ? frozenBaseline.softenedWeeklyRateOfChangePct!
        : frozenBaseline.baseWeeklyRateOfChangePct;

    final effectiveCalories = effectiveDeficitSoftened
        ? frozenBaseline.softenedRecommendedAverageCalories!
        : frozenBaseline.baseRecommendedAverageCalories;

    final effectiveWorkoutDays =
        useWorkout && frozenBaseline.syncedWorkoutDays != null
            ? frozenBaseline.syncedWorkoutDays!
            : frozenBaseline.baseWorkoutDays;

    final DayAllocationType effectiveAllocation;
    if (useWeekend) {
      effectiveAllocation = DayAllocationType.weekendShift;
    } else if (useWorkout) {
      effectiveAllocation = DayAllocationType.shiftedWorkout;
    } else {
      effectiveAllocation = frozenBaseline.baseAllocationType;
    }

    final effectiveProfile = frozenBaseline.profile.copyWith(
      proteinPreference: effectiveProteinPref,
      weeklyRateOfChangePct: effectiveRatePct,
      distributionMode: effectiveAllocation.name,
    );

    final effectiveProgram = CoachingEngine.buildWeeklyProgram(
      profile: effectiveProfile,
      expenditureKcal: frozenBaseline.expenditureKcal,
      style: frozenBaseline.currentProgram.style,
      allocationType: effectiveAllocation,
      workoutDays: effectiveWorkoutDays,
      programStartDate: frozenBaseline.currentProgram.createdAt,
      lastCheckInDate: frozenBaseline.evaluationDate,
      checkInDayOfWeek: frozenBaseline.currentProgram.checkInDayOfWeek,
      customDailyAverage: effectiveCalories,
      carbShareOverride:
          effectiveProfile.programMode == ProgramMode.collaborative
              ? frozenBaseline.currentProgram.carbShareOverride
              : null,
    ).copyWith(id: frozenBaseline.frozenProgramId);

    final effectiveDelta =
        effectiveCalories - frozenBaseline.currentProgram.dailyAverageCalories;

    final updatedOptions = availableModifications.map((opt) {
      final enabled = switch (opt.kind) {
        CheckInModificationKind.proteinProtection => useProtein,
        CheckInModificationKind.workoutSync => useWorkout,
        CheckInModificationKind.weekendShift => useWeekend,
      };
      return opt.copyWith(isEnabled: enabled);
    }).toList(growable: false);

    final String effectiveInsight;
    if (useProtein && frozenBaseline.proteinProtectionInsight != null) {
      effectiveInsight = frozenBaseline.proteinProtectionInsight!;
    } else {
      effectiveInsight = frozenBaseline.baseMetabolicInsight;
    }

    return CheckInRecommendationV2(
      isDue: isDue,
      daysUntilNextCheckIn: daysUntilNextCheckIn,
      programMode: programMode,
      currentExpenditureKcal: currentExpenditureKcal,
      previousAverageCalories: previousAverageCalories,
      recommendedAverageCalories: effectiveCalories,
      calorieDelta: effectiveDelta,
      rawCalorieDelta: effectiveDeficitSoftened
          ? effectiveDelta
          : frozenBaseline.baseRawCalorieDelta,
      dampedCalorieDelta: effectiveDelta,
      wasClamped:
          effectiveDeficitSoftened ? false : frozenBaseline.baseWasClamped,
      silentRecompDetected: silentRecompDetected,
      metabolicInsight: effectiveInsight,
      suggestedProgram: effectiveProgram,
      suggestedProfile: effectiveProfile,
      signalSummary: signalSummary,
      availableModifications: updatedOptions,
      proteinProtectionEnabled: useProtein,
      workoutSyncEnabled: useWorkout,
      weekendShiftEnabled: useWeekend,
      deficitSoftened: effectiveDeficitSoftened,
      rateFloorGuardTriggered: frozenBaseline.rateFloorGuardTriggered,
      intakeWeightDisagreementNotice: intakeWeightDisagreementNotice,
      excludedPartialDaysCount: excludedPartialDaysCount,
      proposedChallenges: proposedChallenges,
      challengeSeed: challengeSeed,
      frozenBaseline: frozenBaseline,
    );
  }

  /// Toggles a single adaptation chip purely from [frozenBaseline].
  CheckInRecommendationV2 toggleModification(CheckInModificationKind kind) {
    return switch (kind) {
      CheckInModificationKind.proteinProtection =>
        withModifications(proteinProtectionEnabled: !proteinProtectionEnabled),
      CheckInModificationKind.workoutSync =>
        withModifications(workoutSyncEnabled: !workoutSyncEnabled),
      CheckInModificationKind.weekendShift =>
        withModifications(weekendShiftEnabled: !weekendShiftEnabled),
    };
  }

  /// Serializes [signalSummary] for `CoachingCheckIn.signalSummaryJson`.
  String toSignalSummaryJson() => jsonEncode(signalSummary.toJson());

  /// Serializes active adaptations and rate/macro deltas for `CoachingCheckIn.appliedModificationsJson`.
  String toAppliedModificationsJson() => jsonEncode({
        'programMode': programMode.name,
        'proteinProtectionEnabled': proteinProtectionEnabled,
        'workoutSyncEnabled': workoutSyncEnabled,
        'weekendShiftEnabled': weekendShiftEnabled,
        'deficitSoftened': deficitSoftened,
        'rateFloorGuardTriggered': rateFloorGuardTriggered,
        'appliedModificationKeys': appliedModificationKeys,
        'previousRatePct': frozenBaseline.baseWeeklyRateOfChangePct,
        'suggestedRatePct': suggestedProfile.weeklyRateOfChangePct,
        'previousProteinPreference': frozenBaseline.baseProteinPreference.name,
        'suggestedProteinPreference': suggestedProfile.proteinPreference.name,
        'previousDistributionMode': frozenBaseline.baseAllocationType.name,
        'suggestedDistributionMode': suggestedProfile.distributionMode,
        'previousCalories': previousAverageCalories,
        'suggestedCalories': recommendedAverageCalories,
        'challengeSeed': challengeSeed,
        'proposedChallengeIds': proposedChallenges.map((c) => c.id).toList(),
      });

  /// Converts to the legacy [CheckInRecommendation] shape when needed.
  CheckInRecommendation toLegacyRecommendation() {
    return CheckInRecommendation(
      isDue: isDue,
      daysUntilNextCheckIn: daysUntilNextCheckIn,
      currentExpenditureKcal: currentExpenditureKcal,
      previousAverageCalories: previousAverageCalories,
      recommendedAverageCalories: recommendedAverageCalories,
      calorieDelta: calorieDelta,
      metabolicInsight: metabolicInsight,
      suggestedProgram: suggestedProgram,
      rawCalorieDelta: rawCalorieDelta,
      dampedCalorieDelta: dampedCalorieDelta,
      wasClamped: wasClamped,
      silentRecompDetected: silentRecompDetected,
    );
  }
}
