# Spatial OS Motion Overhaul — Wave 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship Wave 1 (Spatial Chrome & 3D Depth) of Sique's Spatial OS motion overhaul: global 3D backdrop recession behind bottom sheets, origin-anchored container morphs, radial FAB bloom into `QuickActionsSheet`, and a tighter fluid floating dock.

**Architecture:** Provide a single `SiqueSheetDepthController` above `MaterialApp` via `SiqueSheetDepthScope`, and wrap route contents (`ScaffoldWithNavBar`, `SiquePageRoute`, `SiqueContainerRoute`) inside `SiqueSheetDepthHost` so every pushed `ModalBottomSheetRoute` stays crisp above the recessed page with an opaque backdrop. Build `SiqueContainerRoute<T>` for origin-anchored full-screen transitions, convert `QuickActionsSheet` to a single `AnimationController` + `Interval` radial bloom, and tighten dock tab icon micro-motion via `SiqueMorphIcon`.

**Tech Stack:** Flutter 3.47.2 / Dart 3.13.2, `flutter_riverpod`, `flutter_test` (zero new dependencies).

**Spec:** [docs/superpowers/specs/2026-12-25-spatial-os-motion-design.md](../specs/2026-12-25-spatial-os-motion-design.md)

## Global Constraints

- Zero new packages and zero APK bloat (pure Flutter + existing `lottie: ^3.3.1` only).
- `0ms` startup delay; all transitions and blooms are `100%` interruptible mid-flight.
- No `Timer`-based stagger sequences (use a single `AnimationController` + `Interval`).
- Every new animation honors `MediaQuery.disableAnimationsOf(context)` (collapsing to `Duration.zero` / static state).
- Matte Obsidian / Pure Paper `SiqueColors` tokens only; zero persistent colored `BoxShadow` glows.
- Zero `Cupertino*` widgets and zero `// ignore:` analyzer suppressions in `lib/`.
- Do **not** modify `WeightTrendCard`'s empty state (`hasWeight == false` copy, layout, or `onLogWeightTap` action).
- Do **not** touch domain math, SQLite schema, or Firestore sync logic.
- Do **not** stage protected untracked files (`.agents/`, `skills-lock.json`, `docs/*AUDIT*`, `coverage/`, desktop generated registrants).

## Review Focus

1. **Nested bottom sheets & `Navigator.removeRoute` cleanup:** Opening a second sheet over a first (`QuickActionsSheet` → `WeightLogModal`) or removing a sheet route directly via `removeRoute` must never snap background scale prematurely or leave a stuck `0.945` recessed state. *(Pinned by Task 1 tests.)*
2. **Pushed route edge peek behind 3D sheet recession:** Opening a bottom sheet on top of a pushed `SiquePageRoute` / `SiqueContainerRoute` must paint an opaque backdrop (`Colors.black` dark / `sc.background` light) behind the `0.945`-scaled child so the previous screen never peeks around the `24px` corners. *(Pinned by Task 1 tests.)*
3. **Stale/unmounted `sourceRect` or tiny/off-screen trigger in `SiqueContainerRoute`:** If the trigger context is unmounted, has zero size, or `disableAnimations` is true, `SiqueContainerRoute` must fall back to a crisp slide/instant transition with zero assertion/NaN layout exceptions. *(Pinned by Task 2 tests.)*
4. **Mid-flight interruption on `QuickActionsSheet` radial bloom:** Tapping a bento tile while the `360ms` radial bloom is halfway through must immediately trigger the action without waiting for the bloom to finish, and dismissing mid-flight must dispose the single `AnimationController` with zero pending timers. *(Pinned by Task 3 tests.)*
5. **Rapid tab switching & narrow screen dock layout:** Rapidly tapping across all 4 tabs must interrupt the spring pill/icon morph cleanly without `RenderFlex` overflow at `320px` width or `1.5x` text scale. *(Pinned by Task 4 tests.)*

## File Structure

