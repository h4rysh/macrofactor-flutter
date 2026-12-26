import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/algorithms/recomposition_analyzer.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/user_profile.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/presentation/providers/challenge_slot_replacer.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

// ============================================================================
// Intermittent Fasting Providers
// ============================================================================

class FastingSessionNotifier extends Notifier<FastingSession?> {
  @override
  FastingSession? build() {
    ref.watch(userDataEpochProvider);
    final db = ref.watch(databaseProvider);
    return db.fastingDao.getActiveFast();
  }

  void startFast(FastingProtocol protocol, {DateTime? startTime}) {
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final start = startTime ?? now;
    final targetEnd = start.add(Duration(hours: protocol.fastHours));

    final session = FastingSession(
      id: 'fast_${now.millisecondsSinceEpoch}',
      protocol: protocol,
      startTime: start,
      targetEndTime: targetEnd,
      state: 'active',
    );

    db.fastingDao.startFast(session);
    state = session;
    ref
        .read(cloudSyncStateProvider.notifier)
        .syncDailyBucket(BackupCodec.formatLocalDate(start));
  }

  void endFast({bool completed = true}) {
    final current = state;
    if (current == null) return;

    final db = ref.read(databaseProvider);
    db.fastingDao.endFast(current.id, completed: completed);
    state = null;
    ref
        .read(cloudSyncStateProvider.notifier)
        .syncDailyBucket(BackupCodec.formatLocalDate(current.startTime));
  }
}

final fastingSessionProvider =
    NotifierProvider<FastingSessionNotifier, FastingSession?>(
      FastingSessionNotifier.new,
    );

// ============================================================================
// Anthropometric Body Measurements Providers
// ============================================================================

class BodyMeasurementsNotifier extends Notifier<List<BodyMeasurementEntry>> {
  @override
  List<BodyMeasurementEntry> build() {
    ref.watch(userDataEpochProvider);
    final db = ref.watch(databaseProvider);
    return db.bodyMeasurementsDao.getRecentMeasurements(limit: 90);
  }

  void loadRecent() {
    final db = ref.read(databaseProvider);
    state = db.bodyMeasurementsDao.getRecentMeasurements(limit: 90);
  }

  void saveMeasurement(BodyMeasurementEntry entry) {
    final db = ref.read(databaseProvider);
    db.bodyMeasurementsDao.upsertMeasurement(entry);
    loadRecent();
    ref.read(cloudSyncStateProvider.notifier).syncBodyMeasurement(entry);
  }

  void deleteMeasurement(String id) {
    final db = ref.read(databaseProvider);
    db.bodyMeasurementsDao.deleteMeasurement(id);
    loadRecent();
    ref.read(cloudSyncStateProvider.notifier).deleteBodyMeasurement(id);
  }
}

final bodyMeasurementsProvider =
    NotifierProvider<BodyMeasurementsNotifier, List<BodyMeasurementEntry>>(
      BodyMeasurementsNotifier.new,
    );

/// Evaluates whether the user is in a state of Silent Recomposition.
/// Uses bidirectional WeightTrendV2Series smoothed weight (immune to 1-day water/sodium spikes)
/// and applies time-aware 1D exponential smoothing to waist measurements.
final recompositionStatusProvider = Provider<bool>((ref) {
  final measurements = ref.watch(bodyMeasurementsProvider);
  final weights = ref.watch(weightLogsProvider);
  return RecompositionAnalyzer.isSilentRecompositionFromLogs(
    weights: weights,
    measurements: measurements,
  );
});

// ============================================================================
// Dynamic Weekly Behavioral Challenges Providers
// ============================================================================

final Expando<Set<String>> _suppressedChallengeInitUsers = Expando<Set<String>>(
  'suppressedChallengeInitUsers',
);

