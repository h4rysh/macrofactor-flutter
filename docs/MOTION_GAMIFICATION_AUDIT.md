# Sique — Motion, Micro-Interaction & Gamification Audit (Full Redo)

> **Status:** Audit & Blueprint ONLY (zero app source, test, or `pubspec.yaml` changes made).
> **App:** Sique (`com.h4rysh.sique`) — Flutter / Dart Android Material 3 + Google Health Connect (`v5.0.0+46`, v5.1 UI redesign).
> **Creative North Star (`DESIGN.md` / `PRODUCT.md`):** **"The Precision Instrument"** — monochrome obsidian/paper canvases (`#000000` / `#1C1C1E` / `#2C2C2E` Dark; `#F2F2F7` / `#FFFFFF` / `#EBEBF0` Light), single Vitality Coral-Red signal (`#FF375F` Dark / `#FF6482` Dark text / `#C4163C` Light), semantic success (`#30D158` Dark / `#166534` Light), warning (`#FFD60A` Dark / `#92400E` Light), oversized tabular `Inter` numerals, and adherence-neutral coaching (zero guilt/shaming).
> **Benchmark:** Top-1% shipped consumer apps — Apple Fitness / Apple Health, MacroFactor, Duolingo, Whoop, Linear.
> **Active Audit Stack:** `emilkowalski/skills` (`emil-design-eng`, `animate`, `choreograph`, `gestures`, `interrupt-ui`, `animation-performance`, `find-animation-opportunities`, `improve-animations`, `remove-animations`, `fix-layout-shift`), `motion-design` (LottieFiles), `gamification-loops`, `impeccable` (`/impeccable animate` & `/impeccable delight`), `creator-mcp` (dotLottie/Lottie export), and `rive` (`.riv` interactive state machines).

---

## 1. Motion Readiness Score (`3.1 / 10`) & Top 5 Motion/Delight Opportunities

### Why the Earlier `6.4 / 10` Score Was Unjustified

The initial draft inspected only ~10 shared primitive files and assumed those primitives were wired across the app. A full, line-by-line audit across all presentation screens and widgets under `app/lib/presentation/` reveals that those primitives are largely **orphaned, duplicated, or broken** while the global theme actively suppresses press feedback:

| Codebase Telemetry Metric (`app/lib/presentation/`) | Verified Count | Reality Check |
| :--- | :---: | :--- |
| `AnimatedList` / `SliverAnimatedList` | **0 / 0** | Zero list insert/remove choreography anywhere in the app. |
| `AnimatedCrossFade` / `AnimatedPositioned` | **0 / 0** | Zero smooth height/crossfade state swaps or sliding dock indicators. |
| `PageRouteBuilder` | **0** | 100% stock `MaterialPageRoute` pushes (`20` sites); zero shared-element transitions. |
| `showModalBottomSheet` using `sheetAnimationStyle` | **0 / 22** | Every modal sheet ignores `AppMotion.sheetSlide` / `AppMotion.stitchSheet`. |
| `SiquePopBadge` external usages | **0** | Dead unused primitive. |
| `SiqueAnimatedBar` external usages | **1** | Raw static `LinearProgressIndicator`s used instead across sheets/screens. |
| `SiqueNumberTick` external usages | **3** | **0 usages** across Search, Plate Serving, Weight Log, and Strategy. |
| `SiqueShimmer` file usages | **1** | Used only in `food_search_indian_staples.dart` vs **12 raw `CircularProgressIndicator`s**. |
| `lottie` / `rive` packages & `.lottie` / `.riv` assets | **0 / 0** | Zero authored vector animations or interactive state machines. |
| Global `NoSplash.splashFactory` + `highlightColor: Colors.transparent` | **Active** | `app_theme.dart:147-148` leaves every unwrapped Material button, chip, icon, and tile **100% visually dead on press**. |
| Double- / triple-haptic call sites | **30+** | `SiqueBouncy`, `SiqueButton`, and `SiqueTonalCard` fire haptics unconditionally while callers fire `AppHaptics.*` again. |

### Weighted Score Breakdown

| Dimension | Weight | Score | Weighted | Primary Justification |
| :--- | :---: | :---: | :---: | :--- |
| **Tactile Micro-Interactions & Haptics** | 25% | **2.8 / 10** | 0.70 | Global `NoSplash` kills every unwrapped Material control; 30+ double/triple-haptics from `SiqueBouncy` / `SiqueButton` / `SiqueTonalCard`; dead `SiqueMathKeyboard`, `BarcodeScannerSheet`, `BestMatchFoodCard` `+` button. |
| **Spatial Continuity, Transitions & List Choreography** | 20% | **2.2 / 10** | 0.44 | Broken `IndexedStack` outgoing tab cut; `0` `AnimatedList`/`SliverAnimatedList`; `0/22` sheets use `sheetAnimationStyle`; colliding `pop+push` / `pop+sheet` calls across `QuickActionsSheet`, `FoodSearchScreen`, `RecipeBuilderSheet`, `StrategyScreen`. |
| **Progress, Charts & Async State Feedback** | 20% | **3.2 / 10** | 0.64 | Static target dials (`PlateTargetDial`), static hero numbers, keystroke FTS skeleton flash, un-animated keyboard insets, `card_07_save_strategy.dart` donut math bug, `SiqueSparkline` repaint leak, 12 raw spinners with zero morphs. |
| **Celebrations, Delight & Authored Vector Assets** | 15% | **1.8 / 10** | 0.27 | `0` Lottie/Rive assets; static `sique_illustrations.dart`; naked barcode viewfinder; ungated/misfiring `MacroGaugeRing` sparkle & `FoodLogScreen` haptics; buried `'Goal weight reached!'` 11px text; flat `CheckinReviewSheet` data dump. |
| **Ethical Gamification Loops & Continuity** | 10% | **4.6 / 10** | 0.46 | Good adherence-neutral voice & 3-ring Weekly Challenge concept, dragged down by invisible `weeklyDataCoverageProvider`, no Monday-reset trophy archive, dead-end food hints, and `Extreme Wildcard Challenges` defaulting ON. |
| **Performance & Reduced-Motion Plumbing** | 10% | **6.2 / 10** | 0.62 | Solid `MediaQuery.disableAnimationsOf` awareness in `AppMotion`/`SiqueEntrance`/`OnboardingFlowScreen`, undercut by `SiqueShimmer` infinite loop leak, `strategy_setup_wizard.dart` bypass, `AnimatedMacroBar` width layout thrash, and `BackdropFilter` blur cost. |
| **Total Weighted Score** | **100%** | — | **3.1 / 10** | **Pre-polish prototype with orphaned motion primitives.** |

