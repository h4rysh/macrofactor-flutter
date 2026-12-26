import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sique/presentation/theme/tokens/app_motion.dart';

/// Semantic haptic intent owned by leaf interactive wrappers (e.g. `SiqueBouncy`,
/// `SiqueButton`, `SiqueTonalCard`) so taps never fire duplicate vibrations.
enum SiqueHaptic {
  none,
  selection,
  detent,
  light,
  medium,
  heavy,
  thresholdSnap,
  success,
  milestoneBloom,
  warning,
}

/// Centralized haptic feedback coordinator for the Sique Clean-Room Design System.
///
/// On Android, dispatches rich [VibrationEffect.Composition] primitives through
/// the native `com.h4rysh.sique/haptics` channel (following OS touch feedback
/// via `VibrationAttributes.USAGE_TOUCH`), with graceful fallback to Flutter
/// [HapticFeedback] when native playback returns `false` or is unavailable.
class AppHaptics {
  AppHaptics._();

  static const MethodChannel _channel = MethodChannel(
    'com.h4rysh.sique/haptics',
  );

  /// User-controlled toggle synchronized by `hapticsEnabledProvider`.
  static bool enabled = true;

  static final Stopwatch _detentClock = Stopwatch();
  static int? _lastDetentMs;

  static void Function(String pattern)? _testHook;

  /// Optional test hook capturing dispatched pattern names deterministically.
  @visibleForTesting
  static void Function(String pattern)? get testHook => _testHook;

  @visibleForTesting
  static set testHook(void Function(String pattern)? fn) => _testHook = fn;

  /// Whether a deterministic test hook is currently attached.
  static bool get hasTestHook => _testHook != null;

  /// Routes [pattern] to the active test hook when attached.
  static bool dispatchToTestHook(String pattern) {
    final hook = _testHook;
    if (hook == null) return false;
    hook(pattern);
    return true;
  }

  /// Resets the monotonic detent throttle clock and enables haptics for tests.
  @visibleForTesting
  static void resetDetentThrottleForTest() {
    enabled = true;
    _lastDetentMs = null;
    _detentClock.reset();
    _detentClock.start();
  }

  /// Resets enabled flag, throttle clock, and [testHook] between tests.
  @visibleForTesting
  static void resetForTest() {
    enabled = true;
    _testHook = null;
    _lastDetentMs = null;
    _detentClock.reset();
    _detentClock.start();
  }

  static bool get _inWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static bool get _useNativeAndroid => !kIsWeb && Platform.isAndroid;

  /// Maps a semantic [SiqueHaptic] intent to its native Android pattern name.
  static String? patternName(SiqueHaptic haptic) {
    switch (haptic) {
      case SiqueHaptic.none:
        return null;
      case SiqueHaptic.selection:
        return 'selection';
      case SiqueHaptic.detent:
        return 'detent';
      case SiqueHaptic.light:
        return 'light';
      case SiqueHaptic.medium:
        return 'medium';
      case SiqueHaptic.heavy:
        return 'heavy';
      case SiqueHaptic.thresholdSnap:
        return 'thresholdSnap';
      case SiqueHaptic.success:
        return 'success';
      case SiqueHaptic.milestoneBloom:
        return 'milestoneBloom';
      case SiqueHaptic.warning:
        return 'warning';
    }
  }

  /// Shared monotonic throttle gate for `detent` bursts across [AppHaptics]
  /// and `AppFeedback.playPair`.
  static bool shouldAllowDetent({
    Duration minInterval = AppMotion.detentThrottle,
  }) {
    if (!enabled) return false;
    if (!_detentClock.isRunning) {
      _detentClock.start();
    }
    final nowMs = _detentClock.elapsedMilliseconds;
    final lastMs = _lastDetentMs;
    if (lastMs != null && (nowMs - lastMs) < minInterval.inMilliseconds) {
      return false;
    }
    _lastDetentMs = nowMs;
    return true;
  }