| File | Action | Responsibility |
|---|---|---|
| `lib/presentation/widgets/sique_sheet_depth_host.dart` | Create | `SiqueSheetDepthController`, `SiqueSheetDepthScope`, and `SiqueSheetDepthHost` (3D scale `1.0→0.945`, top radius `0→24`, vertical shift `0→10px`, scrim dim, opaque backdrop) |
| `lib/presentation/widgets/sique_sheet_helper.dart` | Modify | Instantiate and push `ModalBottomSheetRoute<T>` directly to bind `route.animation` 1:1 with `SiqueSheetDepthController` and unregister reliably on `route.completed` / `removeRoute` |
| `lib/main.dart` | Modify | Provide `SiqueSheetDepthScope` above `MaterialApp` |
| `lib/presentation/widgets/sique_page_route.dart` | Modify | Wrap pushed page content in `SiqueSheetDepthHost` |
| `lib/presentation/widgets/sique_container_route.dart` | Create | Origin-anchored container-transform `PageRouteBuilder<T>` with `rectOf`, `340ms` forward / `260ms` reverse, `SiqueSheetDepthHost` wrapping, and null/zero-size/reduced-motion fallback |
| `lib/presentation/screens/food_search_screen.dart` | Modify | Widen `FoodSearchScreen.route` return type to `Route<void>` with optional `sourceRect`, `sourceBorderRadius`, `sourceColor` |
| `lib/presentation/widgets/strategy/metabolic_analytics_sheet.dart` | Modify | Add `bool isFullScreen = false` and `static Route<void> route(...)` rendering a `Scaffold` with back button and no grabber while keeping `show(context)` intact |
| `lib/presentation/widgets/weight_trend_card.dart` | Modify | Add optional `VoidCallback? onAnalyticsTap` invoked only for populated compact card (`hasWeight && onAnalyticsTap != null`); empty state untouched |
| `lib/presentation/screens/dashboard_screen.dart` | Modify | Wire `+ Log Food` → `FoodSearchScreen.route`, `DynamicExpenditureCard` & populated `WeightTrendCard` → `MetabolicAnalyticsSheet.route`, `ProfileAvatarButton` → `SiqueContainerRoute` |
| `lib/presentation/screens/food_log_screen.dart` | Modify | Wire empty-state `Log Food` button → `FoodSearchScreen.route(sourceRect: ...)` |
| `lib/presentation/screens/scaffold_with_nav_bar.dart` | Modify | Wrap root `Scaffold` in `SiqueSheetDepthHost`; pass `center_action_fab` global center `Offset` into `QuickActionsSheet.show`; tighten dock pill curve & `SiqueMorphIcon` choreography |
| `lib/presentation/screens/quick_actions_sheet.dart` | Modify | Convert to `StatefulWidget` with single `AnimationController` (`360ms`) + `Interval` (`35ms` stagger) radial bloom from FAB `origin` |
| `test/presentation/widgets/sique_sheet_depth_host_test.dart` | Create | Tests for Task 1 |
| `test/presentation/widgets/sique_container_route_test.dart` | Create | Tests for Task 2 |
| `test/presentation/widgets/quick_actions_radial_bloom_test.dart` | Create | Tests for Task 3 |
| `test/presentation/widgets/dock_morph_choreography_test.dart` | Create | Tests for Task 4 |

---

### Task 1: Global 3D Sheet Recession (`SiqueSheetDepthHost` & `showSiqueSheet`)

