# Sique — Spatial OS 4-Wave Motion Overhaul Design

**Date:** 2026-12-25
**App:** Sique (`com.h4rysh.sique`, Flutter/Android, baseline `v5.1.1+52`)
**Status:** Approved

---

## 1. Intent & The Why

The circular theme-changing wipe in `lib/presentation/widgets/sique_theme_wipe.dart` (`SiqueThemeWipeHost`) stands out because it is the only transition in Sique that **starts at the user's fingertip**, **transforms the entire viewport in one continuous physical motion**, and **never blocks input** (`IgnorePointer` + frame-0 start).

By contrast, most other transitions feel detached:
- Screen pushes (`SiquePageRoute.push`) use a generic `16px` slide + fade rather than expanding from the card or button tapped.
- Bottom sheets (`showSiqueSheet`) slide over a flat, unresponsive background instead of creating spatial depth.
- Logging food, scrubbing charts, and adjusting weight update cleanly but lack strong physical cause-and-effect between the gesture and the visual response.

This design brings the same origin-anchored, zero-delay physical DNA across **four dimensions** requested by the user:
1. **Spatial continuity & physical morphs** from the exact tap point.
2. **Hero full-screen moments** for earned rituals (onboarding completion, weekly check-in calibration).
3. **Fluid physical responsiveness everywhere** (3D sheet recession, vernier ruler physics, spring-tracked charts, elastic pull-to-sync).
4. **Playful, restrained milestone delight** (theme-tokenized Lottie animations, geometric bursts, native haptic blooms).

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- **Zero new dependencies, zero APK bloat:** Built strictly with pure Flutter (`ClipPath`, `CustomPainter`, `PageRoute`, `AnimationController`, `SpringSimulation`), native Android haptics (`AppHaptics`), and the already-bundled `lottie: ^3.3.1`.
- **Expressive yet 100% interruptible:** Bold visible motion (`240–480ms`) with `0ms` startup delay. Every transition and sheet can be tapped through, reversed, or dismissed mid-flight so fast daily logging never waits.
- **Cohesive across the whole app:** Shared hosts (`SiqueSheetDepthHost`, `SiqueCircularRevealHost`, `SiqueContainerRoute`) upgrade existing screens and all `showSiqueSheet` callers without ad-hoc per-screen hacks.
- **Accessibility & test safety:** Every new animation honors `MediaQuery.disableAnimationsOf(context)` (collapsing to `Duration.zero` / static states) and stays safe in headless `flutter test` (`pumpAndSettle()` never stalls).

### Non-Goals
- Redesigning screen layouts, navigation structure, or information architecture.
- Adding Rive, physics engines, GLSL shader pipelines, or any third-party motion packages.
- Modifying domain math (`ExpenditureKalmanV5`, `WeightTrendV2`, coaching algorithms), SQLite schema, or Firestore sync logic.
- Modifying `WeightTrendCard`'s empty state copy or layout.

### Anti-Goals
- Adding delays before a user can tap the next control.
- `Timer`-based stagger sequences (use a single `AnimationController` + `Interval` so `TickerMode` and interrupts behave cleanly).
- Non-interruptible modals or splash-style blockers during everyday logging.
- Persistent colored neon `BoxShadow` glows on cards that violate Matte Obsidian `DESIGN.md` restraint.
- `Cupertino*` widgets, `// ignore:` analyzer suppressions, or widget-test timeouts / `RenderFlex` overflows.

---

## 3. Constraints & Motion Contract

### Three-Layer Aesthetic Assignment
To prevent visual noise, each motion flavor owns one clear layer:

