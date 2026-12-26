import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/local/coaching_data_aggregator.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/algorithms/challenge_generation_service.dart';
import 'package:sique/domain/algorithms/coaching_engine.dart';
import 'package:sique/domain/algorithms/macro_allocation_service.dart';
import 'package:sique/domain/algorithms/week_rebalance_helper.dart';
import 'package:sique/domain/algorithms/weekly_program_builder.dart';
import 'package:sique/domain/models/check_in_v2_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/lifestyle_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

export 'lifestyle_providers.dart';

/// Notifier managing active 7-day WeeklyMacroProgram and persistence.
class WeeklyMacroProgramNotifier extends Notifier<WeeklyMacroProgram> {
  @override
  WeeklyMacroProgram build() {
    ref.watch(userDataEpochProvider);
    return _loadInitial(ref);
  }

  bool _isRegenerating = false;

  static bool _isProgramWithinSafeBounds(WeeklyMacroProgram program) {
    if (program.days.length != 7) return false;
    final isManual = program.mode == ProgramMode.manual;
    final minBound = isManual ? 400.0 : 800.0;
    final maxBound = isManual
        ? 10000.0
        : WeeklyProgramBuilder.maxRebalanceDailyKcal;
    if (!program.dailyAverageCalories.isFinite ||
        program.dailyAverageCalories < minBound ||
        program.dailyAverageCalories > maxBound) {
      return false;
    }
    for (final day in program.days) {
      if (!day.calories.isFinite ||
          day.calories < minBound ||
          day.calories > maxBound) {
        return false;
      }
    }
    return true;
  }

  static WeeklyMacroProgram _loadInitial(Ref ref) {
    final db = ref.read(databaseProvider);
    final saved = db.getCoachingProgram();
    if (saved != null && _isProgramWithinSafeBounds(saved)) {
      return saved;
    }

    final profile = ref.read(userProfileProvider);
    final expenditure = ref.read(expenditureStateProvider);

    final defaultProgram = CoachingEngine.buildWeeklyProgram(
      profile: profile,
      expenditureKcal: expenditure.expenditureKcal,
      style: saved?.style ?? MacroProgramStyle.balanced,
      allocationType: saved?.allocationType ?? DayAllocationType.shiftedWorkout,
      workoutDays: saved?.workoutDays ?? const {1, 3, 5}, // Mon, Wed, Fri
      programStartDate: saved?.createdAt,
      lastCheckInDate: saved?.lastCheckInDate,
      checkInDayOfWeek: saved?.checkInDayOfWeek ?? 1,
      carbShareOverride: profile.programMode == ProgramMode.collaborative
          ? saved?.carbShareOverride
          : null,
    );

    db.saveCoachingProgram(defaultProgram);
    db.setSetting('last_rebalance_week_signature', '');
    db.setSetting(
      'rebalance_week_baseline_kcal',
      defaultProgram.dailyAverageCalories.round().toString(),
    );
    return defaultProgram;
  }

  void updateProgram(
    WeeklyMacroProgram newProgram, {
    bool clearRebalanceSignature = true,
  }) {
    final db = ref.read(databaseProvider);
    if (clearRebalanceSignature) {
      db.setSetting('last_rebalance_week_signature', '');
      db.setSetting(
        'rebalance_week_baseline_kcal',
        newProgram.dailyAverageCalories.round().toString(),
      );
    }
    db.saveCoachingProgram(newProgram);
    state = newProgram;
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }

  /// Immediately regenerates and persists weekly program when driving profile attributes change.
  void regenerateFromProfile(
    UserProfile profile, {
    bool applyReverseRamp = false,
  }) {
    if (_isRegenerating) return;
    _isRegenerating = true;
    try {
      final expenditure = ref.read(expenditureStateProvider);
      final currentProgram = state;
      final updatedProgram = CoachingEngine.buildWeeklyProgram(
        profile: profile,
        expenditureKcal: expenditure.expenditureKcal,
        style: currentProgram.style,
        allocationType: currentProgram.allocationType,
        workoutDays: currentProgram.workoutDays,
        checkInDayOfWeek: currentProgram.checkInDayOfWeek,
        lastCheckInDate: currentProgram.lastCheckInDate,
        programStartDate: currentProgram.createdAt,
        carbShareOverride: profile.programMode == ProgramMode.collaborative
            ? currentProgram.carbShareOverride
            : null,
        previousAvgCalories: currentProgram.dailyAverageCalories,
        applyReverseRamp: applyReverseRamp,
      );
      updateProgram(updatedProgram);
    } finally {
      _isRegenerating = false;
    }
  }

