import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/domain/repositories/auth_repository.dart';

/// Production implementation of [AuthRepository] combining Google OAuth,
/// Firebase Authentication, and local SQLite session persistence.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required AppDatabase db,
    fb_auth.FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    this.isConfigured = true,
    bool allowLegacyFallbackWithoutFirebase = false,
  })  : _db = db,
        _injectedFirebaseAuth = firebaseAuth,
        _allowLegacyFallbackWithoutFirebase =
            allowLegacyFallbackWithoutFirebase,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              scopes: const ['email', 'profile'],
              serverClientId:
                  _serverClientId.isNotEmpty ? _serverClientId : null,
            ) {
    final cached = _db.getAccountSession();
    if (cached != null && cached.isAuthenticated) {
      _currentCachedUser = cached;
    }
    _attachIdTokenListener();
  }

  static const String _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  final AppDatabase _db;
  final fb_auth.FirebaseAuth? _injectedFirebaseAuth;
  final bool _allowLegacyFallbackWithoutFirebase;
  final GoogleSignIn _googleSignIn;
  final StreamController<UserAccount?> _authStateController =
      StreamController<UserAccount?>.broadcast();
  StreamSubscription<fb_auth.User?>? _idTokenSub;
  bool _isDisposed = false;

  UserAccount? _currentCachedUser;

  void _attachIdTokenListener() {
    final auth = _firebaseAuth;
    if (auth == null) return;
    try {
      _idTokenSub = auth.idTokenChanges().listen(
        (fbUser) {
          if (_isDisposed) return;
          if (fbUser == null && _currentCachedUser != null) {
            developer.log(
              'Firebase idTokenChanges reported signed-out user; reconciling local session',
              name: 'FirebaseAuthRepository',
            );
            _currentCachedUser = null;
            _db.clearAccountSession();
            _emit(null);
          } else if (fbUser != null &&
              _currentCachedUser != null &&
              fbUser.uid != _currentCachedUser!.id) {
            developer.log(
              'Firebase idTokenChanges reported user swap; reconciling local session',
              name: 'FirebaseAuthRepository',
            );
            final mapped = _mapFirebaseUser(fbUser);
            _currentCachedUser = mapped;
            _db.saveAccountSession(mapped);
            _emit(mapped);
          }
        },
        onError: (Object err, StackTrace st) {
          developer.log(
            'idTokenChanges stream error',
            name: 'FirebaseAuthRepository',
            error: err,
            stackTrace: st,
          );
        },
      );
    } catch (e, st) {
      developer.log(
        'Failed to subscribe to Firebase idTokenChanges',
        name: 'FirebaseAuthRepository',
        error: e,
        stackTrace: st,
      );
    }
  }

  fb_auth.FirebaseAuth? get _firebaseAuth {
    if (_injectedFirebaseAuth != null) return _injectedFirebaseAuth;
    try {
      if (Firebase.apps.isEmpty) return null;
      return fb_auth.FirebaseAuth.instance;
    } catch (e, st) {
      developer.log(
        'FirebaseAuth unavailable',
        name: 'FirebaseAuthRepository',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  @override
  final bool isConfigured;

  @override
  Stream<UserAccount?> get authStateChanges async* {
    yield _currentCachedUser;
    yield* _authStateController.stream;
  }

  void _emit(UserAccount? account) {
    if (!_authStateController.isClosed) {
      _authStateController.add(account);
    }
  }

  UserAccount _mapFirebaseUser(
    fb_auth.User fbUser, {
    String? googleUserId,
  }) {
    final cached = _currentCachedUser ?? _db.getAccountSession();
    final now = DateTime.now();
    final rawName = fbUser.displayName?.trim();
    final email = fbUser.email ?? '';
    final effectiveDisplayName = (rawName != null && rawName.isNotEmpty)
        ? rawName
        : (email.isNotEmpty && email.contains('@')
            ? email.split('@').first
            : 'Google Athlete');
    return UserAccount(
      id: fbUser.uid,
      googleUserId: googleUserId ?? cached?.googleUserId ?? fbUser.uid,
      displayName: effectiveDisplayName,
      email: email,
      photoUrl: fbUser.photoURL,
      healthConnectEnabled: cached?.healthConnectEnabled ?? false,
      lastHealthSyncTime: cached?.lastHealthSyncTime,
      authProvider: AuthProviderType.google,
      createdAt: fbUser.metadata.creationTime ?? cached?.createdAt ?? now,
      updatedAt: now,
      isAuthenticated: true,
    );
  }

  @override
  Future<UserAccount?> getCurrentUser() async {
    final auth = _firebaseAuth;
    if (auth != null) {
      final liveUser = auth.currentUser;
      if (liveUser == null) return null;
      final mapped = _mapFirebaseUser(liveUser);
      _currentCachedUser = mapped;
      return mapped;
    }

    if (_currentCachedUser != null) return _currentCachedUser;
    final cached = _db.getAccountSession();
    if (cached != null && cached.isAuthenticated) {
      _currentCachedUser = cached;
      return cached;
    }
    return null;
  }

  @override
  Future<UserAccount> signInWithGoogle() async {
    if (!isConfigured) {
      throw StateError('Sign-in unavailable: Firebase not configured');
    }

    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google Sign-In canceled by user');
      }

      final googleAuth = await googleUser.authentication;
      final auth = _firebaseAuth;
      if (auth == null && !_allowLegacyFallbackWithoutFirebase) {
        try {
          await _googleSignIn.signOut();
        } catch (e, st) {
          developer.log(
            'Google sign-out rollback failed',
            name: 'FirebaseAuthRepository',
            error: e,
            stackTrace: st,
          );
        }
        throw StateError('Sign-in unavailable: Firebase not initialized');
      }
      final UserAccount user;
      if (auth != null) {
        final credential = fb_auth.GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        final userCredential = await auth.signInWithCredential(credential);
        final fbUser = userCredential.user;
        if (fbUser == null) {
          try {
            await _googleSignIn.signOut();
          } catch (e, st) {
            developer.log(
              'Google sign-out rollback failed after null Firebase user',
              name: 'FirebaseAuthRepository',
              error: e,
              stackTrace: st,
            );
          }
          throw StateError('Sign-in failed: Firebase returned no user session');
        }
        user = _mapFirebaseUser(fbUser, googleUserId: googleUser.id);
      } else {
        final now = DateTime.now();
        user = UserAccount(
          id: googleUser.id,
          googleUserId: googleUser.id,
          displayName: (googleUser.displayName?.trim().isNotEmpty == true)
              ? googleUser.displayName!.trim()
              : 'Google Athlete',
          email: googleUser.email,
          photoUrl: googleUser.photoUrl,
          authProvider: AuthProviderType.google,
          createdAt: now,
          updatedAt: now,
          isAuthenticated: true,
        );
      }

      _db.saveAccountSession(user);
      _currentCachedUser = user;
      _emit(user);
      return user;
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        throw Exception('Google Sign-In canceled by user');
      }
      if (e.code == GoogleSignIn.kNetworkError) {
        throw Exception(
          'Network error during Google Sign-In. Please check your connection.',
        );
      }
      final msg = e.message ?? '';
      final code = e.code;
      if (code == '10' ||
          RegExp(r'\b(ApiException:\s*10|DEVELOPER_ERROR)\b').hasMatch(msg)) {
        throw Exception(
          'Google Sign-In is unavailable for this build signature. '
          'Please verify your app signing configuration.',
        );
      }
      throw Exception('Google Sign-In failed: ${msg.isNotEmpty ? msg : code}');
    } on fb_auth.FirebaseAuthException catch (e) {
      throw Exception(
        e.message?.isNotEmpty == true
            ? 'Google Sign-In failed: ${e.message}'
            : 'Google Sign-In failed (${e.code})',
      );
    } catch (e) {
      if (e is StateError) rethrow;
      if (e is Exception) rethrow;
      throw Exception('Google Sign-In failed: $e');
    }
  }

  @override
  Future<void> deleteAccount({Future<void> Function()? beforeDelete}) async {
    final auth = _firebaseAuth;
    final fbUser = auth?.currentUser;

    if (fbUser != null) {
      final googleUser =
          await _googleSignIn.signInSilently() ?? await _googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception(
          'Re-authentication canceled. Account was not deleted.',
        );
      }
      final expectedEmail = fbUser.email?.trim().toLowerCase();
      final selectedEmail = googleUser.email.trim().toLowerCase();
      if (expectedEmail != null &&
          expectedEmail.isNotEmpty &&
          selectedEmail != expectedEmail) {
        throw Exception(
          'Please select the signed-in Google account (${fbUser.email}) to confirm deletion.',
        );
      }
      final googleAuth = await googleUser.authentication;
      final credential = fb_auth.GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await fbUser.reauthenticateWithCredential(credential);
      if (beforeDelete != null) {
        await beforeDelete();
      }
      await fbUser.delete();
    } else if (beforeDelete != null) {
      await beforeDelete();
    }

    if (fbUser != null ||
        (_currentCachedUser != null &&
            _currentCachedUser!.authProvider == AuthProviderType.google)) {
      try {
        await _googleSignIn.disconnect();
      } catch (e, st) {
        developer.log(
          'GoogleSignIn.disconnect failed during account deletion; falling back to signOut',
          name: 'FirebaseAuthRepository',
          error: e,
          stackTrace: st,
        );
        try {
          await _googleSignIn.signOut();
        } catch (signOutErr, signOutSt) {
          developer.log(
            'GoogleSignIn.signOut fallback failed during account deletion',
            name: 'FirebaseAuthRepository',
            error: signOutErr,
            stackTrace: signOutSt,
          );
        }
      }
    }

    _db.clearAccountSession();
    _currentCachedUser = null;
    _emit(null);
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth?.signOut();
    } on Exception catch (e, st) {
      developer.log(
        'Exception during FirebaseAuth.signOut',
        name: 'FirebaseAuthRepository',
        error: e,
        stackTrace: st,
      );
    }

    try {
      await _googleSignIn.signOut();
    } on PlatformException catch (e, st) {
      developer.log(
        'PlatformException during GoogleSignIn.signOut',
        name: 'FirebaseAuthRepository',
        error: e,
        stackTrace: st,
      );
    } on Exception catch (e, st) {
      developer.log(
        'Exception during GoogleSignIn.signOut',
        name: 'FirebaseAuthRepository',
        error: e,
        stackTrace: st,
      );
    }

    _db.clearAccountSession();
    _currentCachedUser = null;
    _emit(null);
  }

  /// Releases the ID token subscription and broadcast stream controller when disposed.
  Future<void> dispose() async {
    _isDisposed = true;
    await _idTokenSub?.cancel();
    _idTokenSub = null;
    if (!_authStateController.isClosed) {
      await _authStateController.close();
    }
  }
}
