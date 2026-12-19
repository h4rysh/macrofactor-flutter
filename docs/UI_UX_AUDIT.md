# Sique v5.1 — Public-Release UI/UX Audit

> **Method:** design review only (detector not applicable, native platform)
> **Mode:** Audit-only — zero app source files, tests, or configs were modified.
> **Date:** 2026-12-19
> **Baseline Commit:** `d15906c` (`feat(ui): v5.1 Tactile Apple Health Minimal redesign across all screens`)

## Tooling & Skill Activation

| Tool / Skill | Status | Role in This Audit |
|---|---|---|
| `impeccable` | Active | Ran `impeccable context`; applied `critique.md` (10 Nielsen heuristics) & `audit.native.md` (5 native dimensions). |
| `ui-ux-pro-max` | Active | Queried design-system profile, Flutter stack rules, and UX empty/loading/error/validation guidelines. |
| `frontend-design` | Active | Evaluated hierarchy, typographic craft, copy discipline, and AI-slop tells (em-dashes, arrows, all-caps eyebrows, middle-dot clutter). |
| `design-skills` MCP | Active | Ran `check_contrast` on 30 Light/Dark token pairs and `design_checklist(stage: "pre-launch")`. |

## Tech Stack & Surface Map

- **Framework:** Flutter (Dart `>=3.2.0 <4.0.0`), Material 3 (`useMaterial3: true`), `Inter` bundled font family (`400`, `500`, `600`, `700`, `900` — **note:** `800` is missing).
- **State & Storage:** `flutter_riverpod`, `sqlite3` / `sqlite3_flutter_libs`, Firebase Auth/Firestore/Crashlytics, `google_sign_in`, `health` (Health Connect), `mobile_scanner`.
- **Theme System:** `lib/presentation/theme/extensions/sique_colors.dart` (Light `#F2F2F7` / Dark `#000000` + Vitality Coral-Red `#C4163C` / `#FF375F`), `macro_colors.dart`, `app_theme.dart`, and `tokens/` (`app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_radii.dart`, `app_motion.dart`, `app_haptics.dart`).
- **Surface Coverage (100+ Dart files in `lib/presentation/`):**
  - **4 Primary Tabs + Dock:** `Dashboard`, `Food Log`, `Strategy`, `More` (`scaffold_with_nav_bar.dart`)
  - **Onboarding & Auth (11 screens):** `WelcomeScreen`, `AuthGateScreen`, `OnboardingCoordinator`, `OnboardingFlowScreen`, `StrategySetupWizard`, `Card01`–`Card07`
  - **Secondary Screens (8):** `NutrientExplorerScreen`, `AccountProfileScreen`, `ProfileTargetsScreen` (+5 sub-cards), `ExpenditureSettingsScreen`, `FoodLogSettingsScreen`, `HealthSyncSettingsScreen`, `DataExportScreen`, `AboutScreen`
  - **Food Logging & Search (13):** `FoodSearchScreen`, `QuickActionsSheet`, `DayNoteSheet`, `PlateServingSheet`, `StagingPlateSheet`, `QuickAddMacrosSheet`, `RecipeBuilderSheet`, `BarcodeScannerSheet`, `NutritionLabelOcrSheet`, `MicronutrientBreakdownSheet`, `WeightLogModal`, `BodyMeasurementsSheet`, `SiqueMathKeyboard`
  - **Strategy & Coaching (10):** `GoalAndMetabolicHeroCard`, `SevenDayDistributionChart`, `WeeklyChallengeCard`, `CheckinReviewSheet` (+ sections), `CheckinHistorySheet`, `CollaborativeMacroEditorSheet`, `MetabolicAnalyticsSheet`, `MetabolicDriverSummaryCard`, `ProgramAndSplitCard`, `StrategyPreferencesSheet`, `WhatIfEtaSimulator`
- **Visual Hygiene Wins:** Zero legacy `AppTheme.*` / `AppColors.*` or hardcoded `Color(0x...)` / `Colors.white` / `Colors.black` usages remain across screens and widgets (except intentional brand mark colors in `sique_logo_mark.dart` and shadow alpha in `sique_tonal_card.dart`).

---

## 1. Launch Readiness Score & Top 5 Visual/UX Weaknesses

### Overall Launch Readiness: **6.8 / 10** — *Strong visual foundation, not yet ready for public release.*

The v5.1 Monochrome Ink + Vitality Coral-Red direction looks sharp on flagship dark-mode golden previews (`dashboard_screen.png`, `strategy_screen.png`, `food_log_screen.png`, `welcome_screen.png`). However, **6 P0 launch blockers** (unactivatable VoiceOver/TalkBack navigation, an unreadable disabled CTA on onboarding, a root-route back-button trap, and 3 guaranteed `RenderFlex` overflows) plus systemic dark-mode contrast failures, unconstrained bottom sheets, and token bypasses prevent a clean public release today.

### Impeccable Nielsen 10-Heuristic Score: **27 / 40 (Acceptable → Good)**

| # | Heuristic | Score | Key Finding |
|---|---|---|---|
| 1 | Visibility of System Status | 2 | Invisible progress track (`micronutrient_breakdown_sheet.dart`), identical `>=80%` bar color (`nutrient_explorer_screen.dart`), misleading flat sparkline on empty Weight Trend (`dashboard_screen.png`), no loading state on Health Connect permission button. |
| 2 | Match System / Real World | 3 | Strong adherence-neutral tone overall, undercut by raw `POHA_UPMA` slug (`card_05_diet_preferences.dart`), engineering jargon (`EXPENDITURE PRIORS`, `Synced Telemetry`, `Bidirectional Smoothed`), and raw `MobileScannerErrorCode` enum names. |
| 3 | User Control and Freedom | 2 | `AuthGateScreen` back button pops root route; `StrategySetupWizard` lacks `PopScope`; `DayNoteAndRepeatsBanner` disappears on empty days; floating SnackBar `Undo` actions hidden behind the bottom dock. |
| 4 | Consistency and Standards | 2 | Macro order flips between Dashboard (`P / C / F`) and Food Log/Strategy (`P / F / C`); inconsistent settings chrome across 6 screens; Card 7 CTA style diverges from Cards 1–6; 82% raw `fontSize:` bypass of `AppTypography`. |
| 5 | Error Prevention | 2 | Silent validation on Cards 2, 3, 6, Weight Log Modal (10kg stepper vs 20kg validator), OCR parse failures, empty AES decrypt passphrase, and Recipe Edit dialog. |
| 6 | Recognition Rather Than Recall | 3 | Clean icon-driven navigation and visual 7-day bar chart, hurt by `PhysicalStatsCard` tiles lacking edit affordance and `NoSplash.splashFactory` removing ripple feedback on raw `GestureDetector`/`InkWell` rows. |
| 7 | Flexibility and Efficiency | 3 | Quick Actions, Recent Foods, Repeat chips, and Math Keyboard are great accelerators; batch toolbar overflows on 320–360px phones and `WorkoutStatsHeroGrid` clips at large text scales. |
| 8 | Aesthetic and Minimalist Design | 3 | Crisp v5.1 dark/light visual direction and copy diet, weakened by leftover AI-slop tells (`Build my strategy — 2 min →`, all-caps eyebrows/singular chips, 9pt micro-badges, `●` middle-dot strings). |
| 9 | Error Recovery | 2 | Missing inline errors and recovery paths for camera denial, OCR failure, blank backup paste, and unconfigured Firebase auth dead-end on Card 7. |
| 10 | Help and Documentation | 3 | Clear disclaimer and in-context explanations, with contradictory account-required copy (`Card 7` vs `HealthSyncSettingsScreen`) and version string mismatch (`v5.1` vs `v5.1.0`). |
| **Total** | | **27 / 40** | **Acceptable (upper bound — 1 point from Good)** |

