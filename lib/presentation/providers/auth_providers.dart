import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firebase_auth_repository.dart';
import 'package:sique/data/services/crashlytics_telemetry.dart';
import 'package:sique/data/services/home_widget_sync_service.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/repositories/auth_repository.dart';
import 'package:sique/presentation/providers/cloud_sync_providers.dart';
import 'package:sique/presentation/providers/core_providers.dart';
import 'package:sique/presentation/providers/food_log_providers.dart';
import 'package:sique/presentation/providers/health_sync_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/providers/profile_providers.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/providers/strategy_providers.dart';
import 'package:sique/presentation/providers/weight_providers.dart';
import 'package:sique/presentation/providers/workout_providers.dart';

/// Sealed state hierarchy representing authentication status.
@immutable
sealed class AuthState {
  const AuthState({required this.user});

  /// The active user account (authenticated user or UserAccount.guest).
  final UserAccount user;

  /// Convenience getter indicating whether the user is an authenticated user.
  bool get isAuthenticated => user.isAuthenticated;

  /// Convenience getter for display name.
  String get displayName => user.displayName;

  /// Convenience getter for email.
  String get email => user.email;

  /// Convenience getter for profile photo URL.
  String? get photoUrl => user.photoUrl;
}

/// Unauthenticated guest state.
final class AuthUnauthenticated extends AuthState {
  AuthUnauthenticated({UserAccount? guestUser})
      : super(user: guestUser ?? UserAccount.guest);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthUnauthenticated && user == other.user;

  @override
  int get hashCode => user.hashCode ^ 0x11;

  @override
  String toString() => 'AuthUnauthenticated(id: ${user.id})';
}

/// Transient loading state during authentication operations.
final class AuthLoading extends AuthState {
  const AuthLoading({required super.user});

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AuthLoading && user == other.user;

  @override
  int get hashCode => user.hashCode ^ 0x22;

  @override
  String toString() => 'AuthLoading(id: ${user.id})';
}

/// Successfully authenticated account state.
final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(UserAccount user) : super(user: user);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthAuthenticated && user == other.user;

  @override
  int get hashCode => user.hashCode ^ 0x33;

  @override
  String toString() =>
      'AuthAuthenticated(id: ${user.id}, provider: ${user.authProvider.name})';
}

/// Error state when authentication or session operation fails.
final class AuthError extends AuthState {
  const AuthError({
    required super.user,
    required this.message,
  });

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthError && user == other.user && message == other.message;

  @override
  int get hashCode => Object.hash(user, message);

  @override
  String toString() => 'AuthError(message: "$message", id: ${user.id})';
}

