import 'package:flutter/material.dart';

/// Centralized motion tokens for the Sique Clean-Room Design System.
///
/// Standardizes animation durations and easing curves across transitions,
/// tactile touches, and count-up counters.
class AppMotion {
  AppMotion._();

  // ===========================================================================
  // Standard Duration Tokens
  // ===========================================================================

  /// 150ms. Fast micro-interactions, button taps, and quick fades.
  static const Duration fast = Duration(milliseconds: 150);

  /// 250ms. Standard component transitions, sheet expansions, and dialogs.
  static const Duration normal = Duration(milliseconds: 250);

  /// 400ms. Screen transitions, hero card staggers, and layout shifts.
  static const Duration slow = Duration(milliseconds: 400);

  // ===========================================================================
  // Specialized Component Durations
  // ===========================================================================

  /// 80–100ms. Tactile pressed state dwell time on quick taps (SiqueBouncy).
  static const Duration tactileDwell = Duration(milliseconds: 100);

  /// 650ms. Macro bar progression fill animation.
  static const Duration macroBar = Duration(milliseconds: 650);

  /// 750ms. Count-up numerical animation duration.
  static const Duration countUp = Duration(milliseconds: 750);

  /// 1400ms. Standardized skeleton shimmer sweep duration.
  static const Duration shimmer = Duration(milliseconds: 1400);

  // ===========================================================================
  // Stitch v2 Choreography Durations
  // ===========================================================================

  /// 480ms. Card reveal stagger duration.
  static const Duration cardReveal = Duration(milliseconds: 480);

  /// 950ms. Semicircular calorie arc sweep duration.
  static const Duration arcDraw = Duration(milliseconds: 950);

  /// 900ms. Weekly challenge ring fill animation.
  static const Duration ringFill = Duration(milliseconds: 900);

  /// 900ms. Sparkline stroke-draw animation.
  static const Duration sparklineDraw = Duration(milliseconds: 900);

  /// 650ms. Vertical calorie split bar growth animation.
  static const Duration barGrow = Duration(milliseconds: 650);

  /// 800ms. Horizontal goal progress fill animation.
  static const Duration progressFill = Duration(milliseconds: 800);

  /// 420ms. Bottom sheet slide-up entrance.
  static const Duration sheetSlide = Duration(milliseconds: 420);

  /// 220ms. Tactile number tick scale bounce.
  static const Duration numberTick = Duration(milliseconds: 220);

  /// 2400ms. Ambient breathing pulse dot cycle.
  static const Duration pulseCycle = Duration(milliseconds: 2400);

  /// 12s. Welcome logo outer orbit rotation cycle.
  static const Duration orbitCycle = Duration(seconds: 12);

  // ===========================================================================
  // Standard Animation Curves
  // ===========================================================================

  /// Standard natural acceleration and deceleration.
  static const Curve standard = Curves.easeInOutCubicEmphasized;

  /// Emphasized entrance easing with smooth deceleration.
  static const Curve emphasized = Curves.easeInOutCubic;

  /// Decelerated easing for quick settle on touch or dismissal.
  static const Curve decelerated = Curves.easeOutCubic;

  /// Stitch v2 primary ease-out curve for cards, bars, rings, and arcs.
  static const Curve stitchEaseOut = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Stitch v2 spring pop curve for pill/check/tick micro-interactions.
  static const Curve stitchSpring = Cubic(0.34, 1.56, 0.64, 1.0);

  /// Stitch v2 damped spring for bar growth and bento pop-ins.
  static const Curve stitchBarSpring = Cubic(0.34, 1.4, 0.64, 1.0);

  /// Stitch v2 sheet slide-up deceleration curve.
  static const Curve stitchSheet = Cubic(0.32, 0.72, 0.0, 1.0);
}
