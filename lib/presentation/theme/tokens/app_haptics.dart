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
/// the native `com.h4rysh.sique/haptics` channel (following the system Touch
/// Feedback setting), with graceful fallback to Flutter [HapticFeedback] on
/// other platforms or if the native channel is unavailable.
class AppHaptics {
  AppHaptics._();

  static const MethodChannel _channel =
      MethodChannel('com.h4rysh.sique/haptics');
  static final Stopwatch _detentClock = Stopwatch();
  static int? _lastDetentMs;

  /// Optional test hook capturing dispatched pattern names deterministically.
  @visibleForTesting
  static void Function(String pattern)? testHook;

  /// Resets the monotonic detent throttle clock between unit tests.
  @visibleForTesting
  static void resetDetentThrottleForTest() {
    _lastDetentMs = null;
    _detentClock.reset();
    _detentClock.start();
  }

  static bool get _inWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static bool get _useNativeAndroid => !kIsWeb && Platform.isAndroid;

  static Future<void> _dispatch(
    String pattern, {
    required Future<void> Function() fallback,
  }) async {
    final hook = testHook;
    if (hook != null) {
      hook(pattern);
      return;
    }
    if (_useNativeAndroid && !_inWidgetTest) {
      try {
        await _channel.invokeMethod<bool>('play', {'pattern': pattern});
        return;
      } on MissingPluginException {
        // Fall through to stock Flutter HapticFeedback.
      } on PlatformException {
        // Fall through to stock Flutter HapticFeedback.
      } catch (_) {
        // Never disrupt UI interaction on unexpected haptic failures.
        return;
      }
    }
    try {
      await fallback();
    } catch (_) {}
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
    if (!_detentClock.isRunning) {
      _detentClock.start();
    }
    final nowMs = _detentClock.elapsedMilliseconds;
    final lastMs = _lastDetentMs;
    if (lastMs != null && (nowMs - lastMs) < minInterval.inMilliseconds) {
      return;
    }
    _lastDetentMs = nowMs;
    await _dispatch(
      'detent',
      fallback: HapticFeedback.selectionClick,
    );
  }

  /// Extremely subtle micro-tap for incremental stepper changes and selections.
  static Future<void> selectionClick() async {
    await _dispatch(
      'selection',
      fallback: HapticFeedback.selectionClick,
    );
  }

  /// Light tactile confirmation for card presses, button clicks, and chip selections.
  static Future<void> lightImpact() async {
    await _dispatch(
      'light',
      fallback: HapticFeedback.lightImpact,
    );
  }

  /// Medium tactile confirmation for modal opens, major state toggles, and sync completions.
  static Future<void> mediumImpact() async {
    await _dispatch(
      'medium',
      fallback: HapticFeedback.mediumImpact,
    );
  }

  /// Heavy tactile feedback for destructive confirmations or significant threshold events.
  static Future<void> heavyImpact() async {
    await _dispatch(
      'heavy',
      fallback: HapticFeedback.heavyImpact,
    );
  }

  /// Crisp physical snap when crossing a swipe/dismiss gesture threshold.
  static Future<void> thresholdSnap() async {
    await _dispatch(
      'thresholdSnap',
      fallback: HapticFeedback.mediumImpact,
    );
  }

  /// Distinct two-beat success completion pattern (`tick` -> `60ms` -> `click`).
  /// Skips the inter-pulse delay inside widget tests to avoid pending timers.
  static Future<void> successFeedback() async {
    await _dispatch(
      'success',
      fallback: () async {
        await HapticFeedback.lightImpact();
        if (!_inWidgetTest) {
          await Future<void>.delayed(const Duration(milliseconds: 75));
        }
        await HapticFeedback.mediumImpact();
      },
    );
  }

  /// Ascending 3-beat celebration bloom for check-in commits, 3/3 weekly
  /// challenges, and goal-weight milestones.
  static Future<void> milestoneBloom() async {
    await _dispatch(
      'milestoneBloom',
      fallback: () async {
        await HapticFeedback.lightImpact();
        if (!_inWidgetTest) {
          await Future<void>.delayed(const Duration(milliseconds: 45));
        }
        await HapticFeedback.heavyImpact();
        if (!_inWidgetTest) {
          await Future<void>.delayed(const Duration(milliseconds: 55));
        }
        await HapticFeedback.selectionClick();
      },
    );
  }

  /// Distinct cautionary double-thud for validation errors, floor hits, and
  /// destructive confirmations.
  static Future<void> warningFeedback() async {
    await _dispatch(
      'warning',
      fallback: () async {
        await HapticFeedback.heavyImpact();
        if (!_inWidgetTest) {
          await Future<void>.delayed(const Duration(milliseconds: 65));
        }
        await HapticFeedback.lightImpact();
      },
    );
  }
}