/// Marks [userId] on [db] so the next [WeeklyChallengesNotifier] initialization
/// loads the restored snapshot as-is without auto-expiring or zeroing progress.
void suppressNextChallengeInitSync(AppDatabase db, String userId) {
  final set = _suppressedChallengeInitUsers[db] ?? <String>{};
  set.add(userId);
  _suppressedChallengeInitUsers[db] = set;
}

/// Clears any pending init-sync suppression for [userId] on [db].
void clearSuppressedChallengeInitSync(AppDatabase db, String userId) {
  _suppressedChallengeInitUsers[db]?.remove(userId);
}

bool _consumeSuppressChallengeInitSync(AppDatabase db, String userId) {
  final set = _suppressedChallengeInitUsers[db];
  if (set == null) return false;
  return set.remove(userId);
}

class WeeklyChallengesNotifier extends Notifier<List<WeeklyChallengeModel>> {
  bool _isSyncing = false;

  @override
  List<WeeklyChallengeModel> build() {
    ref.watch(userDataEpochProvider);
    ref.watch(databaseProvider);
    ref.listen<int>(foodLogsRevisionProvider, (_, __) => syncFromLogs());
    ref.listen(weightLogsProvider, (_, __) => syncFromLogs());
    ref.listen(workoutSessionsProvider, (_, __) => syncFromLogs());
    ref.listen(bodyMeasurementsProvider, (_, __) => syncFromLogs());
    ref.listen(fastingSessionProvider, (_, __) => syncFromLogs());
    ref.listen<int>(biometricsRevisionProvider, (_, __) => syncFromLogs());
    ref.listen(dayCompletionsProvider, (_, __) => syncFromLogs());
    ref.listen<int>(
      challengeSettingsRevisionProvider,
      (_, __) => syncFromLogs(),
    );
    ref.listen(userProfileProvider, (_, __) => syncFromLogs());
    ref.listen(weeklyMacroProgramProvider, (_, __) => syncFromLogs());
    state = const [];
    _initChallenges();
    return state;
  }

  void _initChallenges() {
    final db = ref.read(databaseProvider);
    var active = db.challengesDao.getActiveChallenges();

    if (_consumeSuppressChallengeInitSync(db, db.currentUserId)) {
      state = List.unmodifiable(active);
      return;
    }

    // Check if existing challenges expired (> 7 days since start)
    final now = ref.read(clockProvider)();
    final isExpired =
        active.isNotEmpty && now.isAfter(active.first.weekEndDate);

    if (active.isEmpty || isExpired) {
      // Mark old as completed/failed if expired
      if (isExpired) {
        for (final ch in active) {
          final status = ch.isFulfilled
              ? ChallengeStatus.completed
              : ChallengeStatus.failed;
          db.challengesDao.updateChallengeStatus(ch.id, status);
        }
      }

      final newChallenges = ChallengeSlotReplacer.generateDeckForWindow(
        db,
        profile: ref.read(userProfileProvider),
        now: now,
        weekStart: now,
      );

      for (final ch in newChallenges) {
        db.challengesDao.upsertChallenge(ch);
      }
      active = newChallenges;
    } else if (active.length < 3) {
      // Top up partial active decks (e.g. after retiring/removing a legacy row)
      // while preserving existing rows, progress, and 2 non-wildcard + 1 wildcard slots.
      final toppedUp = List<WeeklyChallengeModel>.from(active);
      final existingIds = toppedUp.map((c) => c.id).toSet();
      final existingTemplateIds = toppedUp
          .map((c) => c.templateId)
          .whereType<String>()
          .toSet();
      var hasWildcard = toppedUp.any((c) => c.isWildcard);
      var nonWildcardCount = toppedUp.where((c) => !c.isWildcard).length;

      final candidates = ChallengeSlotReplacer.generateDeckForWindow(
        db,
        profile: ref.read(userProfileProvider),
        now: now,
        weekStart: active.first.weekStartDate,
      );
      for (final candidate in candidates) {
        if (toppedUp.length >= 3) break;
        if (existingIds.contains(candidate.id)) continue;
        if (candidate.templateId != null &&
            existingTemplateIds.contains(candidate.templateId)) {
          continue;
        }
        if (candidate.isWildcard) {
          if (hasWildcard) continue;
          hasWildcard = true;
        } else {
          if (nonWildcardCount >= 2) continue;
          nonWildcardCount++;
        }
        db.challengesDao.upsertChallenge(candidate);
        toppedUp.add(candidate);
        existingIds.add(candidate.id);
        if (candidate.templateId != null) {
          existingTemplateIds.add(candidate.templateId!);
        }
      }
      active = toppedUp;
    }

    state = active;
    syncFromLogs();
  }