### Impeccable Native 5-Dimension Score: **13 / 20 (Acceptable)**

| # | Dimension | Score | Key Finding |
|---|---|---|---|
| 1 | Accessibility | 2 | P0 `excludeSemantics: true` breaks VoiceOver/TalkBack activation on bottom nav & Center FAB; `#FF375F` on `#2C2C2E` fails AA (`3.96:1`); disabled `SiqueButton` ~`1.6:1`; small `<44dp` targets on Card 4, Strategy mode chips, and collapsed timeline icons. |
| 2 | Performance | 3 | Solid Riverpod/SQLite separation; `_pickAndRestoreFile` reads up to 25 MB before showing loading state. |
| 3 | Appearance & Theming | 3 | Zero raw `Color(0x...)` in screens/widgets; docked by `#FF375F`/`#2C2C2E` contrast failure, invisible chip checkmarks, green-on-red Accepted badge, 601 raw `fontSize:`, 131 raw `BorderRadius.circular`, and dead `MacroColorsExtension`. |
| 4 | Platform Conformance | 3 | Clean `SliverAppBar` and native `Cupertino`/`Zoom` page transitions; docked by `NoSplash.splashFactory`, missing `PopScope` on `StrategySetupWizard`, root-route back button on `AuthGateScreen`, and SnackBars occluded by floating dock. |
| 5 | Adaptivity | 2 | 3 P0 `RenderFlex` overflows (`BatchDiaryToolbar`, `WorkoutConsistencyTracker`, `WorkoutStatsHeroGrid`), `PlateServingSheet` pushed under status bar by keyboard, 5 modals missing `maxHeight`/`maxWidth: 640`, and double bottom `SafeArea` padding on `StrategySetupWizard`/`AuthGateScreen`. |
| **Total** | | **13 / 20** | **Acceptable** |

### Top 5 Visual / UX Weaknesses

1. **Primary navigation & onboarding CTA accessibility failures:** `ScaffoldWithNavBar` uses `excludeSemantics: true` around `SiqueBouncy` without forwarding `onTap`/`onLongPress`, making all 4 tabs and the `+` FAB unactivatable via VoiceOver/TalkBack. On `Card07SaveStrategy`, disabled `SiqueButton` renders `#000000` on dark maroon / `#FFFFFF` on pale pink (~`1.6–1.7:1` contrast).
2. **Dark-mode Coral-Red contrast & surface collisions:** Verified via `design-skills` `check_contrast`, `#FF375F` on `#2C2C2E` is **`3.96:1` (FAIL AA)** — hitting every dark `SnackBar` action button, tinted `ChoiceChip`/`FilterChip`, and `WeeklyChallengeCard` badge. `GoogleAccountCard` warning SnackBars hit **`1.4:1`** (`#FFFFFF` on `#FFD60A`). `MicronutrientBreakdownSheet` renders an invisible `cardElevated`-on-`cardElevated` progress track, and `CheckinHistorySheet` pairs green text on a coral-red tint.
3. **Narrow-phone (320–360px) & Dynamic Type layout breakage:** Three guaranteed `RenderFlex` overflows exist in `BatchDiaryToolbar`, `WorkoutConsistencyTracker`, and `WorkoutStatsHeroGrid`. Five modal sheets lack `maxHeight`/`maxWidth: 640` constraints, `PlateServingSheet` pushes its header behind the status bar when the keyboard opens, and floating `SnackBar` `Undo` actions render directly behind the bottom navigation dock.
4. **Systemic token bypass & cross-tab inconsistency:** `601` raw `fontSize:` declarations vs `129` `AppTypography.*` usages (**82% bypass**); `FontWeight.w800` is used across hero UI while `pubspec.yaml` bundles only `400/500/600/700/900`; `131` raw `BorderRadius.circular(...)` vs `213` `AppRadii.*` (**38% bypass**); macro order flips between Dashboard (`Protein / Carbs / Fat`) and Food Log/Strategy (`Protein / Fat / Carbs`); and `MoreScreen` vs sub-settings screens mix 4 different card/row patterns.
5. **Silent form validation, dead-ends & leftover AI-slop/jargon:** `AuthGateScreen` can pop the root route; `Card02`, `Card03`, `Card06`, `WeightLogModal`, `NutritionLabelOcrSheet`, `RecipeBuilderSheet` edit dialog, and `DataExportDialogs` fail silently or mismatch constraints; `Card05` displays raw `POHA_UPMA`; `WelcomeScreen` still uses `Build my strategy — 2 min →` (em-dash + arrow); and `dashboard_screen.png` shows an orphan dot (`Mon, Nov 9 •`) and a misleading flat sparkline on empty Weight Trend.

---

## 2. Design System Gaps & Recommended Unified Token Spec

### 2.1 Verified WCAG 2.x Contrast Matrix (`design-skills` MCP `check_contrast`)