**Files:**
- Create: `lib/presentation/widgets/sique_sheet_depth_host.dart`
- Modify: `lib/presentation/widgets/sique_sheet_helper.dart`
- Modify: `lib/main.dart`
- Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart`
- Modify: `lib/presentation/widgets/sique_page_route.dart`
- Test: `test/presentation/widgets/sique_sheet_depth_host_test.dart`

**Interfaces:**
- Consumes: `SiqueColors` (`context.sc.background`), `AppMotion.sheetAnimationStyle`.
- Produces:
  - `class SiqueSheetDepthController extends ChangeNotifier` with `double get progress`, `Object register(Animation<double> animation)`, `void unregister(Object token, {bool immediate = false})`, `void resetAll()`, and `void dispose()`.
  - `class SiqueSheetDepthScope extends InheritedNotifier<SiqueSheetDepthController>` with `static SiqueSheetDepthController? readOf(BuildContext context) => context.getInheritedWidgetOfExactType<SiqueSheetDepthScope>()?.notifier;` (non-listening lookup so callers never rebuild during sheet animations).
  - `class SiqueSheetDepthHost extends StatelessWidget` (`required Widget child`).
  - `showSiqueSheet<T>(...)` (preserves all existing named parameters, adds optional `void Function(Object token)? onTokenRegistered`).

- [ ] **Step 1: Write the failing test**

Create `test/presentation/widgets/sique_sheet_depth_host_test.dart` with these tests:
1. `recesses underlying page on sheet open and restores on close`: mounts `SiqueSheetDepthScope` + `MaterialApp` + `SiqueSheetDepthHost` wrapping a `Scaffold` button that calls `showSiqueSheet`. Asserts idle state has `controller.progress == 0.0` and no `ClipRRect`; mid-open / settled open has `controller.progress == 1.0`, a `Transform` scaling by `0.945`, top `BorderRadius.circular(24.0)`, a `10.0` vertical offset, and an opaque backdrop `ColoredBox` (`Colors.black` in dark mode, `SiqueColors.light.background` in light mode). Pops sheet, settles, asserts `progress == 0.0`.
2. `does not rebuild trigger or wrapped page child during sheet animation`: counts builds on the triggering button and wrapped page body while opening and closing the sheet, asserting build counts stay constant during animation frames.
3. `nested sheet keeps max progress without snapping`: opens sheet A, then opens sheet B on top, pops sheet B, asserts `controller.progress` remains `1.0`; pops sheet A, asserts `progress` returns to `0.0`.
4. `Navigator.removeRoute unregisters depth token cleanly`: opens sheet via `showSiqueSheet`, captures route token via `onTokenRegistered`, removes the route via `Navigator.of(context).removeRoute(route)`, settles, asserts `controller.progress == 0.0`.
5. `disableAnimations keeps progress at 0.0 with no transform or clip`: wraps app in `MediaQuery(data: const MediaQueryData(disableAnimations: true), ...)`, opens sheet, asserts `progress == 0.0` and no `ClipRRect`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/sique_sheet_depth_host_test.dart`
Expected: FAIL with missing `sique_sheet_depth_host.dart`.

- [ ] **Step 3: Implement `sique_sheet_depth_host.dart` and wire `showSiqueSheet`, `main.dart`, `scaffold_with_nav_bar.dart`, `sique_page_route.dart`**

1. Create `lib/presentation/widgets/sique_sheet_depth_host.dart`:
   - `SiqueSheetDepthController` stores `final Map<Object, _DepthEntry> _entries = {}` where `_DepthEntry` holds `(Animation<double> animation, VoidCallback listener)`. On every animation tick (or `register`/`unregister`), recompute `_progress` as the max `animation.value.clamp(0.0, 1.0)` across active entries and call `notifyListeners()` only if value changed. `unregister(token, {bool immediate = false})` removes the listener immediately and recomputes `_progress` (snapping to `0.0` when `entries` is empty). `resetAll()` removes all listeners and resets `_progress = 0.0`.
   - `SiqueSheetDepthScope` wraps a `SiqueSheetDepthController` as an `InheritedNotifier<SiqueSheetDepthController>` and exposes `static SiqueSheetDepthController? readOf(BuildContext context) => context.getInheritedWidgetOfExactType<SiqueSheetDepthScope>()?.notifier;` (non-listening lookup; never use `dependOnInheritedWidgetOfExactType`).
   - `SiqueSheetDepthHost` obtains `controller` via `SiqueSheetDepthScope.readOf(context)`. If null or `disableAnimations` is true, return `child` directly. Otherwise wrap with `ListenableBuilder(listenable: controller, child: child, builder: (context, inner) { ... })` so `inner` (e.g., `ScaffoldWithNavBar`) is never rebuilt on animation ticks. When `progress <= 0.001`, return `inner!` directly with zero `ClipRRect` / backdrop overhead. When `progress > 0.001`, render a `Stack` with:
     - Bottom opaque `Positioned.fill(child: ColoredBox(color: isDark ? Colors.black : sc.background))`
     - Transformed `RepaintBoundary` child: `Transform.translate(offset: Offset(0, 10.0 * p))` → `Transform.scale(scale: 1.0 - 0.055 * p, alignment: Alignment.topCenter)` → `ClipRRect(borderRadius: BorderRadius.vertical(top: Radius.circular(24.0 * p)))` → `Stack` containing `inner!` and `IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: (isDark ? 0.18 : 0.08) * p)))`.