### Top 5 Highest-Impact Motion & Delight Opportunities

1. **Eliminate Dead `NoSplash` Controls & Fix the Double/Triple-Haptic Epidemic** (`app_theme.dart:147-148`, `sique_bouncy.dart:120-125`, `sique_controls.dart:92-97`, `sique_tonal_card.dart:87-99`, 30+ call sites) — single highest-frequency tactile upgrade touching every tap in the app.
2. **Fix Broken Spatial Transitions, Colliding Sheet Pops & Zero List Choreography** (`scaffold_with_nav_bar.dart:63-69,211-238`, all `22` `showModalBottomSheet` calls, `quick_actions_sheet.dart:104-262`, `food_search_screen.dart:171-174,546-776`, `staging_plate_sheet.dart:358-498`, `recipe_builder_sheet.dart:372-402`).
3. **Bring Live Precision Telemetry to Life & Fix Broken Charts/Dials** (`plate_metric_dials.dart:92-97`, `indian_serving_controls.dart:272-280`, `weight_log_modal.dart:316-495`, `card_07_save_strategy.dart:487-530` donut math cancellation bug, `sique_sparkline.dart:40-56,133-175`, `barcode_scanner_sheet.dart:207-267` naked viewfinder).
4. **Transform the Weekly Check-In & 3-Ring Weekly Challenges into Signature Rituals** (`checkin_review_sheet.dart:162-542`, `weekly_challenge_card.dart:62-967`, `goal_and_metabolic_hero_card.dart`, `weight_trend_card.dart:49,366-375`).
5. **Close the Ethical Gamification & Continuity Loop** (render hidden `weeklyDataCoverageProvider` visually, add Monday-reset Weekly Challenge trophy archive, flip `Extreme Wildcard Challenges` to opt-in default OFF in `strategy_preferences_sheet.dart:188-195`, fix misfiring `MacroGaugeRing` sparkle & `FoodLogScreen` celebratory haptics).

---

## 2. Unified Motion Token Spec ("The Precision Instrument")

### Brand Motion Personality
Crisp, calibrated, physical, and restrained — like a mechanical chronograph or Apple Health instrument. High-frequency daily actions (logging food, stepping servings, switching tabs) stay **sub-250ms** and interruptible. Authored celebrations are reserved strictly for genuine milestones (**Emil Kowalski Frequency Rule**).

### Standard Duration Tiers (`AppMotion` v2)

| Tier | Range | Token(s) | Applied To |
| :--- | :--- | :--- | :--- |
| **Micro** | `100–150ms` | `tactileDwell = 100ms`, `micro = 140ms`, `numberTick = 180ms` | Press scale, chip/toggle/icon state swaps, `SiqueNumberTick` bounces. |
| **State** | `180–260ms` | `tabFade = 200ms`, `switcher = 200ms`, `inlineSize = 220ms`, `listItem = 240ms`, `pageSlide = 260ms` | Tab crossfades, `AnimatedSwitcher` text swaps, error/banner reveals, list insert/collapse, onboarding steps. |
| **Layout** | `300–400ms` | `sheetOpen = 360ms`, `sheetClose = 260ms`, `route = 320ms`, `barFill = 420ms`, `ringFill = 500ms`, `arcDraw = 550ms`, `countUp = 420ms` | Bottom sheets (`AnimationStyle`), route transitions, macro/nutrient bars, target rings, hero count-ups. |
| **Celebration** | `550–850ms` | `celebration = 800ms`, `milestone = 900ms` | Weekly Check-In accepted, 3/3 Weekly Challenge sweep, Goal Weight reached, Onboarding Blueprint Live. |

**Explicit Anti-Sluggish Cuts:**
- Remove `SiqueEntrance` from routine Operate tabs (`DashboardScreen`, `StrategyScreen`). Keep entrance staggers only on first-visit onboarding / modals at **`240ms` duration + `25ms` stagger** (down from `480ms` + `60ms`).
- Trim `arcDraw` (`950ms → 550ms`), `ringFill` (`900ms → 500ms`), and `countUp` (`750ms → 420ms`).

### Easing Curves & Flutter `SpringDescription` Physics

| Token | Definition | Use Case |
| :--- | :--- | :--- |
| `enter` | `Cubic(0.16, 1.0, 0.3, 1.0)` | Entrances, reveals, count-ups. **Never use `easeIn` on entrances.** |
| `exit` | `Cubic(0.4, 0.0, 1.0, 1.0)` | Dismissals, list removals. |
| `standard` | `Cubic(0.2, 0.0, 0.0, 1.0)` | M3 emphasized in-place transitions. |
| `sheet` | `Cubic(0.32, 0.72, 0.0, 1.0)` | Bottom sheet `sheetAnimationStyle` (`AnimationStyle`). |
| `tactilePress` | `SpringDescription(mass: 1.0, stiffness: 520, damping: 32)` | `SiqueBouncy` press/release (interruptible, zero wobble; replaces `Timer` + `AnimatedScale`). |
| `badgePop` | `SpringDescription(mass: 1.0, stiffness: 420, damping: 22)` | `+ → ✓ → 2×` staging badges, checkmarks, trophy icons (~4% overshoot). |
| `sheetSettle` | `SpringDescription(mass: 1.0, stiffness: 320, damping: 30)` | Critically damped drawer / modal settle. |
| `errorShake` | Damped sine `±8px`, 3 cycles, `360ms` | Invalid input / floor / failed barcode lookup. |

### Single-Owner `AppHaptics` Matrix

> **Hard Rule:** Leaf interactive wrappers (`SiqueBouncy`, `SiqueButton`, `SiqueTonalCard`) expose `haptic: SiqueHaptic` (default `light`, or `none` when caller supplies a semantic haptic). **Never fire `AppHaptics.*` both inside a wrapper and inside `onTap`.**