  /// Rebuilds the active weekly program with custom Collaborative carb-to-fat ratio & day allocation.
  void applyCollaborativeCustomization({
    required double carbSharePct,
    required DayAllocationType allocationType,
    required Set<int> workoutDays,
  }) {
    final profile = ref.read(userProfileProvider);
    final updatedProfile = profile.programMode == ProgramMode.collaborative
        ? profile
        : profile.copyWith(programMode: ProgramMode.collaborative);
    if (profile.programMode != ProgramMode.collaborative) {
      ref
          .read(userProfileProvider.notifier)
          .updateProfile(updatedProfile, regenerateProgram: false);
    }
    final expenditure = ref.read(expenditureStateProvider);
    final updated = CoachingEngine.buildWeeklyProgram(
      profile: updatedProfile,
      expenditureKcal: expenditure.expenditureKcal,
      style: state.style,
      allocationType: allocationType,
      workoutDays: workoutDays,
      checkInDayOfWeek: state.checkInDayOfWeek,
      lastCheckInDate: state.lastCheckInDate,
      programStartDate: state.createdAt,
      carbShareOverride: carbSharePct,
      previousAvgCalories: state.dailyAverageCalories,
      applyReverseRamp: false,
    );
    updateProgram(updated);
  }

  /// Locks exact Manual custom targets onto the profile & weekly schedule.
  void applyManualTargets({
    required double calories,
    required double proteinGrams,
    required double carbsGrams,
    required double fatGrams,
  }) {
    final profile = ref
        .read(userProfileProvider)
        .copyWith(
          programMode: ProgramMode.manual,
          customCalories: calories,
          customProteinGrams: proteinGrams,
          customCarbsGrams: carbsGrams,
          customFatGrams: fatGrams,
        );
    ref
        .read(userProfileProvider.notifier)
        .updateProfile(profile, regenerateProgram: false);
    regenerateFromProfile(profile);
  }

  void applyCheckIn(CheckInRecommendation recommendation) {
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final checkIn = CoachingCheckIn(
      id: 'chk_${now.millisecondsSinceEpoch}',
      checkInDate: now,
      previousCalories: recommendation.previousAverageCalories,
      recommendedCalories: recommendation.recommendedAverageCalories,
      expenditureKcal: recommendation.currentExpenditureKcal,
      weightTrendKg:
          ref.read(latestTrendWeightProvider)?.trendWeightKg ??
          ref.read(userProfileProvider).currentWeightKg,
      isAccepted: true,
      statusNote: recommendation.metabolicInsight,
      createdAt: now,
      rawCalorieDelta: recommendation.rawCalorieDelta,
      dampedCalorieDelta: recommendation.dampedCalorieDelta,
      wasClamped: recommendation.wasClamped,
      silentRecompDetected: recommendation.silentRecompDetected,
    );

    db.insertCoachingCheckIn(checkIn);
    updateProgram(recommendation.suggestedProgram);
    ref.invalidate(coachingCheckInHistoryProvider);
    ref.read(cloudSyncStateProvider.notifier).syncCheckIn(checkIn);
  }

  void declineCheckIn(CheckInRecommendation recommendation) {
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final checkIn = CoachingCheckIn(
      id: 'chk_${now.millisecondsSinceEpoch}',
      checkInDate: now,
      previousCalories: recommendation.previousAverageCalories,
      recommendedCalories: recommendation.recommendedAverageCalories,
      expenditureKcal: recommendation.currentExpenditureKcal,
      weightTrendKg:
          ref.read(latestTrendWeightProvider)?.trendWeightKg ??
          ref.read(userProfileProvider).currentWeightKg,
      isAccepted: false,
      statusNote: 'Program retained without changes.',
      createdAt: now,
      rawCalorieDelta: recommendation.rawCalorieDelta,
      dampedCalorieDelta: recommendation.dampedCalorieDelta,
      wasClamped: recommendation.wasClamped,
      silentRecompDetected: recommendation.silentRecompDetected,
    );

    db.insertCoachingCheckIn(checkIn);
    // Defer check-in by updating lastCheckInDate to today
    final updated = state.copyWith(lastCheckInDate: now);
    updateProgram(updated);
    ref.invalidate(coachingCheckInHistoryProvider);
    ref.read(cloudSyncStateProvider.notifier).syncCheckIn(checkIn);
  }