2. Update `lib/presentation/widgets/sique_sheet_helper.dart`:
   - Instantiate `ModalBottomSheetRoute<T>` directly (setting `capturedThemes: InheritedTheme.capture(from: context, to: navigator.context)`, `isScrollControlled`, `isDismissible`, `enableDrag`, `useSafeArea`, `backgroundColor`, `shape`, `clipBehavior`, `constraints`, `sheetAnimationStyle`).
   - Push via `navigator.push(route)`. Immediately after pushing (when `route.animation != null` and `!disableAnimations`), register `route.animation!` on `SiqueSheetDepthScope.readOf(context)` (non-listening lookup so the trigger widget never rebuilds during the animation) and invoke `onTokenRegistered?.call(token)`.
   - Clean up in `route.completed.whenComplete(() => controller?.unregister(token))` so normal pops, barrier taps, drag dismissals, and `Navigator.removeRoute(route)` all unregister cleanly.
3. Update `lib/main.dart`: instantiate a `SiqueSheetDepthController _depthController = SiqueSheetDepthController();` inside `_SiqueAppState` (disposed in `dispose()`) and wrap `MaterialApp` in `SiqueSheetDepthScope(controller: _depthController, child: MaterialApp(...))`.
4. Update `lib/presentation/screens/scaffold_with_nav_bar.dart`: wrap the `Scaffold(...)` returned inside `PopScope` in `SiqueSheetDepthHost(child: ...)`.
5. Update `lib/presentation/widgets/sique_page_route.dart`: wrap `builder(context)` inside `SiquePageRoute.push` and `SiquePageRoute.modal` with `SiqueSheetDepthHost(child: builder(context))`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/sique_sheet_depth_host_test.dart`
Expected: PASS (all 4 tests).

- [ ] **Step 5: Commit**

```bash
cd "/Users/harrish/Documents/antigravity/MF REA/app" && \
git add lib/presentation/widgets/sique_sheet_depth_host.dart lib/presentation/widgets/sique_sheet_helper.dart lib/main.dart lib/presentation/screens/scaffold_with_nav_bar.dart lib/presentation/widgets/sique_page_route.dart test/presentation/widgets/sique_sheet_depth_host_test.dart && \
git commit -m "feat(motion): add global 3D sheet depth recession host"
```

---

### Task 2: Origin-Anchored Container Morphs (`SiqueContainerRoute` & Call Sites)

**Files:**
- Create: `lib/presentation/widgets/sique_container_route.dart`
- Modify: `lib/presentation/screens/food_search_screen.dart`
- Modify: `lib/presentation/widgets/strategy/metabolic_analytics_sheet.dart`
- Modify: `lib/presentation/widgets/weight_trend_card.dart`
- Modify: `lib/presentation/screens/dashboard_screen.dart`
- Modify: `lib/presentation/screens/food_log_screen.dart`
- Test: `test/presentation/widgets/sique_container_route_test.dart`

**Interfaces:**
- Consumes: `SiqueSheetDepthHost`, `SiquePageRoute` (`SiquePageRoute.push`), `AppMotion.stitchEaseOut`.
- Produces:
  - `class SiqueContainerRoute<T> extends PageRouteBuilder<T>` with constructor `SiqueContainerRoute({required WidgetBuilder builder, Rect? sourceRect, BorderRadius sourceBorderRadius = const BorderRadius.all(Radius.circular(16)), Color? sourceColor, RouteSettings? settings})` and `static Rect? rectOf(BuildContext context)`.
  - `FoodSearchScreen.route({MealType mealType = MealType.lunch, DateTime? initialLoggedAt, Rect? sourceRect, BorderRadius? sourceBorderRadius, Color? sourceColor})` returning `Route<void>`.
  - `MetabolicAnalyticsSheet({super.key, this.isFullScreen = false})` and `static Route<void> route({Rect? sourceRect, BorderRadius? sourceBorderRadius, Color? sourceColor})`.
  - `WeightTrendCard({..., this.onAnalyticsTap})` (`VoidCallback?`).

- [ ] **Step 1: Write the failing test**

Create `test/presentation/widgets/sique_container_route_test.dart` with these tests:
1. `morphs from valid sourceRect and pops cleanly`: pushes `SiqueContainerRoute` with `sourceRect: const Rect.fromLTWH(40, 200, 120, 48)`, pumps `100ms`, verifies destination exists with an animated `ClipRRect` / `Positioned` transition; pops and settles cleanly.
2. `falls back safely when sourceRect is null or zero-sized`: pushes with `sourceRect: null` and with `sourceRect: Rect.zero`; verifies zero exceptions and destination renders cleanly.
3. `disableAnimations skips container morph`: wraps in `MediaQuery(data: const MediaQueryData(disableAnimations: true), ...)`, pushes `SiqueContainerRoute` with valid `sourceRect`, asserts destination is immediately visible on frame 1 with no exceptions.
4. `MetabolicAnalyticsSheet.route renders full-screen Scaffold with back button and no grabber`: pumps `MetabolicAnalyticsSheet.route()`, asserts `Icons.arrow_back_rounded` is found, `SiqueSheetGrabber` is not found, and tapping back pops the route; verifies default `MetabolicAnalyticsSheet()` still renders `SiqueSheetGrabber`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/sique_container_route_test.dart`
Expected: FAIL with missing `sique_container_route.dart`.

