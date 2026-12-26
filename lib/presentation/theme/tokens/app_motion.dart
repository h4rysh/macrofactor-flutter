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

  /// 0ms. Instant reduced-motion fallback.
  static const Duration instant = Duration.zero;

  /// 90ms. Pointer-down tactile compression.
  static const Duration press = Duration(milliseconds: 90);

  /// 140ms. Crisp micro-interactions, chips, toggles, and icon state swaps.
  static const Duration micro = Duration(milliseconds: 140);

  /// 180ms. Fast micro-interactions, button taps, and quick fades.
  static const Duration fast = Duration(milliseconds: 180);

  /// 120ms. Fast, crisp bottom dock tab crossfade transition.
  static const Duration tabFade = Duration(milliseconds: 120);

  /// 800ms. Minimum cooldown between replayed entrance, counter, and theme
  /// wipe animations so deliberate actions animate while rapid spam stays instant.
  static const Duration replayCooldown = Duration(milliseconds: 800);

  /// 220ms. Inline error banners, conditional rows, and AnimatedSize transitions.
  static const Duration inlineSize = Duration(milliseconds: 220);

  /// 240ms. Standard component transitions, routes, and panel switches.
  static const Duration normal = Duration(milliseconds: 240);

  /// 340ms. Primary data visualizations (macro bars, rings, 7-day bars).
  static const Duration data = Duration(milliseconds: 340);

  // ===========================================================================
  // Specialized Component Durations
  // ===========================================================================

  /// 100ms. Tactile pressed state dwell reference on quick taps.
  static const Duration tactileDwell = Duration(milliseconds: 100);

  /// 340ms. Standardized horizontal bar progression fill animation.
  static const Duration barFill = data;

  /// 480ms. Count-up / count-down numerical interpolation duration.
  static const Duration countUp = Duration(milliseconds: 480);

  /// 1400ms. Standardized skeleton shimmer sweep duration.
  static const Duration shimmer = Duration(milliseconds: 1400);

  // ===========================================================================
  // Stitch v2 Choreography Durations
  // ===========================================================================

  /// 340ms. Card reveal entrance duration (first-visit & tab re-entry).
  static const Duration cardReveal = Duration(milliseconds: 340);

  /// 55ms. Stagger interval between sibling card reveals.
  static const Duration cardStagger = Duration(milliseconds: 55);

  /// 580ms. Semicircular calorie arc sweep duration.
  static const Duration arcDraw = Duration(milliseconds: 580);

  /// 340ms. Weekly challenge ring fill animation.
  static const Duration ringFill = data;

  /// 600ms. Sparkline stroke-draw animation.
  static const Duration sparklineDraw = Duration(milliseconds: 600);

  /// 340ms. Vertical calorie split bar growth animation.
  static const Duration barGrow = data;

  /// 500ms. Horizontal goal progress fill animation.
  static const Duration progressFill = Duration(milliseconds: 500);

  /// 300ms. Bottom sheet slide-up entrance.
  static const Duration sheetOpen = Duration(milliseconds: 300);

  /// 220ms. Bottom sheet slide-down dismiss.
  static const Duration sheetClose = Duration(milliseconds: 220);

  /// 180ms. Tactile number tick scale bounce.
  static const Duration numberTick = Duration(milliseconds: 180);

  /// 32ms. Shared monotonic throttle for haptic & audio slider/ruler detents.
  static const Duration detentThrottle = Duration(milliseconds: 32);

  /// 340ms. Rolling digit odometer transition duration.
  static const Duration digitRoll = Duration(milliseconds: 340);

  /// 280ms. Vector checkmark stroke-draw duration.
  static const Duration checkmarkDraw = Duration(milliseconds: 280);

  /// 2400ms. Ambient breathing pulse dot cycle.
  static const Duration pulseCycle = Duration(milliseconds: 2400);

  /// 12s. Welcome logo outer orbit rotation cycle.
  static const Duration orbitCycle = Duration(seconds: 12);

  // ===========================================================================
  // Standard Animation Curves
  // ===========================================================================

  /// Monotonic deceleration for opacity, bars, text, routes, and layout shifts.
  static const Curve easeOut = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Smooth bidirectional curve for morphs and sweeps.
  static const Curve easeInOut = Cubic(0.4, 0.0, 0.2, 1.0);

  /// Decelerated easing for quick settle on touch or dismissal.
  static const Curve decelerated = Curves.easeOutCubic;

  /// Primary ease-out alias for cards, bars, rings, and arcs.
  static const Curve stitchEaseOut = easeOut;

  /// Fluid pill & gauge sweep curve with subtle tactile overshoot.
  static const Curve fluidPill = Cubic(0.25, 1.08, 0.35, 1.0);

  /// Expressive overshoot curve for selection capsules and icon pops.
  static const Curve expressiveOvershoot = Cubic(0.22, 1.15, 0.36, 1.0);

  /// Spring pop curve for icon micro-interactions (never on live text).
  static const Curve stitchSpring = Cubic(0.34, 1.56, 0.64, 1.0);

  /// Damped spring curve alias.
  static const Curve stitchBarSpring = Cubic(0.34, 1.4, 0.64, 1.0);

  // ===========================================================================
  // Flutter Spring Physics Presets
  // ===========================================================================

  /// Crisp mechanical detent tactile press ($\zeta \approx 0.833$, minimal settle).
  static const SpringDescription tactilePress = SpringDescription(
    mass: 1.0,
    stiffness: 520.0,
    damping: 38.0,
  );

  /// Controlled celebration pop spring ($\zeta \approx 0.646$) for icons/badges only.
  static const SpringDescription badgePop = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 26.5,
  );

  /// Lively elastic pop spring for celebratory badges and FAB reveals.
  static const SpringDescription elasticPop = SpringDescription(
    mass: 1.0,
    stiffness: 360.0,
    damping: 20.0,
  );

  /// Critically damped precision spring (zero wobble) for scroll pills,
  /// row collapses, and live numerical layouts.
  static const SpringDescription precisionSpring = SpringDescription(
    mass: 1.0,
    stiffness: 580.0,
    damping: 48.0,
  );

  /// Fluid physical spring (subtle lively overshoot) for sliding capsules,
  /// plate tray morphs, chart callouts, and directional day glides.
  static const SpringDescription fluidSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 30.0,
  );

  /// Tight tolerance so `pumpAndSettle()` never stalls on microscopic spring tails.
  static const Tolerance springTolerance = Tolerance(
    distance: 0.002,
    velocity: 0.01,
  );

  /// Unified bottom sheet transition style enforced via `showSiqueSheet`.
  static const AnimationStyle sheetAnimationStyle = AnimationStyle(
    duration: sheetOpen,
    reverseDuration: sheetClose,
    curve: easeOut,
    reverseCurve: Curves.easeInCubic,
  );
}