| Layer | Aesthetic Flavor | Concrete Behaviors |
|---|---|---|
| **Navigation, Chrome & Sheets** | **Precision Optical & Physical** | Origin-anchored container morphs, 3D backdrop recession behind sheets, vernier ruler tick physics, fluid dock capsule |
| **Live Data & Logging Feedback** | **Fluid Kinetic & Luminous** | Specular light sheen sweep on calorie arc, coral energy impulse on log, spring macro/bar fills, spring-tracked chart crosshairs, elastic pull-to-sync |
| **Milestones, Rituals & Empty States** | **Playful & Illustrated** | Generalized circular wave reveals for earned rituals, theme-tokenized `SiqueLottie` animations, geometric confetti bursts + `AppHaptics.milestoneBloom()` |

### Timing, Physics & Accessibility Contract
- **Duration range:** `240–480ms` for visible transitions, `AppMotion.press` (`90ms`) for tactile down-press, `AppMotion.replayCooldown` (`800ms`) where re-entry/trigger replays are cooldown-gated.
- **Startup delay:** `0ms`. Motion begins on frame 0 from the triggering gesture.
- **Overlay hit-testing:** All purely visual overlay layers (snapshot reveals, sparkles, confetti, specular sheens) are wrapped in `IgnorePointer`.
- **Reduced motion:** Check `MediaQuery.disableAnimationsOf(context)` (and `maybeDisableAnimationsOf` above `MaterialApp`). Fall back immediately to instant state changes / `Duration.zero` / static icon fallbacks.
- **Headless widget tests:** Guard continuous loops, snapshot `toImage()` captures, and particle bursts against `WidgetsBinding.instance.runtimeType.toString().contains('Test')` where needed (matching `SiqueThemeWipeHost` and `SiqueLottie`).
- **Design tokens:** Matte Obsidian (`#09090B` canvas / `#1A1A1E` surface / `#28282D` elevated) & Pure Paper light tokens from `SiqueColors`, single Vitality Coral accent (`#FF375F` dark / `#C4163C` light), `Inter` with `FontFeature.tabularFigures()` on live metrics.

---

## 4. Approaches Considered & Selection

| Approach | Summary | Trade-offs | Decision |
|---|---|---|---|
| **A — Shared-Surface & Physical Instrument Engine ("Spatial OS")** | Build 5 reusable foundational primitives (`SiqueSheetDepthHost`, `SiqueContainerRoute`, `SiqueWeightRuler`, `SiquePullToSync`, generalized `SiqueCircularRevealHost`), then wire tactile instruments, kinetic logging, and rituals across 4 testable waves. | Slightly more foundation plumbing in Wave 1 before the flashiest instruments land, in exchange for cohesive physical feel across *every* screen and sheet at locked 60/120fps with zero new packages. | **Selected** |
| **B — GLSL Shader & Fluid Physics ("Luminous Lab")** | Add Impeller `FragmentShader`s (`shaders/*.frag`) for liquid macro fills, optical wave refraction, and animated mesh glows alongside Approach A's primitives. | High GPU/battery draw on mid-range Android, extra Skia/test fallback paths, and risk of clashing with Matte Obsidian restraint. | Not selected |
| **C — Screen-by-Screen Set Pieces ("Bespoke Choreography")** | Skip global hosts and hand-craft 6–8 standalone hero animations on top screens only. | Fastest individual demos, but ~15 other sheets and routes stay stock Material, creating an uneven feel. | Not selected |

---

## 5. Detailed 4-Wave Architecture

### Wave 1 — Spatial Chrome & 3D Depth

