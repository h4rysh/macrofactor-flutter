import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Semantic haptic intent owned by leaf interactive wrappers (e.g. `SiqueBouncy`,
/// `SiqueButton`, `SiqueTonalCard`) so taps never fire duplicate vibrations.
enum SiqueHaptic {
  none,
  selection,
  light,
  medium,
  heavy,
  success,
  warning,
}

/// Centralized haptic feedback coordinator for the Sique Clean-Room Design System.
///
/// Wraps native platform haptics with defensive error handling so haptic failures
/// never interrupt UI interactions or crash headless test harnesses.
class AppHaptics {
  AppHaptics._();

  static bool get _inWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  /// Dispatches a semantic [SiqueHaptic] intent.
  static Future<void> trigger(SiqueHaptic haptic) {
    switch (haptic) {
      case SiqueHaptic.none:
        return Future<void>.value();
      case SiqueHaptic.selection:
        return selectionClick();
      case SiqueHaptic.light:
        return lightImpact();
      case SiqueHaptic.medium:
        return mediumImpact();
      case SiqueHaptic.heavy:
        return heavyImpact();
      case SiqueHaptic.success:
        return successFeedback();
      case SiqueHaptic.warning:
        return warningFeedback();
    }
  }

  /// Extremely subtle micro-tap for incremental stepper changes and sliders.
  static Future<void> selectionClick() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  /// Light tactile confirmation for card presses, button clicks, and chip selections.
  static Future<void> lightImpact() async {
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// Medium tactile confirmation for modal opens, major state toggles, and sync completions.
  static Future<void> mediumImpact() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Heavy tactile feedback for destructive confirmations or significant threshold events.
  static Future<void> heavyImpact() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Distinct two-beat success completion pattern (`light` -> `75ms` -> `medium`).
  /// Skips the inter-pulse delay inside widget tests to avoid pending timers.
  static Future<void> successFeedback() async {
    try {
      await HapticFeedback.lightImpact();
      if (!_inWidgetTest) {
        await Future<void>.delayed(const Duration(milliseconds: 75));
      }
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Distinct cautionary double-thud (`heavy` -> `65ms` -> `light`) for
  /// validation errors, floor hits, and destructive confirmations.
  static Future<void> warningFeedback() async {
    try {
      await HapticFeedback.heavyImpact();
      if (!_inWidgetTest) {
        await Future<void>.delayed(const Duration(milliseconds: 65));
      }
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }
}
