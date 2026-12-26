import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:intl/intl.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/presentation/providers/app_providers.dart';

/// Configurable app lifecycle observer that triggers quiet background
/// synchronization with Google Health Connect upon app launch and app resume.
///
/// Features:
/// - Fires on initial frame render (`addPostFrameCallback`) and `AppLifecycleState.resumed`.
/// - Guards against unauthenticated or disabled states (`user.healthConnectEnabled`).
/// - Guards against concurrent sync execution (`state.isSyncing`).
/// - Enforces a throttle duration (default: 5 minutes) to avoid spamming Health Connect.
/// - Catches transient platform errors quietly without interrupting the UI.
class AppLifecycleSyncObserver extends ConsumerStatefulWidget {
  const AppLifecycleSyncObserver({
    super.key,
    required this.child,
    this.throttleDuration = const Duration(minutes: 5),
    this.periodicCheckInterval = const Duration(minutes: 1),
    this.clock,
    this.onSyncTriggered,
  });

  /// The child widget tree (e.g. [ScaffoldWithNavBar] or root navigation).
  final Widget child;

  /// Minimum interval required between automated background sync executions.
  final Duration throttleDuration;

  /// Periodic interval to check for midnight date rollover in the foreground.
  final Duration periodicCheckInterval;

  /// Optional clock provider for deterministic time manipulation in tests.
  final DateTime Function()? clock;

  /// Optional callback invoked when auto-sync is dispatched (for tests & telemetry).
  final void Function(String reason)? onSyncTriggered;

  @override
  ConsumerState<AppLifecycleSyncObserver> createState() =>
      _AppLifecycleSyncObserverState();
}

class _AppLifecycleSyncObserverState
    extends ConsumerState<AppLifecycleSyncObserver>
    with WidgetsBindingObserver {
  DateTime? _lastAttemptTime;
  String? _lastObservedToday;
  Timer? _rolloverTimer;

  DateTime get _currentTime =>
      widget.clock != null ? widget.clock!() : ref.read(clockProvider)();

  void _startRolloverTimer() {
    _rolloverTimer?.cancel();
    _rolloverTimer = Timer.periodic(widget.periodicCheckInterval, (_) {
      if (mounted) {
        _checkDateRollover();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _lastObservedToday = DateFormat('yyyy-MM-dd').format(_currentTime);
    WidgetsBinding.instance.addObserver(this);
    _startRolloverTimer();

    // Initial launch auto-sync: triggered immediately after the first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkDateRollover();
        ref.read(notificationReconcilerProvider)();
        unawaited(triggerSync(reason: 'launch'));
      }
    });
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    _rolloverTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startRolloverTimer();
      _checkDateRollover();
      _reconcileBackgroundDayCompletion();
      ref.read(notificationReconcilerProvider)();
      unawaited(triggerSync(reason: 'resume'));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _rolloverTimer?.cancel();
      _rolloverTimer = null;
    }
  }

  void _reconcileBackgroundDayCompletion() {
    try {
      final db = ref.read(databaseProvider);
      final todayStr = DateFormat('yyyy-MM-dd').format(_currentTime);
      final dbComplete = db.isDayComplete(todayStr);
      final cachedComplete =
          ref.read(dayCompletionsProvider)[todayStr] ?? false;
      if (dbComplete != cachedComplete) {
        ref
            .read(dayCompletionsProvider.notifier)
            .setDayComplete(todayStr, dbComplete);
      }
    } on UnimplementedError {
      // Isolated widget tests without databaseProvider skip this check.
    } on ProviderException catch (e) {
      Object cur = e;
      while (cur is ProviderException) {
        cur = cur.exception;
      }
      if (cur is UnimplementedError) return;
      rethrow;
    }
  }

  void _checkDateRollover() {
    final todayStr = DateFormat('yyyy-MM-dd').format(_currentTime);
    if (_lastObservedToday == null) {
      _lastObservedToday = todayStr;
      return;
    }

    if (todayStr != _lastObservedToday) {
      final selectedDate = ref.read(selectedDateProvider);
      // Only advance selectedDate if the user was actively viewing "today"
      if (selectedDate == _lastObservedToday) {
        ref.read(selectedDateProvider.notifier).set(todayStr);
      }
      _lastObservedToday = todayStr;
    }
  }

  /// Evaluates preconditions and dispatches quiet background synchronization.
  Future<bool> triggerSync({required String reason}) async {
    // 1. Guard: check if another synchronization is already in progress
    final syncState = ref.read(healthConnectSyncProvider);
    if (syncState.isSyncing) {
      return false;
    }

    // 2. Guard: verify user has explicitly enabled Health Connect synchronization
    final user = ref.read(currentUserProvider);
    if (!user.healthConnectEnabled) {
      return false;
    }

    // 3. Guard: throttle check against recent attempt and persistent lastSyncedAt
    final now = _currentTime;
    if (_lastAttemptTime != null &&
        now.difference(_lastAttemptTime!) < widget.throttleDuration) {
      return false;
    }

    if (syncState.lastSyncedAt != null &&
        now.isAfter(syncState.lastSyncedAt!) &&
        now.difference(syncState.lastSyncedAt!) < widget.throttleDuration) {
      return false;
    }

    // Record attempt timestamp to throttle immediate subsequent transitions
    _lastAttemptTime = now;
    widget.onSyncTriggered?.call(reason);

    // 4. Quiet background execution
    try {
      final success = await ref
          .read(healthConnectSyncProvider.notifier)
          .syncNow();
      return success;
    } catch (e, st) {
      developer.log(
        'Quiet background auto-sync failed ($reason)',
        name: 'AppLifecycleSyncObserver',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
