import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sique/data/local/app_database_coaching.dart';
import 'package:sique/data/local/dao/diary_tools_dao.dart';
import 'package:sique/data/repositories/firestore_user_repository.dart';
import 'package:sique/data/services/crashlytics_telemetry.dart';
import 'package:sique/domain/models/body_measurement_entry.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/lifestyle_models.dart';
import 'package:sique/domain/models/macro_program.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/models/scale_weight_entry.dart';
import 'package:sique/domain/models/weekly_challenge_model.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/health_sync_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

/// Operational status for Cloud Firestore synchronization.
enum CloudSyncStatus { idle, syncing, synced, offline, error }

/// Immutable state for Cloud Firestore synchronization.
@immutable
class CloudSyncState {
  const CloudSyncState({
    this.status = CloudSyncStatus.idle,
    this.lastSyncedAt,
    this.errorMessage,
  });

  final CloudSyncStatus status;
  final DateTime? lastSyncedAt;
  final String? errorMessage;

  CloudSyncState copyWith({
    CloudSyncStatus? status,
    DateTime? lastSyncedAt,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CloudSyncState(
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CloudSyncState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          lastSyncedAt == other.lastSyncedAt &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(status, lastSyncedAt, errorMessage);
}

/// Provides [FirestoreUserRepository] when Firebase is initialized, or
/// [NoopUserCloudRepository] in headless unit/widget tests.
final userCloudRepositoryProvider = Provider<UserCloudRepository>((ref) {
  try {
    if (Firebase.apps.isNotEmpty) {
      return FirestoreUserRepository();
    }
  } catch (_) {
    // Fall back to no-op in headless tests without Firebase initialization.
  }
  return const NoopUserCloudRepository();
});

/// Controller orchestrating Cloud Firestore hydration, manual sync, and
/// debounced write-through persistence for all user-scoped mutations.
class CloudSyncController extends Notifier<CloudSyncState> {
  late UserCloudRepository _cloudRepo;

  Timer? _rootDebounce;
  final Map<String, Timer> _dailyDebounces = {};
  int _sessionEpoch = 0;
  static const Duration _debounceDelay = Duration(milliseconds: 350);

  @override
  CloudSyncState build() {
    _cloudRepo = ref.watch(userCloudRepositoryProvider);
    ref.onDispose(_cancelPendingTimers);
    return const CloudSyncState();
  }

  String? get _authenticatedUid {
    final auth = ref.read(authNotifierProvider);
    if (!auth.isAuthenticated ||
        auth.user.id.isEmpty ||
        auth.user.id == 'guest') {
      return null;
    }
    return auth.user.id;
  }

  void _cancelPendingTimers() {
    _rootDebounce?.cancel();
    _rootDebounce = null;
    for (final timer in _dailyDebounces.values) {
      timer.cancel();
    }
    _dailyDebounces.clear();
  }

  /// Resets sync state and cancels pending debounced writes (e.g. on sign-out).
  void resetState() {
    _sessionEpoch++;
    _cancelPendingTimers();
    if (ref.mounted) {
      state = const CloudSyncState();
    }
  }

  /// Hydrates local SQLite cache from Firestore on sign-in / session restore,
  /// then invalidates all user-scoped providers so UI reflects cloud state.
  Future<void> hydrateForSignIn(String uid) async {
    if (uid.isEmpty || uid == 'guest') return;
    final epoch = _sessionEpoch;
    if (ref.mounted) {
      state = state.copyWith(status: CloudSyncStatus.syncing, clearError: true);
    }
    try {
      final db = ref.read(databaseProvider);
      await _cloudRepo.hydrateLocalCache(uid: uid, db: db);
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _invalidateHydratedProviders();
      if (ref.mounted) {
        state = state.copyWith(
          status: CloudSyncStatus.synced,
          lastSyncedAt: ref.read(clockProvider)(),
          clearError: true,
        );
      }
    } catch (e, st) {
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _handleSyncError('hydrateForSignIn', e, st);
    }
  }

  /// Manually pushes local cache and hydrates remote changes for the active user.
  Future<bool> syncNow() async {
    final uid = _authenticatedUid;
    if (uid == null) return false;
    _cancelPendingTimers();
    final epoch = _sessionEpoch;
    if (ref.mounted) {
      state = state.copyWith(status: CloudSyncStatus.syncing, clearError: true);
    }
    try {
      final db = ref.read(databaseProvider);
      // Pull/hydrate remote state BEFORE pushing local cache so a fresh or stale
      // device never overwrites newer remote meals on multi-device sync.
      await _cloudRepo.hydrateLocalCache(uid: uid, db: db);
      if (!ref.mounted || epoch != _sessionEpoch || _authenticatedUid != uid) {
        return false;
      }
      await _cloudRepo.pushAllFromLocalCache(uid: uid, db: db);
      if (!ref.mounted || epoch != _sessionEpoch || _authenticatedUid != uid) {
        return false;
      }
      _invalidateHydratedProviders();
      if (ref.mounted) {
        state = state.copyWith(
          status: CloudSyncStatus.synced,
          lastSyncedAt: ref.read(clockProvider)(),
          clearError: true,
        );
      }
      return true;
    } catch (e, st) {
      if (!ref.mounted || epoch != _sessionEpoch) return false;
      _handleSyncError('syncNow', e, st);
      return false;
    }
  }

  /// Debounced write-through for root `users/{uid}` state (profile, settings, program).
  void syncRootState() {
    final uid = _authenticatedUid;
    if (uid == null) return;
    final epoch = _sessionEpoch;
    _rootDebounce?.cancel();
    _rootDebounce = Timer(_debounceDelay, () {
      unawaited(_pushRootNow(uid, epoch));
    });
  }

  Future<void> _pushRootNow(String uid, int epoch) async {
    if (!ref.mounted || epoch != _sessionEpoch || _authenticatedUid != uid) {
      return;
    }
    try {
      final db = ref.read(databaseProvider);
      final settings = db.getAllSettings();
      await _cloudRepo.pushRootState(
        uid: uid,
        profile: db.getUserProfile(),
        settings: settings,
        activeProgram: db.getCoachingProgram(),
        onboardingCompleted: settings['onboarding_completed'] == 'true',
      );
      if (ref.mounted && epoch == _sessionEpoch) _markSynced();
    } catch (e, st) {
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _handleSyncError('syncRootState', e, st);
    }
  }

  /// Debounced write-through for `users/{uid}/daily_logs/{dateStr}`.
  void syncDailyBucket(String dateStr) {
    final uid = _authenticatedUid;
    if (uid == null || dateStr.isEmpty) return;
    final epoch = _sessionEpoch;
    _dailyDebounces[dateStr]?.cancel();
    _dailyDebounces[dateStr] = Timer(_debounceDelay, () {
      _dailyDebounces.remove(dateStr);
      unawaited(_pushDailyBucketNow(uid, dateStr, epoch));
    });
  }

  Future<void> _pushDailyBucketNow(
    String uid,
    String dateStr,
    int epoch,
  ) async {
    if (!ref.mounted || epoch != _sessionEpoch || _authenticatedUid != uid) {
      return;
    }
    try {
      final db = ref.read(databaseProvider);
      final foodLogs = db.getFoodLogsForDate(dateStr);
      final parsedDate = DateTime.tryParse(dateStr);
      final waterLogs = parsedDate != null
          ? db.waterDao.getWaterEntriesForDate(parsedDate)
          : const <WaterLog>[];
      final dayComplete = db.expenditureDao.getDayCompletions(
        startDate: dateStr,
        endDate: dateStr,
      )[dateStr];
      final dayNote = db.diaryToolsDao.getDayNote(dateStr);
      final bioList = db.biometricsDao.getStepsRange(dateStr, dateStr);
      final bio = bioList.isNotEmpty ? bioList.first : null;
      final fasts = db.fastingDao.getFastsForDate(dateStr);
      // Workout tracking is retired; send an empty list to stay schema-compatible
      // without scanning a dead SQLite table on every meal log save.
      const workouts = <WorkoutSession>[];
      await _cloudRepo.pushDailyBucket(
        uid: uid,
        dateStr: dateStr,
        foodLogs: foodLogs,
        waterLogs: waterLogs,
        dayComplete: dayComplete,
        dayNote: dayNote,
        steps: bio?.steps,
        stepSource: bio?.stepSource,
        fastingSessions: fasts,
        workouts: workouts,
      );
      if (ref.mounted && epoch == _sessionEpoch) _markSynced();
    } catch (e, st) {
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _handleSyncError('syncDailyBucket($dateStr)', e, st);
    }
  }

  void syncWeightLog(ScaleWeightEntry entry) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncWeightLog',
        () => _cloudRepo.pushWeightLog(uid: uid, entry: entry),
      ),
    );
  }