| Method | Platform Pattern | Trigger Events |
| :--- | :--- | :--- |
| `selectionClick()` | `HapticFeedback.selectionClick()` | `±` steppers, deduped slider steps, chips, chart scrub index change, math keyboard keys, torch toggle. |
| `lightImpact()` | `HapticFeedback.lightImpact()` | Standard cards, nav tabs, secondary actions. |
| `mediumImpact()` | `HapticFeedback.mediumImpact()` | Center FAB, staging food, modal opens, Weekly Check-In open, Rebalance Week. |
| `successFeedback()` | `lightImpact()` → `75ms` → `mediumImpact()` | Meal/plate committed, weight saved, check-in accepted, challenge completed, sync/backup succeeded. |
| `warningFeedback()` | `heavyImpact()` → `65ms` → `lightImpact()` | Validation failure, barcode not found, destructive confirm, stepper floor hit. |

### Global Press-Feedback Contract (Fixing `NoSplash.splashFactory`)
Apply **both** layers together:
1. Restore a subtle monochrome safety net in `AppTheme` (`highlightColor: sc.textPrimary.withValues(alpha: 0.06)`, restrained ink ripple) so zero unwrapped Material `IconButton`, `TextButton`, `OutlinedButton`, `ListTile`, or `Chip` can ever feel dead.
2. Wrap primary CTAs, bento cards, list action rows, and custom `GestureDetector` controls in the upgraded spring-based `SiqueBouncy` (`scale: 0.97` + subtle surface highlight tint).

### Reduced-Motion Fallback Rules (`MediaQuery.disableAnimationsOf(context)`)
- Replace slides, scales, shakes, and spring overshoots with **`120ms` opacity crossfades** (never instant `0ms` teleports that lose spatial context).
- **Mandatory stops under reduced motion:**
  - `SiqueShimmer` stops `_controller.repeat()` and renders a static tonal placeholder.
  - `SiquePulseDot` renders a static solid dot.
  - `SiqueLogoMark` stops its 12s orbit.
  - `SiqueSparkleBurst`, Lottie, and Rive jump straight to their settled final/static frame.
  - `strategy_setup_wizard.dart` calls `jumpToPage(...)` instead of `nextPage` / `previousPage`.

---

## 3. Prioritized Motion & Gamification Backlog (P0–P3)

### P0 — Critical / Broken / Dead UX