- [ ] **Step 3: Implement `SiqueContainerRoute` and wire entry points**

1. Create `lib/presentation/widgets/sique_container_route.dart`:
   - `static Rect? rectOf(BuildContext context)`: checks `context.mounted`, finds `RenderObject`, verifies `is RenderBox && renderBox.hasSize && !renderBox.size.isEmpty`, computes `renderBox.localToGlobal(Offset.zero) & renderBox.size`, returns `null` if any coordinate is non-finite.
   - `transitionDuration: const Duration(milliseconds: 340)`, `reverseTransitionDuration: const Duration(milliseconds: 260)`.
   - Wraps `builder(context)` in `SiqueSheetDepthHost`.
   - In `transitionsBuilder`: if `MediaQuery.disableAnimationsOf(context)` is true, return `child`. If `sourceRect == null || sourceRect!.isEmpty || !sourceRect!.isFinite`, delegate to a crisp horizontal slide + fade (`16px`, `AppMotion.stitchEaseOut`). Otherwise interpolate `Rect.lerp(sourceRect, Offset.zero & size, t)` and `BorderRadius.lerp(sourceBorderRadius, BorderRadius.zero, t)` using `CurvedAnimation(parent: animation, curve: AppMotion.stitchEaseOut, reverseCurve: Curves.easeInOutCubic)` inside a `Stack` with a faint scrim, clipped container fill (`sourceColor ?? context.sc.cardSurface`), and crossfading `child`.