  /// Applies an accepted V2 check-in recommendation: persists [suggestedProgram],
  /// updates [UserProfile] adaptation defaults (`proteinPreference`,
  /// `distributionMode`, `weeklyRateOfChangePct`), saves full rollback JSON
  /// snapshots, and rolls active challenges over to `proposedChallenges`.
  void applyCheckInV2(CheckInRecommendationV2 recommendation) {
    final now = ref.read(clockProvider)();
    final previousProfile = ref.read(userProfileProvider);
    final nextProfile = recommendation.isManualMode
        ? null
        : recommendation.suggestedProfile.copyWith(
            allergies: previousProfile.allergies,
          );
    final nextProgram = recommendation.isManualMode
        ? state.copyWith(lastCheckInDate: now)
        : recommendation.suggestedProgram.copyWith(lastCheckInDate: now);

    _commitV2CheckIn(
      recommendation: recommendation,
      now: now,
      kind: 'accept',
      isAccepted: true,
      statusNote: recommendation.metabolicInsight,
      recommendedCalories: recommendation.recommendedAverageCalories,
      rawCalorieDelta: recommendation.rawCalorieDelta,
      dampedCalorieDelta: recommendation.dampedCalorieDelta,
      wasClamped: recommendation.wasClamped,
      appliedModificationsJson: recommendation.toAppliedModificationsJson(),
      nextProgram: nextProgram,
      nextProfile: nextProfile,
      nextChallenges: recommendation.proposedChallenges,
      replaceChallenges: true,
    );
  }

  /// "Keep Current Program": retains existing macro targets & profile fields
  /// unchanged while rolling over weekly challenges and advancing `lastCheckInDate`
  /// with full rollback snapshots so Revert works symmetrically.
  void declineCheckInV2(CheckInRecommendationV2 recommendation) {
    final now = ref.read(clockProvider)();
    _commitV2CheckIn(
      recommendation: recommendation,
      now: now,
      kind: 'keep',
      isAccepted: false,
      statusNote: 'Program retained without changes.',
      recommendedCalories: recommendation.recommendedAverageCalories,
      rawCalorieDelta: recommendation.rawCalorieDelta,
      dampedCalorieDelta: recommendation.dampedCalorieDelta,
      wasClamped: recommendation.wasClamped,
      appliedModificationsJson: jsonEncode({
        'programMode': recommendation.programMode.name,
        'keptCurrentProgram': true,
        'challengeSeed': recommendation.challengeSeed,
        'proposedChallengeIds': recommendation.proposedChallenges
            .map((c) => c.id)
            .toList(),
      }),
      nextProgram: state.copyWith(lastCheckInDate: now),
      nextProfile: null,
      nextChallenges: recommendation.proposedChallenges,
      replaceChallenges: true,
    );
  }

  /// Manual-mode check-in CTA ("Roll Over Weekly Challenges"): keeps calories/macros
  /// and profile locked, records a check-in with rollback snapshots, and rolls
  /// active challenges over to `recommendation.proposedChallenges`.
  void rolloverManualChallengesCheckIn(CheckInRecommendationV2 recommendation) {
    final now = ref.read(clockProvider)();
    _commitV2CheckIn(
      recommendation: recommendation,
      now: now,
      kind: 'manual_rollover',
      isAccepted: true,
      statusNote: 'Manual mode: weekly challenges rolled over.',
      recommendedCalories: state.dailyAverageCalories,
      rawCalorieDelta: 0.0,
      dampedCalorieDelta: 0.0,
      wasClamped: false,
      appliedModificationsJson: jsonEncode({
        'programMode': ProgramMode.manual.name,
        'manualChallengeRollover': true,
        'challengeSeed': recommendation.challengeSeed,
        'proposedChallengeIds': recommendation.proposedChallenges
            .map((c) => c.id)
            .toList(),
      }),
      nextProgram: state.copyWith(lastCheckInDate: now),
      nextProfile: null,
      nextChallenges: recommendation.proposedChallenges,
      replaceChallenges: true,
    );
  }