| ID | Screen / Component | File Path & Line(s) | Trigger | Exact Motion Behavior (Native vs. Lottie/Rive) | Perf / A11y Note |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **P0-1** | **Global `NoSplash` Dead Controls** | `app_theme.dart:147-148`; affects `food_log_screen.dart:398-479,519-545`, `food_search_screen.dart:341-447,620-641`, `best_match_food_card.dart:175-214`, `staging_plate_sheet.dart:270-309,383-451,485-529`, `quick_add_macros_sheet.dart:187-203,290-301`, `recipe_builder_sheet.dart:334-642`, `barcode_scanner_sheet.dart:174-495`, `nutrition_label_ocr_sheet.dart:105-183`, `weight_log_modal.dart:276-303,594-640`, `sique_math_keyboard.dart:90-170`, `more_screen.dart:373-573`, `nutrient_explorer_screen.dart:41-352`, `checkin_history_sheet.dart:38-337`, `strategy_preferences_sheet.dart:334-419`, `day_note_banner.dart:33-134,242-277`, `batch_diary_toolbar.dart:155-165,210-257`, `about_screen.dart:102-130`, `food_log_settings_screen.dart:123-350`, `expenditure_settings_screen.dart:383-439`, `physical_stats_card.dart:62-581`, `google_account_card.dart:102-559`, `health_sync_settings_screen.dart:134-457`, `export_card_tile.dart:100-121`, `welcome_screen.dart:76-96`, `auth_gate_screen.dart:93-98,250-274`, `card_02`–`card_07` | Tap/press on any unwrapped Material control or raw `GestureDetector` | **Native:** Restore `0.06` monochrome `highlightColor` safety net in `AppTheme` + wrap custom/primary controls (`BestMatchFoodCard` `+`, `SiqueMathKeyboard` keys, `BarcodeScannerSheet` buttons, `TimelineFoodCard`, `DateCarouselRibbon` header, `WeeklyChallengeCard` rings, onboarding chips) in spring `SiqueBouncy`. | Preserves `>=48dp` targets and removes 0%-feedback dead taps across 35+ files. |
| **P0-2** | **Systemic Double / Triple Haptics** | `sique_bouncy.dart:29,120-125`, `sique_controls.dart:92-97`, `sique_tonal_card.dart:87-99`; double/triple sites: `scaffold_with_nav_bar.dart:43,143-154,263-264`, `date_carousel_ribbon.dart:173-178`, `timeline_hour_slot.dart:136-141,295-301`, `metabolic_series_chart.dart:193-201`, `food_search_screen.dart:77,578-583`, `food_search_indian_staples.dart:216-221`, `quick_actions_sheet.dart:325-390`, `plate_serving_sheet.dart:146,214,567`, `plate_serving_sections.dart:56-68,126-135`, `plate_metric_dials.dart:156-158,247-252`, `indian_serving_controls.dart:50-55,160-165`, `weight_log_modal.dart:91,106,320,423,509`, `body_measurements_sheet.dart:214-220,429,558`, `strategy_screen.dart:530-533`, `weekly_challenge_card.dart:717-804`, `checkin_review_sheet.dart:408-542`, `collaborative_macro_editor_sheet.dart:212-259`, `strategy_preferences_sheet.dart:112-231`, `welcome_screen.dart:38-48`, `strategy_setup_wizard.dart:88,100,195,278-280`, `wizard_input_tiles.dart:26-30`, `card_01`–`card_06`, `card_07_save_strategy.dart:46,435-444` (3×) | Every tap on listed controls | **Native:** Refactor `SiqueBouncy`, `SiqueButton`, and `SiqueTonalCard` to accept `enableHaptics` / `SiqueHaptic`; remove `AppHaptics.lightImpact()` from `sique_controls.dart:95` and all duplicate caller invocations; fix `SiqueButtonVariant.destructive` token (`sique_controls.dart:54` currently uses `sc.protein`). | Eliminates muddy back-to-back Taptic buzzes and routes `strategy_setup_wizard.dart` through `AppHaptics`. |
| **P0-3** | **Broken `IndexedStack` Tab Transition & Desynced `SiqueEntrance`** | `scaffold_with_nav_bar.dart:63-69,211-238`, `dashboard_screen.dart:197-328` | Switching bottom nav tabs / initial launch | **Native:** Replace `IndexedStack` opacity hack with a true crossfade stack (`AnimatedOpacity` + `IgnorePointer` kept mounted for state preservation during `200ms` exit, then `Offstage`). Remove `SiqueEntrance` from routine Operate tabs (`Dashboard`, `Strategy`) so hidden-tab launch timers never skip/desync reveals. | Eliminates 1-frame outgoing tab cuts and `720ms` tab arrival lag. |
| **P0-4** | **Onboarding Macro Donut Math Bug** | `card_07_save_strategy.dart:487-530` | Onboarding Step 7 load | **Native:** Currently multiplies `protein`, `carbs`, `fat` by `progress` before dividing by `total = p+c+f`, so `progress` cancels out (`p*t / (total*t) == p/total`), snapping to 100% on frame 1. Multiply each arc's `sweepAngle` by `progress` inside `_DonutChartPainter.paint` with `AppMotion.arcDraw` (`550ms`, `enter`). | Fixes 900ms of identical wasted repaints and makes the blueprint donut actually sweep in. |
| **P0-5** | **Infinite Ticker Leak, Reduced-Motion Bypass & Repaint Leak** | `sique_shimmer.dart:37-40,54`, `strategy_setup_wizard.dart:90-105`, `sique_sparkline.dart:40-56,133-137,175` | Reduced motion enabled / Dashboard rebuilds | **Native:** Guard `SiqueShimmer` `_controller.repeat()` with `MediaQuery.disableAnimationsOf(context)` and replace translucent `sc.cardBorder` highlight with opaque surface step. Guard `strategy_setup_wizard.dart` `nextPage`/`previousPage` with `jumpToPage`. Cache `PathMetrics` in `SiqueSparkline` and compare list contents (not reference equality) in `shouldRepaint`. | Stops 60/120fps ticker leaks, respects OS a11y settings, and eliminates redundant sparkline paints. |
| **P0-6** | **Naked Camera Viewfinder (`BarcodeScannerSheet`)** | `barcode_scanner_sheet.dart:207-267` | Opening barcode scanner / scanning / locking barcode | **Rive (`barcode_reticle.riv`) + Native:** Overlay animated 4-corner precision brackets + sweeping scan line inside a `Stack` over `MobileScanner`; trigger spring lock-on + `#30D158` check flash on capture, horizontal shake + `warningFeedback()` on not-found, and animated torch icon swap. | Transforms an unfinished camera rectangle into a shipped MacroFactor-grade scanner; static brackets under reduced motion. |
| **P0-7** | **Ungated / Misfiring Celebrations** | `macro_gauge_ring.dart:36-37,68-79`, `food_log_screen.dart:178-204,335-342` | Revisiting past completed days / mounting ring over budget | **Native:** Gate `SiqueSparkleBurst` and `successFeedback()` strictly on live edge transition (`prev < target && curr >= target && curr <= target * 1.15`) keyed by date, never on initial mount or `>115%` over-budget. Merge dual simultaneous timers in `FoodLogScreen`. | Stops fake celebration haptics on date navigation and colliding dual vibrations. |
| **P0-8** | **Keystroke Skeleton Flash, Header Jump, Silent Data Drop & Wrong Restore Spinner** | `food_search_screen.dart:171-174,546-665`, `nutrition_label_ocr_sheet.dart:53-74,133-165`, `body_measurements_sheet.dart:363-390`, `data_export_screen.dart:260` | Typing in Search / OCR / saving measurements / restoring backup | **Native:** Keep prior local FTS results mounted during search (remove synchronous `_isLoading = true` flash); wrap Recent/Staples header in `AnimatedSize`. Debounce OCR `_parse()` (`250ms`) and wrap error/preview in `AnimatedSize`+`AnimatedSwitcher`. Surface explicit inline validation error instead of silently dropping out-of-range `BodyMeasurementsSheet` values. Use a distinct `_activeExportAction = 'restore'` key in `DataExportScreen`. | Eliminates jarring layout jumps, silent data loss, and misleading restore progress UI. |
| **P0-9** | **Frozen Challenge Detail Sheet & Opt-Out Dark Pattern** | `weekly_challenge_card.dart:62-94,735,806`, `strategy_preferences_sheet.dart:188-195,300-308` | Tapping `Swap` / `Not for me` in sheet; default Extreme Wildcard setting | **Native:** Have `_openDetailSheet` watch the live challenge slot via `Consumer` (crossfading old→new card on `Swap`/`Not for me` instead of freezing on a stale snapshot). Flip `Extreme Wildcard Challenges` (`800 kcal Spike Day`, `20h Clean Fast`) default from `'true'` to `'false'` (opt-in with clear disclaimer). | Fixes stale modal bug and eliminates safety/dark-pattern default. |

---

### P1 — High-Impact Polish & Spatial Continuity

