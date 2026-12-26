import 'dart:convert';
import 'dart:developer' as developer;

import 'package:cryptography/cryptography.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Privacy-safe Crashlytics telemetry coordinator.
///
/// Strictly no-ops in debug builds or when Firebase is uninitialized so local
/// development and headless widget/unit tests never fail or emit noise.
/// Never sends emails, display names, or raw user IDs to Crashlytics.
class CrashlyticsTelemetry {
  CrashlyticsTelemetry._();

  static final Sha256 _sha256 = Sha256();
  static const int _hashedIdHexLength = 16;

  static bool get _isActive => !kDebugMode && Firebase.apps.isNotEmpty;

  /// Returns a deterministic, non-PII SHA-256 prefixed identifier for [uid].
  /// Returns an empty string when [uid] is null or blank.
  static Future<String> hashUserId(String? uid) async {
    final normalized = uid?.trim() ?? '';
    if (normalized.isEmpty || normalized == 'guest') return '';
    final digest = await _sha256.hash(utf8.encode(normalized));
    final buffer = StringBuffer('uid_');
    for (final byte in digest.bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
      if (buffer.length >= 4 + _hashedIdHexLength) break;
    }
    return buffer.toString();
  }

  /// Sets low-cardinality, non-PII diagnostic context keys on Crashlytics.
  static Future<void> setContextKeys({
    String? appVersion,
    String? authMode,
    String? themeMode,
    String? storageMode,
  }) async {
    if (!_isActive) return;
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      if (appVersion != null) {
        await crashlytics.setCustomKey('app_version', appVersion);
      }
      if (authMode != null) {
        await crashlytics.setCustomKey('auth_mode', authMode);
      }
      if (themeMode != null) {
        await crashlytics.setCustomKey('theme_mode', themeMode);
      }
      if (storageMode != null) {
        await crashlytics.setCustomKey('storage_mode', storageMode);
      }
    } catch (e, st) {
      developer.log(
        'CrashlyticsTelemetry.setContextKeys failed',
        name: 'CrashlyticsTelemetry',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Binds a hashed non-PII user identifier (or clears it on sign-out).
  static Future<void> bindUser(String? uid) async {
    if (!_isActive) return;
    try {
      final hashed = await hashUserId(uid);
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setUserIdentifier(hashed);
      await crashlytics.setCustomKey(
        'auth_mode',
        hashed.isEmpty ? 'guest' : 'authenticated',
      );
    } catch (e, st) {
      developer.log(
        'CrashlyticsTelemetry.bindUser failed',
        name: 'CrashlyticsTelemetry',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Records a short, non-PII operational breadcrumb in Crashlytics logs.
  static void logBreadcrumb(String message) {
    if (!_isActive) return;
    try {
      FirebaseCrashlytics.instance.log(message);
    } catch (e, st) {
      developer.log(
        'CrashlyticsTelemetry.logBreadcrumb failed',
        name: 'CrashlyticsTelemetry',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Records a non-fatal error with optional low-cardinality custom keys.
  static void recordNonFatal(
    Object error,
    StackTrace stackTrace, {
    required String reason,
    Map<String, Object>? keys,
  }) {
    if (!_isActive) return;
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      if (keys != null) {
        for (final entry in keys.entries) {
          crashlytics.setCustomKey(entry.key, entry.value);
        }
      }
      crashlytics.recordError(
        error,
        stackTrace,
        reason: reason,
        fatal: false,
      );
    } catch (e, st) {
      developer.log(
        'CrashlyticsTelemetry.recordNonFatal failed',
        name: 'CrashlyticsTelemetry',
        error: e,
        stackTrace: st,
      );
    }
  }
}