  /// Manual-mode check-in CTA ("Skip This Week"): keeps calories/macros, profile,
  /// and existing active challenges untouched while advancing `lastCheckInDate`.
  void skipManualChallengesCheckIn(CheckInRecommendationV2 recommendation) {
    final now = ref.read(clockProvider)();
    _commitV2CheckIn(
      recommendation: recommendation,
      now: now,
      kind: 'manual_skip',
      isAccepted: false,
      statusNote: 'Manual mode: weekly check-in skipped.',
      recommendedCalories: state.dailyAverageCalories,
      rawCalorieDelta: 0.0,
      dampedCalorieDelta: 0.0,
      wasClamped: false,
      appliedModificationsJson: jsonEncode({
        'programMode': ProgramMode.manual.name,
        'manualChallengeSkipped': true,
        'challengeSeed': recommendation.challengeSeed,
        'proposedChallengeIds': const <String>[],
      }),
      nextProgram: state.copyWith(lastCheckInDate: now),
      nextProfile: null,
      nextChallenges: null,
      replaceChallenges: false,
    );
  }

  void _commitV2CheckIn({
    required CheckInRecommendationV2 recommendation,
    required DateTime now,
    required String kind,
    required bool isAccepted,
    required String statusNote,
    required double recommendedCalories,
    required double rawCalorieDelta,
    required double dampedCalorieDelta,
    required bool wasClamped,
    required String appliedModificationsJson,
    required WeeklyMacroProgram nextProgram,
    required UserProfile? nextProfile,
    required List<WeeklyChallengeModel>? nextChallenges,
    required bool replaceChallenges,
  }) {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;
    final previousProgram = state;
    final previousProfile = ref.read(userProfileProvider);
    final previousChallenges = db.challengesDao.getActiveChallenges(
      userId: uid,
    );

    final checkIn = CoachingCheckIn(
      id: _buildCheckInId(
        uid: uid,
        now: now,
        kind: kind,
        seed: recommendation.challengeSeed,
      ),
      checkInDate: now,
      previousCalories: recommendation.previousAverageCalories,
      recommendedCalories: recommendedCalories,
      expenditureKcal: recommendation.currentExpenditureKcal,
      weightTrendKg: _resolveWeightTrendKg(recommendation, previousProfile),
      isAccepted: isAccepted,
      statusNote: statusNote,
      createdAt: now,
      rawCalorieDelta: rawCalorieDelta,
      dampedCalorieDelta: dampedCalorieDelta,
      wasClamped: wasClamped,
      silentRecompDetected: recommendation.silentRecompDetected,
      signalSummaryJson: recommendation.toSignalSummaryJson(),
      appliedModificationsJson: appliedModificationsJson,
      previousProgramJson: jsonEncode(previousProgram.toJson()),
      previousProfileJson: jsonEncode(previousProfile.toMap()),
      previousChallengesJson: jsonEncode(
        previousChallenges.map((c) => c.toMap()).toList(),
      ),
    );

    db.commitCheckInTransaction(
      checkIn: checkIn,
      nextProgram: nextProgram,
      nextProfile: nextProfile,
      nextChallenges: nextChallenges,
      replaceChallenges: replaceChallenges,
      userId: uid,
    );

    db.setSetting('last_rebalance_week_signature', '');
    db.setSetting(
      'rebalance_week_baseline_kcal',
      nextProgram.dailyAverageCalories.round().toString(),
    );
    state = nextProgram;
    if (nextProfile != null) {
      ref.read(userProfileProvider.notifier).setProfileState(nextProfile);
    }
    if (replaceChallenges) {
      refreshChallengesAfterRollover();
    }
    ref.invalidate(coachingCheckInHistoryProvider);
    final cloud = ref.read(cloudSyncStateProvider.notifier);
    cloud.syncCheckIn(checkIn);
    cloud.syncRootState();
    if (replaceChallenges && ref.read(weeklyChallengesProvider.exists)) {
      for (final ch in ref.read(weeklyChallengesProvider)) {
        cloud.syncWeeklyChallenge(ch);
      }
    }
  }

