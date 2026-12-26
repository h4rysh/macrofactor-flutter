import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Semantic sound intent for Sique's Precision Tactile Instrument audio layer.
enum SiqueSound {
  none,
  detent,
  tick,
  nav,
  sheetOpen,
  sheetClose,
  logFood,
  waterDrop,
  barcodeLock,
  weightSettle,
  themeWipe,
  deleteUndo,
  errorKnock,
  milestone,
}

/// Centralized low-latency sound effects coordinator mirroring [AppHaptics].
///
/// On Android, plays preloaded studio-synthesized WAV assets via native
/// `SoundPool` on `com.h4rysh.sique/sounds` (respects Silent/Vibrate modes and
/// never interrupts music/podcasts).
class AppSounds {
  AppSounds._();

  static const MethodChannel _channel =
      MethodChannel('com.h4rysh.sique/sounds');

  /// User-controlled toggle synchronized by `soundEffectsEnabledProvider`.
  static bool enabled = true;

  static final Stopwatch _detentClock = Stopwatch();
  static int? _lastDetentMs;

  /// Optional test hook capturing dispatched sound names deterministically.
  @visibleForTesting
  static void Function(String sound)? testHook;

  /// Resets the throttle clock, re-enables sounds, and clears [testHook].
  @visibleForTesting
  static void resetForTest() {
    enabled = true;
    testHook = null;
    _lastDetentMs = null;
    _detentClock.reset();
    _detentClock.start();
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
      case SiqueSound.waterDrop:
        return waterDrop();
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
    Duration minInterval = const Duration(milliseconds: 36),
  }) async {
    if (!enabled) return;
    if (!_detentClock.isRunning) {
      _detentClock.start();
    }
    final nowMs = _detentClock.elapsedMilliseconds;
    final lastMs = _lastDetentMs;
    if (lastMs != null && (nowMs - lastMs) < minInterval.inMilliseconds) {
      return;
    }
    _lastDetentMs = nowMs;
    await _dispatch('detent', volume: 0.72, rate: rate);
  }

  /// Crisp tactile tap for steppers, chips, and segmented controls.
  static Future<void> tick() => _dispatch('tick', volume: 0.78);

  /// Subtle low-mid muted glass tap for bottom navigation tab switches.
  static Future<void> nav() => _dispatch('nav', volume: 0.72);

  /// Airy upward silk brush when opening a bottom sheet.
  static Future<void> sheetOpen() => _dispatch('sheet_open', volume: 0.70);

  /// Soft downward settle when closing a bottom sheet.
  static Future<void> sheetClose() => _dispatch('sheet_close', volume: 0.65);

  /// Tactile ceramic pop when logging food.
  static Future<void> logFood() => _dispatch('log_food', volume: 0.88);

  /// Damped acoustic water droplet when logging water.
  static Future<void> waterDrop() => _dispatch('water_drop', volume: 0.85);

  /// Precision optical scanner double-chirp on barcode lock.
  static Future<void> barcodeLock() => _dispatch('barcode_lock', volume: 0.82);

  /// Grounded two-note harmonic settle on weight log / day complete.
  static Future<void> weightSettle() =>
      _dispatch('weight_settle', volume: 0.86);

  /// Silky airy shimmer sweep on Dark/Light theme wipe.
  static Future<void> themeWipe() => _dispatch('theme_wipe', volume: 0.76);

  /// Muted low acoustic thud on delete or undo.
  static Future<void> deleteUndo() => _dispatch('delete_undo', volume: 0.80);

  /// Gentle muted wooden double-knock on validation/error feedback.
  static Future<void> errorKnock() => _dispatch('error_knock', volume: 0.78);

  /// Warm 3-note acoustic marimba/bell bloom for genuine milestones.
  static Future<void> milestone() => _dispatch('milestone', volume: 0.92);
}
