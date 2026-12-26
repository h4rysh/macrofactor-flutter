import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
// ignore: depend_on_referenced_packages
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/repositories/firebase_auth_repository.dart';
import 'package:sique/domain/models/user_account.dart';

class _FakeGoogleSignInPlatform extends GoogleSignInPlatform {
  GoogleSignInUserData? mockUserData;
  Object? exceptionToThrow;
  bool shouldThrowOnDisconnect = false;
  int initCount = 0;
  int authenticateCount = 0;
  int signOutCount = 0;
  int disconnectCount = 0;

  @override
  Future<void> init(InitParameters params) async {
    initCount++;
  }

  @override
  bool supportsAuthenticate() => true;

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<AuthenticationResults?> attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) async {
    if (exceptionToThrow != null) throw exceptionToThrow!;
    final user = mockUserData;
    if (user == null) return null;
    return AuthenticationResults(
      user: user,
      authenticationTokens: const AuthenticationTokenData(
        idToken: 'fake_id_token',
      ),
    );
  }

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    authenticateCount++;
    if (exceptionToThrow != null) throw exceptionToThrow!;
    final user = mockUserData;
    if (user == null) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
    }
    return AuthenticationResults(
      user: user,
      authenticationTokens: const AuthenticationTokenData(
        idToken: 'fake_id_token',
      ),
    );
  }

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async =>
      const ClientAuthorizationTokenData(accessToken: 'fake_access_token');

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> signOut(SignOutParams params) async {
    signOutCount++;
    mockUserData = null;
  }

  @override
  Future<void> disconnect(DisconnectParams params) async {
    disconnectCount++;
    if (shouldThrowOnDisconnect) {
      throw PlatformException(code: 'disconnect_error');
    }
    mockUserData = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late _FakeGoogleSignInPlatform fakePlatform;
  late FirebaseAuthRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    fakePlatform = _FakeGoogleSignInPlatform();
    GoogleSignInPlatform.instance = fakePlatform;
    repo = FirebaseAuthRepository(
      db: db,
      googleSignIn: GoogleSignIn.instance,
      allowLegacyFallbackWithoutFirebase: true,
    );
  });

  tearDown(() async {
    await repo.dispose();
    db.close();
  });

  group('FirebaseAuthRepository Unit Tests (google_sign_in v7)', () {
    test(
      'signInWithGoogle succeeds, persists session to SQLite, and emits event',
      () async {
        fakePlatform.mockUserData = const GoogleSignInUserData(
          id: 'google_uid_123',
          email: 'athlete@sique.app',
          displayName: 'Sique Athlete',
          photoUrl: 'https://example.com/avatar.png',
        );

        final emitted = <UserAccount?>[];
        final sub = repo.authStateChanges.listen(emitted.add);
        addTearDown(sub.cancel);

        final account = await repo.signInWithGoogle();
        await Future<void>.delayed(Duration.zero);

        expect(fakePlatform.initCount, equals(1));
        expect(fakePlatform.authenticateCount, equals(1));
        expect(account.googleUserId, equals('google_uid_123'));
        expect(account.displayName, equals('Sique Athlete'));
        expect(account.email, equals('athlete@sique.app'));
        expect(account.isAuthenticated, isTrue);

        final stored = db.getAccountSession();
        expect(stored, isNotNull);
        expect(stored!.googleUserId, equals('google_uid_123'));
        expect(emitted, contains(account));
      },
    );

    test(
      'signInWithGoogle throws clean cancel exception when user dismisses dialog',
      () async {
        fakePlatform.mockUserData = null;

        await expectLater(
          () => repo.signInWithGoogle(),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Google Sign-In canceled by user'),
            ),
          ),
        );
      },
    );

    test('signInWithGoogle maps GoogleSignInException codes cleanly', () async {
      fakePlatform.exceptionToThrow = const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Google Sign-In canceled by user'),
          ),
        ),
      );

      fakePlatform.exceptionToThrow = const GoogleSignInException(
        code: GoogleSignInExceptionCode.clientConfigurationError,
        description: 'DEVELOPER_ERROR',
      );
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('unavailable for this build signature'),
          ),
        ),
      );

      fakePlatform.exceptionToThrow = const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'Network timeout while contacting Google',
      );
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Network error during Google Sign-In'),
          ),
        ),
      );
    });

    test('signInWithGoogle maps PlatformException codes cleanly', () async {
      fakePlatform.exceptionToThrow = PlatformException(
        code: 'sign_in_canceled',
      );
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Google Sign-In canceled by user'),
          ),
        ),
      );

      fakePlatform.exceptionToThrow = PlatformException(code: 'network_error');
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Network error during Google Sign-In'),
          ),
        ),
      );

      fakePlatform.exceptionToThrow = PlatformException(
        code: '10',
        message: 'DEVELOPER_ERROR',
      );
      await expectLater(
        () => repo.signInWithGoogle(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('unavailable for this build signature'),
          ),
        ),
      );
    });

    test(
      'signInWithGoogle throws StateError when isConfigured is false',
      () async {
        final unconfigured = FirebaseAuthRepository(
          db: db,
          googleSignIn: GoogleSignIn.instance,
          isConfigured: false,
        );
        addTearDown(unconfigured.dispose);

        await expectLater(
          () => unconfigured.signInWithGoogle(),
          throwsA(isA<StateError>()),
        );
      },
    );

    test(
      'signOut clears SQLite session, calls GoogleSignIn.signOut, and emits null',
      () async {
        fakePlatform.mockUserData = const GoogleSignInUserData(
          id: 'uid_signout',
          email: 'signout@sique.app',
          displayName: 'Signout User',
        );
        await repo.signInWithGoogle();
        expect(await repo.getCurrentUser(), isNotNull);

        final emitted = <UserAccount?>[];
        final sub = repo.authStateChanges.listen(emitted.add);
        addTearDown(sub.cancel);

        await repo.signOut();
        await Future<void>.delayed(Duration.zero);

        expect(fakePlatform.signOutCount, equals(1));
        expect(db.getAccountSession(), isNull);
        expect(await repo.getCurrentUser(), isNull);
        expect(emitted, contains(isNull));
      },
    );

    test(
      'deleteAccount disconnects Google, falls back to signOut on error, and clears session',
      () async {
        fakePlatform.mockUserData = const GoogleSignInUserData(
          id: 'uid_delete',
          email: 'delete@sique.app',
          displayName: 'Delete User',
        );
        await repo.signInWithGoogle();

        fakePlatform.shouldThrowOnDisconnect = true;
        await repo.deleteAccount();

        expect(fakePlatform.disconnectCount, equals(1));
        expect(fakePlatform.signOutCount, equals(1));
        expect(db.getAccountSession(), isNull);
        expect(await repo.getCurrentUser(), isNull);
      },
    );
  });
}