2. Update `lib/presentation/screens/food_search_screen.dart`: change `FoodSearchScreen.route` return type to `Route<void>` returning `SiqueContainerRoute<void>` with optional `sourceRect`, `sourceBorderRadius`, `sourceColor`.
3. Update `lib/presentation/widgets/strategy/metabolic_analytics_sheet.dart`: add `final bool isFullScreen` (default `false`) and `static Route<void> route({Rect? sourceRect, BorderRadius? sourceBorderRadius, Color? sourceColor})` returning `SiqueContainerRoute<void>(builder: (_) => const MetabolicAnalyticsSheet(isFullScreen: true), ...)`. When `isFullScreen == true`, render inside a `Scaffold(backgroundColor: sc.background)` with an `AppBar` or header containing `Icons.arrow_back_rounded` (`tooltip: 'Back'`) and omit `SiqueSheetGrabber`. Keep `MetabolicAnalyticsSheet.show(context)` and default `isFullScreen == false` completely unchanged.
4. Update `lib/presentation/widgets/weight_trend_card.dart`: add `final VoidCallback? onAnalyticsTap;`. In compact mode **only when `hasWeight` is true and `onAnalyticsTap != null`**, pass `onAnalyticsTap` to `SiqueTonalCard.onTap`. When `hasWeight` is false, keep `onLogWeightTap` untouched.
5. Update `lib/presentation/screens/dashboard_screen.dart`:
   - Capture rects via `Builder` + `SiqueContainerRoute.rectOf(btnCtx)` (or `GlobalKey`s) for:
     - `+ Log Food` pill → `FoodSearchScreen.route(..., sourceRect: ..., sourceBorderRadius: BorderRadius.circular(AppRadii.pill), sourceColor: sc.buttonBackground)`
     - `DynamicExpenditureCard` → `Navigator.of(context).push(MetabolicAnalyticsSheet.route(sourceRect: ..., sourceBorderRadius: AppRadii.cardLarge, sourceColor: sc.cardSurface))`
     - `WeightTrendCard` `onAnalyticsTap` → `Navigator.of(context).push(MetabolicAnalyticsSheet.route(sourceRect: ..., sourceBorderRadius: AppRadii.cardLarge, sourceColor: sc.cardSurface))` (leaving `onLogWeightTap: () => WeightLogModal.show(context)` untouched)
     - `ProfileAvatarButton` → `SiqueContainerRoute<void>(builder: (_) => const AccountProfileScreen(), sourceRect: ..., sourceBorderRadius: BorderRadius.circular(24), sourceColor: sc.cardElevated)`
6. Update `lib/presentation/screens/food_log_screen.dart`: wrap empty-state `Log Food` button in a `Builder` and pass `sourceRect: SiqueContainerRoute.rectOf(btnCtx)` into `FoodSearchScreen.route(...)`.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/sique_container_route_test.dart test/presentation/strategy_hero_analytics_test.dart test/presentation/widgets/wave_m4_gamification_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
cd "/Users/harrish/Documents/antigravity/MF REA/app" && \
git add lib/presentation/widgets/sique_container_route.dart lib/presentation/screens/food_search_screen.dart lib/presentation/widgets/strategy/metabolic_analytics_sheet.dart lib/presentation/widgets/weight_trend_card.dart lib/presentation/screens/dashboard_screen.dart lib/presentation/screens/food_log_screen.dart test/presentation/widgets/sique_container_route_test.dart && \
git commit -m "feat(motion): add origin-anchored SiqueContainerRoute and full-screen analytics morph"
```

---

### Task 3: Center `+` FAB Radial Tile Bloom into `QuickActionsSheet`

**Files:**
- Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart`
- Modify: `lib/presentation/screens/quick_actions_sheet.dart`
- Test: `test/presentation/widgets/quick_actions_radial_bloom_test.dart`

**Interfaces:**
- Consumes: `showSiqueSheet`, `AppMotion.expressiveOvershoot`, `AppMotion.easeOut`.
- Produces:
  - `QuickActionsSheet({super.key, this.origin})` (`final Offset? origin`).
  - `QuickActionsSheet.show(BuildContext context, {Offset? origin})`.

- [ ] **Step 1: Write the failing test**

