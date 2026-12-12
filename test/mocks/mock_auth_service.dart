import 'dart:async';

import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/repositories/auth_repository.dart';

/// Deterministic mock implementation of [AuthRepository] for headless tests and CI.
class MockAuthService implements AuthRepository {
  MockAuthService({
    UserAccount? initialUser,
    UserAccount? mockUser,
    this.shouldFailSignIn = false,
    this.shouldFailDeleteAccount = false,
    this.signInErrorMessage = 'Google Sign-In canceled by user',
    this.deleteAccountErrorMessage = 'Account deletion failed',
    this.delay = Duration.zero,
    this.isConfigured = true,
  })  : _currentUser = initialUser,
        _mockUser = mockUser ?? _defaultMockUser();

  UserAccount? _currentUser;
  final UserAccount _mockUser;
  final StreamController<UserAccount?> _authStateController =
      StreamController<UserAccount?>.broadcast();

  /// Whether [signInWithGoogle] should throw an error.
  bool shouldFailSignIn;

  /// Whether [deleteAccount] should throw an error.
  bool shouldFailDeleteAccount;

  /// Error message thrown when [shouldFailSignIn] is true.
  String signInErrorMessage;

  /// Error message thrown when [shouldFailDeleteAccount] is true.
  String deleteAccountErrorMessage;

  /// Simulated asynchronous latency.
  Duration delay;

  @override
  final bool isConfigured;

  @override
  Stream<UserAccount?> get authStateChanges => _authStateController.stream;

  // Telemetry & Call tracking for test assertions
  int getCurrentUserCallCount = 0;
  int signInSilentlyCallCount = 0;
  int signInWithGoogleCallCount = 0;
  int signOutCallCount = 0;
  int deleteAccountCallCount = 0;

  @override
  Future<UserAccount?> getCurrentUser() async {
    getCurrentUserCallCount++;
    if (delay > Duration.zero) await Future.delayed(delay);
    return _currentUser;
  }

  Future<UserAccount?> signInSilently() async {
    signInSilentlyCallCount++;
    if (delay > Duration.zero) await Future.delayed(delay);
    return _currentUser;
  }

  @override
  Future<UserAccount> signInWithGoogle() async {
    signInWithGoogleCallCount++;
    if (delay > Duration.zero) await Future.delayed(delay);

    if (shouldFailSignIn) {
      throw Exception(signInErrorMessage);
    }

    _currentUser = _mockUser;
    if (!_authStateController.isClosed) {
      _authStateController.add(_currentUser);
    }
    return _mockUser;
  }

  @override
  Future<void> signOut() async {
    signOutCallCount++;
    if (delay > Duration.zero) await Future.delayed(delay);
    _currentUser = null;
    if (!_authStateController.isClosed) {
      _authStateController.add(null);
    }
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCallCount++;
    if (delay > Duration.zero) await Future.delayed(delay);
    if (shouldFailDeleteAccount) {
      throw Exception(deleteAccountErrorMessage);
    }
    _currentUser = null;
    if (!_authStateController.isClosed) {
      _authStateController.add(null);
    }
  }

  /// Sets the active user directly for test setup.
  void setCurrentUser(UserAccount? user) {
    _currentUser = user;
    if (!_authStateController.isClosed) {
      _authStateController.add(user);
    }
  }

  /// Resets call counters and state for test isolation.
  void reset() {
    getCurrentUserCallCount = 0;
    signInSilentlyCallCount = 0;
    signInWithGoogleCallCount = 0;
    signOutCallCount = 0;
    deleteAccountCallCount = 0;
    shouldFailSignIn = false;
    shouldFailDeleteAccount = false;
    _currentUser = null;
  }

  Future<void> dispose() => _authStateController.close();

  static UserAccount _defaultMockUser() {
    return UserAccount.fromGoogle(
      id: 'active_session',
      googleUserId: 'google_1092837465',
      displayName: 'Alex Mercer',
      email: 'alex.mercer@gmail.com',
      photoUrl: 'https://lh3.googleusercontent.com/a/mock_avatar_id',
      healthConnectEnabled: true,
      lastHealthSyncTime: DateTime.now().subtract(const Duration(hours: 2)),
    );
  }
}

typedef MockAuthRepository = MockAuthService;