| Foreground | Background | Ratio | Normal Text (4.5:1) | Large / UI (3:1) | Status / Action |
|---|---|---:|:---:|:---:|---|
| `#000000` (`textPrimary` L) | `#F2F2F7` (`background` L) | 18.82 | AA / AAA | Pass | OK |
| `#000000` (`textPrimary` L) | `#FFFFFF` (`cardSurface` L) | 21.00 | AA / AAA | Pass | OK |
| `#55555A` (`textSecondary` L) | `#FFFFFF` | 7.41 | AA / AAA | Pass | OK |
| `#636368` (`textMuted` L) | `#FFFFFF` / `#F2F2F7` / `#EBEBF0` | 5.97 / 5.35 / 5.03 | AA | Pass | OK |
| `#C4163C` (`accent` L) | `#FFFFFF` / `#F2F2F7` / `#EBEBF0` | 5.95 / 5.34 / 5.01 | AA | Pass | OK |
| `#FFFFFF` (`buttonText` L) | `#C4163C` (`accent` L) | 5.95 | AA | Pass | OK |
| `#166534` / `#92400E` / `#B91C1C` | `#FFFFFF` | 7.13 / 7.09 / 6.47 | AA / AAA | Pass | OK |
| `#FFFFFF` (`textPrimary` D) | `#000000` / `#1C1C1E` | 21.00 / 17.01 | AA / AAA | Pass | OK |
| `#A1A1AA` (`textSecondary` D) | `#1C1C1E` / `#2C2C2E` | 6.64 / 5.44 | AA | Pass | OK |
| `#98989D` (`textMuted` D) | `#1C1C1E` / `#2C2C2E` | 5.93 / 4.85 | AA | Pass | OK |
| `#FF375F` (`accent` D) | `#1C1C1E` (`cardSurface` D) | 4.83 | AA | Pass | OK (tight) |
| **`#FF375F` (`accent` D)** | **`#2C2C2E` (`cardElevated` D)** | **3.96** | **FAIL** | Pass | **Fix: use `#FF6482` (`4.91:1`) for small text/SnackBar actions on `cardElevated`** |
| `#FF6482` (`activeBlueText` D) | `#1C1C1E` / `#2C2C2E` | 5.99 / 4.91 | AA | Pass | OK |
| `#000000` (`buttonText` D) | `#FF375F` (`accent` D) | 5.96 | AA | Pass | OK |
| **`#FFFFFF` (hardcoded)** | **`#FF375F` (`accent` D)** | **3.52** | **FAIL** | Pass | **Fix: always use `sc.buttonText`** |
| `#30D158` / `#FFD60A` (`success`/`warning` D) | `#1C1C1E` | 8.42 / 12.05 | AA / AAA | Pass | OK |
| **`#FFFFFF` (`textPrimary` D)** | **`#FFD60A` (`warning` D)** | **1.40** | **FAIL** | **FAIL** | **Fix: never use `sc.warning` as SnackBar bg with `textPrimary` text** |

### 2.2 Structural Design System Gaps

| Gap | Measured Evidence | Impact |
|---|---|---|
| **Typography bypass** | `601` raw `fontSize:` vs `129` `AppTypography.*` (82% bypass) | Inconsistent leading, tracking, and missing `tabularFigures()` on numeric metrics. |
| **Missing `Inter` `w800` asset** | `pubspec.yaml:68-79` declares `400, 500, 600, 700, 900` — **no `800`** | Hero headings & numerals asking for `FontWeight.w800` fall back unpredictably to `w700`/`w900` across platforms. |
| **Radius drift** | `131` raw `BorderRadius.circular(...)` vs `213` `AppRadii.*` (38% bypass) | Cards mix `14`, `16`, `18`, `20`, `22` px across tabs and settings screens. |
| **Semantic color collision** | `SiqueColors`: `calories == activeBlue == accent` (`#C4163C` L / `#FF375F` D) | `NutrientExplorerScreen` bar `ratio >= 0.80 ? calories : activeBlue` renders identically; no distinct attainment color. |
| **Dead rainbow extension** | `MacroColorsExtension` (`macro_colors.dart`) wired into `ThemeData` but **0 call sites** | Confuses future contributors; documents obsolete orange/rose/cyan/lavender macro palette. |
| **Stale `AppColors` static palette** | `app_colors.dart` still holds legacy `#FF5722` / `#3B82F6` dark-only tokens | Doc comments and `AppTheme.*` forwards contradict `SiqueColors`. |
| **Global `NoSplash.splashFactory`** | `app_theme.dart:147-148` disables ink ripples + highlights app-wide | Raw `GestureDetector`/`InkWell` rows give zero visual tap feedback. |
| **Macro order inconsistency** | Dashboard: `P / C / F`; Food Log & Strategy: `P / F / C` | Users have to re-parse columns on every tab switch. |
| **Modal constraint drift** | Some sheets set `maxWidth: 640` & `maxHeight: 0.88`; 11+ sheets omit one or both | Full-bleed tablet sheets and status-bar collisions under soft keyboard. |

### 2.3 Recommended Unified Token Spec (Target State)

- **Color Roles (`SiqueColors`):**
  - Keep Light (`#F2F2F7` bg / `#FFFFFF` card / `#EBEBF0` elevated / `#C4163C` accent / `#FFFFFF` `buttonText`) and Dark (`#000000` bg / `#1C1C1E` card / `#2C2C2E` elevated / `#FF375F` accent / `#000000` `buttonText`).
  - Add rule: **any small text or link (`<18.66px` bold / `<24px`) on `cardElevated` or translucent coral tints uses `sc.accentText`** (Light `#C4163C`, Dark `#FF6482` = `4.91:1` AA). Update `snackBarTheme.actionTextColor` to `colors.activeBlueText`.
  - Remove `MacroColorsExtension` (or align it to `SiqueColors`) and clearly mark `AppColors` as test/compat-only or retire legacy hex constants after contrast tests migrate.
  - Distinct attainment/progress semantic token: use `sc.success` (`#166534` L / `#30D158` D) for `>=80%` nutrient attainment and positive deltas.
- **Typography (`AppTypography`):**
  - Either map `w800` hero styles to `FontWeight.w700` (Bold) / `w900` (Black) or bundle `Inter-ExtraBold.ttf` in `pubspec.yaml`.
  - Enforce `AppTypography.numeric*` (`FontFeature.tabularFigures()`) on every numeric readout, streak, timer, percentage, and macro count.
  - Floor micro-badges at **`11sp`** (ban `9sp` / `10sp`).
- **Spacing & Radii:**
  - Strict 4/8dp rhythm: `xs: 4`, `sm: 8`, `md: 12`, `lg: 16`, `xl: 20`, `xxl: 24`.
  - Standardize screen gutter at **`16dp`** (`AppSpacing.lg`), card radius at **`16dp`** (`AppRadii.lg`), modal sheet top radius at **`20dp`** (`AppRadii.xl`), pill buttons/chips at `AppRadii.pill`.
- **Canonical Interaction & Sheet Defaults:**
  - Touch target floor: **`>= 44×44pt` (iOS) / `>= 48×48dp` (Android)** on all buttons, chips, day pills, and collapsed icons.
  - Bottom sheet baseline: `isScrollControlled: true`, `constraints: const BoxConstraints(maxWidth: 640)`, `SiqueSheetGrabber`, `SafeArea(top: false)`, body `maxHeight: math.max(240, (height - viewInsets.bottom) * 0.88)`.
  - Canonical macro display order everywhere: **`Protein · Carbs · Fat`**.
  - Settings screens share one unified `SettingsInsetGroup` + `SettingsRow` + `SettingsToggleRow` component (`horizontal: 16`, `radius: 16`, `indent: 52`).