Create `test/presentation/widgets/quick_actions_radial_bloom_test.dart` with these tests:
1. `renders all 6 quick actions with and without origin`: pumps `QuickActionsSheet(origin: const Offset(200, 760))`, settles, verifies all 6 labels (`Search Food`, `Scan Barcode`, `Quick Add Macros`, `Log Scale Weight`, `Copy Yesterday's Meals`, `Add Day Note`) are rendered at full opacity. Repeats with `origin: null`.
2. `tile is tappable mid-flight at 120ms`: opens sheet via `QuickActionsSheet.show`, pumps `120ms`, taps `Copy Yesterday's Meals`, asserts tap registers immediately (sheet pops without waiting for `360ms`).
3. `dismissing mid-bloom leaves zero pending timers`: opens sheet, pumps `120ms`, pops route, settles; test exits cleanly with zero pending timers/errors.
4. `disableAnimations renders immediately at opacity 1.0`: wraps in `MediaQuery(data: const MediaQueryData(disableAnimations: true), ...)`, pumps 1 frame, verifies tile `Opacity` / `FadeTransition` is `1.0`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/quick_actions_radial_bloom_test.dart`
Expected: FAIL because `QuickActionsSheet` has no `origin` parameter.

- [ ] **Step 3: Implement radial bloom in `quick_actions_sheet.dart` and pass FAB origin from `scaffold_with_nav_bar.dart`**

1. In `lib/presentation/screens/scaffold_with_nav_bar.dart`: add `final GlobalKey _fabKey = GlobalKey();` on the `center_action_fab` container. Inside `_openQuickActions(BuildContext context)`, compute `Offset? origin` via `SiqueContainerRoute.rectOf(_fabKey.currentContext!)?.center` (guarded if null) and pass `origin: fabOrigin` into `QuickActionsSheet.show(context, origin: fabOrigin)`.
2. In `lib/presentation/screens/quick_actions_sheet.dart`:
   - Add `final Offset? origin;` to `QuickActionsSheet` and `{Offset? origin}` to `QuickActionsSheet.show`.
   - Convert `QuickActionsSheet` to a `StatefulWidget` with `SingleTickerProviderStateMixin`.
   - Create a single `AnimationController _bloomController = AnimationController(vsync: this, duration: const Duration(milliseconds: 360))`. Guard startup in `didChangeDependencies()` with `bool _hasStarted = false;` so subsequent `MediaQuery` / inset / keyboard changes never re-enter the startup branch: snap `_bloomController.value = 1.0` if `MediaQuery.disableAnimationsOf(context)` is true, otherwise call `_bloomController.forward()` once and set `_hasStarted = true`. Zero `Timer`s.
   - Replace the 6 `SiqueEntrance(index: i, ...)` wrappers with a private helper `_buildBloomTile({required int index, required double horizontalBias, required Widget child})` driven by `_bloomController` using `Interval(start, end, curve: AppMotion.expressiveOvershoot)` where `start = (index * 35) / 360` and `end = (start + 0.55).clamp(0.0, 1.0)`. Each tile interpolates:
     - `opacity`: `0.0 → 1.0` (`AppMotion.easeOut`)
     - `scale`: `0.86 → 1.0`
     - `translation`: `Offset(dx * (1 - t), dy * (1 - t))` biased gently from `origin` (left tiles drift slightly from right-bottom, right tiles from left-bottom, utility rows rise from bottom center; default symmetric bottom-center bias if `origin == null`).
   - Do not wrap tiles in `IgnorePointer` during bloom so every tile stays immediately tappable.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/quick_actions_radial_bloom_test.dart`
Expected: PASS (all 4 tests).

- [ ] **Step 5: Commit**

```bash
cd "/Users/harrish/Documents/antigravity/MF REA/app" && \
git add lib/presentation/screens/scaffold_with_nav_bar.dart lib/presentation/screens/quick_actions_sheet.dart test/presentation/widgets/quick_actions_radial_bloom_test.dart && \
git commit -m "feat(motion): add radial FAB tile bloom into QuickActionsSheet"
```

---

### Task 4: Floating Dock Fluid Morph, Subtle Icon Choreography & Wave 1 Gate

