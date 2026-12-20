import 'package:flutter/material.dart';

/// Centralized motion tokens for the Sique Clean-Room Design System.
///
/// Standardizes animation durations, spring physics, and easing curves across
/// transitions, tactile touches, and count-up counters.
class AppMotion {
  AppMotion._();

  // ===========================================================================
  // Standard Duration Tokens
  // ===========================================================================

  /// 140ms. Crisp micro-interactions, chips, toggles, and icon state swaps.
  static const Duration micro = Duration(milliseconds: 140);

  /// 180ms. Fast micro-interactions, button taps, and quick fades.
  static const Duration fast = Duration(milliseconds: 180);

  /// 220ms. Bottom dock tab directional slide + crossfade transitions.
  static const Duration tabFade = Duration(milliseconds: 220);

  /// 220ms. Inline error banners, conditional rows, and AnimatedSize transitions.
  static const Duration inlineSize = Duration(milliseconds: 220);

  /// 240ms. List item insert/collapse choreography.
  static const Duration listItem = Duration(milliseconds: 240);

  /// 250ms. Standard component transitions, sheet expansions, and dialogs.
  static const Duration normal = Duration(milliseconds: 250);

  /// 400ms. Screen transitions, hero card staggers, and layout shifts.
  static const Duration slow = Duration(milliseconds: 400);

  // ===========================================================================
  // Specialized Component Durations
  // ===========================================================================

  /// 100ms. Tactile pressed state dwell reference on quick taps (SiqueBouncy).
  static const Duration tactileDwell = Duration(milliseconds: 100);

  /// 520ms. Standardized horizontal bar progression fill animation.
  static const Duration barFill = Duration(milliseconds: 520);

  /// 520ms. Macro bar progression fill animation.
  static const Duration macroBar = Duration(milliseconds: 520);

  /// 480ms. Count-up / count-down numerical interpolation duration.
  static const Duration countUp = Duration(milliseconds: 480);

  /// 1400ms. Standardized skeleton shimmer sweep duration.
  static const Duration shimmer = Duration(milliseconds: 1400);

  // ===========================================================================
  // Stitch v2 Choreography Durations (Crisp & Alive + Staggered Wave)
  // ===========================================================================

  /// 240ms. Card reveal entrance duration (first-visit & tab re-entry).
  static const Duration cardReveal = Duration(milliseconds: 240);

  /// 35ms. Stagger interval between sibling card reveals.
  static const Duration cardStagger = Duration(milliseconds: 35);

  /// 580ms. Semicircular calorie arc sweep duration.
  static const Duration arcDraw = Duration(milliseconds: 580);

  /// 520ms. Weekly challenge ring fill animation.
  static const Duration ringFill = Duration(milliseconds: 520);

  /// 600ms. Sparkline stroke-draw animation.
  static const Duration sparklineDraw = Duration(milliseconds: 600);

  /// 480ms. Vertical calorie split bar growth animation.
  static const Duration barGrow = Duration(milliseconds: 480);

  /// 500ms. Horizontal goal progress fill animation.
  static const Duration progressFill = Duration(milliseconds: 500);

  /// 360ms. Bottom sheet slide-up entrance.
  static const Duration sheetOpen = Duration(milliseconds: 360);

  /// 240ms. Bottom sheet slide-down dismiss.
  static const Duration sheetClose = Duration(milliseconds: 240);

  /// 360ms. Legacy alias for bottom sheet slide-up entrance.
  static const Duration sheetSlide = sheetOpen;

  /// 180ms. Tactile number tick scale bounce.
  static const Duration numberTick = Duration(milliseconds: 180);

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

  // ===========================================================================
  // Flutter Spring Physics Presets
  // ===========================================================================

  /// Lively spring tactile press with subtle overshoot bounce on release.
  static const SpringDescription tactilePress = SpringDescription(
    mass: 1.0,
    stiffness: 480.0,
    damping: 22.0,
  );

  /// Subtle ~6% overshoot pop spring for `+ -> ✓ -> 2×` badges and checkmarks.
  static const SpringDescription badgePop = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 19.0,
  );

  /// Bouncy modal/drawer settle spring.
  static const SpringDescription sheetSettle = SpringDescription(
    mass: 1.0,
    stiffness: 300.0,
    damping: 24.0,
  );

  /// Tight tolerance so `pumpAndSettle()` never stalls on microscopic spring tails.
  static const Tolerance springTolerance = Tolerance(
    distance: 0.002,
    velocity: 0.01,
  );

  /// Unified bottom sheet transition style enforced via `showSiqueSheet`.
  ///
  /// `reverseCurve` is evaluated directly as `t: 1.0 -> 0.0` (not flipped),
  /// so `Curves.easeInCubic` starts dismissing quickly and settles gently.
  static const AnimationStyle sheetAnimationStyle = AnimationStyle(
    duration: sheetOpen,
    reverseDuration: sheetClose,
    curve: stitchSheet,
    reverseCurve: Curves.easeInCubic,
  );
}