  /// Executes the Flutter [HapticFeedback] fallback for [haptic].
  static Future<void> runFallback(SiqueHaptic haptic) async {
    if (!enabled) return;
    try {
      switch (haptic) {
        case SiqueHaptic.none:
          return;
        case SiqueHaptic.selection:
        case SiqueHaptic.detent:
          await HapticFeedback.selectionClick();
          return;
        case SiqueHaptic.light:
          await HapticFeedback.lightImpact();
          return;
        case SiqueHaptic.medium:
        case SiqueHaptic.thresholdSnap:
          await HapticFeedback.mediumImpact();
          return;
        case SiqueHaptic.heavy:
          await HapticFeedback.heavyImpact();
          return;
        case SiqueHaptic.success:
          await HapticFeedback.lightImpact();
          if (!_inWidgetTest) {
            await Future<void>.delayed(const Duration(milliseconds: 60));
          }
          await HapticFeedback.mediumImpact();
          return;
        case SiqueHaptic.milestoneBloom:
          await HapticFeedback.lightImpact();
          if (!_inWidgetTest) {
            await Future<void>.delayed(const Duration(milliseconds: 65));
          }
          await HapticFeedback.heavyImpact();
          if (!_inWidgetTest) {
            await Future<void>.delayed(const Duration(milliseconds: 70));
          }
          await HapticFeedback.selectionClick();
          return;
        case SiqueHaptic.warning:
          await HapticFeedback.heavyImpact();
          if (!_inWidgetTest) {
            await Future<void>.delayed(const Duration(milliseconds: 65));
          }
          await HapticFeedback.lightImpact();
          return;
      }
    } catch (_) {}
  }

  static Future<void> _dispatch(SiqueHaptic haptic) async {
    if (!enabled) return;
    final pattern = patternName(haptic);
    if (pattern == null) return;
    final hook = _testHook;
    if (hook != null) {
      hook(pattern);
      return;
    }
    if (_useNativeAndroid && !_inWidgetTest) {
      try {
        final played = await _channel.invokeMethod<bool>('play', {
          'pattern': pattern,
        });
        if (played == true) return;
        // Native returned false — fall through to Flutter HapticFeedback.
      } on MissingPluginException {
        // Fall through to stock Flutter HapticFeedback.
      } on PlatformException {
        // Fall through to stock Flutter HapticFeedback.
      } catch (_) {
        // Never disrupt UI interaction on unexpected haptic failures.
        return;
      }
    }
    await runFallback(haptic);
  }

  /// Dispatches a semantic [SiqueHaptic] intent.
  static Future<void> trigger(SiqueHaptic haptic) {
    switch (haptic) {
      case SiqueHaptic.none:
        return Future<void>.value();
      case SiqueHaptic.selection:
        return selectionClick();
      case SiqueHaptic.detent:
        return detent();
      case SiqueHaptic.light:
        return lightImpact();
      case SiqueHaptic.medium:
        return mediumImpact();
      case SiqueHaptic.heavy:
        return heavyImpact();
      case SiqueHaptic.thresholdSnap:
        return thresholdSnap();
      case SiqueHaptic.success:
        return successFeedback();
      case SiqueHaptic.milestoneBloom:
        return milestoneBloom();
      case SiqueHaptic.warning:
        return warningFeedback();
    }
  }

  /// Ultra-crisp mechanical detent throttled monotonically so rapid slider,
  /// chart, or hold-to-repeat scrubbing never blurs into a buzz.
  static Future<void> detent({
    Duration minInterval = AppMotion.detentThrottle,
  }) async {
    if (!shouldAllowDetent(minInterval: minInterval)) return;
    await _dispatch(SiqueHaptic.detent);
  }

  /// Crisp discrete micro-tap for incremental steppers, chips, switches, and selections.
  static Future<void> selectionClick() => _dispatch(SiqueHaptic.selection);

  /// Light tactile confirmation for card presses, button clicks, and chip selections.
  static Future<void> lightImpact() => _dispatch(SiqueHaptic.light);

  /// Medium tactile confirmation for modal opens, major state toggles, and sync completions.
  static Future<void> mediumImpact() => _dispatch(SiqueHaptic.medium);

  /// Heavy tactile feedback for destructive confirmations or significant threshold events.
  static Future<void> heavyImpact() => _dispatch(SiqueHaptic.heavy);

  /// Crisp physical snap when crossing a swipe/dismiss gesture threshold.
  static Future<void> thresholdSnap() => _dispatch(SiqueHaptic.thresholdSnap);

  /// Distinct two-beat success completion pattern (`tick` -> `60ms` -> `click`).
  /// Skips the inter-pulse delay inside widget tests to avoid pending timers.
  static Future<void> successFeedback() => _dispatch(SiqueHaptic.success);

  /// Ascending 3-beat celebration bloom (`quickRise` -> `65ms` -> `click` -> `70ms` -> `tick`)
  /// synced with `sique_milestone.wav` note onsets.
  static Future<void> milestoneBloom() => _dispatch(SiqueHaptic.milestoneBloom);

  /// Distinct cautionary double-click for validation errors, floor hits, and
  /// destructive confirmations (`click` -> `65ms` -> `click`).
  static Future<void> warningFeedback() => _dispatch(SiqueHaptic.warning);
}