/// Notifier managing authentication lifecycle, offline session persistence, and credential providers.
class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._db, this._authRepo, [this._ref])
      : super(_loadInitialState(_db)) {
    var sawAuthenticatedEvent = false;
    _authSub = _authRepo.authStateChanges.listen((session) {
      if (!mounted) return;
      if (session != null && session.isAuthenticated) {
        sawAuthenticatedEvent = true;
        return;
      }
      if (sawAuthenticatedEvent &&
          session == null &&
          !_explicitTransitionInProgress &&
          state is AuthAuthenticated &&
          _authRepo.isConfigured) {
        _ref?.read(cloudSyncStateProvider.notifier).resetState();
        unawaited(_resetLocalUserSession());
        state = AuthUnauthenticated();
      }
    });
  }

  final AppDatabase _db;
  final AuthRepository _authRepo;
  final Ref? _ref;
  StreamSubscription<UserAccount?>? _authSub;
  bool _explicitTransitionInProgress = false;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  DateTime _now() => _ref?.read(clockProvider)() ?? DateTime.now();

  /// Loads cached session from SQLite on app startup.
  static AuthState _loadInitialState(AppDatabase db) {
    try {
      final session = db.getAccountSession();
      if (session != null && session.isAuthenticated) {
        if (session.id.isNotEmpty && session.id != 'guest') {
          db.migrateDefaultUserDataTo(session.id);
          db.setUserId(session.id);
        }
        return AuthAuthenticated(session);
      }
    } on Exception catch (e, st) {
      developer.log(
        'Failed to read account session from SQLite on startup',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    }
    return AuthUnauthenticated();
  }

  /// Checks current authentication status silently on startup.
  Future<void> checkCurrentUser() async {
    try {
      final currentUser = await _authRepo.getCurrentUser();
      if (!mounted) return;
      if (currentUser != null) {
        _db.saveAccountSession(currentUser);
        _db.migrateDefaultUserDataTo(currentUser.id);
        _db.setUserId(currentUser.id);
        await _ref
            ?.read(cloudSyncStateProvider.notifier)
            .hydrateForSignIn(currentUser.id);
        unawaited(CrashlyticsTelemetry.bindUser(currentUser.id));
        CrashlyticsTelemetry.logBreadcrumb('auth:session_restored');
        if (!mounted) return;
        state = AuthAuthenticated(currentUser);
      } else if (state.isAuthenticated && _authRepo.isConfigured) {
        _ref?.read(cloudSyncStateProvider.notifier).resetState();
        unawaited(CrashlyticsTelemetry.bindUser(null));
        await _resetLocalUserSession();
        if (!mounted) return;
        state = AuthUnauthenticated();
      }
    } on PlatformException catch (e, st) {
      developer.log(
        'PlatformException checking current user (preserving offline state)',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    } on Exception catch (e, st) {
      developer.log(
        'Exception checking current user (preserving offline state)',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Initiates interactive Google Sign-In.
  Future<bool> signInWithGoogle() async {
    final previousUser = state.user;
    state = AuthLoading(user: previousUser);
    try {
      final user = await _authRepo.signInWithGoogle();
      _db.saveAccountSession(user);
      _db.migrateDefaultUserDataTo(user.id);
      _db.setUserId(user.id);
      await _ref
          ?.read(cloudSyncStateProvider.notifier)
          .hydrateForSignIn(user.id);
      unawaited(CrashlyticsTelemetry.bindUser(user.id));
      CrashlyticsTelemetry.logBreadcrumb('auth:sign_in_ok');
      if (!mounted) return true;
      state = AuthAuthenticated(user);
      return true;
    } catch (e) {
      if (!mounted) return false;
      final cleanMessage =
          e.toString().replaceFirst(RegExp(r'^(Exception|StateError):\s*'), '');
      state = AuthError(
        user: previousUser,
        message: cleanMessage.isEmpty ? 'Google Sign-In failed' : cleanMessage,
      );
      return false;
    }
  }

  /// Permanently deletes the active account, wipes Firestore user subtree
  /// only after Firebase re-authentication succeeds, and wipes local session data.
  Future<bool> deleteAccount() async {
    final currentUser = state.user;
    _explicitTransitionInProgress = true;
    state = AuthLoading(user: currentUser);
    _ref?.read(cloudSyncStateProvider.notifier).resetState();
    try {
      Future<void> wipeCloudData() async {
        if (currentUser.isAuthenticated &&
            currentUser.id.isNotEmpty &&
            currentUser.id != 'guest') {
          await _ref
              ?.read(userCloudRepositoryProvider)
              .deleteAllUserData(uid: currentUser.id);
        }
      }

      final authRepo = _authRepo;
      if (authRepo is FirebaseAuthRepository) {
        await authRepo.deleteAccount(beforeDelete: wipeCloudData);
      } else {
        await authRepo.deleteAccount();
        await wipeCloudData();
      }
      await _resetLocalUserSession();
      await _ref?.read(userCloudRepositoryProvider).clearLocalPersistence();
      _ref?.read(cloudSyncStateProvider.notifier).resetState();
      unawaited(CrashlyticsTelemetry.bindUser(null));
      CrashlyticsTelemetry.logBreadcrumb('auth:account_deleted');
      if (!mounted) return true;
      state = AuthUnauthenticated();
      return true;
    } catch (e) {
      if (!mounted) return false;
      final cleanMessage = e.toString().replaceFirst(
          RegExp(r'^(Exception|ArgumentError|StateError):\s*'), '');
      state = AuthError(
        user: currentUser,
        message:
            cleanMessage.isEmpty ? 'Account deletion failed' : cleanMessage,
      );
      return false;
    } finally {
      _explicitTransitionInProgress = false;
    }
  }

  /// Clears all local user data, resets every user-scoped Riverpod provider,
  /// deletes residual export files, and clears the Android home widget.
  Future<void> _resetLocalUserSession() async {
    try {
      _db.clearAllData();
      _db.setUserId('default_user');
    } on Exception catch (e, st) {
      developer.log(
        'Failed to clear SQLite user data during session reset',
        name: 'AuthNotifier',
        error: e,
        stackTrace: st,
      );
    }
    _invalidateUserDataProviders();
    try {
      await Future.wait([
        _wipeExportResidualFiles(),
        HomeWidgetSyncService.clearMacros(),
      ]).timeout(const Duration(milliseconds: 500));
    } on TimeoutException catch (e) {
      developer.log(
        'Session cleanup timed out; continuing reset',
        name: 'AuthNotifier',
        error: e,
      );
    }
  }

  void _invalidateUserDataProviders() {
    final ref = _ref;
    if (ref == null) return;
    try {
      ref.read(userDataEpochProvider.notifier).state++;
      ref.invalidate(userProfileProvider);
      ref.invalidate(dayCompletionsProvider);
      ref.invalidate(foodLogsRevisionProvider);
      ref.invalidate(foodLogSettingsRevisionProvider);
      ref.invalidate(expenditureSettingsRevisionProvider);
      ref.invalidate(biometricsRevisionProvider);
      ref.invalidate(challengeSettingsRevisionProvider);
      ref.invalidate(selectedDateProvider);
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
        'Provider invalidation notice',
        name: 'AuthNotifier',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _wipeExportResidualFiles() async {
    try {
      final dirs = <Directory>[
        Directory(
            p.join((await getApplicationDocumentsDirectory()).path, 'exports')),
        Directory(
            p.join((await getTemporaryDirectory()).path, 'sique_exports')),
      ];
      for (final dir in dirs) {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      }
    } on MissingPluginException {
      // Safe no-op in headless unit tests without platform path_provider plugins
    } catch (e, st) {
      developer.log(
        'Failed to wipe residual export files',
        name: 'AuthNotifier',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Authenticates using a Demo Athlete profile for debug/local testing only.
  Future<void> signInWithDemoAthlete({
    String displayName = 'Athlete (Demo)',
    String email = 'athlete.demo@sique.local',
  }) async {
    if (!kDebugMode) return;
    final demoUser = UserAccount(
      id: 'active_session',
      googleUserId: 'demo_athlete_001',
      displayName: displayName,
      email: email,
      photoUrl: null,
      healthConnectEnabled: true,
      authProvider: AuthProviderType.google,
      createdAt: _now(),
      updatedAt: _now(),
      isAuthenticated: true,
    );
    try {
      _db.saveAccountSession(demoUser);
      _db.setUserId(demoUser.id);
    } on Exception catch (e, st) {
      developer.log(
        'Failed to save demo athlete session to DB',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    }
    state = AuthAuthenticated(demoUser);
  }

  /// Non-destructive cloud sign-out: signs out of Firebase/Google and wipes
  /// local cache, providers, export temp files, Firestore persistence cache, and
  /// home widget cache while preserving Firestore cloud data.
  Future<void> signOut() async {
    final currentUser = state.user;
    _explicitTransitionInProgress = true;
    state = AuthLoading(user: currentUser);
    _ref?.read(cloudSyncStateProvider.notifier).resetState();
    try {
      await _authRepo.signOut();
    } on PlatformException catch (e, st) {
      developer.log(
        'Platform error during remote signOut',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    } on Exception catch (e, st) {
      developer.log(
        'Error during remote signOut',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    } finally {
      await _resetLocalUserSession();
      await _ref?.read(userCloudRepositoryProvider).clearLocalPersistence();
      _ref?.read(cloudSyncStateProvider.notifier).resetState();
      unawaited(CrashlyticsTelemetry.bindUser(null));
      CrashlyticsTelemetry.logBreadcrumb('auth:sign_out_ok');
      _explicitTransitionInProgress = false;
      if (mounted) {
        state = AuthUnauthenticated();
      }
    }
  }

  /// Updates Health Connect enablement flag for both authenticated and guest sessions.
  void setHealthConnectEnabled(bool enabled) {
    _db.setSetting('hc_sync_enabled', enabled ? 'true' : 'false');
    final current = state.user;
    if (!current.isAuthenticated) {
      final updatedGuest = current.copyWith(
        healthConnectEnabled: enabled,
        updatedAt: _now(),
      );
      if (state is AuthUnauthenticated || !state.isAuthenticated) {
        state = AuthUnauthenticated(guestUser: updatedGuest);
      }
      return;
    }
    final updated = current.copyWith(
      healthConnectEnabled: enabled,
      updatedAt: _now(),
    );
    try {
      _db.saveAccountSession(updated);
    } on Exception catch (e, st) {
      developer.log(
        'Failed to save updated Health Connect enablement to session DB',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    }
    if (state is AuthAuthenticated) {
      state = AuthAuthenticated(updated);
    }
  }

  /// Updates the last health sync timestamp on authenticated sessions.
  void updateLastHealthSync(DateTime syncTime) {
    final current = state.user;
    if (!current.isAuthenticated) return;
    final updated = current.copyWith(
      lastHealthSyncTime: syncTime,
      updatedAt: _now(),
    );
    try {
      _db.saveAccountSession(updated);
    } on Exception catch (e, st) {
      developer.log(
        'Failed to update last health sync timestamp in session DB',
        name: 'AuthProviders',
        error: e,
        stackTrace: st,
      );
    }
    if (state is AuthAuthenticated) {
      state = AuthAuthenticated(updated);
    }
  }

  /// Resets an active AuthError back to normal state.
  void clearError() {
    if (state is AuthError) {
      if (state.user.isAuthenticated) {
        state = AuthAuthenticated(state.user);
      } else {
        state = AuthUnauthenticated(guestUser: state.user);
      }
    }
  }
}

/// Provider for AuthRepository abstraction.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final repo = FirebaseAuthRepository(db: db);
  ref.onDispose(repo.dispose);
  return repo;
});

/// Riverpod StateNotifierProvider for authentication state.
final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final db = ref.watch(databaseProvider);
  final authRepo = ref.watch(authRepositoryProvider);
  final notifier = AuthNotifier(db, authRepo, ref);
  Future<void>.microtask(() => notifier.checkCurrentUser());
  return notifier;
});

/// Convenience provider returning the active [UserAccount].
final currentUserProvider = Provider<UserAccount>((ref) {
  return ref.watch(authNotifierProvider).user;
});