| ID | Screen / Component | File Path & Line(s) | Trigger | Exact Motion Behavior (Native vs. Lottie/Rive) | Perf / A11y Note |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **P1-1** | **Missing `sheetAnimationStyle` & Colliding Route Pops** | All 22 `showModalBottomSheet` calls (`quick_actions_sheet.dart:21,106`, `plate_serving_sheet.dart:85`, `staging_plate_sheet.dart:32`, `quick_add_macros_sheet.dart:28`, `recipe_builder_sheet.dart:33,292`, `barcode_scanner_sheet.dart:33`, `nutrition_label_ocr_sheet.dart:24`, `micronutrient_breakdown_sheet.dart:15`, `weight_log_modal.dart:18`, `body_measurements_sheet.dart:18`, `strategy_screen.dart:34,49`, `weekly_challenge_card.dart:63,908`, `goal_and_metabolic_hero_card.dart:95`, `collaborative_macro_editor_sheet.dart:24`, `metabolic_analytics_sheet.dart:33`, `strategy_preferences_sheet.dart:375`, `nutrient_explorer_screen.dart:253`, `day_note_banner.dart:206`); colliding pops: `quick_actions_sheet.dart:104-262`, `food_search_screen.dart:280`, `recipe_builder_sheet.dart:372-402`, `strategy_screen.dart:372-378`, `micronutrient_breakdown_sheet.dart:59-67` | Opening or chaining any modal sheet / page push | **Native:** Define `AppMotion.sheetAnimationStyle` (`duration: 360ms`, `reverseDuration: 260ms`) and pass it to a single `showSiqueSheet()` helper used by all 22 call sites. Replace same-frame `nav.pop(); showModalBottomSheet/push(...)` with `await nav.pop()` or sequenced post-dismiss transition so double scrims never collide. | Eliminates triple-pop route collisions (e.g., `RecipeBuilderSheet` + `FoodSearchScreen`). |
| **P1-2** | **GPU `AnimatedMacroBar` & Smart `AnimatedCountText`** | `animated_primitives.dart:44-57,82-135` | Any progress bar or counter update | **Native:** Replace `Container(width: ...)` inside `LayoutBuilder` with GPU-composited `FractionallySizedBox` / `Transform.scale(alignment: Alignment.centerLeft)` and remove `BoxShadow` glow (violates `DESIGN.md`). Change `AnimatedCountText` to `StatefulWidget` or omit hardcoded `begin: 0.0` so updates interpolate `oldValue → newValue` over `420ms` instead of restarting from `0` over `750ms`. | Zero layout thrash; smooth incremental ticking on edits. |
| **P1-3** | **Static Target Dials & Progress Bars** | `plate_metric_dials.dart:89-98`, `micronutrient_breakdown_sheet.dart:163-167`, `nutrient_explorer_screen.dart:223-228`, `weekly_challenge_card.dart:581-585`, `strategy_setup_wizard.dart:250-255` | Opening sheet / adjusting serving / switching `7d/14d/30d` | **Native:** Replace static `CircularProgressIndicator` / `LinearProgressIndicator` with animated `TweenAnimationBuilder` rings (`StrokeCap.round`, `420ms`) and `SiqueAnimatedBar` fills (`420ms`, `enter`). | Reuse existing `SiqueAnimatedBar` instead of duplicating widgets. |
| **P1-4** | **Live Ticking Hero Numerics + Tabular Digits** | `indian_serving_controls.dart:272-280`, `weight_log_modal.dart:366-398`, `food_search_indian_staples.dart:366-408`, `goal_and_metabolic_hero_card.dart:146-338`, `expenditure_card.dart:88-97`, `weight_trend_card.dart:110-119`, `nutrition_summary_banner.dart:81-90,228-236`, `checkin_review_sheet.dart:162-275`, `workout_stats_hero_grid.dart:187`, `macro_gauge_ring.dart:115-139,230-259`, `plate_metric_dials.dart:43-54` | Adjusting serving, staging item, logging weight, toggling adaptations | **Native:** Wire `SiqueNumberTick` (`180ms`) on steppers/badges and `AnimatedCountText` (`420ms`) on hero readouts. Add `FontFeature.tabularFigures()` to `PlateHeaderSummary` 40pt calories (`indian_serving_controls.dart:272-280`) so digit width changes stop shifting layout horizontally. | Matches MacroFactor live-updating numeric feel with zero CLS jitter. |
| **P1-5** | **List Choreography & Swipe-to-Delete** | `food_log_screen.dart:371-379,500-677`, `staging_plate_sheet.dart:358-498`, `recipe_builder_sheet.dart:464-571`, `metabolic_driver_summary_card.dart:133-139`, `day_note_banner.dart:48-135`, `batch_diary_toolbar.dart:371-379`, `timeline_food_card.dart:28-92`, `food_search_screen.dart:708-776` | Adding, staging, deleting, batch-toggling, or undoing items | **Native:** Add `ValueKey(id)` to every list row. Wrap `PlateReviewBar`, `BatchDiaryToolbar`, `staging_plate_undo_banner`, and excluded-day rows in `AnimatedSize` + `AnimatedSwitcher`. Add `Dismissible` swipe-to-delete (with threshold haptic + icon scale reveal) to `StagingPlateSheet` and `RecipeBuilderSheet`; add threshold haptic + icon scale to `TimelineFoodCard`'s existing `Dismissible`. | Fixes 20-tap removal friction in `StagingPlateSheet` (`step=10g`). |
| **P1-6** | **Stepper Gesture Bug, Hold-to-Repeat & `+` Double-Tap Trap** | `weight_log_modal.dart:316-323,419-426`, `plate_serving_sections.dart:56-148`, `best_match_food_card.dart:175-214`, `search_food_result_tile.dart:113-177` | Holding `±0.1` weight / `±10g` serving / tapping `+` twice on search result | **Native:** Move `onLongPressStart` inside `SiqueBouncy` (or unify gesture detector) so `WeightLogModal` buttons stay pressed while repeating. Add hold-to-repeat acceleration to `PlateQuantityAndUnitRow` and dim `-` at floor without firing bounce/haptic. Change second tap on `+` in `BestMatchFoodCard`/`SearchFoodResultTile` to increment `1× → 2×` with `SiquePopBadge` spring pop (tap `PlateReviewBar` to review). | Fixes 25-tap serving friction and makes `2×` badge reachable directly from search. |
| **P1-7** | **Morphing Async CTAs & Shimmer Skeletons** | `sique_controls.dart:67-109`, `google_account_card.dart:309-317,445-453,564-571`, `health_sync_settings_screen.dart:245-252,363`, `health_connect_sync_card.dart:216-249`, `food_log_settings_screen.dart:421-448`, `export_card_tile.dart:122-129`, `auth_gate_screen.dart:212-221`, `card_07_save_strategy.dart:394-403`, `delete_account_dialog.dart:140-147` | Sign-in, Sync Now, Backup, Export, Restore, Delete Account | **Native:** Upgrade `SiqueButton` to support `SiqueAsyncState { idle, loading, success, error }` via `AnimatedSwitcher` (`idle → loading` compact spinner + `"Syncing..."` → `success` `#30D158` check morph for `1.2s` → `idle`, or `error` shake + `warningFeedback()`). Replace raw `CircularProgressIndicator`s in list loads with context-matched `SiqueShimmer` skeletons. | Eliminates frozen `"Sync Now"` / static `Icons.sync_rounded` labels during live ops. |
| **P1-8** | **Animated Keyboard Insets & Form Error Shakes** | `plate_serving_sheet.dart:195-197,296-302`, `collaborative_macro_editor_sheet.dart:107-142,221-235`, `quick_add_macros_sheet.dart:94-100,154-178`, `weight_log_modal.dart:247,571-589`, `sique_math_keyboard.dart:102-113`, `body_measurements_sheet.dart:385-389,448,543`, `quick_actions_sheet.dart:494-499`, `nutrition_label_ocr_sheet.dart:87`, `barcode_scanner_sheet.dart:90-108,155` | Keyboard show/hide or invalid form submission | **Native:** Wrap sheet bottom padding in `AnimatedPadding(duration: 180ms, curve: enter)` for smooth keyboard tracking. Wrap validation error banners in `AnimatedSize` and add `SiqueErrorShake` (`±8px`, 3 cycles, `360ms`) + `AppHaptics.warningFeedback()` on failed submits. | Eliminates abrupt sheet jumps and silent invalid-input reverts. |