  /// Reverts the most recent check-in for the active tenant if valid rollback
  /// snapshots exist, atomically restoring `WeeklyMacroProgram`, `UserProfile`,
  /// and prior `WeeklyChallengeModel`s + progress while discarding new-week challenges.
  bool revertLastCheckIn() {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;
    final history = db.getCoachingCheckIns(userId: uid);
    if (history.isEmpty) return false;

    final latest = history.first;
    final progRaw = latest.previousProgramJson;
    final profRaw = latest.previousProfileJson;
    final chalRaw = latest.previousChallengesJson;
    if (progRaw == null ||
        progRaw.trim().isEmpty ||
        profRaw == null ||
        profRaw.trim().isEmpty ||
        chalRaw == null ||
        chalRaw.trim().isEmpty) {
      return false;
    }

    final WeeklyMacroProgram previousProgram;
    final UserProfile previousProfile;
    final List<WeeklyChallengeModel> previousChallenges;
    final List<String> discardChallengeIds;
    try {
      final progDecoded = jsonDecode(progRaw);
      final profDecoded = jsonDecode(profRaw);
      final chalDecoded = jsonDecode(chalRaw);
      if (progDecoded is! Map<String, dynamic> ||
          profDecoded is! Map<String, dynamic> ||
          chalDecoded is! List<dynamic>) {
        return false;
      }
      if (!profDecoded.containsKey('id') ||
          !profDecoded.containsKey('goalType')) {
        return false;
      }
      previousProgram = WeeklyMacroProgram.fromJson(progDecoded);
      previousProfile = UserProfile.fromMap(profDecoded);
      previousChallenges = <WeeklyChallengeModel>[];
      for (final item in chalDecoded) {
        if (item is! Map<String, dynamic>) return false;
        final model = BackupCodec.challengeFromMap(item);
        if (model.userId != uid && model.userId != 'default_user') {
          return false;
        }
        previousChallenges.add(model);
      }
      discardChallengeIds = _extractProposedChallengeIds(
        latest.appliedModificationsJson,
      );
    } on Object catch (e, st) {
      developer.log(
        'Cannot revert check-in ${latest.id}: invalid rollback snapshot',
        name: 'StrategyProviders',
        error: e,
        stackTrace: st,
      );
      return false;
    }

    db.revertCheckInTransaction(
      checkInId: latest.id,
      previousProgram: previousProgram,
      previousProfile: previousProfile,
      previousChallenges: previousChallenges,
      discardChallengeIds: discardChallengeIds,
      discardCreatedAtOrAfter: latest.createdAt,
      userId: uid,
    );

    db.setSetting('last_rebalance_week_signature', '');
    db.setSetting(
      'rebalance_week_baseline_kcal',
      previousProgram.dailyAverageCalories.round().toString(),
    );
    ref.read(userProfileProvider.notifier).setProfileState(previousProfile);
    suppressNextChallengeInitSync(db, uid);
    state = previousProgram;
    // Notify any mounted WeeklyChallengesNotifier asynchronously so Riverpod 3
    // never raises a CircularDependencyError while reverting inside this notifier.
    final container = ref.container;
    Future.microtask(() {
      container.invalidate(weeklyChallengesProvider);
    });
    ref.invalidate(coachingCheckInHistoryProvider);
    final cloud = ref.read(cloudSyncStateProvider.notifier);
    cloud.syncRootState();
    cloud.deleteCheckIn(latest.id);
    for (final cid in discardChallengeIds) {
      cloud.deleteWeeklyChallenge(cid);
    }
    for (final ch in previousChallenges) {
      cloud.syncWeeklyChallenge(ch);
    }
    return true;
  }

  double _resolveWeightTrendKg(
    CheckInRecommendationV2 recommendation,
    UserProfile profile,
  ) {
    return recommendation.signalSummary.trendWeightKg ??
        ref.read(latestTrendWeightProvider)?.trendWeightKg ??
        profile.currentWeightKg;
  }

  String _buildCheckInId({
    required String uid,
    required DateTime now,
    required String kind,
    required int seed,
  }) {
    final hash = fnv1a32FromParts([uid, kind, now.toIso8601String(), seed]);
    return 'chk_${now.millisecondsSinceEpoch}_$hash';
  }