  void deleteWeightLog(String dateStr) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'deleteWeightLog',
        () => _cloudRepo.deleteWeightLog(uid: uid, dateStr: dateStr),
      ),
    );
  }

  void syncBodyMeasurement(BodyMeasurementEntry entry) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncBodyMeasurement',
        () => _cloudRepo.pushBodyMeasurement(uid: uid, entry: entry),
      ),
    );
  }

  void deleteBodyMeasurement(String id) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'deleteBodyMeasurement',
        () => _cloudRepo.deleteBodyMeasurement(uid: uid, id: id),
      ),
    );
  }

  void syncCheckIn(CoachingCheckIn checkIn) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncCheckIn',
        () => _cloudRepo.pushCheckIn(uid: uid, checkIn: checkIn),
      ),
    );
  }

  void deleteCheckIn(String id) {
    final uid = _authenticatedUid;
    if (uid == null || id.isEmpty) return;
    unawaited(
      _runWrite(
        'deleteCheckIn',
        () => _cloudRepo.deleteCheckIn(uid: uid, id: id),
      ),
    );
  }

  void syncWeeklyChallenge(WeeklyChallengeModel challenge) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncWeeklyChallenge',
        () => _cloudRepo.pushWeeklyChallenge(uid: uid, challenge: challenge),
      ),
    );
  }

  void deleteWeeklyChallenge(String id) {
    final uid = _authenticatedUid;
    if (uid == null || id.isEmpty) return;
    unawaited(
      _runWrite(
        'deleteWeeklyChallenge',
        () => _cloudRepo.deleteWeeklyChallenge(uid: uid, id: id),
      ),
    );
  }

  void syncCustomRecipe(CustomRecipe recipe) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncCustomRecipe',
        () => _cloudRepo.pushCustomRecipe(uid: uid, recipe: recipe),
      ),
    );
  }

  void deleteCustomRecipe(String id) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'deleteCustomRecipe',
        () => _cloudRepo.deleteCustomRecipe(uid: uid, id: id),
      ),
    );
  }

  void syncCustomFood(FoodItem food) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncCustomFood',
        () => _cloudRepo.pushCustomFood(uid: uid, food: food),
      ),
    );
  }

  void deleteCustomFood(String docId) {
    final uid = _authenticatedUid;
    if (uid == null || docId.isEmpty) return;
    unawaited(
      _runWrite(
        'deleteCustomFood',
        () => _cloudRepo.deleteCustomFood(uid: uid, docId: docId),
      ),
    );
  }

  void syncRepeatItem(RepeatItemRecord item) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncRepeatItem',
        () => _cloudRepo.pushRepeatItem(uid: uid, item: item),
      ),
    );
  }

  void deleteRepeatItem(String id) {
    final uid = _authenticatedUid;
    if (uid == null || id.isEmpty) return;
    unawaited(
      _runWrite(
        'deleteRepeatItem',
        () => _cloudRepo.deleteRepeatItem(uid: uid, id: id),
      ),
    );
  }

  void syncMicroGoal(int nutrientId, double target) {
    final uid = _authenticatedUid;
    if (uid == null) return;
    unawaited(
      _runWrite(
        'syncMicroGoal',
        () => _cloudRepo.pushMicroGoal(
          uid: uid,
          nutrientId: nutrientId,
          target: target,
        ),
      ),
    );
  }

  void deleteMicroGoal(int nutrientId) {
    final uid = _authenticatedUid;
    if (uid == null || nutrientId <= 0) return;
    unawaited(
      _runWrite(
        'deleteMicroGoal',
        () => _cloudRepo.deleteMicroGoal(uid: uid, nutrientId: nutrientId),
      ),
    );
  }

  /// Pushes the entire local SQLite cache to Firestore (e.g. after backup restore).
  void syncAll() {
    final uid = _authenticatedUid;
    if (uid == null) return;
    _cancelPendingTimers();
    unawaited(
      _runWrite('syncAll', () {
        final db = ref.read(databaseProvider);
        return _cloudRepo.pushAllFromLocalCache(uid: uid, db: db);
      }),
    );
  }

  Future<void> _runWrite(String label, Future<void> Function() action) async {
    final epoch = _sessionEpoch;
    try {
      await action();
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _markSynced();
    } catch (e, st) {
      if (!ref.mounted || epoch != _sessionEpoch) return;
      _handleSyncError(label, e, st);
    }
  }

  void _markSynced() {
    if (!ref.mounted) return;
    state = state.copyWith(
      status: CloudSyncStatus.synced,
      lastSyncedAt: ref.read(clockProvider)(),
      clearError: true,
    );
  }

  void _handleSyncError(String op, Object e, StackTrace st) {
    developer.log(
      'Cloud sync failed during $op',
      name: 'CloudSyncController',
      error: e,
      stackTrace: st,
    );
    if (!ref.mounted) return;
    if (e is FirebaseException &&
        (e.code == 'unavailable' || e.code == 'deadline-exceeded')) {
      state = state.copyWith(
        status: CloudSyncStatus.offline,
        errorMessage: 'Offline — changes queued locally',
      );
      return;
    }
    final code = e is FirebaseException ? e.code : e.runtimeType.toString();
    CrashlyticsTelemetry.recordNonFatal(
      e,
      st,
      reason: 'cloud_sync:$op',
      keys: {'sync_op': op, 'firebase_code': code},
    );
    final friendlyMessage =
        (e is FirebaseException &&
            (e.code == 'permission-denied' || e.code == 'unauthenticated'))
        ? 'Sign in again to resume cloud sync'
        : 'Cloud sync paused — will retry automatically';
    state = state.copyWith(
      status: CloudSyncStatus.error,
      errorMessage: friendlyMessage,
    );
  }

  void _invalidateHydratedProviders() {
    try {
      ref.read(userDataEpochProvider.notifier).bump();
      ref.invalidate(userProfileProvider);
      ref.invalidate(dayCompletionsProvider);
      ref.invalidate(foodLogsRevisionProvider);
      ref.invalidate(foodLogSettingsRevisionProvider);
      ref.invalidate(expenditureSettingsRevisionProvider);
      ref.invalidate(biometricsRevisionProvider);
      ref.invalidate(challengeSettingsRevisionProvider);
      ref.invalidate(weightLogsProvider);
      ref.invalidate(workoutSessionsProvider);
      ref.invalidate(healthConnectSyncProvider);
      ref.invalidate(plateStagingProvider);
      ref.invalidate(fastingSessionProvider);
      ref.invalidate(weeklyMacroProgramProvider);
      ref.invalidate(weeklyChallengesProvider);
      ref.invalidate(bodyMeasurementsProvider);
      ref.invalidate(customRecipesProvider);
      ref.invalidate(useImperialUnitsProvider);
      ref.invalidate(coachingCheckInHistoryProvider);
      ref.invalidate(dailyMicronutrientsProvider);
    } catch (e, st) {
      developer.log(
        'Provider invalidation notice after cloud hydration',
        name: 'CloudSyncController',
        error: e,
        stackTrace: st,
      );
    }
  }
}

/// Riverpod provider for Cloud Firestore synchronization state & controller.
final cloudSyncStateProvider =
    NotifierProvider<CloudSyncController, CloudSyncState>(
      CloudSyncController.new,
    );