---

### P2 — Progress, Micro-Interactions & Gamification Loops

| ID | Screen / Component | File Path & Line(s) | Trigger | Exact Motion Behavior (Native vs. Lottie/Rive) | Perf / A11y Note |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **P2-1** | **Weekly Check-In 3-Beat Ritual** | `checkin_review_sheet.dart:162-542`, `checkin_review_sections.dart:107-130,315-392` | Opening & accepting Weekly Check-In | **Native + Lottie (`checkin_calibrated.lottie`):** Replace the 7-section static scroll dump with a calm 3-beat progressive reveal (1. Week Recap → 2. Adaptive Burn Shift with count-up → 3. New Target + tappable Proposed Challenges). On `Accept & Update Program`, play `checkin_calibrated.lottie` inline before dismissing (replacing the buried `28×28` SnackBar dot) + `successFeedback()`. | Peak-end moment for Sique's core weekly habit loop; reduced motion shows static calibrated check. |
| **P2-2** | **Weekly Challenge 3-Ring Lifecycle & Trophy Archive** | `weekly_challenge_card.dart:136-312,436-656,948-967` | Selecting ring, incrementing day, completing 1/3 or 3/3, Monday rollover | **Rive (`weekly_challenge_rings.riv`) + Native:** Wire interactive 3-ring Rive state machine (`r0..r2`, `selectedIndex`, `complete0..2`, `allThreeSweep`). Crossfade detail row via `AnimatedSwitcher`. Add `+ Quick Log` button on `_showFixingFoodsSheet` hint rows to close the loop. Add Monday-reset **Weekly Trophy Archive** + cumulative completed counter so completed rings aren't erased silently. | Respects Frequency Rule: crisp ring tick on daily progress, sweep celebration only on `3/3`. |
| **P2-3** | **Visible 7-Day Continuity & Goal Weight Milestone** | `nutrition_summary_banner.dart:27,60`, `dashboard_screen.dart:407-524`, `weight_trend_card.dart:49,366-375`, `weight_log_modal.dart:209-228,457-495` | Viewing Food Log / Dashboard / logging scale weight / reaching goal weight | **Native + Lottie (`goal_milestone_trophy.lottie`):** Render the already-computed `weeklyDataCoverageProvider` (`N / 7 days logged`) visually as a calm 7-dot continuity strip (no guilt/red!). Replace 11px muted `'Goal weight reached!'` with a celebratory milestone card + `goal_milestone_trophy.lottie`. In `WeightLogModal`, animate `SiquePulseDot` trend pill + show trend delta (`▼ -0.14 kg`) and calm water-fluctuation reassurance when scale spikes on `'High salt'`/`'Travel'`. | Adherence-neutral continuity replaces punishing streak counters. |
| **P2-4** | **Dock Pill, Swipeable Date Ribbon & Chart Choreography** | `scaffold_with_nav_bar.dart:265-292`, `date_carousel_ribbon.dart:50-257`, `metabolic_series_chart.dart:123-268`, `seven_day_distribution_chart.dart:46-54,267-378` | Switching tabs, panning dates, scrubbing charts, tapping `Rebalance Week` | **Native:** Add sliding indicator pill + `AnimatedSwitcher` outlined→filled icon morph in bottom dock. Add horizontal week swipe, directional header slide, and `"Back to Today"` pill in `DateCarouselRibbon` (keyed by `day`). Add draw-in, floating scrub callout, and `AnimatedContainer` window pills in `MetabolicSeriesChart`. Stagger `SevenDayDistributionChart` bars (`25ms` wave), decouple logged bar animation from planned height, and debounce `SemanticsService.sendAnnouncement` on scrub. | Stops TalkBack queue spam during continuous chart drags. |
| **P2-5** | **Onboarding Blueprint Reveal & Handoff** | `onboarding_coordinator.dart:20-36`, `onboarding_flow_screen.dart:409-434`, `card_06_tdee_blueprint.dart:146-319`, `card_07_save_strategy.dart`, `wizard_input_tiles.dart:161-164` | Completing onboarding steps & launching Sique | **Native + Lottie (`goal_milestone_trophy.lottie`):** Add `AnimatedSwitcher` crossfade between coordinator stages + `Hero` handoff on `SiqueLogoMark`. Stagger BMR, TDEE, and 3 macro cards on Card 6. Fix `wizard_input_tiles.dart:161` decimal slider haptic threshold (`(newVal * 10).round() != (value * 10).round()`). Play completion crest on `"Your Blueprint is Live."`. | Fixes silent 1-step haptic bug on `0.1..1.0` rate slider. |
| **P2-6** | **What-If Simulator, Strategy Previews & Macro Editor** | `what_if_eta_simulator.dart:46-177`, `strategy_screen.dart:447-498`, `collaborative_macro_editor_sheet.dart:309-495` | Dragging pace slider, toggling Diet Break / Reverse Diet, editing manual kcal | **Native:** Add ticking concrete calendar date (`"Est. Aug 14"`), pace-safety zone tint at `1.5%/wk`, and `"Apply this pace"` CTA in `WhatIfEtaSimulator`. Add calorie-impact preview when toggling Diet Break / Reverse Diet. Add `onChanged` to `_ManualField` (`collaborative_macro_editor_sheet.dart:483-487`) so `belowFloor` warning reacts live + live P/C/F stacked bar preview. | Dedupes slider `selectionClick()` when value hasn't changed. |

---

### P3 — Delight Refinements