---

## 3. Prioritized Issue Tracker (P0 to P3)

### P0 — Launch Blockers (6)

| ID | Screen / Component | Exact File Path | What's Wrong | Concrete Fix |
|---|---|---|---|---|
| **P0-1** | Bottom Nav & Center FAB | `lib/presentation/screens/scaffold_with_nav_bar.dart:127-166, 245-299` | Outer `Semantics(button: true, excludeSemantics: true)` wraps `SiqueBouncy` without forwarding `onTap`/`onLongPress`. `excludeSemantics: true` prunes descendant tap actions, so VoiceOver/TalkBack users can focus tabs and the `+` FAB but **cannot activate them**. | Remove `excludeSemantics: true` from outer `Semantics` (pass `semanticLabel` to `SiqueBouncy`, or forward `onTap`/`onLongPress` to `Semantics` and wrap only the visual child in `ExcludeSemantics`). |
| **P0-2** | Onboarding Card 7 Disabled CTA | `lib/presentation/screens/onboarding/cards/card_07_save_strategy.dart:435-444`, `lib/presentation/widgets/sique_controls.dart:44-46` | Every unauthenticated user lands on Card 7 with `SiqueButton(onPressed: null)`. Disabled `SiqueButton` paints `sc.calories.withAlpha(80)` with `sc.buttonForeground` text (`#FFFFFF` on pale pink ~`1.7:1` L; `#000000` on dark maroon ~`1.6:1` D). | In `SiqueButton`, set disabled background to `sc.cardElevated` and disabled foreground to `sc.textMuted` (matching `elevatedButtonTheme`), and align Card 7's enabled CTA style with Cards 1–6. |
| **P0-3** | `AuthGateScreen` Root Back Trap | `lib/presentation/screens/onboarding/auth_gate_screen.dart:90-99`, `lib/presentation/screens/onboarding/onboarding_coordinator.dart:20-31` | When rendered as the root route while signed out, `AuthGateScreen` unconditionally renders a back `IconButton` calling `Navigator.of(context).pop()`, popping the root route to a blank screen or exiting the app. | Set `automaticallyImplyLeading: false` and render `leading` only when `Navigator.of(context).canPop()`. |
| **P0-4** | `BatchDiaryToolbar` Overflow | `lib/presentation/widgets/food/batch_diary_toolbar.dart:183-224` | Non-wrapping `Row` fits `Text('${selectedIds.length} selected')`, `Spacer()`, two `TextButton.icon`s (`Copy`, `Move`), and two `44×44` `IconButton`s (~`312px` min) into `262–302px` on 320–360px phones — guaranteed horizontal `RenderFlex` overflow at `1.0x`. | Wrap count label in `Flexible` and use compact `IconButton`s with tooltips (or a responsive `Wrap`/two-line layout on narrow widths or high text scales). |
| **P0-5** | `WorkoutConsistencyTracker` Overflow | `lib/presentation/widgets/workout_consistency_tracker.dart:54-67, 111-161` | 7 day pills with fixed `width: 38, height: 44` need `266px` min width, overflowing `256px` on a 320px screen at `1.0x`; fixed `height: 44` overflows vertically at `1.5x–2.0x` text scale. | Wrap each day pill in `Expanded` with `2px` horizontal margin instead of fixed `width: 38`, and use `constraints: const BoxConstraints(minHeight: 44)`. |
| **P0-6** | `WorkoutStatsHeroGrid` Overflow | `lib/presentation/widgets/workout_stats_hero_grid.dart:46-52, 115-164` | `GridView.count(crossAxisCount: 2, childAspectRatio: 1.45)` fixes tile height to `~96–110px`, overflowing 3 stacked text rows at `1.5x–2.0x` text scale. | Replace `GridView.count` with intrinsic-height 2-column rows that stack to 1 column when `textScale >= 1.5 || maxWidth < 340` (matching `DashboardScreen`). |

### P1 — High-Impact Polish (28)