  List<String> _extractProposedChallengeIds(String? appliedModsJson) {
    if (appliedModsJson == null || appliedModsJson.trim().isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(appliedModsJson);
      if (decoded is Map<String, dynamic> &&
          decoded['proposedChallengeIds'] is List) {
        return (decoded['proposedChallengeIds'] as List)
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toList();
      }
    } on Object catch (e, st) {
      developer.log(
        'Failed to decode proposedChallengeIds from signalSummaryJson',
        name: 'StrategyProviders',
        error: e,
        stackTrace: st,
      );
    }
    return const [];
  }

  void refreshChallengesAfterRollover() {
    final db = ref.read(databaseProvider);
    clearSuppressedChallengeInitSync(db, db.currentUserId);
    if (ref.read(weeklyChallengesProvider.exists)) {
      ref.read(weeklyChallengesProvider.notifier).reloadFromDb();
    }
  }

  /// Rebalances the remaining days of the current week around actual logged intake,
  /// strictly excluding [excludedWildcardSavingsKcal] from completed bonus wildcards.
  /// Anchors to the profile's un-rebalanced daily baseline so repeated taps cannot compound.
  void applyMidWeekRebalance({
    required double consumedCaloriesSoFar,
    required int completedDaysCount,
    double excludedWildcardSavingsKcal = 0.0,
    DateTime? weekMonday,
  }) {
    final db = ref.read(databaseProvider);
    final profile = ref.read(userProfileProvider);
    final expenditure = ref.read(expenditureStateProvider);
    final storedBaseline = double.tryParse(
      db.getSetting('rebalance_week_baseline_kcal', ''),
    );
    final double baselineDaily;
    if (storedBaseline != null &&
        storedBaseline.isFinite &&
        storedBaseline > 0) {
      baselineDaily = storedBaseline;
    } else if (state.dailyAverageCalories.isFinite &&
        state.dailyAverageCalories > 0) {
      baselineDaily = state.dailyAverageCalories;
      db.setSetting(
        'rebalance_week_baseline_kcal',
        baselineDaily.round().toString(),
      );
    } else {
      baselineDaily = CoachingEngine.calculateDailyAverageCalories(
        profile: profile,
        expenditureKcal: expenditure.expenditureKcal,
        previousAvgCalories: state.dailyAverageCalories,
        applyReverseRamp: false,
      );
      db.setSetting(
        'rebalance_week_baseline_kcal',
        baselineDaily.round().toString(),
      );
    }
    final rebalanced = CoachingEngine.rebalanceRemainingWeek(
      currentProgram: state,
      profile: profile,
      consumedCaloriesSoFar: consumedCaloriesSoFar,
      completedDaysCount: completedDaysCount,
      excludedWildcardSavingsKcal: excludedWildcardSavingsKcal,
      baselineDailyCalories: baselineDaily,
    );
    final now = ref.read(clockProvider)();
    final sig = WeekRebalanceHelper.buildRebalanceSignature(
      weekMonday: weekMonday ?? WeekRebalanceHelper.mondayOfWeek(now),
      completedDaysCount: completedDaysCount,
      consumedCaloriesSoFar: consumedCaloriesSoFar,
      excludedWildcardSavingsKcal: excludedWildcardSavingsKcal,
    );
    db.setSetting('last_rebalance_week_signature', sig);
    updateProgram(rebalanced, clearRebalanceSignature: false);
  }
}

/// Provider for active 7-day WeeklyMacroProgram.
final weeklyMacroProgramProvider =
    NotifierProvider<WeeklyMacroProgramNotifier, WeeklyMacroProgram>(
      WeeklyMacroProgramNotifier.new,
    );

/// Evaluates whether a weekly metabolic check-in is due and recommends adjustments.
final coachingCheckInStatusProvider = Provider<CheckInRecommendation>((ref) {
  final program = ref.watch(weeklyMacroProgramProvider);
  final profile = ref.watch(userProfileProvider);
  final expenditure = ref.watch(expenditureStateProvider);
  final silentRecomp = ref.watch(recompositionStatusProvider);
  final now = ref.watch(clockProvider)();

  return CoachingEngine.evaluateWeeklyCheckIn(
    currentProgram: program,
    profile: profile,
    currentExpenditureKcal: expenditure.expenditureKcal,
    currentDate: now,
    kalmanConfidence: expenditure.confidence,
    silentRecompActive: silentRecomp,
  );
});