| ID | Screen / Component | File Path & Line(s) | Trigger | Exact Motion Behavior (Native vs. Lottie/Rive) | Perf / A11y Note |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **P3-1** | **Living Illustrations & Empty States** | `sique_illustrations.dart:7-371`, `sique_empty_state.dart:31-116` | Empty diary / empty trend / trophy badge | **Lottie (`empty_plate_pulse.lottie`) + Native:** Swap static empty-day illustration for `empty_plate_pulse.lottie`. Add subtle reduced-motion-aware stroke-draw & ambient node pulse to `SiqueTrendWaveIllustration`, `SiqueMetabolicOrbIllustration`, and `SiqueTrophyRingIllustration`. | Auto-pauses under reduced motion. |
| **P3-2** | **Workouts & Check-In History Polish** | `workout_consistency_tracker.dart:119-187`, `recent_workout_card.dart:133-193`, `checkin_history_sheet.dart:197-342` | Viewing profile workouts / check-in ledger | **Native:** Make consistency day pills interactive with spring checkmarks + weekly target progress bar. Make `RecentWorkoutCard` tappable to inspect details. Remove `shrinkWrap: true` in `CheckinHistorySheet` for lazy virtualization + add cumulative check-in milestone header and `warningFeedback()` on destructive Revert. | Improves scroll perf as history grows. |
| **P3-3** | **Power-User Flourishes** | `recipe_builder_sheet.dart:389-411`, `sique_math_keyboard.dart:102-157`, `body_measurements_sheet.dart:66-167,484-556` | Exploding recipe, typing math expression, logging circumferences | **Native:** Stagger timeline ingredient inserts on `"Explode N Ingredients to Timeline"`. Add live `= 300` preview pill on `SiqueMathKeyboard`. Add live US Navy BF% / WHtR preview pill + Silent Recomposition unlock transition on `BodyMeasurementsSheet`. | High-trust feedback for power users. |

### Ethical Gamification & Anti-Dark-Pattern Guardrails
1. **Opt-In Extreme Wildcards Only:** `Extreme Wildcard Challenges` (`800 kcal Spike Day`, `20h Clean Fast`) **must default to `'false'` (OFF)** in `strategy_preferences_sheet.dart:188-195` with clear informed-consent copy. Never nudge restrictive spikes by default.
2. **Adherence-Neutrality (No Streak Guilt):** Never display red broken-streak alerts or shame copy for missed days. Use rolling forgiving coverage (`N of 7 days logged`) and celebrate `Diet Break` pauses as intentional adherence.
3. **Frequency Rule Enforcement:** Zero confetti, sparkles, or modal celebrations on routine meal logging or `±` stepping — keep daily logging sub-250ms and quiet. Reserve authored Lottie/Rive celebrations strictly for **Weekly Check-In accepted**, **3/3 Weekly Challenge sweep**, **Goal Weight reached**, and **Onboarding Blueprint Live**.
4. **No Celebration Fatigue / Misfires:** Every celebration must be strictly edge-triggered (`prev < threshold && curr >= threshold`) and persisted so revisiting historical dates or rotating the screen never replays it.

---

## 4. Custom Lottie (`creator-mcp`) & Rive (`rive`) Asset Briefs

### Native Code vs. Bespoke Vector Asset Decision Matrix

| Layer | Build With | Why |
| :--- | :--- | :--- |
| Button springs, chips, press states, number ticks, progress bars, list choreography, chart scrubs, shimmers | **100% Native Flutter** | Zero asset overhead, 120Hz crisp rendering, direct Riverpod/theme reactivity, instant reduced-motion fallback. |
| One-shot vector milestone celebrations & subtle empty-state ambient loop | **`creator-mcp` (dotLottie `.lottie`)** | Rich multi-path choreography with tiny payload (`<= 22 KB`), deterministic playback, zero state-machine boilerplate. |
| Interactive multi-state hero components responding live to numbers/selection/camera state | **`rive` (`.riv` State Machine)** | Seamless scrubbing, input-driven state blending (`0..100` rings, scanner lock-on), single GPU canvas. |

### 5 Production-Ready Asset Briefs

#### 1. `assets/rive/weekly_challenge_rings.riv` (`rive` MCP — Interactive State Machine)
- **Dimensions / FPS / Budget:** `240×88` unified artboard (three `68×68` rings spaced `18px` apart), `60fps`, **`<= 25 KB`**.
- **Palette Tokens (`DESIGN.md`):**
  - Dark: Ring 0 `#FF375F`, Ring 1 `#30D158`, Ring 2 `#FFD60A`, Track `#2C2C2E`, Surface `#1C1C1E`.
  - Light: Ring 0 `#C4163C`, Ring 1 `#166534`, Ring 2 `#92400E`, Track `#EBEBF0`, Surface `#FFFFFF`.
- **State Machine Inputs:** `Number r0, r1, r2` (`0..100`), `Number selectedIndex` (`0..2`), `Trigger complete0, complete1, complete2`, `Trigger allThreeSweep`, `Boolean isDark`.
- **Trigger Condition:** Rendered in `WeeklyChallengeCard` on `StrategyScreen` (`weekly_challenge_card.dart`). Fires `completeN` strictly on `prev < target && curr >= target`; fires `allThreeSweep` when all 3 reach `100`.
- **Reduced-Motion Fallback:** Jump directly to settled arc angles for `r0..r2`, static checkmark glyph on completed rings, no sweep/spark.

#### 2. `assets/rive/barcode_reticle.riv` (`rive` MCP — Interactive State Machine)
- **Dimensions / FPS / Budget:** `280×160` transparent overlay, `60fps`, **`<= 18 KB`**.
- **Palette Tokens:** Bracket idle `#FFFFFF` (`85%` alpha), scan beam `#FF375F`, lock-on `#30D158`, error `#FF375F`.
- **State Machine Inputs:** `Number state` (`0 = scanning`, `1 = locked`, `2 = notFound`, `3 = torchOn`), `Boolean isDark`.
- **Behavior:** Soft vertical coral laser sweep + breathing corner brackets in `scanning`; spring-snaps inward to barcode bounds with emerald check flash in `locked`; damped horizontal shake (`±8px`) in `notFound`.
- **Trigger Condition:** Overlaid via `Stack` on `MobileScanner` inside `BarcodeScannerSheet` (`barcode_scanner_sheet.dart:207-267`).
- **Reduced-Motion Fallback:** Static corner brackets (no laser sweep), instant color shift on lock-on/error.

#### 3. `assets/lottie/checkin_calibrated.lottie` (`creator-mcp` — One-Shot Celebration)
- **Dimensions / FPS / Duration / Budget:** `160×160`, `60fps`, `800ms` (48 frames), **`<= 20 KB`**.
- **Palette (`DESIGN.md` / `creator-mcp` 0–1 floats):**
  - Coral Dark `#FF375F` (`{r:1.0, g:0.216, b:0.373, a:1}`), Success Dark `#30D158` (`{r:0.188, g:0.82, b:0.345, a:1}`), Track `#2C2C2E` (`{r:0.173, g:0.173, b:0.18, a:1}`). Light variant swaps `#C4163C` / `#166534` / `#EBEBF0`.
