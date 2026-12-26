import 'dart:async';
import 'dart:developer' as developer;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/health_connect_sync_adapter.dart';
import 'package:sique/data/utils/backup_codec.dart';
import 'package:sique/domain/algorithms/weight_trend_v2.dart';
import 'package:sique/domain/models/workout_session.dart';
import 'package:sique/domain/services/health_sync_adapter.dart';
import 'package:sique/presentation/providers/auth_providers.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/expenditure_providers.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

/// Discrete operational status of Health Connect synchronization.
enum HealthSyncStatus {
  idle,
  syncing,
  success,
  error,
}

/// Immutable state modeling Health Connect synchronization status, telemetry, and error reporting.
@immutable
class HealthSyncState {
  const HealthSyncState({
    this.status = HealthSyncStatus.idle,
    this.lastSyncedAt,
    this.errorMessage,
    this.syncedWorkoutsCount = 0,
    this.syncedWeightsCount = 0,
    this.isAvailable = true,
    this.hasPermissions = false,
    this.writeNutritionEnabled = false,
  });

  /// Current operation status.
  final HealthSyncStatus status;

  /// Timestamp of last successful synchronization.
  final DateTime? lastSyncedAt;

  /// Error message if last sync attempt failed.
  final String? errorMessage;

  /// Count of workouts synced in the most recent operation.
  final int syncedWorkoutsCount;

  /// Count of scale weights synced in the most recent operation.
  final int syncedWeightsCount;

  /// Whether Health Connect is available on the device.
  final bool isAvailable;

  /// Whether necessary Health Connect read permissions are granted.
  final bool hasPermissions;

  /// Whether two-way nutrition write-back to Health Connect is enabled.
  final bool writeNutritionEnabled;

  /// Convenience getters.
  bool get isSyncing => status == HealthSyncStatus.syncing;
  bool get isSuccess => status == HealthSyncStatus.success;
  bool get isError => status == HealthSyncStatus.error;

  /// Formatted last synced string (e.g. "Today at 2:30 PM" or "Never").
  String get formattedLastSync {
    if (lastSyncedAt == null) return 'Never';
    final now = clock.now();
    final difference = now.difference(lastSyncedAt!);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    return DateFormat('MMM d, h:mm a').format(lastSyncedAt!);
  }