#### 1.1 Global 3D Sheet Recession (`SiqueSheetDepthHost`)
- **Files:**
  - New: `lib/presentation/widgets/sique_sheet_depth_host.dart`
  - Modify: `lib/presentation/widgets/sique_sheet_helper.dart`
  - Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart` (wrap root `Scaffold` body + dock inside `SiqueSheetDepthHost`)
  - Modify: `lib/presentation/widgets/sique_page_route.dart` & `lib/presentation/widgets/sique_container_route.dart` (wrap pushed route content in `SiqueSheetDepthHost` so sheets opened from pushed screens also recess the route behind them)
  - Modify: `lib/main.dart` (provide a single `SiqueSheetDepthController` above `MaterialApp` via `SiqueSheetDepthScope` — do **not** wrap `MaterialApp.builder`'s `Navigator` child directly, or the open `ModalBottomSheetRoute` would scale/round/dim along with the page)
- **Design:**
  - `SiqueSheetDepthController` (provided above `MaterialApp` via `SiqueSheetDepthScope`) tracks active sheet routes (`Map<Object, Animation<double>>` keyed by a unique token per sheet call) and exposes a `ValueNotifier<double>` whose value is the **maximum** progress (`0.0..1.0`) among currently open sheets. This makes nested sheets (e.g., `QuickActionsSheet` → `WeightLogModal` or `QuickAddMacrosSheet`) stack-safe with no jump when the inner sheet opens or closes.
  - Because `SiqueSheetDepthHost` sits *inside* each route (around `ScaffoldWithNavBar` and around each `SiquePageRoute` / `SiqueContainerRoute` child), every pushed `ModalBottomSheetRoute` renders on the `Navigator` layer **above** the recessed host — staying full-scale, sharp, and undimmed while the underlying page and floating dock recess cleanly behind it.
  - `showSiqueSheet` instantiates and pushes `ModalBottomSheetRoute<T>` directly (rather than calling `showModalBottomSheet()`) so it can attach directly to `route.animation` for 1:1 interactive drag tracking, and unregisters the depth token inside `route.completed.whenComplete(...)` (plus an optional `immediateReset` / `unregister(token, immediate: true)` path) so both normal pops and `Navigator.removeRoute` clean up cleanly.
  - `SiqueSheetDepthHost` wraps its child in a `RepaintBoundary` and, whenever `progress > 0.001`, paints an **opaque backdrop** (`Colors.black` in dark mode, `sc.background` in light mode) behind the scaled/clipped child so sheets opened over a pushed `SiquePageRoute` / `SiqueContainerRoute` never let the previous route peek through the `0.945`-scaled edges or `24px` corners. It applies:
    - `scale`: `1.0 → 0.945`
    - top corner radius: `0.0 → 24.0` (`ClipRRect` applied **only** while `progress > 0.001` so idle frames pay zero clipping cost)
    - subtle top scrim dim (`Colors.black` alpha `0.0 → 0.18` in dark, `0.0 → 0.08` in light)
    - slight vertical shift (`0.0 → 10.0px`) so the recessed screen sits cleanly under the status bar.
  - **Reduced motion / test safety:** When `disableAnimations` is true, `progress` stays `0.0` (no transform or clip).
  - **Reach:** Immediately upgrades all 22+ existing `showSiqueSheet` call sites with zero `useRootNavigator` changes.

#### 1.2 Origin-Anchored Container Morphs (`SiqueContainerRoute`)
- **Files:**
  - New: `lib/presentation/widgets/sique_container_route.dart`
  - Modify: `lib/presentation/screens/dashboard_screen.dart` (`+ Log Food` CTA, `ExpenditureCard`, `WeightTrendCard`)
  - Modify: `lib/presentation/screens/food_log_screen.dart` (search trigger)
  - Modify: `lib/presentation/widgets/profile_avatar_button.dart` (→ `AccountProfileScreen`)
- **Design:**
  - `SiqueContainerRoute<T>` extends `PageRouteBuilder<T>` accepting:
    - `required WidgetBuilder builder`
    - `Rect? sourceRect` (captured via `SiqueContainerRoute.rectOf(BuildContext context)` using `RenderBox.localToGlobal`)
    - `BorderRadius sourceBorderRadius` (default `BorderRadius.circular(16)`)
    - `Color? sourceColor`
  - Forward (`340ms`, `AppMotion.stitchEaseOut`) & reverse (`260ms`, `Curves.easeInOutCubic`) interpolate the container rect from `sourceRect` to the full viewport, blending `sourceBorderRadius → BorderRadius.zero`, fading in the destination screen cleanly, and using `IgnorePointer` on the transitioning chrome overlay while keeping the route interruptible on pop.
  - Graceful fallback: if `sourceRect == null` or `MediaQuery.disableAnimationsOf(context)` is true, behaves identically to `SiquePageRoute.push`.
  - **Wired entry points:**
    - Dashboard `+ Log Food` CTA & Food Log Search / empty-state trigger → `FoodSearchScreen.route(sourceRect: ...)`
    - Dashboard `ExpenditureCard` & populated `WeightTrendCard` → full-screen `MetabolicAnalyticsSheet.route(sourceRect: ...)` (locked decision: full-screen `SiqueContainerRoute` with back button and no grabber; `MetabolicAnalyticsSheet.show(context)` remains intact for backward compatibility & tests; empty `WeightTrendCard` keeps `onLogWeightTap` untouched)
    - `ProfileAvatarButton` → `AccountProfileScreen`

#### 1.3 Center `+` FAB Radial Bloom → `QuickActionsSheet`
- **Files:**
  - Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart`
  - Modify: `lib/presentation/screens/quick_actions_sheet.dart`