| ID | Screen / Component | Exact File Path | What's Wrong | Concrete Fix |
|---|---|---|---|---|
| **P1-1** | Dark `SnackBar` Action Contrast | `lib/presentation/theme/app_theme.dart:207` | `actionTextColor: colors.accent` (`#FF375F`) on `cardElevated` (`#2C2C2E`) measures **`3.96:1` (FAIL AA)** via `design-skills` `check_contrast`. | Change `actionTextColor` to `colors.activeBlueText` (`#FF6482` = `4.91:1` Dark / `#C4163C` = `5.01:1` Light). |
| **P1-2** | `SnackBar` Occluded by Dock | `scaffold_with_nav_bar.dart:60-75`, `food_log_screen.dart:239-267,360,614-658`, `dashboard_screen.dart:65,79-84`, `batch_diary_toolbar.dart:71-77,130-136,168-170` | Tab screens wrap content in nested `Scaffold`s inside `ScaffoldWithNavBar(extendBody: true)`. Floating `SnackBar`s (including delete/duplicate `Undo`) render directly behind the ~82px floating dock. | Remove nested `Scaffold`s inside tab screens (or apply bottom clearance `margin: EdgeInsets.fromLTRB(16, 0, 16, 92)` on floating snackbars). |
| **P1-3** | Warning `SnackBar` Contrast (`1.4:1`) | `lib/presentation/widgets/google_account_card.dart:402-408` | Sets `backgroundColor: context.sc.warning` while inheriting `textPrimary` (`#FFFFFF` on `#FFD60A` = **`1.4:1`** Dark; `#000000` on `#92400E` = `3.0:1` Light). | Use default `sc.cardElevated` background with a `sc.warning` leading icon. |
| **P1-4** | Invisible Progress Bar Track | `lib/presentation/widgets/food/micronutrient_breakdown_sheet.dart:131, 167` | Card container and `LinearProgressIndicator.backgroundColor` both use `sc.cardElevated`, making the unfilled track 100% invisible in both themes. | Set `backgroundColor` to `sc.background` or `sc.textPrimary.withValues(alpha: 0.08)`. |
| **P1-5** | Invisible Chip Checkmarks | `strategy_screen.dart:469-487`, `collaborative_macro_editor_sheet.dart:378-393`, `checkin_review_sections.dart:107-129` | Override `selectedColor` to translucent coral tint without overriding `checkmarkColor`, inheriting `colors.buttonText` (black on dark coral / white on pale pink). | Set `checkmarkColor: sc.activeBlueText` or `showCheckmark: false`. |
| **P1-6** | Green-on-Coral Accepted Badge | `lib/presentation/widgets/strategy/checkin_history_sheet.dart:237-251` | Accepted badge puts green `sc.success` text on coral `sc.accentSoft` fill. | Use `sc.success.withValues(alpha: 0.14)` when `item.isAccepted` is true. |
| **P1-7** | Small Coral Text on Tinted Coral | `lib/presentation/widgets/weekly_challenge_card.dart:489-529, 690-708` | `COMPLETED` (10pt) and `Foods that fix this` (11pt) render `themeColor` on `themeColor.withValues(alpha: 0.12–0.20)` (~`3.6:1` Dark / `4.1:1` Light). | Use `sc.textPrimary` (or `sc.activeBlueText` in Dark Mode) and bump badge font size to `>= 11pt`. |
| **P1-8** | `NutrientExplorerScreen` Bar Color, Overflow & SafeArea | `lib/presentation/screens/nutrient_explorer_screen.dart:48-50, 149-151, 235-241, 294-337` | `ratio >= 0.80 ? sc.calories : sc.activeBlue` resolves to the exact same color; `isOverUl` relies on color alone; custom-goal `Row` crushes `TextField` on 320px/large text; body & sheet ignore bottom `SafeArea`. | Use `sc.success` for `>= 0.80` + explicit `"Over UL"` badge; stack `TextField` above `Reset`/`Save Goal` row; wrap list and sheet in `SafeArea(top: false)`. |
| **P1-9** | Cross-Tab Macro Order & Empty Dashboard Visuals | `macro_gauge_ring.dart`, `nutrition_summary_banner.dart`, `dashboard_screen.dart`, `weight_trend_card.dart` *(seen in golden previews)* | Dashboard displays `Protein · Carbs · Fat`, while Food Log & Strategy flip to `Protein · Fat · Carbs`. Empty `Dashboard` shows an orphan dot (`Mon, Nov 9 •`) and a flat misleading sparkline on `Weight Trend`. | Standardize macro order to `Protein · Carbs · Fat` everywhere; suppress trailing `•` when no subtitle follows; render a dashed/empty placeholder when `Weight Trend` has 0 logs. |
| **P1-10** | `DayNoteAndRepeatsBanner` Hidden & Clipped | `lib/presentation/screens/food_log_screen.dart:494`, `lib/presentation/widgets/food/day_note_banner.dart:28-31, 199-255` | Gated by `if (visibleHours.isNotEmpty)`, hiding daily repeat chips & Day Notes on empty days; `SizedBox(height: 44)` clips chips at `1.5x–2.0x`; empty `_pickRepeatFood` opens a blank sheet with no `SafeArea`. | Always render `DayNoteAndRepeatsBanner`; use `SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(...))`; add empty state & `SafeArea(top: false)` to repeat sheet. |
| **P1-11** | `PlateServingSheet` Keyboard Collision | `lib/presentation/screens/plate_serving_sheet.dart:295-301` | `Padding(bottom: bottomInset)` wraps `ConstrainedBox(maxHeight: 0.88 * H)`, pushing the header/close button under the status bar when the keyboard opens. | Set `maxHeight: math.max(240.0, (MediaQuery.sizeOf(context).height - bottomInset) * 0.90)` (or place `ConstrainedBox` outside keyboard padding). |
| **P1-12** | 5 Modal Sheets Unconstrained | `barcode_scanner_sheet.dart:33-42,141-152`, `nutrition_label_ocr_sheet.dart:24-33,78-82`, `weight_log_modal.dart:17-24,229-249`, `body_measurements_sheet.dart:18-23,436-446`, `quick_actions_sheet.dart:20-27,104-129,472-491` | All 5 open with `isScrollControlled: true` and no `maxHeight` or `maxWidth: 640`, expanding behind the status bar on small phones and edge-to-edge on tablets. | Pass `constraints: const BoxConstraints(maxWidth: 640)` to `showModalBottomSheet` and wrap bodies in `ConstrainedBox(maxHeight: height * 0.88)`. |
| **P1-13** | `FoodSearchScreen` Fixed Header & SafeArea | `lib/presentation/screens/food_search_screen.dart:393-535, 701-706` | `AppBar.bottom` uses fixed `PreferredSize(Size.fromHeight(124))` which overflows at `>=1.3x` text scale; `ListView` bottom padding hardcodes `16` ignoring home indicator. | Move search bar & filter pills into `body` `Column` (or scale `PreferredSize`); add `MediaQuery.paddingOf(context).bottom` to list bottom padding. |
| **P1-14** | `Card02Biometrics` Silent Validation & Unit Desync | `lib/presentation/screens/onboarding/cards/card_02_biometrics.dart:46-47, 571-577, 590-646, 687-701` | Out-of-range/empty height & weight are silently ignored and Continue submits stale values; imperial `ft`/`in` lack `inputFormatters` and default empty `ft` to `5.0`; units hardcode metric ignoring `useImperialUnitsProvider`. | Show inline `errorText`, disable Continue while invalid, add `FilteringTextInputFormatter.digitsOnly`, and initialize units from `initialUseImperial`. |
| **P1-15** | `Card03WeightPacing` Stale Goal/Rate | `lib/presentation/screens/onboarding/cards/card_03_weight_pacing.dart:69-91` | `didUpdateWidget` does not resync `_targetWeightKg`/`_ratePct` when switching between `fatLoss` and `muscleGain`, leaving opposite-direction target and spurious guardrail errors. | Resync target weight, rate, and controller text whenever `widget.goalType != oldWidget.goalType` or initial props change. |
| **P1-16** | `Card06TdeeBlueprint` Unenforced Override | `lib/presentation/screens/onboarding/cards/card_06_tdee_blueprint.dart:238-285, 443-451` | Invalid TDEE override shows an error yet Continue stays enabled and silently discards it; lacks numeric `inputFormatters` and comma normalization in `errorText`. | Disable Continue when `_hasOverride && _customTdee == null`; add `digitsOnly`; share one parser between `errorText` and `onChanged`. |
| **P1-17** | `Card04ActivityTraining` Tiny Targets & Semantics | `lib/presentation/screens/onboarding/cards/card_04_activity_training.dart:214-263, 279-338, 379-460` | 8 workout-count buttons (`0..7`) shrink to `~32.5dp` wide and 7 day pills to `~37.7dp` on 360dp phones; missing `Semantics(selected: isSelected)`. | Reflow `0..7` into a 4×2 grid or `Wrap` with `minWidth: 44, minHeight: 44`; add `Semantics(button: true, selected: isSelected, label: ...)`. |
| **P1-18** | `Card07SaveStrategy` Dead-End & Missing Legal Footer | `lib/presentation/screens/onboarding/cards/card_07_save_strategy.dart:295, 342-358, 435-445` | Marks account `(Required)` (dead-ending if `!isAuthConfigured`) while `health_sync_settings_screen.dart:468` says *"no account required"*; omits `AuthLegalFooter` next to Google Sign-In. | Reconcile local-first vs required-account copy, add `AuthLegalFooter`, and provide a clear recovery/continue path if auth isn't configured. |
| **P1-19** | `StrategySetupWizard` & `AuthGateScreen` Inset/Back/Motion | `strategy_setup_wizard.dart:90-105,218-276`, `auth_gate_screen.dart:86,100,276-277`, `wizard_input_tiles.dart:191-286`, `wizard_preview_step.dart:66-106,182-203` | Double bottom `SafeArea` padding; missing `PopScope` in wizard; 320ms transitions ignore `disableAnimationsOf`; `WizardSmallChoiceChip` ~32dp tall without `Semantics`; `WizardPreviewStep` row texts overflow at large scale. | Use fixed `16` bottom padding inside `SafeArea`; add `PopScope`; jump pages under reduced motion; enforce `minHeight: 44` + `Semantics`; wrap preview row texts in `Expanded`/`Flexible`. |
| **P1-20** | `BarcodeScannerSheet` Raw Enum Error | `lib/presentation/widgets/food/barcode_scanner_sheet.dart:218-230` | Shows raw `'Camera unavailable (${error.errorCode.name})'` with no icon or permission recovery action. | Map `MobileScannerErrorCode` to plain copy with icon and retry/settings button. |
| **P1-21** | `NutritionLabelOcrSheet` Silent Parse Failure | `lib/presentation/widgets/food/nutrition_label_ocr_sheet.dart:52-73, 113-148` | Unparseable text leaves Save silently disabled with zero feedback. | Show inline helper/error text with `Semantics(liveRegion: true)` when text is non-empty and `_preview == null`. |
| **P1-22** | `WeightLogModal` Range Mismatch | `lib/presentation/screens/weight_log_modal.dart:97, 575-581` | Stepper allows `10.0 kg` while Save silently disables `< 20.0 kg` or `> 500.0 kg`. | Align `minVal` to `20.0 kg` (`44.1 lbs`) and show inline validation error for out-of-range input. |
| **P1-23** | `CollaborativeMacroEditorSheet` Overflow & Padding | `lib/presentation/widgets/strategy/collaborative_macro_editor_sheet.dart:137-142, 325-346, 408-460` | Fuel-split `Row` overflows at `>1.15x` scale; 7 fixed `width: 44` circles (`308px`) overflow `320px` phones by `28px`; keyboard removes bottom `18px` breathing room. | Use `Wrap`/`Flexible` on header, `Expanded` on day circles, and `bottomInset + 18` padding. |
| **P1-24** | `RecipeBuilderSheet` Colliding Fields & Unconstrained Sheet | `lib/presentation/widgets/food/recipe_builder_sheet.dart:292-307, 591-633` | Edit Recipe stacks 3 outlined `TextField`s with `0px` spacing and silent validation; `_showLogRecipeOptions` lacks `isScrollControlled`, `maxWidth: 640`, scroll wrapper, and grabber. | Add `SizedBox(height: 10)` and inline validation; add `isScrollControlled: true`, `maxWidth: 640`, `SingleChildScrollView`, and `SiqueSheetGrabber`. |
| **P1-25** | `StrategyScreen` Settings Sheet & Mode Chips | `lib/presentation/screens/strategy_screen.dart:48-133, 506-564` | Settings sheet lacks `SafeArea(top: false)`, `maxWidth: 640`, `SiqueSheetGrabber`, and Close button; `_buildModeChip` is ~38–40px tall with no `Semantics(selected:)`. | Add `SafeArea`, `maxWidth: 640`, `SiqueSheetGrabber`, Close `IconButton`; add `minHeight: 44` + `Semantics(button: true, selected: isSelected)`. |
| **P1-26** | `SiqueMathKeyboard` & `BodyMeasurementsSheet` A11y | `sique_math_keyboard.dart:121-139`, `body_measurements_sheet.dart:213-246, 542-572, 609` | Math operators read raw symbols (`"asterisk"`, `"slash"`); `BodyMeasurementsSheet` uses `sc.calories` for errors, lacks `liveRegion`, button `Semantics`, and `minHeight: 44`; hint uses `textSecondary`. | Add descriptive `Semantics` + `44×44` targets on math keys; switch errors to `sc.errorText` + `liveRegion: true`, hints to `sc.textMuted`, and add `minHeight: 44`. |
| **P1-27** | `GoogleAccountCard` & `HealthConnectSyncCard` | `google_account_card.dart:174-181, 498-519`, `health_connect_sync_card.dart:23-97` | Toggle ON skips `requestPermissions()`; header/telemetry `Row`s lack `Expanded`/`Flexible`; `HealthConnectSyncCard` lacks a Sync Now / Manage action in normal state. | Call `requestPermissions()` on toggle ON (revert if denied); wrap row texts in `Expanded`/`Flexible`; add Sync Now / Manage button. |
| **P1-28** | `DataExportScreen` / `Dialogs`, `TimelineHourSlot`, `RecentWorkoutCard` & `NoSplash` | `data_export_dialogs.dart:97-111,203,228-234`, `data_export_screen.dart:337-361`, `timeline_hour_slot.dart:180-182,205-231,320-358`, `recent_workout_card.dart:22-41,117,157-173`, `app_theme.dart:147-148` | Blank decrypt passphrase & silent empty paste; 25 MB read before loading state; `TimelineHourSlot` ignores reduced motion + `26×26` icons; `RecentWorkoutCard` emits fake disabled-button semantics; global `NoSplash.splashFactory`. | Validate passphrase & paste; set loading before `readAsString()`; honor `disableAnimationsOf` + `44×44` hit targets; remove `SiqueBouncy` without `onTap` and wrap chips; enable subtle platform splash or route all tapables through `SiqueBouncy`. |