  HealthSyncState copyWith({
    HealthSyncStatus? status,
    DateTime? lastSyncedAt,
    String? errorMessage,
    int? syncedWorkoutsCount,
    int? syncedWeightsCount,
    bool? isAvailable,
    bool? hasPermissions,
    bool? writeNutritionEnabled,
    bool clearError = false,
  }) {
    return HealthSyncState(
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      syncedWorkoutsCount: syncedWorkoutsCount ?? this.syncedWorkoutsCount,
      syncedWeightsCount: syncedWeightsCount ?? this.syncedWeightsCount,
      isAvailable: isAvailable ?? this.isAvailable,
      hasPermissions: hasPermissions ?? this.hasPermissions,
      writeNutritionEnabled:
          writeNutritionEnabled ?? this.writeNutritionEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HealthSyncState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          lastSyncedAt == other.lastSyncedAt &&
          errorMessage == other.errorMessage &&
          syncedWorkoutsCount == other.syncedWorkoutsCount &&
          syncedWeightsCount == other.syncedWeightsCount &&
          isAvailable == other.isAvailable &&
          hasPermissions == other.hasPermissions &&
          writeNutritionEnabled == other.writeNutritionEnabled;

  @override
  int get hashCode => Object.hash(
        status,
        lastSyncedAt,
        errorMessage,
        syncedWorkoutsCount,
        syncedWeightsCount,
        isAvailable,
        hasPermissions,
        writeNutritionEnabled,
      );

  @override
  String toString() =>
      'HealthSyncState(status: $status, lastSynced: $lastSyncedAt, workouts: $syncedWorkoutsCount, weights: $syncedWeightsCount, err: $errorMessage)';
}

/// Notifier executing background and manual synchronization with Health Connect.
class HealthSyncNotifier extends StateNotifier<HealthSyncState> {
  HealthSyncNotifier({
    required AppDatabase db,
    required HealthSyncAdapter adapter,
    Ref? ref,
  })  : _db = db,
        _adapter = adapter,
        _ref = ref,
        super(_loadInitialState(db)) {
    checkAvailabilityAndPermissions();
  }

  final AppDatabase _db;
  final HealthSyncAdapter _adapter;
  final Ref? _ref;

  static HealthSyncState _loadInitialState(AppDatabase db) {
    try {
      final writeNutrition =
          db.getSetting('hc_write_nutrition', 'false') == 'true';
      final session = db.getAccountSession();
      final guestSyncAt =
          DateTime.tryParse(db.getSetting('hc_last_sync_at', ''));
      final guestPerms = db.getSetting('hc_sync_enabled', 'false') == 'true';
      if (session != null) {
        return HealthSyncState(
          lastSyncedAt: session.lastHealthSyncTime ?? guestSyncAt,
          hasPermissions: session.healthConnectEnabled || guestPerms,
          writeNutritionEnabled: writeNutrition,
        );
      }
      return HealthSyncState(
        lastSyncedAt: guestSyncAt,
        hasPermissions: guestPerms,
        writeNutritionEnabled: writeNutrition,
      );
    } on Exception catch (e, st) {
      developer.log(
        'Failed to load initial health sync state from session',
        name: 'HealthSyncProviders',
        error: e,
        stackTrace: st,
      );
    }
    return const HealthSyncState();
  }

  /// Verifies availability and current permission status.
  Future<void> checkAvailabilityAndPermissions() async {
    try {
      final available = await _adapter.isAvailable();
      final perms = available && await _adapter.hasPermissions();
      if (!mounted) return;
      state = state.copyWith(
        isAvailable: available,
        hasPermissions: perms,
      );
    } on PlatformException catch (e, st) {
      developer.log(
        'PlatformException while checking Health Connect availability',
        name: 'HealthSyncProviders',
        error: e,
        stackTrace: st,
      );
    } on Exception catch (e, st) {
      developer.log(
        'Exception while checking Health Connect availability',
        name: 'HealthSyncProviders',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Requests required Health Connect permissions from the user.
  Future<bool> requestPermissions() async {
    try {
      final granted = await _adapter.requestPermissions();
      if (!mounted) return false;
      state = state.copyWith(hasPermissions: granted);
      if (granted) {
        _ref?.read(authNotifierProvider.notifier).setHealthConnectEnabled(true);
      }
      return granted;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        status: HealthSyncStatus.error,
        errorMessage: 'Failed to request permissions: ${e.toString()}',
      );
      return false;
    }
  }

  /// Synchronizes workouts and smart scale weights from Health Connect.
  /// Inserts results into SQLite and refreshes dependent Riverpod providers.
  bool _syncInFlight = false;
  DateTime? _lastSyncAttemptAt;

  Future<bool> syncNow({int trailingDays = 30}) async {
    final nowAttempt = _ref != null ? _ref.read(clockProvider)() : clock.now();
    if (state.isSyncing || _syncInFlight) return false;
    if (_lastSyncAttemptAt != null &&
        nowAttempt.difference(_lastSyncAttemptAt!) <
            const Duration(seconds: 5)) {
      return false;
    }
    _syncInFlight = true;
    _lastSyncAttemptAt = nowAttempt;

    state = state.copyWith(
      status: HealthSyncStatus.syncing,
      clearError: true,
    );

    try {
      final isAvailable = await _adapter.isAvailable();
      if (!mounted) return false;
      if (!isAvailable) {
        state = state.copyWith(
          status: HealthSyncStatus.error,
          errorMessage: 'Google Health Connect is not available on this device',
          isAvailable: false,
        );
        return false;
      }

      var hasPerms = await _adapter.hasPermissions();
      if (!mounted) return false;
      if (!hasPerms) {
        hasPerms = await _adapter.requestPermissions();
        if (!mounted) return false;
        if (!hasPerms) {
          state = state.copyWith(
            status: HealthSyncStatus.error,
            errorMessage: 'Health Connect permissions not granted',
            hasPermissions: false,
          );
          return false;
        }
      }

      state = state.copyWith(hasPermissions: true);

      if (trailingDays > 30 && _adapter is HealthConnectSyncAdapter) {
        await _adapter.requestHistoryPermission();
        if (!mounted) return false;
      }

      final now = _ref != null ? _ref.read(clockProvider)() : clock.now();
      final startTime = DateTime(now.year, now.month, now.day - trailingDays);

      // Fetch workouts, weights & daily steps concurrently
      final workoutsFuture = _adapter.fetchWorkouts(
        startTime: startTime,
        endTime: now,
      );
      final weightsFuture = _adapter.fetchWeights(
        startTime: startTime,
        endTime: now,
      );
      final stepsFuture = _adapter.fetchDailyStepsRange(
        startTime: startTime,
        endTime: now,
      );

      final results =
          await Future.wait([workoutsFuture, weightsFuture, stepsFuture])
              .timeout(const Duration(seconds: 12));
      if (!mounted) return false;
      final workouts = results[0] as List<WorkoutSession>;
      final weights = results[1] as List<ScaleWeightEntry>;
      final stepsByDate =
          results[2] as Map<String, ({int steps, String stepSource})>;

      // 1. Persist workouts to SQLite & refresh workoutSessionsProvider
      if (workouts.isNotEmpty) {
        _db.insertWorkoutSessions(workouts);
        _ref?.read(workoutSessionsProvider.notifier).refresh();
      }

      // 2. Persist smart scale weights to SQLite & refresh weightLogsProvider
      if (weights.isNotEmpty) {
        final Map<String, List<ScaleWeightEntry>> weightsByDate = {};
        for (final entry in weights) {
          final localDate = entry.date.toLocal();
          final dateStr = DateFormat('yyyy-MM-dd').format(localDate);
          weightsByDate.putIfAbsent(dateStr, () => []).add(entry);
        }

        for (final mapEntry in weightsByDate.entries) {
          final dateStr = mapEntry.key;
          final dateWeights = mapEntry.value;
          final avgWeight =
              dateWeights.map((e) => e.weightKg).reduce((a, b) => a + b) /
                  dateWeights.length;
          final notes = dateWeights
              .map((e) => e.note)
              .where((n) => n != null && n.trim().isNotEmpty)
              .toSet()
              .join(', ');
          final note = notes.isNotEmpty ? notes : 'Health Connect';

          _db.insertWeightLog(
            dateStr,
            avgWeight,
            note,
            source: 'health_connect',
          );
        }
        final ref = _ref;
        if (ref != null) {
          ref.read(weightLogsProvider.notifier).refresh();
          ref.invalidate(userProfileProvider);
          final updatedProfile = ref.read(userProfileProvider);
          ref
              .read(weeklyMacroProgramProvider.notifier)
              .regenerateFromProfile(updatedProfile);
        }
      }

      // 2b. Persist daily steps + source into BiometricsDao (daily_biometrics)
      if (stepsByDate.isNotEmpty) {
        final entries = stepsByDate.entries
            .map(
              (e) => (
                date: e.key,
                steps: e.value.steps,
                stepSource: e.value.stepSource,
              ),
            )
            .toList();
        _db.biometricsDao.upsertDailyStepsBatch(entries);
        _ref?.read(biometricsRevisionProvider.notifier).state++;
        final todayStr = DateFormat('yyyy-MM-dd').format(now);
        final todaySteps = stepsByDate[todayStr]?.steps;
        if (todaySteps != null) {
          _db.setSetting('hc_last_steps', todaySteps.toString());
        }
      }

      // 2c. Optional Two-Way Health Connect: Nutrition write-back
      if (_adapter is HealthConnectSyncAdapter) {
        if (_db.getSetting('hc_write_nutrition', 'false') == 'true') {
          final todayStr = DateFormat('yyyy-MM-dd').format(now);
          final todayLogs = _db.getFoodLogsForDate(todayStr);
          if (todayLogs.isNotEmpty) {
            final kcal = todayLogs.fold(0.0, (s, e) => s + e.calories);
            final p = todayLogs.fold(0.0, (s, e) => s + e.protein);
            final c = todayLogs.fold(0.0, (s, e) => s + e.carbs);
            final f = todayLogs.fold(0.0, (s, e) => s + e.fat);
            final fib = todayLogs.fold(0.0, (s, e) => s + e.fiber);
            final sig =
                '$todayStr:${kcal.toStringAsFixed(1)}:${p.toStringAsFixed(1)}:${c.toStringAsFixed(1)}:${f.toStringAsFixed(1)}:${fib.toStringAsFixed(1)}';
            if (_db.getSetting('hc_last_written_nutrition', '') != sig) {
              final wrote = await _adapter.writeNutritionSummary(
                startTime: DateTime(now.year, now.month, now.day, 8, 0),
                endTime: now,
                mealName: 'Sique Daily Intake',
                calories: kcal,
                protein: p,
                carbs: c,
                fat: f,
                fiber: fib,
              );
              if (!mounted) return false;
              if (wrote) {
                _db.setSetting('hc_last_written_nutrition', sig);
              }
            }
          }
        }
      }

      if (workouts.isNotEmpty || weights.isNotEmpty || stepsByDate.isNotEmpty) {
        _ref?.read(expenditureSyncServiceProvider).syncCurrent();
      }

      // 3. Persist sync time for both authenticated & guest users
      _db.setSetting('hc_last_sync_at', now.toIso8601String());
      _db.setSetting('hc_sync_enabled', 'true');
      _ref?.read(authNotifierProvider.notifier).updateLastHealthSync(now);

      final cloud = _ref?.read(cloudSyncStateProvider.notifier);
      if (cloud != null) {
        final affectedDates = <String>{
          for (final w in workouts) BackupCodec.formatLocalDate(w.startTime),
          ...stepsByDate.keys,
        };
        for (final dateStr in affectedDates) {
          cloud.syncDailyBucket(dateStr);
        }
        final syncedWeightDates = <String>{
          for (final w in weights)
            BackupCodec.formatLocalDate(w.date.toLocal()),
        };
        for (final dateStr in syncedWeightDates) {
          final resolved = _db.weightDao.getWeightLogForDate(dateStr);
          if (resolved != null) {
            cloud.syncWeightLog(resolved);
          }
        }
        cloud.syncRootState();
      }

      if (!mounted) return false;
      state = state.copyWith(
        status: HealthSyncStatus.success,
        lastSyncedAt: now,
        syncedWorkoutsCount: workouts.length,
        syncedWeightsCount: weights.length,
        clearError: true,
      );
      return true;
    } on TimeoutException {
      if (!mounted) return false;
      state = state.copyWith(
        status: HealthSyncStatus.error,
        errorMessage: 'Health Connect sync timed out',
      );
      return false;
    } catch (e) {
      if (!mounted) return false;
      final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      state = state.copyWith(
        status: HealthSyncStatus.error,
        errorMessage: msg.isEmpty ? 'Health Connect sync failed' : msg,
      );
      return false;
    } finally {
      _syncInFlight = false;
    }
  }

  /// Clears transient error state.
  void clearError() {
    state = state.copyWith(clearError: true, status: HealthSyncStatus.idle);
  }

  /// Persists and toggles two-way nutrition write-back to Health Connect.
  void setNutritionWriteBack(bool enabled) {
    _db.setSetting('hc_write_nutrition', enabled ? 'true' : 'false');
    state = state.copyWith(writeNutritionEnabled: enabled);
    _ref?.read(cloudSyncStateProvider.notifier).syncRootState();
  }
}

/// Provider for HealthSyncAdapter abstraction. Defaults to [HealthConnectSyncAdapter] for production Health Connect sync.
final healthSyncAdapterProvider = Provider<HealthSyncAdapter>((ref) {
  return HealthConnectSyncAdapter();
});

/// Riverpod StateNotifierProvider for Health Connect synchronization.
final healthConnectSyncProvider =
    StateNotifierProvider<HealthSyncNotifier, HealthSyncState>((ref) {
  ref.watch(userDataEpochProvider);
  final db = ref.watch(databaseProvider);
  final adapter = ref.watch(healthSyncAdapterProvider);
  return HealthSyncNotifier(
    db: db,
    adapter: adapter,
    ref: ref,
  );
});