  /// Reloads active challenges from SQLite (e.g., after check-in rollover).
  void reloadFromDb({bool syncLogs = true}) {
    final db = ref.read(databaseProvider);
    clearSuppressedChallengeInitSync(db, db.currentUserId);
    state = db.challengesDao.getActiveChallenges();
    if (syncLogs) {
      syncFromLogs();
    }
  }

  /// Restores exact snapshot challenge list & progress without re-running log sync.
  void restoreSnapshotState(List<WeeklyChallengeModel> challenges) {
    state = List.unmodifiable(challenges);
  }

  /// Rolls active challenges over for a weekly check-in using [proposedChallenges]
  /// or by generating a fresh deterministic 2+1 deck via [CoachingDataAggregator]
  /// and [ChallengeGenerationService.generateAdaptiveChallengesV2].
  List<WeeklyChallengeModel> rolloverForCheckIn({
    List<WeeklyChallengeModel>? proposedChallenges,
    DateTime? weekStart,
    DateTime? archivedAt,
  }) {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;
    clearSuppressedChallengeInitSync(db, uid);
    final now = ref.read(clockProvider)();
    final effectiveStart = weekStart ?? DateTime(now.year, now.month, now.day);

    final nextChallenges =
        (proposedChallenges != null && proposedChallenges.isNotEmpty)
        ? proposedChallenges
        : ChallengeSlotReplacer.generateDeckForWindow(
            db,
            profile: ref.read(userProfileProvider),
            now: now,
            weekStart: effectiveStart,
          );

    db.challengesDao.replaceActiveChallenges(
      nextChallenges,
      archivedAt: archivedAt ?? now,
      userId: uid,
    );
    state = List.unmodifiable(nextChallenges);
    syncFromLogs();
    return state;
  }

  /// Automatically synchronizes active challenge progress against SQLite logs.
  void syncFromLogs() {
    if (_isSyncing || state.isEmpty) return;
    _isSyncing = true;
    try {
      final db = ref.read(databaseProvider);
      final profile = ref.read(userProfileProvider);
      final program = db.getCoachingProgram(userId: db.currentUserId);
      final now = ref.read(clockProvider)();
      final pTarget =
          (profile.programMode == ProgramMode.manual &&
              profile.customProteinGrams != null)
          ? profile.customProteinGrams!
          : profile.proteinPreference.gramsPerKg * profile.currentWeightKg;

      var changed = false;
      var dayCompletionsUpdated = false;
      final syncedList = <WeeklyChallengeModel>[];
      for (final ch in state) {
        final res = db.challengesDao.syncChallengeWithLogsDetailed(
          ch,
          proteinTargetG: pTarget,
          dailyCalorieTargetKcal:
              program?.dailyAverageCalories ?? profile.customCalories,
          scheduledWorkoutWeekdays: program?.workoutDays,
          referenceDate: now,
        );
        if (res.dayCompletionsUpdated) {
          dayCompletionsUpdated = true;
        }
        final newVal = res.syncedValue;
        final isFulfilled = newVal >= ch.targetValue;
        final nextStatus = isFulfilled
            ? ChallengeStatus.completed
            : (ch.status == ChallengeStatus.completed
                  ? ChallengeStatus.active
                  : ch.status);
        if (newVal != ch.currentValue || nextStatus != ch.status) {
          changed = true;
          syncedList.add(
            ch.copyWith(
              currentValue: newVal,
              status: nextStatus,
              completedAt: isFulfilled ? (ch.completedAt ?? now) : null,
              clearCompletedAt: !isFulfilled,
            ),
          );
        } else {
          syncedList.add(ch);
        }
      }
      if (changed) {
        state = syncedList;
      }
      if (dayCompletionsUpdated) {
        Future<void>.microtask(() {
          if (!ref.mounted) return;
          if (ref.read(dayCompletionsProvider.exists)) {
            ref.read(dayCompletionsProvider.notifier).refresh();
          }
        });
      }
    } finally {
      _isSyncing = false;
    }
  }