### P2 — Visual Refinements (14)

| ID | Screen / Component | Exact File Path | What's Wrong | Concrete Fix |
|---|---|---|---|---|
| **P2-1** | Raw Slug & Developer Jargon | `card_05_diet_preferences.dart:235,364,374`, `card_03_weight_pacing.dart:146,591,665`, `card_04_activity_training.dart:107`, `card_07_save_strategy.dart:244`, `expenditure_settings_screen.dart:195,230,463`, `health_connect_sync_card.dart:79` | Displays literal `Staple: POHA_UPMA` and `Oil: LOW`/`EXTRA`, plus jargon (`EXPENDITURE PRIORS`, `Enable Automatic Ingestion`, `Bidirectional Smoothed`, `Synced Telemetry`). | Map slugs to human display names and rewrite technical strings in plain consumer language. |
| **P2-2** | Translucent Coral Export Buttons | `data_export_dialogs.dart:224-227`, `export_card_tile.dart:130-134` | `#FF375F` on translucent coral tint in Dark Mode yields `~3.7–3.9:1` (<4.5:1 AA). | Use `sc.buttonBackground`/`sc.buttonText` for primary dialog actions and `sc.activeBlueText` (`#FF6482`) on tinted buttons. |
| **P2-3** | Inconsistent Settings Chrome | `more_screen.dart`, `account_profile_screen.dart:62`, `profile_targets_screen.dart:36`, `about_screen.dart:90-156`, `food_log_settings_screen.dart:318-377` | Mixes inset grouped cards (`r:16`), `SiqueTonalCard` (`r:22` + shadow), raw bordered containers, `ListTile`, and `SwitchListTile`. | Extract shared `SettingsInsetGroup`, `SettingsRow`, and `SettingsToggleRow` (`horizontal: 16`, `radius: 16`, `indent: 52`). |
| **P2-4** | Dead Health Connect Card | `lib/presentation/screens/food_log_settings_screen.dart:67, 382-471` | Non-interactive card duplicates `HealthSyncSettingsScreen` inside Food Log Settings. | Remove `_buildHealthConnectSyncCard` from `FoodLogSettingsScreen`. |
| **P2-5** | `ProfileTargetsScreen` Sub-Cards | `physical_stats_card.dart:138-181,530-545`, `calorie_target_card.dart:149-168` | Metric tiles lack edit affordance & button `Semantics`; Age input lacks `digitsOnly`; slider `min: 1200` mismatches onboarding `1000 kcal` floor and lacks `Semantics`. | Add edit icon + `Semantics`, `digitsOnly` + max length 3, slider `Semantics`, and `min: 1000.0`. |
| **P2-6** | Text-Scale Overflow Risks | `more_screen.dart:368-397`, `health_sync_settings_screen.dart:168-179`, `welcome_screen.dart:239` | Legal link `Row`, Health Sync header `Row`, and `WelcomeScreen` `maxLines: 1` clip at `1.3x+` font scale. | Use `Wrap` / `AuthLegalFooter`, `Flexible`/`Expanded`, and `maxLines: 2`. |
| **P2-7** | Missing Selection Semantics (Cards 3 & 5) | `card_03_weight_pacing.dart:689-731`, `card_05_diet_preferences.dart:469-529` | Pacing pills and protein cards omit `Semantics(selected: isSelected)`. | Wrap in `Semantics(button: true, selected: isSelected, label: ...)`. |
| **P2-8** | Redundant Semantics & Negative Remaining kcal | `nutrition_summary_banner.dart:50-61`, `macro_gauge_ring.dart:45-60,208-262`, `expenditure_card.dart:42-46,125-129`, `weight_trend_card.dart:69-72,136-138`, `timeline_food_card.dart:153-164`, `workout_consistency_tracker.dart:109-163`, `date_carousel_ribbon.dart:168-173` | Double-reads totals; announces `"-150 calories remaining"` over target; day pills lack full weekday + active state. | Format over-target as `"${remaining.abs()} calories over"`; add `excludeSemantics: true` on non-interactive summaries; add full weekday + status labels on day pills. |
| **P2-9** | Text Clipping & Crushed `FittedBox` | `weight_trend_card.dart:320-351`, `dashboard_screen.dart:381-401,473-501`, `macro_gauge_ring.dart:248-259`, `timeline_food_card.dart:127-163` | `maxLines: 1` clips Water noise/ETA; 3 Quick Action pills crush text; `AnimatedCountText` squeezes `'kcal'`; `'120...'` macro truncation; 4-dot macro line wraps jaggedly. | Allow `maxLines: 2` on footer lines; wrap `AnimatedCountText` in `Flexible`; tighten copy and replace 4-dot chains with compact columns/pills. |
| **P2-10** | `InkWell` Dead Zones | `nutrition_summary_banner.dart:92-121`, `day_note_banner.dart:137-176` | `InkWell` lacks `Material` ancestor or wraps opaque `Container` under `NoSplash.splashFactory`. | Replace both with `SiqueBouncy` + `semanticLabel`. |
| **P2-11** | Missing `tabularFigures` & Commas | `workout_stats_hero_grid.dart:144-162`, `recent_workout_card.dart:34,150,162,169`, `workout_consistency_tracker.dart:74,86`, `batch_diary_toolbar.dart:186`, `nutrient_explorer_screen.dart:79,284` | Numeric readouts lack `FontFeature.tabularFigures()` and `NumberFormat('#,##0')`. | Apply `AppTypography.numeric*` / `tabularFigures()` and comma formatting. |
| **P2-12** | `DayNoteSheet` & `QuickActionsSheet` | `quick_actions_sheet.dart:153-260, 522-526, 576-623` | Missing Close tooltip, button `Semantics`, `minHeight: 48`; 2×2 bento rows lack `IntrinsicHeight`. | Add tooltip, `Semantics`, `minHeight: 48`, and `IntrinsicHeight` + `CrossAxisAlignment.stretch`. |
| **P2-13** | Remaining Sheets & Recent Strip | `food_search_screen.dart:566-646`, `micronutrient_breakdown_sheet.dart:14-21`, `recipe_builder_sheet.dart:33-42`, `checkin_history_sheet.dart:87-90,258-286`, `metabolic_analytics_sheet.dart:33-38,95-98`, `strategy_preferences_sheet.dart:375-383`, `weekly_challenge_card.dart:63-92` | Fixed `height: 58` recent foods strip; sheets missing `maxWidth: 640`; `CheckinHistorySheet` calorie row overflows at `1.5x+`; missing `SiqueSheetGrabber` / nested card in challenge sheet. | Scale recent strip height with `textScaler`; add `maxWidth: 640` to all sheets; use `Wrap` on history calorie row; un-nest challenge detail sheet card. |
| **P2-14** | Tooltips, `runSpacing`, Sliders & Empty States | `recipe_builder_sheet.dart:330-349,457-466`, `strategy_screen.dart:460-462`, `collaborative_macro_editor_sheet.dart:347-358,370`, `what_if_eta_simulator.dart:146-156`, `weekly_challenge_card.dart:167-202`, `micronutrient_breakdown_sheet.dart:74-84`, `barcode_scanner_sheet.dart:292-302`, `nutrition_label_ocr_sheet.dart:145` | Missing +/- tooltips, `Wrap.runSpacing`, slider `semanticFormatterCallback`, bare text empty states, `46dp` OCR button, enabled Lookup during loading. | Add tooltips, `runSpacing: 8`, `semanticFormatterCallback`, `SiqueEmptyState`, `minHeight: 48`, and disable Lookup while `_isLookingUp`. |