**Files:**
- Modify: `lib/presentation/screens/scaffold_with_nav_bar.dart`
- Test: `test/presentation/widgets/dock_morph_choreography_test.dart`

**Interfaces:**
- Consumes: `SiqueMorphIcon` (`lib/presentation/widgets/sique_morph_icon.dart`), `AppMotion.fluidPill`.
- Produces: Tightened per-tab active capsule and icon micro-choreography inside `ScaffoldWithNavBar._buildNavItem`.

- [ ] **Step 1: Write the failing test**

Create `test/presentation/widgets/dock_morph_choreography_test.dart` with these tests:
1. `renders SiqueMorphIcon for all 4 dock tabs and switches cleanly on rapid taps`: pumps `ScaffoldWithNavBar`, asserts 4 `SiqueMorphIcon` widgets exist; taps `Dashboard`, `Strategy`, `More`, `Food Log` rapidly with `40ms` between taps, settles, asserts zero exceptions and `Food Log` is selected.
2. `zero RenderFlex overflow at 320px width and 1.5x text scale`: pumps `ScaffoldWithNavBar` in a `320x640` viewport with `TextScaler.linear(1.5)`, taps across all tabs, asserts `tester.takeException() == null`.
3. `disableAnimations swaps active tab icon instantly`: wraps in `MediaQuery(data: const MediaQueryData(disableAnimations: true), ...)`, taps `Dashboard`, pumps 1 frame, verifies `Dashboard` is selected with `Icons.grid_view_rounded`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/dock_morph_choreography_test.dart`
Expected: FAIL asserting `findsNWidgets(4)` for `SiqueMorphIcon`.

- [ ] **Step 3: Upgrade `_buildNavItem` in `lib/presentation/screens/scaffold_with_nav_bar.dart`**

- Switch the active pill `AnimatedContainer` curve from `AppMotion.stitchEaseOut` to `AppMotion.fluidPill` (`duration: disableAnimations ? Duration.zero : AppMotion.fast`).
- Replace the raw `AnimatedSwitcher(child: Icon(...))` inside `_buildNavItem` with `SiqueMorphIcon` using tight, crisp tab-specific parameters:
  - Index `0` (`Dashboard`): `rotationTurns: 0.0`, `AnimatedScale` `1.0 → 1.08`
  - Index `1` (`Food Log`): `rotationTurns: 0.011` (`~±4°` subtle tilt), `AnimatedScale` `1.0 → 1.06`
  - Index `2` (`Strategy`): `rotationTurns: 0.033` (`~12°` restrained hub tick), `AnimatedScale` `1.0 → 1.06`
  - Index `3` (`More`): `rotationTurns: 0.0`, clean `AnimatedScale` `1.0 → 1.06` (drop persistent horizontal `AnimatedSlide` offset so the icon stays centered while selected).
- Keep all existing `Semantics`, `Key('center_action_fab')`, label strings, `FittedBox`, and `softWrap: false` intact.

- [ ] **Step 4: Run Wave 1 targeted tests**

Run: `cd "/Users/harrish/Documents/antigravity/MF REA/app" && flutter test --no-pub test/presentation/widgets/dock_morph_choreography_test.dart`
Expected: PASS (all 3 tests).

- [ ] **Step 5: Run full Wave 1 verification gate**

Run:
```bash
cd "/Users/harrish/Documents/antigravity/MF REA/app" && \
dart format --output=none --set-exit-if-changed lib test && \
flutter analyze --no-pub --fatal-infos && \
flutter test --no-pub --reporter=compact
```
Expected: `0` formatting diffs, `0` analyze issues, all `1,157+` existing tests + `15` new Wave 1 tests PASS.

- [ ] **Step 6: Commit**

```bash
cd "/Users/harrish/Documents/antigravity/MF REA/app" && \
git add lib/presentation/screens/scaffold_with_nav_bar.dart test/presentation/widgets/dock_morph_choreography_test.dart && \
git commit -m "feat(motion): tighten floating dock fluid pill and SiqueMorphIcon choreography"
```