  void incrementProgress(String challengeId, double delta) {
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final updatedList = <WeeklyChallengeModel>[];

    for (final ch in state) {
      if (ch.id == challengeId) {
        final newVal = ch.currentValue + delta;
        final isFulfilled = newVal >= ch.targetValue;
        final newStatus = isFulfilled ? ChallengeStatus.completed : ch.status;

        db.challengesDao.updateChallengeProgress(
          challengeId,
          newVal,
          status: newStatus,
          completedAt: isFulfilled ? now : null,
        );

        final updated = ch.copyWith(
          currentValue: newVal,
          status: newStatus,
          completedAt: isFulfilled ? now : null,
        );
        updatedList.add(updated);
        ref.read(cloudSyncStateProvider.notifier).syncWeeklyChallenge(updated);
      } else {
        updatedList.add(ch);
      }
    }

    state = updatedList;
  }

  void dismissChallenge(String challengeId) {
    final db = ref.read(databaseProvider);
    final target = state.where((ch) => ch.id == challengeId).firstOrNull;
    db.challengesDao.updateChallengeStatus(
      challengeId,
      ChallengeStatus.dismissed,
    );
    state = state.where((ch) => ch.id != challengeId).toList();
    if (target != null) {
      ref
          .read(cloudSyncStateProvider.notifier)
          .syncWeeklyChallenge(
            target.copyWith(status: ChallengeStatus.dismissed),
          );
    }
  }

  /// Permanently retires [challengeId]'s template for the active user via
  /// `'retired_challenge_templates'`, dismisses the card, and immediately refills
  /// the exact same slot (`gap <-> gap`, `wildcard <-> wildcard`).
  /// Returns undo metadata for restoring the previous challenge if undone.
  ({WeeklyChallengeModel previous, String? replacementId})? notForMeChallenge(
    String challengeId,
  ) {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;
    final target =
        state.where((c) => c.id == challengeId).firstOrNull ??
        db.challengesDao
            .getActiveChallenges(userId: uid)
            .where((c) => c.id == challengeId)
            .firstOrNull;
    if (target == null) return null;

    final tid = target.templateId?.trim();
    if (tid != null && tid.isNotEmpty) {
      final retired = {
        ...ChallengeSlotReplacer.loadRetiredTemplateIds(db, uid),
        tid,
      }.toList()..sort();
      db.settingsDao.setSetting(
        'retired_challenge_templates',
        jsonEncode(retired),
        userId: uid,
      );
      ref.read(challengeSettingsRevisionProvider.notifier).bump();
    }

    final replacementId = _replaceSlotWithFreshCandidate(db, target: target);
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
    return (previous: target, replacementId: replacementId);
  }

  /// Clears all user-retired challenge templates (`'retired_challenge_templates'`)
  /// so previously hidden templates become eligible again.
  void resetRetiredTemplates() {
    final db = ref.read(databaseProvider);
    db.settingsDao.setSetting(
      'retired_challenge_templates',
      '',
      userId: db.currentUserId,
    );
    ref.read(challengeSettingsRevisionProvider.notifier).bump();
    ref.read(cloudSyncStateProvider.notifier).syncRootState();
  }