- **Design:**
  - Keep existing `+ → ×` rotation (`turns: 0.125`) and scale pulse on `center_action_fab`.
  - Capture the FAB's global center `Offset` and pass it into `QuickActionsSheet.show(context, origin: fabOrigin)`.
  - Replace/upgrade the sheet's entry choreography with a **single `AnimationController` (`360ms`) + `Interval` windows** (`35ms` stagger across the 2+3 obsidian bento tiles, no `Timer`). Each tile translates gently upward/outward from the FAB's horizontal/vertical bias while scaling `0.86 → 1.0` and fading in (`AppMotion.expressiveOvershoot` for position/scale, `AppMotion.easeOut` for opacity).
  - Fully interruptible: tapping any tile while blooming immediately triggers that action.

#### 1.4 Floating Dock Fluid Morph & Bespoke Icon Choreography
- **Files:**
  - Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart`
- **Design:**
  - Keep the per-tab capsule pill inside `_buildNavItem` (avoiding collision with the fixed `56dp` center `+` FAB slot at index 2).
  - Upgrade the active pill transition to a snappy spring/overshoot curve (`AppMotion.fluidPill`) and add **tight, crisp** bespoke micro-choreography per tab icon via `SiqueMorphIcon` (outlined → filled swap + subtle restrained transform so the nav bar stays precision-instrument crisp rather than playful):
    - `Dashboard`: subtle scale pop (`1.0 → 1.08`)
    - `Food Log`: tight `±4°` (`0.011` turns) tilt-pop
    - `Strategy`: restrained `12°` (`0.033` turns) hub rotation tick
    - `More`: clean scale pop (`1.0 → 1.06`) with no persistent horizontal offset

---

### Wave 2 — Tactile Physical Instruments

#### 2.1 `SiqueWeightRuler` Precision Vernier Dial
- **Files:**
  - New: `lib/presentation/widgets/sique_weight_ruler.dart`
  - Modify: `lib/presentation/screens/weight_log_modal.dart`
- **Design:**
  - Horizontal momentum-scrolling `CustomPainter` ruler rendered inside a `RepaintBoundary`, positioned directly beneath the numeric weight display in `WeightLogModal`.
  - Preserves the existing tap-to-type numeric field and `-0.1` / `+0.1` fine stepper buttons; all three stay **bidirectionally synchronized** without feedback loops (guard updates with an `_isSyncingFromController` / `_isSyncingFromText` flag).
  - **Ticks & Labels:** Supports both `kg` (`20.0–350.0`) and `lbs` (`44.1–771.6`):
    - `0.1` minor tick (short, `sc.textMuted` subtle alpha)
    - `0.5` medium tick (mid-height, `sc.textSecondary`)
    - `1.0` major tick (tall, `sc.textPrimary` + tabular numeric label)
    - Fixed center **Vitality Coral** hairline indicator needle (`sc.accent`) with subtle edge-fade gradients masking left/right ends into `sc.cardSurface`.
  - **Physics & Haptics:**
    - Uses `ScrollController` + `ClampingScrollPhysics` / custom `FixedExtent`/snap settle logic so dragging glides smoothly with momentum and magnetically settles on the nearest `0.1` increment.
    - Fires `AppHaptics.detent()` on each `0.1` tick crossing and `AppHaptics.thresholdSnap()` on each `1.0` whole-unit crossing (deduplicated by rounded tenth/integer index).
    - Live trend weight preview updates smoothly as the ruler scrolls.
  - **Accessibility:** Exposes a `Semantics` slider value with `increasedValue` / `decreasedValue` adjustments (`±0.1`).

#### 2.2 Interactive `MacroGaugeRing` (Specular Sheen & Tap-to-Flip)
- **Files:**
  - Modify: `lib/presentation/widgets/macro_gauge_ring.dart`
- **Design:**
  - **Specular Light Sheen:** Add a `LinearGradient` highlight band swept smoothly along the active calorie arc path inside `_AnimatedRingPainter` whenever calories increase (driven by `_tipPulseController`, `420ms`, `RepaintBoundary` isolated). Strictly restrained to the arc stroke itself — no card glow.
  - **Tap-to-Toggle Focal Readout:** Tapping the center numeric readout toggles between **Remaining** (`1,420 left`) and **Consumed** (`780 consumed`) with a crisp vertical slide/roll + `SiqueRollingDigits` transition and `AppHaptics.selectionClick()`, without hijacking the outer card's `onTap` detail action. *(Builder-check call)* Store `_showConsumed` in local widget `State` (persists across date switches while mounted, not persisted to SQLite/settings) and give the center readout its own focusable `Semantics(button: true, hint: 'Double tap to switch between remaining and consumed calories')` instead of hiding it under `excludeSemantics: true`, preserving the outer card's detail action and `Tooltip`.

#### 2.3 Elastic Pull-to-Sync Header (`SiquePullToSync`)
- **Files:**
  - New: `lib/presentation/widgets/sique_pull_to_sync.dart`
  - Modify: `lib/presentation/screens/dashboard_screen.dart`
- **Design:**
  - Replaces the stock Material `RefreshIndicator` on `DashboardScreen`.
  - Listens to vertical overscroll metrics (`OverscrollNotification` / `ScrollUpdateNotification`) on the primary scroll view.
  - Renders a compact obsidian capsule indicator (`sc.cardElevated`, `sc.cardBorder`) that stretches organically as pull distance approaches the trigger threshold (`72dp`).
  - Draws a circular Vitality Coral progress arc filling `0% → 100%` with pull distance; fires `AppHaptics.thresholdSnap()` once when crossing threshold lock; transitions smoothly into a clean circular stroke spinner while `healthConnectSyncProvider.notifier.syncNow()` executes, then collapses cleanly (`AppMotion.inlineSize`).
  - Falls back gracefully to a static indicator when `disableAnimations` is true.

---

### Wave 3 — Kinetic Food Logging & Live Data

#### 3.1 Log-to-Gauge Energy Impulse & Arrival Highlight
- **Files:**
  - Modify: `lib/presentation/providers/food_log_providers.dart` (add ephemeral `lastLoggedEntryIdsProvider`)
  - Modify: `lib/presentation/screens/plate_serving_sheet.dart` & `lib/presentation/widgets/food/staging_plate_sheet.dart` (record newly inserted entry IDs)
  - Modify: `lib/presentation/widgets/timeline_food_card.dart` (one-shot arrival highlight)
  - Modify: `lib/presentation/widgets/nutrition_summary_banner.dart` (synchronized bar/digit impulse)
- **Design:**
  - *(Builder-check call)* When a food entry (or staged plate batch) is logged, store its row ID(s) in an ephemeral `StateProvider<Map<int, DateTime>>` (`lastLoggedEntryIdsProvider`, mapping entry ID → `clockProvider()` timestamp) instead of a raw `Set<int>`. **On every write, prune any entries older than `6 seconds`** so the map never grows unbounded across a long session.
  - When `TimelineFoodCard` mounts with its `entry.id` present **and** `now.difference(loggedAt) <= const Duration(seconds: 6)`, it plays a one-shot `380ms` hairline Vitality Coral edge sheen sweep + `SiqueAnimatedRow` gentle expand, then removes its ID on animation completion. Entries logged earlier on another tab or scrolled off-screen past the 6-second window never replay unexpectedly (zero widget `Timer`s needed).
  - `MacroGaugeRing` and `NutritionSummaryBanner` react immediately via existing animated sweeps, rolling digits, and Wave 2's specular sheen.

#### 3.2 Spring-Tracked Interactive Charts
- **Files:**
  - Modify: `lib/presentation/widgets/charts/metabolic_series_chart.dart`
  - Modify: `lib/presentation/widgets/weight_trend_card.dart`
  - Modify: `lib/presentation/widgets/expenditure_card.dart`
- **Design:**
  - Upgrade the scrub crosshair vertical hairline, floating callout pill, and active vertex ring halo in `MetabolicSeriesChart` from hard snapping per index to **damped spring / smooth lerp interpolation** (`AnimationController` driven by finger scrub targets) so dragging across points glides like a precision instrument while keeping `AppHaptics.detent()` on index changes.
  - Maintain exact `SemanticsService.sendAnnouncement` behavior and zero scrub delay on initial touch.

#### 3.3 Fluid Day-Carousel & Slider Tactility
- **Files:**
  - Modify: `lib/presentation/widgets/date_carousel_ribbon.dart`
  - Modify: `lib/presentation/screens/profile_targets/calorie_target_card.dart`
  - Modify: `lib/presentation/screens/expenditure_settings_screen.dart`
- **Design:**
  - Animate the active date pill in `DateCarouselRibbon` with a spring-eased glide/scale transition when jumping between dates.
  - Add subtle elastic thumb scale feedback and deduplicated `AppHaptics.detent()` step ticks during continuous slider drags in `CalorieTargetCard` and `ExpenditureSettingsScreen` (leaving `onChangeEnd` persistence intact).

---

### Wave 4 — Full-Screen Wave Rituals & Illustrated Delight

#### 4.1 Generalized `SiqueCircularRevealHost`
- **Files:**
  - Modify: `lib/presentation/widgets/sique_theme_wipe.dart` (keep `SiqueThemeWipeHost` & `triggerWipe` backward-compatible; add `triggerReveal`)
  - Modify: `lib/presentation/widgets/onboarding/card_07_save_strategy.dart` / `lib/presentation/screens/onboarding/onboarding_flow_screen.dart`
  - Modify: `lib/presentation/widgets/strategy/checkin_review_sheet.dart`
- **Design:**
  - Generalize `triggerWipe` into `triggerReveal({required Offset? origin, required VoidCallback onCommit, Color? edgeTintColor, Duration duration = const Duration(milliseconds: 460)})`.
  - When `edgeTintColor` is provided, draw a crisp thin (`1.5–2.0dp`) anti-aliased ring stroke along the expanding cutout perimeter so the reveal feels intentional and luminous without washing out Matte Obsidian surfaces.
  - **Two earned ritual triggers:**
    1. **Onboarding Finish Bloom:** Captures the final onboarding card and blooms the live `ScaffoldWithNavBar` / Dashboard outward from the "Start Tracking" button's global center.
    2. **Weekly Check-in Calibration Wave:** *(Builder-check call)* On tapping "Accept & Update Program" in `CheckinReviewSheet`, capture both the full-viewport snapshot (origin = Accept CTA center) **and `ScaffoldMessenger.of(context)` before dismissing the sheet** so `onComplete` never touches a deactivated `BuildContext`. Inside `onCommit`, call `applyCheckInV2(rec)`, immediately clear that sheet's entry from `SiqueSheetDepthController` (`unregister(token, immediate: true)` so `StrategyScreen` returns straight to full `1.0` scale), and dismiss the sheet via `Navigator.of(context).removeRoute(ModalRoute.of(context)!)` (not `pop()`, so no reverse exit-slide races the circular reveal). The Vitality Coral-edged circular reveal sweeps outward into the live, full-scale `StrategyScreen`, paired with `AppHaptics.milestoneBloom()`; the confirmation snackbar fires via the captured `ScaffoldMessengerState` inside `onComplete`.

#### 4.2 Theme-Tokenized Illustrated Lottie & Milestone Moments
- **Files:**
  - Audit/upgrade: `assets/lottie/checkin_calibrated.json`, `assets/lottie/goal_milestone_trophy.json`, `assets/lottie/empty_plate_pulse.json`
  - New: `assets/lottie/first_meal_spark.json` (`<= 15 KB` lightweight pure vector Lottie)
  - Modify: `lib/presentation/widgets/sique_lottie.dart` (register `firstMealSpark` in `allAssets` and `LottieDelegates`)
  - Modify: `lib/presentation/screens/food_log_screen.dart` (edge-gated Empty Diary → First Meal Logged celebration)
  - Modify: `lib/presentation/widgets/weekly_challenge_card.dart` (3/3 completion ring spring overshoot + checkmark stroke-draw + `SiqueCelebrationConfetti` + `AppHaptics.milestoneBloom()`)
- **Design:**
  - Every Lottie asset binds dynamically to Light/Dark `SiqueColors` tokens via `LottieDelegates`.
  - **Hydration-safe edge gating:** Never fire celebrations on initial cold-start or date-switch hydration (`prev == null`); require a verified `0 → >0` (first meal) or `<3 → 3` (weekly challenge) transition for the same date/week key.
  - Zero persistent glowing shadows on completed cards.

---

## 6. Testing, Performance & Verification Strategy

After **each wave**, before advancing to the next:
1. `dart format lib test` (0 unformatted diffs)
2. `flutter analyze --no-pub --fatal-infos` (0 issues)
3. `flutter test --no-pub --reporter=compact` (all existing 1,157+ tests green + new wave tests)
4. **Focused widget tests per new primitive:**
   - Both normal animation mode **and** `MediaQuery(disableAnimations: true)`.
   - `SiqueSheetDepthHost`: single sheet open/close, nested sheet max-progress handoff, reduced-motion no-op.
   - `SiqueContainerRoute`: push/pop with `sourceRect`, null fallback, reduced-motion fallback.
   - `SiqueWeightRuler`: tick scroll updates value, text-field edit updates ruler without loop, kg/lb bounds, semantics increment/decrement.
   - `MacroGaugeRing`: tap-to-toggle `Remaining ↔ Consumed` without breaking outer `onTap`.
   - `SiquePullToSync`: drag below/above threshold triggers sync only past threshold.
   - `SiqueCircularRevealHost`: backward-compatible `triggerWipe`, `triggerReveal` instant commit under test/reduced-motion.
   - Hydration-safe celebration edge gating (cold start `0 → N` does not false-fire).
5. **Live device/emulator feel pass** (confirm 60/120fps feel, haptics, and zero visual glitches) before moving to the next wave.

---

## 7. What's Left to the Builder

- Exact spring `stiffness` / `damping` tuning values within the `AppMotion` precision/expressive family during device feel checks.
- Exact `SiqueWeightRuler` pixel-per-tenth spacing (`~10–14dp`) and edge gradient fade widths for crisp readability across small and large Android screens.
- Exact `first_meal_spark.json` vector keyframe geometry (within `<= 15 KB` budget and Sique palette tokens).
- Minimal helper/test fixture organization inside `test/presentation/` or `test/regression/`.