/// Evaluates the multi-signal V2 weekly check-in recommendation including
/// frozen modification branches and proposed weekly challenges.
final checkInRecommendationV2Provider = Provider<CheckInRecommendationV2>((
  ref,
) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  final program = ref.watch(weeklyMacroProgramProvider);
  final profile = ref.watch(userProfileProvider);
  final expenditure = ref.watch(expenditureStateProvider);
  final driverSummary = ref.watch(expenditureDriverSummaryProvider);
  ref.watch(foodLogsRevisionProvider);
  ref.watch(weightLogsProvider);
  ref.watch(workoutSessionsProvider);
  ref.watch(bodyMeasurementsProvider);
  ref.watch(fastingSessionProvider);
  ref.watch(dayCompletionsProvider);
  ref.watch(biometricsRevisionProvider);
  ref.watch(challengeSettingsRevisionProvider);
  ref.watch(coachingCheckInHistoryProvider);
  final now = ref.watch(clockProvider)();

  final snapshot = CoachingDataAggregator(
    db,
  ).aggregate(userId: db.currentUserId, asOfDate: now);
  final proteinTargetG =
      snapshot.proteinTargetG ??
      (profile.proteinPreference.gramsPerKg * profile.currentWeightKg);
  final mined = db.challengesDao.mineDeficitMetricsV2(
    userId: db.currentUserId,
    proteinTargetG: proteinTargetG,
    weightKg: profile.currentWeightKg > 0 ? profile.currentWeightKg : 70.0,
    isFemale: !profile.isMale,
    referenceDate: now,
  );
  final weekStart = DateTime(now.year, now.month, now.day);
  var proposed = db.generateAdaptiveChallengesV2(
    metrics: mined,
    snapshot: snapshot,
    weekStart: weekStart,
    userId: db.currentUserId,
    proteinTargetG: proteinTargetG,
    dailyCalorieTargetKcal: snapshot.dailyAverageTargetKcal,
    plannedWorkoutDays: program.workoutDays.length,
    limit: 3,
  );
  if (proposed.isEmpty) {
    final legacyMined = db.challengesDao.mineDeficitMetrics(
      userId: db.currentUserId,
      proteinTargetG: proteinTargetG,
      referenceDate: now,
    );
    proposed = ChallengeGenerationService.generateWeeklyChallenges(
      metrics: legacyMined,
      weekStart: weekStart,
      userId: db.currentUserId,
      proteinTargetG: proteinTargetG,
    );
  }

  return CoachingEngine.evaluateWeeklyCheckInV2(
    snapshot: snapshot,
    currentProgram: program,
    expenditureState: expenditure,
    profile: profile,
    proposedChallenges: proposed,
    currentDate: now,
    driverSummary: driverSummary,
  );
});

/// List of historical coaching check-in entries from SQLite.
final coachingCheckInHistoryProvider = Provider<List<CoachingCheckIn>>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  return db.getCoachingCheckIns();
});

/// Day-specific macro target matching the date currently selected in the UI.
final dayMacroTargetForSelectedDateProvider = Provider<MacroTarget>((ref) {
  final program = ref.watch(weeklyMacroProgramProvider);
  final selectedDateStr = ref.watch(selectedDateProvider);

  if (program.days.isEmpty) {
    final profile = ref.watch(userProfileProvider);
    return MacroAllocationService.computeFallbackMacros(
      calories: program.dailyAverageCalories,
      weightKg: profile.currentWeightKg,
      style: program.style,
      proteinPref: profile.proteinPreference,
    );
  }

  final date = DateTime.tryParse(selectedDateStr);
  if (date == null) {
    developer.log(
      'Invalid selectedDateStr "$selectedDateStr", defaulting to day 1 target',
      name: 'StrategyProviders',
    );
    return program.days.first.toMacroTarget();
  }
  return program.targetForDate(date).toMacroTarget();
});

/// Target daily calories and macronutrient breakdown for the selected date.
/// Automatically reflects 7-day program day-shifting (workout vs rest) when active.
final dailyMacroTargetProvider = Provider<MacroTarget>((ref) {
  return ref.watch(dayMacroTargetForSelectedDateProvider);
});

/// Backwards compatible alias for [dailyMacroTargetProvider].
final macroTargetProvider = dailyMacroTargetProvider;
