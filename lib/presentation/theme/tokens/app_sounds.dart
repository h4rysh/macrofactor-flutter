import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Semantic sound intent for Sique's Precision Tactile Instrument audio layer.
enum SiqueSound {
  none,
  detent,
  tick,
  nav,
  sheetOpen,
  sheetClose,
  logFood,
  barcodeLock,
  weightSettle,
  themeWipe,
  deleteUndo,
  errorKnock,
  milestone,
}

/// Centralized low-latency sound effects coordinator mirroring [AppHaptics].
///
/// On Android, plays preloaded 48 kHz studio-synthesized WAV assets via native
/// `SoundPool` on `com.h4rysh.sique/sounds` (respects Silent/Vibrate, DND,
/// active calls, and TalkBack, and never interrupts music/podcasts).
class AppSounds {
  AppSounds._();

  static const MethodChannel _channel =
      MethodChannel('com.h4rysh.sique/sounds');

  /// User-controlled toggle synchronized by `soundEffectsEnabledProvider`.
  static bool enabled = true;

  /// Optional test override for [isSupported].
  @visibleForTesting
  static bool? debugIsSupportedOverride;

  /// Whether native sound playback is supported on this platform.
  static bool get isSupported =>
      debugIsSupportedOverride ?? (!kIsWeb && Platform.isAndroid);

  static final Stopwatch _clock = Stopwatch();
  static int? _lastDetentMs;
  static int? _lastTier3PlusMs;

  static const Map<String, int> _priorityTiers = {
    'detent': 1,
    'tick': 1,
    'nav': 1,
    'sheet_open': 2,
    'sheet_close': 2,
    'theme_wipe': 2,
    'log_food': 3,
    'weight_settle': 3,
    'barcode_lock': 3,
    'delete_undo': 3,
    'error_knock': 3,
    'milestone': 4,
  };

  /// Optional test hook capturing dispatched sound names deterministically.
  @visibleForTesting
  static void Function(String sound)? testHook;

  /// Resets the throttle clock, arbiter state, override, and [testHook].
  @visibleForTesting
  static void resetForTest() {
    enabled = true;
    testHook = null;
    debugIsSupportedOverride = null;
    _lastDetentMs = null;
    _lastTier3PlusMs = null;
    _clock.reset();
    _clock.start();
  }

  static int _nowMs() {
    if (!_clock.isRunning) {
      _clock.start();
    }
    return _clock.elapsedMilliseconds;
  }

  static bool get _inWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static bool get _useNativeAndroid => !kIsWeb && Platform.isAndroid;

  static Future<void> _dispatch(
    String sound, {
    double volume = 1.0,
    double rate = 1.0,
  }) async {
    if (!enabled) return;

    final nowMs = _nowMs();
    final tier = _priorityTiers[sound] ?? 1;
    final lastHigh = _lastTier3PlusMs;

    // Suppress trailing sheet_close when a commit/delete/milestone sound just fired.
    if (sound == 'sheet_close' &&
        lastHigh != null &&
        (nowMs - lastHigh) < 350) {
      return;
    }
    // Suppress duplicate tier-3 action sounds within 160ms (e.g. logFood + weightSettle).
    if (tier == 3 && lastHigh != null && (nowMs - lastHigh) < 160) {
      return;
    }

    if (tier >= 3) {
      _lastTier3PlusMs = nowMs;
    }

    final hook = testHook;
    if (hook != null) {
      hook(sound);
      return;
    }
    if (!_useNativeAndroid || _inWidgetTest) return;
    try {
      await _channel.invokeMethod<bool>('play', {
        'sound': sound,
        'volume': volume.clamp(0.0, 1.0),
        'rate': rate.clamp(0.85, 1.25),
      });
    } on MissingPluginException {
      // Ignore gracefully when running without the Android host channel.
    } on PlatformException {
      // Ignore gracefully on audio hardware/policy errors.
    } catch (_) {
      // Never disrupt UI interaction on unexpected sound failures.
    }
  }

  /// Dispatches a semantic [SiqueSound] intent.
  static Future<void> trigger(SiqueSound sound) {
    switch (sound) {
      case SiqueSound.none:
        return Future<void>.value();
      case SiqueSound.detent:
        return detent();
      case SiqueSound.tick:
        return tick();
      case SiqueSound.nav:
        return nav();
      case SiqueSound.sheetOpen:
        return sheetOpen();
      case SiqueSound.sheetClose:
        return sheetClose();
      case SiqueSound.logFood:
        return logFood();
      case SiqueSound.barcodeLock:
        return barcodeLock();
      case SiqueSound.weightSettle:
        return weightSettle();
      case SiqueSound.themeWipe:
        return themeWipe();
      case SiqueSound.deleteUndo:
        return deleteUndo();
      case SiqueSound.errorKnock:
        return errorKnock();
      case SiqueSound.milestone:
        return milestone();
    }
  }

  /// Ultra-short throttled ceramic micro-tick for slider and chart scrubbing.
  static Future<void> detent({
    double rate = 1.0,
    Duration minInterval = AppMotion.detentThrottle,
  }) async {
    if (!enabled) return;
    final nowMs = _nowMs();
    final lastMs = _lastDetentMs;
    if (lastMs != null && (nowMs - lastMs) < minInterval.inMilliseconds) {
      return;
    }
    _lastDetentMs = nowMs;
    await _dispatch('detent', rate: rate);
  }

  /// Crisp tactile tap for steppers, chips, and segmented controls.
  static Future<void> tick() => _dispatch('tick');

  /// Subtle low-mid muted glass tap for bottom navigation tab switches.
  static Future<void> nav() => _dispatch('nav');

  /// Airy upward silk brush when opening a bottom sheet.
  static Future<void> sheetOpen() => _dispatch('sheet_open');

  /// Soft downward settle when closing a bottom sheet.
  static Future<void> sheetClose() => _dispatch('sheet_close');

  /// Tactile ceramic pop when logging food.
  static Future<void> logFood() => _dispatch('log_food');

  /// Precision optical scanner double-chirp on barcode lock.
  static Future<void> barcodeLock() => _dispatch('barcode_lock');

  /// Grounded two-note harmonic settle on weight log / day complete.
  static Future<void> weightSettle() => _dispatch('weight_settle');

  /// Silky airy shimmer sweep on Dark/Light theme wipe.
  static Future<void> themeWipe() => _dispatch('theme_wipe');

  /// Muted low acoustic thud on delete or undo.
  static Future<void> deleteUndo() => _dispatch('delete_undo');

  /// Gentle muted wooden double-knock on validation/error feedback.
  static Future<void> errorKnock() => _dispatch('error_knock');

  /// Warm 3-note acoustic marimba/bell bloom for genuine milestones.
  static Future<void> milestone() => _dispatch('milestone');
}