  /// Swaps out a challenge while strictly preserving its slot (`gap <-> gap`,
  /// `wildcard <-> wildcard`) and honoring retired/allergy/diet/extreme rules.
  /// Returns undo metadata for restoring the previous challenge if undone.
  ({WeeklyChallengeModel previous, String? replacementId})? swapChallenge(
    String challengeId,
  ) {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;
    final target =
        state.where((c) => c.id == challengeId).firstOrNull ??
        db.challengesDao
            .getActiveChallenges(userId: uid)
            .where((c) => c.id == challengeId)
            .firstOrNull;
    if (target == null) return null;

    final replacementId = _replaceSlotWithFreshCandidate(db, target: target);
    return (previous: target, replacementId: replacementId);
  }

  /// Restores a challenge that was just swapped or hidden via "Not for me".
  void restoreReplacedChallenge({
    required WeeklyChallengeModel previous,
    String? replacementId,
    bool unretireTemplate = false,
  }) {
    final db = ref.read(databaseProvider);
    final uid = db.currentUserId;

    if (unretireTemplate) {
      final tid = previous.templateId?.trim();
      if (tid != null && tid.isNotEmpty) {
        final retired = ChallengeSlotReplacer.loadRetiredTemplateIds(db, uid)
          ..remove(tid);
        final sorted = retired.toList()..sort();
        db.settingsDao.setSetting(
          'retired_challenge_templates',
          sorted.isEmpty ? '' : jsonEncode(sorted),
          userId: uid,
        );
        ref.read(challengeSettingsRevisionProvider.notifier).bump();
      }
    }

    if (replacementId != null && replacementId != previous.id) {
      db.challengesDao.updateChallengeStatus(
        replacementId,
        ChallengeStatus.dismissed,
        userId: uid,
      );
      ref
          .read(cloudSyncStateProvider.notifier)
          .deleteWeeklyChallenge(replacementId);
    }

    final restored = previous.copyWith(status: ChallengeStatus.active);
    db.challengesDao.upsertChallenge(restored, userId: uid);
    ref.read(cloudSyncStateProvider.notifier).syncWeeklyChallenge(restored);
    if (unretireTemplate) {
      ref.read(cloudSyncStateProvider.notifier).syncRootState();
    }

    final nextList = <WeeklyChallengeModel>[];
    var inserted = false;
    for (final c in state) {
      if (replacementId != null && c.id == replacementId) {
        nextList.add(restored);
        inserted = true;
      } else if (c.id == restored.id) {
        nextList.add(restored);
        inserted = true;
      } else {
        nextList.add(c);
      }
    }
    if (!inserted) {
      nextList.add(restored);
    }
    state = nextList;
    syncFromLogs();
  }

  String? _replaceSlotWithFreshCandidate(
    AppDatabase db, {
    required WeeklyChallengeModel target,
  }) {
    final beforeIds = state.map((c) => c.id).toSet();
    final nextList = ChallengeSlotReplacer.replaceSlot(
      db,
      currentList: state,
      target: target,
      profile: ref.read(userProfileProvider),
      now: ref.read(clockProvider)(),
    );
    state = nextList;
    syncFromLogs();
    final cloud = ref.read(cloudSyncStateProvider.notifier);
    cloud.syncWeeklyChallenge(
      target.copyWith(status: ChallengeStatus.dismissed),
    );
    for (final ch in state) {
      cloud.syncWeeklyChallenge(ch);
    }
    for (final c in nextList) {
      if (!beforeIds.contains(c.id)) {
        return c.id;
      }
    }
    return null;
  }
}

final weeklyChallengesProvider =
    NotifierProvider<WeeklyChallengesNotifier, List<WeeklyChallengeModel>>(
      WeeklyChallengesNotifier.new,
    );