### P3 — Nice-to-Haves (6)

| ID | Screen / Component | Exact File Path | What's Wrong | Concrete Fix |
|---|---|---|---|---|
| **P3-1** | Version Mismatch | `more_screen.dart:157` vs `about_screen.dart:198` | Hardcodes `'v5.1'` on More vs `'v5.1.0'` on About. | Share one version constant (or read from package info). |
| **P3-2** | Health Connect Permission Guard | `health_sync_settings_screen.dart:134-148` | No disabled/loading state while OS permission sheet opens. | Track `_isRequestingPermissions` and disable button while pending. |
| **P3-3** | Bento Symmetry & Swipe Margin | `expenditure_card.dart:76-77`, `weight_trend_card.dart:81-90,111,141`, `timeline_food_card.dart:43-90` | Asymmetric chevron affordance on Dashboard bento pair; hardcoded `BorderRadius.circular(18)`; `Dismissible` background omits `margin: bottom 8`. | Match chevron & `AppRadii.cardLarge`; add `margin: const EdgeInsets.only(bottom: 8)` to swipe backgrounds. |
| **P3-4** | AI-Slop Copy & All-Caps Chrome | `welcome_screen.dart:128` (em-dash + `→`), `nutrient_explorer_screen.dart:105,256`, `dashboard_screen.dart:419-426,463`, `day_note_banner.dart:78,291`, `batch_diary_toolbar.dart:74,133,156,169` | All-caps singular chips (`VITAMIN`, `AMINO`), all-caps eyebrows, raw ISO dates (`Note for 2026-12-19`), `'item(s)'`, missing batch delete Undo & `errorText` on destructive buttons. | Use Title Case plurals, sentence-case labels, formatted dates (`MMM d`), proper pluralization, Undo on batch delete, `sc.errorText` on destructive actions, and remove em-dash/arrow on Welcome CTA. |
| **P3-5** | Micro-Badges, Subtitle & Wrap Align | `seven_day_distribution_chart.dart:433,452`, `checkin_review_sections.dart:381`, `metabolic_analytics_sheet.dart:435`, `what_if_eta_simulator.dart:113-118` | `9pt` badges (`WORKOUT`, `REST`, `WILDCARD`); `_TelemetryRow` subtitle inherits `textPrimary`; `WrapAlignment.spaceBetween` ineffective inside `crossAxisAlignment.start` `Column`. | Bump badges to `11pt`; set subtitle to `sc.textSecondary`; set `crossAxisAlignment.stretch`. |
| **P3-6** | Dead-End Workouts & Unicode Symbols | `recent_workout_card.dart:59-102`, `strategy_setup_wizard.dart:484-485` | `_EmptyWorkoutsCard` has no CTA to connect Health Connect; Wizard uses Unicode `✓` / `⚠` instead of vector icons. | Add CTA button in `_EmptyWorkoutsCard`; replace `✓` / `⚠` with `Icons.check_circle_rounded` / `Icons.warning_amber_rounded`. |

