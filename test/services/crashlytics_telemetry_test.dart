import 'package:flutter_test/flutter_test.dart';
import 'package:sique/data/services/crashlytics_telemetry.dart';

void main() {
  group('CrashlyticsTelemetry', () {
    test('hashUserId returns empty string for null, blank, or guest', () async {
      expect(await CrashlyticsTelemetry.hashUserId(null), isEmpty);
      expect(await CrashlyticsTelemetry.hashUserId('   '), isEmpty);
      expect(await CrashlyticsTelemetry.hashUserId('guest'), isEmpty);
    });

    test(
      'hashUserId produces deterministic non-PII uid_ prefixed hex string',
      () async {
        const rawUid = 'ub1zyJji50hIsmcwMYUpJ5w9nJH2';
        final first = await CrashlyticsTelemetry.hashUserId(rawUid);
        final second = await CrashlyticsTelemetry.hashUserId(rawUid);
        final other = await CrashlyticsTelemetry.hashUserId('other_uid_value');

        expect(first, equals(second));
        expect(first, isNot(equals(other)));
        expect(first, startsWith('uid_'));
        expect(first.length, equals(20)); // 'uid_' + 16 hex chars
        expect(first, isNot(contains(rawUid)));
      },
    );

    test(
      'telemetry methods safely no-op when Firebase is uninitialized',
      () async {
        await CrashlyticsTelemetry.setContextKeys(
          appVersion: 'v5.1.4',
          authMode: 'guest',
          themeMode: 'dark',
          storageMode: 'sqlite_disk',
        );
        await CrashlyticsTelemetry.bindUser('some_uid');
        CrashlyticsTelemetry.logBreadcrumb('test:breadcrumb');
        CrashlyticsTelemetry.recordNonFatal(
          StateError('boom'),
          StackTrace.current,
          reason: 'test_reason',
          keys: const {'sync_op': 'test'},
        );
      },
    );
  });
}