- **Choreography:** 12 radial precision dial ticks converge into a crisp ring (`0–320ms`, `ease: "out"`) → ring flashes coral → emerald check stroke draws in (`320–620ms`) → 6 geometric micro-ticks burst outward and fade (`520–800ms`). No childish confetti.
- **Trigger Condition:** Inline confirmation beat when accepting a Weekly Check-In in `CheckinReviewSheet`.
- **Reduced-Motion Fallback:** Static settled emerald check inside precision ring.

#### 4. `assets/lottie/goal_milestone_trophy.lottie` (`creator-mcp` — One-Shot Celebration)
- **Dimensions / FPS / Duration / Budget:** `180×180`, `60fps`, `900ms` (54 frames), **`<= 22 KB`**.
- **Palette (`DESIGN.md`):** Coral `#FF375F` / `#C4163C`, Success `#30D158` / `#166534`, Warning Accent `#FFD60A` / `#92400E`, Ink `#FFFFFF` / `#000000`.
- **Choreography:** Evolves `SiqueTrophyRingIllustration` — outer precision ring draws clockwise (`0–450ms`), minimalist trophy silhouette scales from `0.6 → 1.0` with damped overshoot (`250–650ms`), subtle dual-arc sheen sweeps `0–100%` (`550–900ms`).
- **Trigger Condition:** Reaching Goal Weight (`weight_trend_card.dart`), completing Onboarding Blueprint (`card_07_save_strategy.dart`), or achieving `3/3` Weekly Challenges.
- **Reduced-Motion Fallback:** Static `SiqueTrophyRingIllustration` final frame.

#### 5. `assets/lottie/empty_plate_pulse.lottie` (`creator-mcp` — Gentle Ambient Loop)
- **Dimensions / FPS / Duration / Budget:** `140×140`, `30fps`, `2400ms` seamless loop, **`<= 15 KB`**.
- **Palette (`DESIGN.md`):** Ink Muted `#98989D` (dark) / `#636368` (light), single Coral node `#FF375F` / `#C4163C`.
- **Choreography:** Evolves `SiquePlateIllustration` — monochrome geometric plate outline sits calmly while a single `6px` Vitality Coral orbital node glides smoothly around the outer precision track.
- **Trigger Condition:** `FoodLogScreen` empty-day state.
- **Reduced-Motion Fallback:** Auto-pauses at frame 0 (static plate + node).

---

## 5. Implementation Waves (Zero-Regression Order)

| Wave | Focus | Key Files | Verification Gate |
| :--- | :--- | :--- | :--- |
| **Wave M1** | **Motion Foundation, `NoSplash` Fix & Broken Primitive Repair** | `app_motion.dart`, `app_haptics.dart`, `app_theme.dart`, `sique_bouncy.dart`, `sique_controls.dart`, `sique_tonal_card.dart`, `sique_shimmer.dart`, `animated_primitives.dart`, `sique_sparkline.dart`, `card_07_save_strategy.dart` (donut math fix) | Unit/widget tests for `SiqueBouncy` single-haptic, `SiqueShimmer` reduced-motion stop, `AnimatedCountText` `old→new`, `SiqueButton` async states, donut painter sweep; `dart format`, `flutter analyze --fatal-infos`, `flutter test`. |
| **Wave M2** | **Spatial Continuity, Sheet Physics & List Choreography** | `scaffold_with_nav_bar.dart`, `dashboard_screen.dart`, `strategy_screen.dart`, all `22` `showModalBottomSheet` sites (`showSiqueSheet`), `quick_actions_sheet.dart`, `food_search_screen.dart`, `nutrition_label_ocr_sheet.dart`, `staging_plate_sheet.dart`, `recipe_builder_sheet.dart`, `food_log_screen.dart`, `batch_diary_toolbar.dart`, `day_note_banner.dart`, `weight_log_modal.dart`, `best_match_food_card.dart`, `search_food_result_tile.dart` | Widget tests for tab crossfade, zero colliding pops, `Dismissible` removal + Undo, `BestMatchFoodCard` `1×→2×` increment, `WeightLogModal` long-press stability. |
| **Wave M3** | **Live Counters, Animated Dials, Shimmers & Form Polish** | `indian_serving_controls.dart`, `plate_metric_dials.dart`, `plate_serving_sections.dart`, `micronutrient_breakdown_sheet.dart`, `nutrient_explorer_screen.dart`, `metabolic_series_chart.dart`, `seven_day_distribution_chart.dart`, `date_carousel_ribbon.dart`, `sique_math_keyboard.dart`, `body_measurements_sheet.dart`, `quick_add_macros_sheet.dart`, `collaborative_macro_editor_sheet.dart`, `data_export_screen.dart`, `google_account_card.dart`, `health_sync_settings_screen.dart`, `export_card_tile.dart` | Verify `tabularFigures()`, live target dials, smooth keyboard `AnimatedPadding`, `BodyMeasurementsSheet` range validation, `DataExportScreen` distinct restore spinner, zero double-haptics. |
| **Wave M4** | **Ethical Gamification Loops, Weekly Check-In Ritual & Continuity** | `macro_gauge_ring.dart`, `food_log_screen.dart`, `nutrition_summary_banner.dart`, `strategy_preferences_sheet.dart`, `weekly_challenge_card.dart`, `checkin_review_sheet.dart`, `checkin_review_sections.dart`, `weight_trend_card.dart`, `what_if_eta_simulator.dart`, `checkin_history_sheet.dart` | Tests verifying edge-triggered celebrations, `Extreme Wildcard Challenges` default OFF, visible `weeklyDataCoverageProvider`, live `Swap`/`Not for me` sheet update, `+ Quick Log` hint action, Monday-reset archive. |
| **Wave M5** | **Bespoke `creator-mcp` & `rive` Asset Generation & Integration** | `pubspec.yaml` (`lottie`, `rive`), `assets/rive/*.riv`, `assets/lottie/*.lottie`, `barcode_scanner_sheet.dart`, `weekly_challenge_card.dart`, `checkin_review_sheet.dart`, `weight_trend_card.dart`, `card_07_save_strategy.dart`, `food_log_screen.dart` | Run `riv_preflight`, `riv_lint`, `riv_optimize`; verify KB budgets, Dark/Light palettes, reduced-motion static fallbacks, and refreshed golden previews. |

---

*Next step when ready: approve **Wave M1** to begin implementing the motion foundation, `NoSplash` safety net, single-owner haptics, and broken primitive fixes.*