---

## 4. Recommended Fix Order (6 Small, Screen-by-Screen Waves)

Each wave ends with the verification gate before starting the next:
```bash
dart format lib test && dart format --output=none --set-exit-if-changed lib test && flutter analyze --fatal-infos && flutter test --exclude-tags golden_macos --reporter compact
```

1. **Wave 1 — P0 Launch Blockers & Global Theme/Contrast Foundations**
   - Fix `P0-1` (`scaffold_with_nav_bar.dart`), `P0-2` (`sique_controls.dart` / `card_07_save_strategy.dart`), `P0-3` (`auth_gate_screen.dart`), `P0-4` (`batch_diary_toolbar.dart`), `P0-5` (`workout_consistency_tracker.dart`), `P0-6` (`workout_stats_hero_grid.dart`).
   - Fix `P1-1` (`snackBarTheme.actionTextColor` → `activeBlueText`) and `P1-2` (remove/clear nested `Scaffold` SnackBar occlusion).
   - Resolve `Inter` `w800` asset gap in `pubspec.yaml` (or map `w800` → `w700`).

2. **Wave 2 — Core Tabs: Dashboard, Food Log & Nutrient Explorer**
   - Fix `P1-8` (`nutrient_explorer_screen.dart`), `P1-9` (canonical `P · C · F` order, empty Weight Trend placeholder, orphan dot), `P1-10` (`day_note_banner.dart` & always-visible banner), `TimelineHourSlot` reduced motion & `44×44` icons, `RecentWorkoutCard` semantics/CTA, `P2-8`–`P2-11`, `P3-3`–`P3-4`.

3. **Wave 3 — Food Search, Logging Sheets & Modals**
   - Fix `P1-4` (`micronutrient_breakdown_sheet.dart` track), `P1-11` (`plate_serving_sheet.dart` keyboard collision), `P1-12` (5 unconstrained sheets), `P1-13` (`food_search_screen.dart`), `P1-20`–`P1-22`, `P1-24`, `P1-26`, `P2-12`–`P2-14`.

4. **Wave 4 — Strategy, Weekly Check-In & Challenges**
   - Fix `P1-5` (chip checkmarks), `P1-6` (Accepted badge), `P1-7` (`weekly_challenge_card.dart` AA contrast), `P1-23` (`collaborative_macro_editor_sheet.dart`), `P1-25` (`strategy_screen.dart` settings sheet & mode chips), `P2-13`, `P3-5`.

5. **Wave 5 — Onboarding, Welcome & Auth Flow**
   - Fix `P1-14` (`Card02Biometrics`), `P1-15` (`Card03WeightPacing`), `P1-16` (`Card06TdeeBlueprint`), `P1-17` (`Card04ActivityTraining`), `P1-18` (`Card07SaveStrategy`), `P1-19` (`StrategySetupWizard` & `AuthGateScreen`), `P2-1` (`POHA_UPMA` + jargon), `P2-7`, `P3-6`.

6. **Wave 6 — Settings, Account, Data Export & Design-System Token Cleanup**
   - Unify settings chrome on shared `SettingsInsetGroup`/`SettingsRow`/`SettingsToggleRow` (`P2-3`), remove dead card (`P2-4`), fix `P1-3` (`GoogleAccountCard` `1.4:1` SnackBar), `P1-27`, `P1-28` (`DataExport`), `P2-2`, `P2-5`, `P2-6`, `P3-1`, `P3-2`.
   - Retire dead `MacroColorsExtension` / stale `AppColors` doc references and refresh real-icon goldens.
