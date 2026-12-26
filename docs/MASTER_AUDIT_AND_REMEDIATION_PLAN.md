# Sique (`com.h4rysh.sique`) — Master Full-Stack UI, UX, Motion, Accessibility, Architecture & Test-Case Audit

**Repository:** `/Users/harrish/Documents/antigravity/MF REA/app`  
**Audited Commit:** `0b7d167` (`feat(motion): crisp & alive polish, directional tab controller & review fixes`, post-Waves M1–M5)  
**App Version:** `5.0.0+46` (`pubspec.yaml`)  
**Scope:** All **226 Dart files (73,385 LOC)**, **133 test files**, Lottie assets (`assets/lottie/`), `DESIGN.md`, `PRODUCT.md`, and Android native build/manifest config (`AndroidManifest.xml`, `build.gradle.kts`, `.gitignore`).  
**Audience:** Direct handoff specification for Antigravity (`agy`) agent execution.

---

## 0. Agent Execution Protocol (Read Before Editing)

1. **Preserve Verified Wins (Do NOT Regress):**
   - Keep `lottie: ^3.3.1` + pure-Dart `CustomPainter`s (do **not** add `rive`).
   - Keep `0` `print()` statements, `0` `// ignore` analyzer suppressions, `0` raw `Colors.white`/`Colors.black` literals, `0` iOS `arrow_back_ios`/`arrow_forward_ios` icons, `0` raw `showDialog` calls (all use `showSiqueDialog`), and `0` `cardBorder.withAlpha` calls.
   - Keep `PRAGMA foreign_keys = ON`, `WAL`, `busy_timeout`, `synchronous = NORMAL`, `allowBackup="false"`, `usesCleartextTraffic="false"`, and release signing guards in `build.gradle.kts`.
   - Keep `app_haptics.dart:50,57,64,71,83,95` and `sique_lottie.dart:40` try/catch no-ops intact (those are intentional platform-channel/headless-test guards).
2. **Non-Negotiable Design & Product Rules (`DESIGN.md` / `PRODUCT.md`):**
   - **Typography:** `11px` absolute minimum font floor (never `9px`/`10px`). Avoid `FontWeight.w800` unless `Inter-ExtraBold.ttf` is bundled in `pubspec.yaml`; otherwise use `w700` (Bold) or `w900` (Black).
   - **Elevated Coral Rule:** Small text (`<= 14px`), links, badges, and SnackBar actions on dark `#2C2C2E` (`cardElevated`) or translucent coral tints (`accentSoft`) MUST use `sc.activeBlueText` (`#FF6482`), **never** `sc.accent` / `sc.activeBlue` / `sc.calories` (`#FF375F`, `3.96:1` fails WCAG AA).
   - **Ink-on-Coral Rule:** Filled Vitality Coral-Red CTAs MUST use `sc.buttonText` (`#000000` Dark / `#FFFFFF` Light), never `Theme.of(context).colorScheme.onPrimary`.
   - **Canonical Macro Order:** **`Protein · Carbs · Fat`** on every surface.
   - **Android Native Standard:** `>= 48dp` minimum touch targets; Material 3 overscroll (zero `BouncingScrollPhysics`); `MediaQuery.disableAnimationsOf(context)` parity; safe at `2.0x` system text scale; full TalkBack reachability.
   - **Consumer Voice:** Adherence-neutral, plain consumer language—zero Kalman/Bayesian/smoothing engineering jargon on user-facing screens.
3. **Execution Order & Verification Gate:**
   - Execute sequentially in 4 clean commits/waves: **Wave M6a (`P0` Blockers)** → **Wave M6b (Motion, Haptics & SnackBars)** → **Wave M6c (Design Taste, AA Contrast & 2.0x Layout)** → **Wave M6d (Perf, Architecture, Crash Hardening & Regression Tests)**.
   - After each wave, run `flutter analyze --no-pub` and `flutter test`, and ensure **all new regression tests in `test/regression/wave_m6_audit_test.dart` pass**.

---

## 1. Executive Scorecard & Unified Test-Case Matrix (32 Cases)

| Audit Domain | Post-M5 Score | PASS | PARTIAL | FAIL | Primary Defect Clusters |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **1. Core Food Logging & Search** | 6.5 / 10 | 0 | 2 | 3 | `P0` Copy-Yesterday Undo deletes wrong entry; staged-tap hijack; 24 raw SnackBars |
| **2. Strategy & Check-In Ritual** | 6.8 / 10 | 0 | 1 | 3 | Un-staged `CheckinReviewSheet` Lottie ritual; double-haptics; jargon & version drift |
| **3. Motion, Haptics & Physics** | 7.0 / 10 | 1 | 1 | 3 | 19 `SiqueBouncy` double-haptics; 8 iOS `BouncingScrollPhysics`; reticle reduced-motion |
| **4. Accessibility & WCAG 2.1 AA** | 6.0 / 10 | 0 | 1 | 4 | `P0` dead TalkBack button on `BestMatchFoodCard`; 42+ sub-48dp targets; 24+ coral AA fails |
| **5. Responsive, 2.0x Scale & Design** | 6.8 / 10 | 0 | 1 | 3 | Fixed-height 2.0x clips; 12 screens missing `SafeArea`; 15 sub-11px fonts; 108 `w800` |
| **6. Performance & Rendering** | 7.2 / 10 | 0 | 0 | 3 | 5 `shrinkWrap: true` lists; 8 `IntrinsicHeight`; 9 `MediaQuery.of`; 2 `build()` callbacks |
| **7. Data Integrity & Architecture** | 6.9 / 10 | 1 | 0 | 2 | 23 throwing `DateTime.parse`; 31 silent `catch (_) {}`; 43 UI SQLite reads; 4 `WidgetRef` fields |
| **8. Auth, Security & Test Coverage** | 8.5 / 10 | 1 | 2 | 0 | Strong Android/SQLite hardening; stale-session `checkCurrentUser` gap; 7 untested screens |
| **TOTAL** | **7.0 / 10** | **3** | **8** | **21** | **2 `P0` · 15 `P1` · 12 `P2` · 3 `P3`** |

### Complete 32-Case Audit Matrix

| Test ID | Test Case Scenario | Verdict | Severity | Linked Issue(s) |
| :--- | :--- | :---: | :---: | :--- |
| `TC-FOOD-01` | Copy Yesterday's hour slot when today already has a later-minute meal, then tap Undo | **FAIL** | `P0` | `ISSUE-01` |
| `TC-FOOD-02` | Stage item in `FoodSearchScreen`, tap badge to increment, press Android Back with staged items | **FAIL** | `P1` | `ISSUE-15` |
| `TC-FOOD-03` | Log food via `PlateServingSheet` / `FoodSearchScreen` and verify SnackBar clears `92dp` dock | **FAIL** | `P1` | `ISSUE-03` |
| `TC-FOOD-04` | Save staged plate as custom recipe with `0` or `-2` servings yield | **PARTIAL** | `P2` | `ISSUE-16` |
| `TC-FOOD-05` | Scan macro rows across Dashboard, Search, Plate Serving, and Profile Targets (`P · C · F`) | **PARTIAL** | `P1` | `ISSUE-09` |
| `TC-STRAT-01` | Open `CheckinReviewSheet` and tap **Accept & Update Program** (ritual, haptic, toast) | **FAIL** | `P1` | `ISSUE-05` |
| `TC-STRAT-02` | Switch Coaching Mode in Program Settings sheet and tap Customize split CTA | **FAIL** | `P1` | `ISSUE-04`, `ISSUE-07` |
| `TC-STRAT-03` | Inspect Expenditure Settings & More screen for jargon and version parity (`5.0.0+46`) | **FAIL** | `P2` | `ISSUE-14` |
| `TC-STRAT-04` | Pull-to-refresh consistency across Dashboard, Food Log, and Strategy | **PARTIAL** | `P2` | `ISSUE-17` |
| `TC-MOT-01` | Tap every `SiqueBouncy` CTA across onboarding, search, quick actions, and check-ins (single pulse) | **FAIL** | `P1` | `ISSUE-04` |
| `TC-MOT-02` | Overscroll on all scrollable screens/sheets on Android (Material 3 stretch, no iOS bounce) | **FAIL** | `P2` | `ISSUE-18` |
| `TC-MOT-03` | Open `BarcodeScannerSheet` with `disableAnimations == true` and scan unknown barcode | **FAIL** | `P2` | `ISSUE-19` |
| `TC-MOT-04` | Switch Dark/Light theme on Lottie assets, switch tabs, trigger `didHaveMemoryPressure` | **PARTIAL** | `P2` | `ISSUE-20` |
| `TC-MOT-05` | Push sub-screens and trigger async spinners/progress bars for visual consistency | **FAIL** | `P2` | `ISSUE-21` |
| `TC-A11Y-01` | TalkBack user focuses `BestMatchFoodCard` quick-stage button and double-taps | **FAIL** | `P0` | `ISSUE-02` |
| `TC-A11Y-02` | TalkBack navigation on `StagingPlateSheet`, `MacroGaugeRing` tooltip, `SiqueBouncy`, `GestureDetector`s | **FAIL** | `P1` | `ISSUE-06` |
| `TC-A11Y-03` | Measure touch targets on all pills, chips, avatar buttons, and onboarding controls (`>= 48dp`) | **FAIL** | `P1` | `ISSUE-07` |
| `TC-A11Y-04` | Verify WCAG 2.1 AA (`>= 4.5:1`) on all `<= 14px` coral text, badges, and SnackBar actions | **FAIL** | `P1` | `ISSUE-08` |
| `TC-A11Y-05` | Verify filled coral/success CTA foreground contrast via `sc.buttonText` (not `onPrimary`) | **PARTIAL** | `P2` | `ISSUE-13` |
| `TC-LAY-01` | Set Android system font scale to `2.0x` on `FoodSearchScreen`, `StagingPlateSheet`, and onboarding | **FAIL** | `P1` | `ISSUE-11` |
| `TC-LAY-02` | Render all secondary `Scaffold` screens on Android 15 edge-to-edge (3-button & gesture nav) | **FAIL** | `P1` | `ISSUE-12` |
| `TC-LAY-03` | Audit `11px` font floor, unbundled `FontWeight.w800`, Light `accentSoft`, shadows, hex colors | **FAIL** | `P1` | `ISSUE-10`, `ISSUE-13`, `ISSUE-22` |
| `TC-LAY-04` | Tab through multi-field forms via IME keyboard and swipe predictive-back with unsaved edits | **PARTIAL** | `P2` | `ISSUE-23` |
| `TC-PERF-01` | Open Micronutrient, Recipe, Staging Plate, Day Note, and Check-In History sheets with 25+ rows | **FAIL** | `P1` | `ISSUE-24` |
| `TC-PERF-02` | Scroll Dashboard / Quick Actions and open keyboard in modal sheets (layout & rebuild count) | **FAIL** | `P1` | `ISSUE-25` |
| `TC-PERF-03` | Rapid tab switch, profile edit, and widget disposal (`addPostFrameCallback`, `WidgetRef`, UI SQLite) | **FAIL** | `P1` | `ISSUE-26`, `ISSUE-27`, `ISSUE-28` |
| `TC-DATA-01` | Verify SQLite `WAL`, `foreign_keys`, `busy_timeout`, FTS5 triggers, and multi-tenant isolation | **PASS** | — | Verified healthy |
| `TC-DATA-02` | Hydrate domain models / replay runner with malformed or empty ISO date strings | **FAIL** | `P1` | `ISSUE-29` |
| `TC-DATA-03` | Trigger SQLite/DAO/coaching exception and verify debug log + Crashlytics non-fatal telemetry | **FAIL** | `P1` | `ISSUE-30` |
| `TC-SEC-01` | Verify `AndroidManifest.xml`, `build.gradle.kts` signing guards, and `.gitignore` secret hygiene | **PASS** | — | Verified healthy |
| `TC-SEC-02` | Launch online after remote session revocation/account deletion (`AuthNotifier.checkCurrentUser`) | **PARTIAL** | `P2` | `ISSUE-31` |
| `TC-SEC-03` | Check direct screen-level test coverage across all 35 files in `lib/presentation/screens/` | **PARTIAL** | `P2` | `ISSUE-32` |

---

## 2. Detailed Issue Breakdown (Issue → What Happened → Why It Happened → How to Fix Properly)

### `ISSUE-01` [`P0` · `TC-FOOD-01`]: Copy-Yesterday Undo Deletes Wrong Pre-Existing Food Entries
- **What Happened:**
  In `lib/presentation/screens/food_log_screen.dart:218–266`, `_copyYesterdayEntries` inserts each yesterday entry via `ref.read(dailyFoodLogsProvider.notifier).addEntry(...)` without storing the returned row IDs. When the user taps **Undo** on the SnackBar (`lines 250–263`), it runs:
  ```dart
  final toRemove = current
      .where((e) => e.date == todayStr && e.loggedAt.hour == hour)
      .toList()
      .reversed
      .take(count)
      .toList();
  ```
- **Why It Happened:**
  Copied entries preserve yesterday's minute (`entry.loggedAt.minute`), and `dailyFoodLogsProvider` orders entries chronologically by `logged_at` (not insertion order). If the user already had an entry at `12:45 PM` today and copied a `12:15 PM` item from yesterday, `.reversed.take(count)` deletes the user's pre-existing `12:45 PM` meal instead of the copied `12:15 PM` item. The same bug also occurs if the user logs another item within the 5-second Undo window.
- **How to Fix It Properly:**
  1. Capture every returned ID in `final insertedIds = <int>[];` during the `for (final entry in yesterdayEntries)` loop (matching `onEntryDuplicate` at `line 588`).
  2. In the Undo callback, remove **strictly** those IDs:
     ```dart
     for (final id in insertedIds) {
       ref.read(dailyFoodLogsProvider.notifier).removeEntry(id);
     }
     ```
  3. Migrate the SnackBar itself to `showSiqueSnackBar(..., aboveDock: true)` (see `ISSUE-03`).
  4. **Regression Test:** Add `TC-FOOD-01` in `test/regression/wave_m6_audit_test.dart`: seed today `12:45 PM` ("Chicken Bowl") and yesterday `12:15 PM` ("Oats"), tap Copy Yesterday on `12 PM`, tap Undo, and assert "Chicken Bowl" still exists and "Oats" is gone.

---

### `ISSUE-02` [`P0` · `TC-A11Y-01`]: Broken TalkBack Double-Tap Activation on `BestMatchFoodCard`
- **What Happened:**
  In `lib/presentation/widgets/food/best_match_food_card.dart:175–183`:
  ```dart
  Semantics(
    button: true,
    label: ...,
    child: ExcludeSemantics(
      child: SiqueBouncy(onTap: ...),
    ),
  )
  ```
  The outer `Semantics` node does **not** forward `onTap:`, while `ExcludeSemantics` strips the inner `SiqueBouncy`'s tap action from the accessibility tree.
- **Why It Happened:**
  `ExcludeSemantics` was added to prevent duplicate child text announcements, but the author forgot to wire `onTap:` on the outer `Semantics` widget—violating `DESIGN.md` (*"Don't put `excludeSemantics: true` around an interactive widget without forwarding `onTap`/`onLongPress`"*).
- **How to Fix It Properly:**
  1. Extract the tap callback (`final VoidCallback handleStageTap = ...;`) and pass `onTap: handleStageTap` to **both** the outer `Semantics(button: true, label: ..., onTap: handleStageTap, ...)` and the inner `SiqueBouncy(onTap: handleStageTap, ...)`.
  2. **Regression Test:** In `wave_m6_audit_test.dart`, enable `tester.ensureSemantics()`, locate the `BestMatchFoodCard` quick-stage `SemanticsNode`, and assert `node.getSemanticsData().hasAction(SemanticsAction.tap)` is `true` and invoking the semantic tap action stages the item.

---

### `ISSUE-03` [`P1` · `TC-FOOD-03`]: 24 Raw `.showSnackBar()` Calls Bypassing `showSiqueSnackBar()`
- **What Happened:**
  Out of 25 `.showSnackBar(` calls in `lib/presentation/`, only `lib/presentation/widgets/sique_snackbar_helper.dart:35` uses the unified helper. The other **24 sites** call raw `ScaffoldMessenger.of(context).showSnackBar(...)`:
  - `lib/presentation/widgets/strategy/checkin_review_sheet.dart:429, 465, 502, 560`
  - `lib/presentation/widgets/strategy/checkin_history_sheet.dart:69`
  - `lib/presentation/screens/food_log_screen.dart:252, 635, 669`
  - `lib/presentation/screens/food_search_screen.dart:272, 314, 365`
  - `lib/presentation/screens/quick_actions_sheet.dart:73, 93, 464`
  - `lib/presentation/screens/weight_log_modal.dart:141, 169`
  - `lib/presentation/screens/data_export_screen.dart:82`
  - `lib/presentation/screens/onboarding/auth_gate_screen.dart:58, 72`
  - `lib/presentation/widgets/google_account_card.dart:403`
  - `lib/presentation/widgets/food/batch_diary_toolbar.dart:73, 134`
  - `lib/presentation/widgets/food/staging_plate_sheet.dart:215, 292`
- **Why It Happened:**
  Wave M1 introduced `showSiqueSnackBar()` and migrated `DashboardScreen` and a few helpers, but left 24 pre-existing sites unmigrated. Several of these (`checkin_review_sheet.dart`, `food_search_screen.dart:272`) pop a modal/route back onto a root tab hosting the `92dp` floating navigation dock, causing the raw toast to render underneath the dock. `food_search_screen.dart:272` also reads `context.sc.cardElevated` inside an async modal callback without checking `mounted`.
- **How to Fix It Properly:**
  1. Extend `showSiqueSnackBar()` (if not already supported) to accept optional `SnackBarAction? action`, `Widget? content`, `Duration? duration`, and `bool aboveDock = false`, always calling `clearSnackBars()` first and using `sc.activeBlueText` (`#FF6482`) for action labels.
  2. Replace all 24 raw `.showSnackBar(` calls with `showSiqueSnackBar(...)`, setting `aboveDock: true` for any toast displayed over `ScaffoldWithNavBar` (Dashboard, Food Log, Strategy, More, or sheets that pop back to them) and `aboveDock: false` for standalone routes (`AuthGateScreen`, `DataExportScreen`).
  3. Capture `final bg = context.sc.cardElevated;` before `PlateServingSheet.show` (or check `if (!mounted) return;`) in `food_search_screen.dart:272`.
  4. **Verification:** `grep -rn "\.showSnackBar(" lib/presentation/` must return **only** `sique_snackbar_helper.dart`.

---

### `ISSUE-04` [`P1` · `TC-MOT-01`, `TC-STRAT-02`]: 19 `SiqueBouncy` Double-Haptic Stacking Bugs
- **What Happened:**
  Nineteen `SiqueBouncy` usages fire `AppHaptics.*` inside their `onTap:` callback **without** setting `enableHaptics: false` or passing a `haptic:` override:
  - `lib/presentation/widgets/strategy/checkin_review_sheet.dart:421, 457, 494, 552`
  - `lib/presentation/screens/onboarding/cards/card_01_goal.dart:138`
  - `lib/presentation/screens/onboarding/cards/card_03_weight_pacing.dart:695`
  - `lib/presentation/screens/onboarding/cards/card_04_activity_training.dart:298, 396`
  - `lib/presentation/screens/onboarding/cards/card_05_diet_preferences.dart:487, 562`
  - `lib/presentation/screens/quick_actions_sheet.dart:326, 387`
  - `lib/presentation/screens/strategy_screen.dart:531`
  - `lib/presentation/screens/food_search_screen.dart:579`
  - `lib/presentation/widgets/body_measurements_sheet.dart:215`
  - `lib/presentation/widgets/food_search_indian_staples.dart:217`
  - `lib/presentation/widgets/strategy/strategy_preferences_sheet.dart:114, 228`
  - `lib/presentation/widgets/timeline_hour_slot.dart:136`
- **Why It Happened:**
  `SiqueBouncy` defaults to `enableHaptics: true` and fires `AppHaptics.lightImpact()` on tap. When existing buttons (which already called `AppHaptics.selectionClick()` or `mediumImpact()`) were wrapped in `SiqueBouncy` during Waves M1–M3, the inner haptic calls were left behind, producing a double-buzz on every press.
- **How to Fix It Properly:**
  1. Add an optional `SiqueHapticType? haptic` parameter to `SiqueBouncy` (`none`, `selection`, `light`, `medium`, `heavy`), defaulting to `light` when `enableHaptics == true`.
  2. At all 19 sites, either pass `haptic: SiqueHapticType.selection` / `medium` and remove the inner `AppHaptics.*` call, or pass `enableHaptics: false` if the callback conditionally fires different haptics.
  3. **Verification:** Static check confirms zero `SiqueBouncy` blocks invoke `AppHaptics.` without `enableHaptics: false`.

---

### `ISSUE-05` [`P1` · `TC-STRAT-01`]: Incomplete `CheckinReviewSheet` Calibration Ritual & Flat Scroll Dump
- **What Happened:**
  In `lib/presentation/widgets/strategy/checkin_review_sheet.dart:85–102, 421–560`:
  - `SiqueLottie.checkinCalibrated` is mounted as a static `36×36` decorative header icon when the sheet opens instead of acting as the confirmation beat on **Accept & Update Program**.
  - Accepting still pops the sheet immediately and triggers the old `28×28` `SiqueSparkleBurst` inside a raw `SnackBar`.
  - All sections render in a single flat scroll dump without staged reveal.
- **Why It Happened:**
  Wave M5 swapped the Lottie asset into the sheet header to satisfy asset wiring, without refactoring the accept-flow state machine or section choreography from the M4/M5 plan.
- **How to Fix It Properly:**
  1. Add a `_isCalibrating` / `_accepted` state in `CheckinReviewSheet`. When **Accept & Update Program** is tapped, commit the check-in, fire a single `AppHaptics.successFeedback()`, and transition the CTA/overlay to an inline `SiqueLottie(assetPath: SiqueLottie.checkinCalibrated, size: 72, repeat: false)` confirmation beat (or instant static check when `MediaQuery.disableAnimationsOf(context)` is `true`).
  2. Hold ~650 ms (0 ms under reduced motion), then `Navigator.of(context).pop()` and call `showSiqueSnackBar(parentContext, ..., aboveDock: true)`.
  3. Wrap the three core review sections (Expenditure Delta → Target Delta → Action Deck) in `SiqueEntrance(index: 0/1/2)` for a crisp 3-beat reveal.

---

### `ISSUE-06` [`P1` · `TC-A11Y-02`]: TalkBack Reachability Gaps (`StagingPlateSheet`, `MacroGaugeRing`, `SiqueBouncy`, `GestureDetector`s, `IconButton`)
- **What Happened:**
  1. `lib/presentation/widgets/food/staging_plate_sheet.dart:369, 411`: `Dismissible` has **zero `customSemanticsActions`** (unlike `TimelineFoodCard`), and its inner `GestureDetector` (`line 411`) has no `Semantics` label/button role.
  2. `lib/presentation/widgets/macro_gauge_ring.dart:123–165`: `Semantics(container: true, excludeSemantics: true, ...)` wraps the adherence-neutral `Tooltip` (`line 165`), making the tooltip message completely invisible to TalkBack.
  3. `lib/presentation/widgets/sique_bouncy.dart`: Emits `Semantics(button: true, enabled: isInteractive)` unconditionally even when `onTap == null && onLongPress == null`, causing inert containers to announce as disabled buttons.
  4. Four interactive `GestureDetector`s lack `Semantics` wrappers: `card_06_tdee_blueprint.dart:400`, `staging_plate_sheet.dart:411`, `wizard_input_tiles.dart:194`, `seven_day_distribution_chart.dart:194`.
  5. `lib/presentation/widgets/body_measurements_sheet.dart:124`: `IconButton` is missing `tooltip:`.
- **Why It Happened:**
  Ad-hoc `Semantics` and `GestureDetector` usage without a shared accessibility checklist across modal sheets and custom charts.
- **How to Fix It Properly:**
  1. Add `Semantics(customSemanticsActions: {const CustomSemanticsAction(label: 'Remove item from plate'): ...})` around `StagingPlateSheet`'s `Dismissible` child, and wrap the `line 411` `GestureDetector` in `Semantics(button: true, label: 'Edit ${item.food.name} portion')`.
  2. In `MacroGaugeRing`, include the adherence-neutral guidance in the `Semantics(hint: 'Targets are ranges, not strict limits.')` or place `Tooltip` outside `excludeSemantics: true`.
  3. In `SiqueBouncy`, only set `button: true` when `isInteractive` (`onTap != null || onLongPress != null`).
  4. Add `Semantics(button: true, label: ...)` to the 4 unwrapped `GestureDetector`s and `tooltip: 'Edit body measurements'` at `body_measurements_sheet.dart:124`.

---

### `ISSUE-07` [`P1` · `TC-A11Y-03`]: 42+ Sub-48dp Touch Targets (`minHeight: 44` / `44×44`)
- **What Happened:**
  Forty-two `minHeight: 44` constraints plus `44×44` icon hitboxes (`food_search_screen.dart:625`, `profile_avatar_button.dart:37`) fall below Android Material 3's `48dp` minimum touch target:
  - `lib/presentation/screens/food_search_screen.dart:499, 625`
  - `lib/presentation/screens/onboarding/cards/card_02_biometrics.dart:489, 516`
  - `lib/presentation/screens/onboarding/cards/card_03_weight_pacing.dart:439, 702`
  - `lib/presentation/screens/onboarding/cards/card_04_activity_training.dart:241, 310`
  - `lib/presentation/screens/onboarding/cards/card_05_diet_preferences.dart:453, 570`
  - `lib/presentation/screens/plate_serving_sheet.dart:382`
  - `lib/presentation/screens/profile_targets/physical_stats_card.dart:67`
  - `lib/presentation/screens/strategy_screen.dart:383, 557`
  - `lib/presentation/screens/weight_log_modal.dart:509`
  - `lib/presentation/widgets/body_measurements_sheet.dart:223`
  - `lib/presentation/widgets/charts/metabolic_series_chart.dart:205`
  - `lib/presentation/widgets/date_carousel_ribbon.dart:103`
  - `lib/presentation/widgets/food/batch_diary_toolbar.dart:213, 227, 241, 254`
  - `lib/presentation/widgets/food/day_note_banner.dart:148`
  - `lib/presentation/widgets/food_search_indian_staples.dart:224, 403`
  - `lib/presentation/widgets/indian_serving_controls.dart:60, 168`
  - `lib/presentation/widgets/nutrition_summary_banner.dart:97`
  - `lib/presentation/widgets/physical_stats_summary_card.dart:59`
  - `lib/presentation/widgets/plate_metric_dials.dart:186, 282`
  - `lib/presentation/widgets/profile_avatar_button.dart:37`
  - `lib/presentation/widgets/sique_empty_state.dart:89`
  - `lib/presentation/widgets/strategy/metabolic_driver_summary_card.dart:210`
  - `lib/presentation/widgets/strategy/program_and_split_card.dart:113, 222`
  - `lib/presentation/widgets/strategy/seven_day_distribution_chart.dart:555`
  - `lib/presentation/widgets/strategy/strategy_preferences_sheet.dart:121, 243`
  - `lib/presentation/widgets/timeline_hour_slot.dart:220, 336`
  - `lib/presentation/widgets/weekly_challenge_card.dart:295`
  - `lib/presentation/widgets/workout_consistency_tracker.dart:135`
- **Why It Happened:**
  Earlier UI passes used iOS HIG's `44pt` target floor instead of Android Material 3's `48dp` standard specified in `DESIGN.md`.
- **How to Fix It Properly:**
  Update `minHeight: 44` → `minHeight: 48` (and `44×44` → `48×48` on `profile_avatar_button.dart` and `food_search_screen.dart:625`). Where compact visual pills are desired (`36–40dp` visible height), keep the visual decoration compact inside a `48dp` transparent `ConstrainedBox` + `HitTestBehavior.opaque` tap zone.

---

### `ISSUE-08` [`P1` · `TC-A11Y-04`]: 24+ Elevated Coral Rule WCAG 2.1 AA Contrast Failures
- **What Happened:**
  Small text (`<= 14px`), badges, links, and undo actions on `#2C2C2E` (`cardElevated`) or `accentSoft` use `#FF375F` (`sc.accent` / `sc.activeBlue` / `sc.calories`, `3.96:1` — fails AA `4.5:1`) instead of `#FF6482` (`sc.activeBlueText`):
  - **Flagship screens:** `lib/presentation/screens/dashboard_screen.dart:345` (`DEFICIT`/`SURPLUS` badge), `lib/presentation/screens/strategy_screen.dart:202` (`Set up your strategy`), `lib/presentation/widgets/food/staging_plate_sheet.dart:292, 519` (Clear Plate & inline Undo actions).
  - **Secondary screens & cards:** `about_screen.dart:183`, `more_screen.dart:526`, `calorie_target_card.dart:101`, `auth_gate_screen.dart:268`, `onboarding/cards/card_01`–`card_07` (`11–14px` `sc.activeBlue`/`sc.calories`), `data_export_dialogs.dart:87`, `google_account_card.dart:96, 331`, `health_connect_sync_card.dart:143`, `indian_serving_controls.dart:251`.
- **Why It Happened:**
  Authors reached for `sc.accent` or `sc.activeBlue` (intended for icons, fills, and large display numerals) instead of `sc.activeBlueText` on small dark-mode copy.
- **How to Fix It Properly:**
  Replace `sc.accent` / `sc.activeBlue` / `sc.calories` with `sc.activeBlueText` on all `Text` widgets with `fontSize <= 14` (and all `SnackBarAction` / `TextButton` labels on dark elevated surfaces).

---

### `ISSUE-09` [`P1` · `TC-FOOD-05`]: 4 Canonical Macro Order Violations (`Fat` Before `Carbs`)
- **What Happened:**
  Four surfaces display `Protein · Fat · Carbs` instead of the canonical `DESIGN.md` order **`Protein · Carbs · Fat`**:
  1. `lib/presentation/widgets/food/best_match_food_card.dart:133–153`
  2. `lib/presentation/screens/profile_targets/macro_distribution_card.dart`
  3. `lib/presentation/widgets/physical_stats_summary_card.dart`
  4. `lib/presentation/widgets/food/plate_serving_sections.dart`
- **Why It Happened:**
  Legacy MacroFactor-era P/F/C layouts were never updated when Sique standardized on P/C/F.
- **How to Fix It Properly:**
  Reorder all 4 widgets to `Protein · Carbs · Fat` (and update the stale comment in `dashboard_screen.dart:200` from `P/F/C` to `P/C/F`).

---

### `ISSUE-10` [`P1` · `TC-LAY-03`]: 15 Sub-11px Font Size Violations (`9px` and `10px`)
- **What Happened:**
  Fifteen text elements violate `DESIGN.md`'s `11px` absolute minimum font floor:
  - **`9px` (3):** `more_screen.dart:527` (`SYNC ACTIVE`), `best_match_food_card.dart:91` (`BEST MATCH`), `checkin_review_sections.dart:382`.
  - **`10px` (12):** `expenditure_settings_screen.dart:150, 197`, `card_03_weight_pacing.dart:729`, `body_measurements_sheet.dart:297`, `data_export_dialogs.dart:189`, `indian_serving_controls.dart:252`, `physical_stats_summary_card.dart:216`, `weekly_challenge_card.dart:427, 719`, `program_and_split_card.dart:283, 323`, `what_if_eta_simulator.dart:202`.
- **Why It Happened:**
  Micro-badges and dense chart captions shrank font sizes below `11px` to avoid wrapping instead of tightening padding or letter-spacing.
- **How to Fix It Properly:**
  Raise all 15 to `fontSize: 11`, using `letterSpacing: 0.4–0.5` and `maxLines: 1, overflow: TextOverflow.ellipsis` (or `FittedBox`) so they remain crisp and never clip.

---

### `ISSUE-11` [`P1` · `TC-LAY-01`]: 2.0x System Font Scale Clipping on Fixed-Height Controls
- **What Happened:**
  - `lib/presentation/screens/food_search_screen.dart:565`: `SizedBox(height: 58)` wraps the horizontal Recent & Frequent row (`13px * 2.0 = 26px` text + vertical padding + `48dp` action icon).
  - `lib/presentation/widgets/food/staging_plate_sheet.dart:534`: `SizedBox(width: double.infinity, height: 50)` wraps the primary `ElevatedButton` (`15px * 2.0 = 30px` text + button padding).
  - 29 fixed-height `SizedBox`/`Container` (`14–28dp`) wrappers directly constrain `Text` widgets across `card_02`–`card_06`, `strategy_setup_wizard.dart:622, 705`, `weight_trend_card.dart:255`, `about_screen.dart:170`, `quick_actions_sheet.dart:352`, and `workout_consistency_tracker.dart:82`.
- **Why It Happened:**
  Fixed `height:` values were tuned only at `1.0x` text scale. Because `main.dart` clamps `textScaler` to `1.0–2.0x`, users at `1.5x–2.0x` hit vertical clipping or `RenderFlex` overflow.
- **How to Fix It Properly:**
  1. Replace `SizedBox(height: 50)` on `staging_plate_sheet.dart:534` with `ConstrainedBox(constraints: const BoxConstraints(minHeight: 50), child: SizedBox(width: double.infinity, child: ElevatedButton(...)))`.
  2. Scale `food_search_screen.dart:565`'s horizontal list height dynamically (`(58.0 * MediaQuery.textScalerOf(context).scale(1.0)).clamp(58.0, 96.0)`) or use `SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(...))`.
  3. Audit the 29 fixed-height text containers and replace rigid `height:` with `minHeight:` or `FittedBox(fit: BoxFit.scaleDown)`.

---

### `ISSUE-12` [`P1` · `TC-LAY-02`]: 12 Full `Scaffold` Screens Missing `SafeArea` (Android 15 Edge-to-Edge)
- **What Happened:**
  Twelve `Scaffold` screens do not wrap their body in `SafeArea`: `about_screen.dart`, `account_profile_screen.dart`, `data_export_screen.dart`, `expenditure_settings_screen.dart`, `food_log_settings_screen.dart`, `food_search_screen.dart` (only `ListView` has bottom padding; empty/error states and `PlateReviewBar` do not consistently clear insets), `health_sync_settings_screen.dart`, `more_screen.dart`, `onboarding_flow_screen.dart`, `profile_targets_screen.dart`, and `strategy_screen.dart`.
- **Why It Happened:**
  On older Android versions, the OS drew opaque navigation bars outside the app viewport. On Android 15+ (`targetSdk 35`), edge-to-edge is enforced by default, placing bottom controls behind the system gesture/3-button bar unless `SafeArea(top: false)` or `MediaQuery.paddingOf(context).bottom` is applied.
- **How to Fix It Properly:**
  Wrap each screen's `Scaffold.body` in `SafeArea(top: false, child: ...)` (or append `MediaQuery.paddingOf(context).bottom` to scrollable bottom padding on screens with transparent edge-to-edge scrolling).

---

### `ISSUE-13` [`P2` · `TC-A11Y-05`, `TC-LAY-03`]: Token Purity Drift (`colorScheme.onPrimary`, Light `accentSoft`, Glow Shadow, Hardcoded Barrier)
- **What Happened:**
  1. **10 `colorScheme.onPrimary` bypasses:** `best_match_food_card.dart:93, 211, 222`, `data_export_dialogs.dart:31, 169`, `google_account_card.dart:239, 452, 459, 471`, `health_connect_sync_card.dart:189`.
  2. **Light `accentSoft` hue drift (`lib/presentation/theme/extensions/sique_colors.dart:106`):** Uses `0x18FF2D55` (iOS pink-red) instead of Light Coral `#C4163C` (`0x18C4163C`).
  3. **Colored `BoxShadow` glow (`lib/presentation/widgets/profile_avatar_button.dart:52`):** Paints `context.sc.activeBlue.withValues(alpha: 0.2)` glow shadow, violating Matte Obsidian flat tonal layering.
  4. **Hardcoded hex barrier (`lib/presentation/widgets/sique_dialog_helper.dart:11`):** Hardcodes `Color(0x80000000)` outside `theme/`.
- **Why It Happened:**
  Pre-v5 theme leftovers survived the `SiqueColors` migration.
- **How to Fix It Properly:**
  Replace all 10 `colorScheme.onPrimary` references with `context.sc.buttonText`; change `sique_colors.dart:106` to `Color(0x18C4163C)`; remove the colored `BoxShadow` in `profile_avatar_button.dart:52` (use a `1px` `sc.cardBorder` hairline instead); and read `barrierColor` from a `SiqueColors` scrim token.

---

### `ISSUE-14` [`P2` · `TC-STRAT-03`]: Jargon Leak (`'Bidirectional Smoothed'`) & Version Drift (`v5.1.0` vs `5.0.0+46`)
- **What Happened:**
  - `lib/presentation/screens/expenditure_settings_screen.dart:195` displays `'Bidirectional Smoothed'` in user-facing UI.
  - `lib/presentation/screens/more_screen.dart:123` hardcodes `'v5.1.0 • Adaptive Nutrition'` while `pubspec.yaml` declares `version: 5.0.0+46`.
- **Why It Happened:**
  Internal Kalman smoother terminology leaked into the settings tile, and the footer version string was edited manually instead of sourced from package metadata.
- **How to Fix It Properly:**
  Rename `'Bidirectional Smoothed'` to `'Balanced Trend'` (or `'Smoothed Daily Estimate'`), and resolve the displayed version from `PackageInfo.fromPlatform()` (with a single `AppVersion.display` fallback matching `pubspec.yaml`).

---

### `ISSUE-15` [`P1` · `TC-FOOD-02`]: `FoodSearchScreen` Staged-Tap Hijack & Orphaned Tray on Back Press
- **What Happened:**
  In `lib/presentation/screens/food_search_screen.dart:706, 725`, `onStagedTap: _openStagingSheet` is passed to both `BestMatchFoodCard` and `SearchFoodResultTile`. Once an item is staged (`1x`), tapping its badge again opens `StagingPlateSheet` instead of incrementing quantity. Additionally, `FoodSearchScreen` has no `PopScope`, so pressing Android Back with staged items leaves them silently orphaned in `plateStagingProvider`.
- **Why It Happened:**
  `onStagedTap` was wired to the sheet as a shortcut, overlapping with the dedicated bottom `PlateReviewBar`, and back-navigation cleanup was overlooked.
- **How to Fix It Properly:**
  Wire tapping the `+` / count chip on search cards to increment quantity (leaving `PlateReviewBar` to expand `StagingPlateSheet`), and wrap `FoodSearchScreen` in `PopScope(canPop: stagedItems.isEmpty, ...)` that prompts **Discard / Log / Cancel** when exiting with uncommitted staged items.

---

### `ISSUE-16` [`P2` · `TC-FOOD-04`]: Unvalidated Recipe Servings Yield in `StagingPlateSheet`
- **What Happened:**
  In `lib/presentation/widgets/food/staging_plate_sheet.dart:184–206`, `_promptSaveRecipe` validates `nameController` but ignores invalid values (`0`, `-2`, empty) in `servingsController`, silently coercing them via `recipe.safeServings`.
- **Why It Happened:**
  Only `nameError` was tracked in `StatefulBuilder`.
- **How to Fix It Properly:**
  Add `String? servingsError;`, validate `final parsed = int.tryParse(servingsController.text.trim()); if (parsed == null || parsed < 1 || parsed > 100)`, and add `textInputAction: TextInputAction.next` / `done` to both fields.

---

### `ISSUE-17` [`P2` · `TC-STRAT-04`]: Pull-to-Refresh Parity on `FoodLogScreen` and `StrategyScreen`
- **What Happened:**
  `DashboardScreen` provides `RefreshIndicator` to trigger `healthConnectSyncProvider.notifier.syncNow()`, whereas `FoodLogScreen` and `StrategyScreen` have no pull-to-refresh gesture.
- **Why It Happened:**
  Sync refresh was added only to the primary Dashboard tab.
- **How to Fix It Properly:**
  Wrap `StrategyScreen`'s scrollable body in `RefreshIndicator` wired to `healthConnectSyncProvider.notifier.syncNow()` + `showSiqueSnackBar(..., aboveDock: true)` on error (keep `FoodLogScreen` optional or add if Health Connect nutrition sync is enabled).

---

### `ISSUE-18` [`P2` · `TC-MOT-02`]: 8 Hardcoded iOS `BouncingScrollPhysics()` Calls
- **What Happened:**
  Eight screens/sheets hardcode `BouncingScrollPhysics()`: `welcome_screen.dart:105`, `strategy_screen.dart:182`, `weight_log_modal.dart:252`, `body_measurements_sheet.dart:477`, `checkin_history_sheet.dart:206`, `checkin_review_sheet.dart:77`, `collaborative_macro_editor_sheet.dart:145`, `metabolic_analytics_sheet.dart:164`.
- **Why It Happened:**
  iOS rubber-band physics were copied from Apple Health reference styling, contradicting Sique's native Android Material 3 guidelines.
- **How to Fix It Properly:**
  Remove `physics: const BouncingScrollPhysics()` at all 8 sites so Flutter uses Android's native Material 3 stretch overscroll (`AlwaysScrollableScrollPhysics` only where `RefreshIndicator` requires it).

---

### `ISSUE-19` [`P2` · `TC-MOT-03`]: `BarcodeReticleOverlay` Reduced-Motion & Missing `notFound` / Lock-On States
- **What Happened:**
  In `lib/presentation/widgets/food/barcode_reticle_overlay.dart:34–99`, when `MediaQuery.disableAnimationsOf(context)` is `true`, `showScanLine: !widget.detected` still paints a static coral laser line frozen at `0.5` across the viewfinder. Furthermore, the widget only accepts `bool detected`, lacking a `notFound` damped horizontal shake and spring bracket lock-on convergence.
- **Why It Happened:**
  Reduced motion stopped the `AnimationController` at `0.5` without hiding the scan line, and the `notFound` state from the M5 plan was omitted.
- **How to Fix It Properly:**
  1. Set `showScanLine: !disableAnimations && widget.state == BarcodeReticleState.scanning`.
  2. Replace `bool detected` with `enum BarcodeReticleState { scanning, detected, notFound }`, adding spring bracket convergence on `detected` and a damped horizontal shake + error tint on `notFound` (instant tint swap under reduced motion).

---

### `ISSUE-20` [`P2` · `TC-MOT-04`]: `SiqueLottie` Fill-Layer Delegates & Unbounded Static Cache
- **What Happened:**
  In `lib/presentation/widgets/sique_lottie.dart` and `assets/lottie/*.json`, `ValueDelegate.strokeColor` overrides strokes on `pulse_ring`, `plate_outer`, and `milestone_halo`, leaving any `fl` (fill) shapes inside those layers unthemed across Dark/Light transitions. `SiqueLottie._cache` is also a static `Map` with no eviction hook on `didHaveMemoryPressure()`.
- **Why It Happened:**
  Delegates were scoped only to `strokeColor`, and memory-pressure eviction was omitted.
- **How to Fix It Properly:**
  Strip unused `fl` shapes from stroke-only ring layers (or add matching `ValueDelegate.color` delegates) and expose `SiqueLottie.clearCache()` invoked from a `WidgetsBindingObserver.didHaveMemoryPressure` hook in `main.dart`.

---

### `ISSUE-21` [`P2` · `TC-MOT-05`]: 15 Raw Progress Indicators & 20 Raw `MaterialPageRoute`s
- **What Happened:**
  - **13 `CircularProgressIndicator` + 2 `LinearProgressIndicator`:**
    `delete_account_dialog.dart:145`, `food_log_settings_screen.dart:425`, `health_sync_settings_screen.dart:249`, `auth_gate_screen.dart:216`, `card_07_save_strategy.dart:397`, `onboarding_flow_screen.dart:427` (`Linear`), `strategy_setup_wizard.dart:264` (`Linear`), `export_card_tile.dart:110, 138`, `barcode_scanner_sheet.dart:363`, `google_account_card.dart:314, 450, 569`, `plate_metric_dials.dart:107`, `sique_controls.dart:91`.
  - **20 raw `MaterialPageRoute`s:** `delete_account_dialog.dart:43`, `dashboard_screen.dart:175`, `food_search_screen.dart:49, 53`, `more_screen.dart:482, 576`, `nutrient_explorer_screen.dart:17`, `auth_gate_screen.dart:39, 44, 256`, `onboarding_flow_screen.dart:346`, `strategy_setup_wizard.dart:218`, `welcome_screen.dart:43, 78`, `strategy_screen.dart:28, 117`, `google_account_card.dart:286`, `physical_stats_summary_card.dart:52`, `recent_workout_card.dart:108`, `program_and_split_card.dart:73`.
- **Why It Happened:**
  Inline spinners and default Material routes predated `AppMotion` and were never consolidated into shared helpers.
- **How to Fix It Properly:**
  1. Create a lightweight `SiqueSpinner` (`strokeWidth: 2.2`, `strokeCap: StrokeCap.round`, themed color) and replace all 13 `CircularProgressIndicator`s; upgrade the 2 wizard `LinearProgressIndicator`s to `SiqueAnimatedBar`.
  2. Introduce a shared `SiquePageRoute<T>` (respecting `disableAnimationsOf(context)` and Android predictive back) and route pushes through it (or configure `PageTransitionsTheme` globally in `AppTheme` so every `MaterialPageRoute` automatically inherits Sique's transition curve).

---

### `ISSUE-22` [`P2` · `TC-LAY-03`]: 108 Unbundled `FontWeight.w800` Usages
- **What Happened:**
  `pubspec.yaml` bundles `Inter` weights `400, 500, 600, 700, 900` and aliases `weight: 800` to `Inter-Bold.ttf`, yet **108 `FontWeight.w800` usages** exist across `lib/presentation/` (including `dashboard_screen.dart:160` and `macro_gauge_ring.dart:174`).
- **Why It Happened:**
  Developers used `w800` expecting ExtraBold weight, which silently collapses to `w700` and contradicts `DESIGN.md` (*"avoid `FontWeight.w800` until an ExtraBold asset is bundled; use `700` (Bold) or `900` (Black)"*).
- **How to Fix It Properly:**
  Choose **one** clean path:
  - **Option A (Recommended, zero APK bloat):** Batch-replace all 108 `FontWeight.w800` references with `FontWeight.w700` (section headers/labels) or `FontWeight.w900` (hero KPI numerals) and remove the aliased `weight: 800` entry from `pubspec.yaml`.
  - **Option B:** Bundle the real `Inter-ExtraBold.ttf` asset (~100 KB), wire `weight: 800` to it in `pubspec.yaml`, and update `DESIGN.md`.

---

### `ISSUE-23` [`P2` · `TC-LAY-04`]: 34 Text Inputs Missing `textInputAction` & Missing `PopScope` Unsaved-Edit Guards
- **What Happened:**
  34 of 43 `TextField`/`TextFormField` widgets lack `textInputAction`:
  - `nutrient_explorer_screen.dart:328`
  - `card_02_biometrics.dart:590, 613`, `card_03_weight_pacing.dart:298`, `card_06_tdee_blueprint.dart:238`
  - `physical_stats_card.dart:376, 400, 531`, `quick_actions_sheet.dart:541`, `body_measurements_sheet.dart:636`
  - `data_export_dialogs.dart:60, 73, 199`
  - `barcode_scanner_sheet.dart:291`, `day_note_banner.dart:333`, `nutrition_label_ocr_sheet.dart:119, 125`
  - `quick_add_macros_sheet.dart:210, 222, 240, 258, 277`
  - `recipe_builder_sheet.dart:74, 85, 102, 119, 140, 157, 600, 605, 611`
  - `staging_plate_sheet.dart:159, 170`, `collaborative_macro_editor_sheet.dart:595`.
  Only 3 `PopScope` guards exist app-wide; multi-field edit modals (`RecipeBuilderSheet`, `BodyMeasurementsSheet`, `CollaborativeMacroEditorSheet`, `PlateServingSheet`, `QuickAddMacrosSheet`) discard unsaved input immediately on an accidental Android back swipe.
- **Why It Happened:**
  Form focus traversal and dirty-state back guards were not standardized in modal sheets.
- **How to Fix It Properly:**
  Set `TextInputAction.next` (advancing focus) on intermediate inputs and `TextInputAction.done` (triggering submit/unfocus) on final inputs across all 34 fields. Add lightweight `isDirty` + `PopScope(canPop: !isDirty, ...)` discard confirmation to the 5 multi-field edit sheets.

---

### `ISSUE-24` [`P1` · `TC-PERF-01`]: 5 Surviving `shrinkWrap: true` Lists in Modal Sheets & Banners
- **What Happened:**
  Five `shrinkWrap: true` list builders remain:
  1. `lib/presentation/widgets/food/day_note_banner.dart:222`
  2. `lib/presentation/widgets/food/micronutrient_breakdown_sheet.dart:88`
  3. `lib/presentation/widgets/food/recipe_builder_sheet.dart:479`
  4. `lib/presentation/widgets/food/staging_plate_sheet.dart:361`
  5. `lib/presentation/widgets/strategy/checkin_history_sheet.dart:205`
- **Why It Happened:**
  Modal sheets placed `ListView` inside `Column(mainAxisSize: MainAxisSize.min)` using `shrinkWrap: true`, forcing O(N) upfront layout of every child on frame 1.
- **How to Fix It Properly:**
  Refactor each sheet body to `CustomScrollView` + `SliverList.builder` (or `Expanded` + `ListView.builder` inside a `DraggableScrollableSheet` / bounded `ConstrainedBox`), removing `shrinkWrap: true`.

---

### `ISSUE-25` [`P1` · `TC-PERF-02`]: 8 `IntrinsicHeight` Traps & 9 `MediaQuery.of(context)` Rebuild Traps
- **What Happened:**
  - **8 `IntrinsicHeight` usages:** `dashboard_screen.dart:328` (wraps `DynamicExpenditureCard` + `WeightTrendCard` with live sparklines!), `scaffold_with_nav_bar.dart:170`, `auth_gate_screen.dart:107`, `quick_actions_sheet.dart:157, 218`, `goal_and_metabolic_hero_card.dart:379`, `workout_stats_hero_grid.dart:111, 122`.
  - **9 `MediaQuery.of(context)` usages:** `plate_serving_sheet.dart:270`, `quick_actions_sheet.dart:499`, `weight_log_modal.dart:204`, `barcode_scanner_sheet.dart:142`, `micronutrient_breakdown_sheet.dart:33`, `quick_add_macros_sheet.dart:147`, `recipe_builder_sheet.dart:431`, `staging_plate_sheet.dart:244`, `food_search_indian_staples.dart:335`.
- **Why It Happened:**
  `IntrinsicHeight` was used to equalize two side-by-side card heights (triggering double layout passes on complex painters), and `MediaQuery.of(context)` subscribes the entire widget to every MediaQuery aspect (rebuilding whole sheets on every keyboard-frame tick).
- **How to Fix It Properly:**
  1. Replace all 9 `MediaQuery.of(context).*` calls with granular `MediaQuery.viewInsetsOf(context)`, `MediaQuery.sizeOf(context)`, and `MediaQuery.paddingOf(context)`.
  2. Remove `IntrinsicHeight` from `dashboard_screen.dart:328` and `scaffold_with_nav_bar.dart:170` (use matching `minHeight` constraints or consistent card internal spacing instead). Wrap the floating dock's `BackdropFilter` in a `RepaintBoundary`.

---

### `ISSUE-26` [`P1` · `TC-PERF-03`]: 4 Surviving `final WidgetRef ref` Constructor Fields
- **What Happened:**
  Four profile-target cards still accept `final WidgetRef ref` via constructor:
  1. `lib/presentation/screens/profile_targets/calorie_target_card.dart:17`
  2. `lib/presentation/screens/profile_targets/goal_selection_card.dart:17`
  3. `lib/presentation/screens/profile_targets/physical_stats_card.dart:19`
  4. `lib/presentation/screens/profile_targets/protein_preference_card.dart:15`
- **Why It Happened:**
  Cards were extracted from a parent `ConsumerWidget` without converting them to `ConsumerWidget` themselves.
- **How to Fix It Properly:**
  Convert all 4 to `ConsumerWidget` / `ConsumerStatefulWidget` and remove `required this.ref` from their constructors.

---

### `ISSUE-27` [`P1` · `TC-PERF-03`]: 43 Direct `databaseProvider` Reads in Presentation (5 Inside `build()`)
- **What Happened:**
  Presentation widgets read `databaseProvider` directly in 43 places, including synchronous SQLite reads inside `build()` at `dashboard_screen.dart:283`, `nutrient_explorer_screen.dart:31`, `weekly_challenge_card.dart:30, 590`, and `strategy_preferences_sheet.dart:186`.
- **Why It Happened:**
  Quick settings/DAO lookups bypassed Riverpod providers, coupling UI directly to SQLite and running sync I/O on the UI thread during rebuilds.
- **How to Fix It Properly:**
  Move the 5 `build()`-time SQLite reads into Riverpod providers (e.g., `goalMilestoneCelebratedProvider(goalKey)` so `onGoalMilestoneReached` also invalidates cleanly instead of mutating SQLite behind the UI's back) and progressively route remaining DAO reads through repository/query providers.

---

### `ISSUE-28` [`P2` · `TC-PERF-03`]: `addPostFrameCallback` Scheduled Inside `build()` (2 Sites)
- **What Happened:**
  `lib/presentation/widgets/weekly_challenge_card.dart:129` (also the largest file in the repo at `1,139 LOC`) and `lib/presentation/widgets/weight_trend_card.dart:88` schedule `WidgetsBinding.instance.addPostFrameCallback` inside `build()`.
- **Why It Happened:**
  Side-effect triggers (animations/celebrations) were placed inline in `build()` rather than in lifecycle hooks.
- **How to Fix It Properly:**
  Move both callbacks into `initState()`, `didUpdateWidget()`, or Riverpod's `ref.listen()`.

---

### `ISSUE-29` [`P1` · `TC-DATA-02`]: 23 Throwing `DateTime.parse(...)` Calls in `lib/domain/`
- **What Happened:**
  Twenty-three model/algorithm parsers call `DateTime.parse(...)` directly without fallback:
  - `lib/domain/algorithms/expenditure_replay_runner.dart:741, 746`
  - `lib/domain/models/body_measurement_entry.dart:104, 114`
  - `lib/domain/models/lifestyle_models.dart:27, 135, 136, 138`
  - `lib/domain/models/macro_program.dart:253, 254, 330, 337`
  - `lib/domain/models/weekly_challenge_model.dart:208, 209, 211, 213, 236, 237, 239, 241`
  - `lib/domain/models/workout_session.dart:77, 78, 85`
- **Why It Happened:**
  Model `fromMap`/`fromJson` constructors assumed every persisted or cloud-synced timestamp is valid ISO-8601. One corrupted backup or Firestore field throws an uncaught `FormatException` and crashes the entire provider/screen.
- **How to Fix It Properly:**
  Replace all 23 with `DateTime.tryParse(raw)` with a safe fallback (e.g., `DateTime.fromMillisecondsSinceEpoch(0)` or `now` + `developer.log`) and add a unit test feeding malformed timestamps to each model's `fromMap`/`fromJson`.

---

### `ISSUE-30` [`P1` · `TC-DATA-03`]: 31 Silent Empty `catch (_) {}` Blocks Across `data/`, `domain/`, and `presentation/`
- **What Happened:**
  Excluding intentional platform-channel/preload no-ops (`app_haptics.dart:50,57,64,71,83,95`, `sique_lottie.dart:40`), **31 empty `catch (_) {}` blocks** silently swallow errors with zero logging or Crashlytics reporting:
  - **Data / SQLite / Auth:** `app_database.dart:706, 713, 750`, `app_database_coaching.dart:154, 188`, `coaching_data_aggregator.dart:322`, `coaching_snapshot_builders.dart:705`, `barcode_dao.dart:223`, `biometrics_dao.dart:153`, `challenge_rule_evaluator.dart:653, 723`, `challenges_dao.dart:152, 251, 615`, `expenditure_dao.dart:101`, `fasting_dao.dart:70`, `food_dao.dart:682, 709`, `firebase_auth_repository.dart:238`.
  - **Domain:** `week_rebalance_helper.dart:117, 141, 186`, `whole_food_hint_service.dart:481, 513`, `weekly_challenge_model.dart:121`.
  - **Providers & UI:** `auth_providers.dart:302`, `cloud_sync_providers.dart:83`, `expenditure_sync_service.dart:580`, `strategy_providers.dart:522`, `data_export_screen.dart:140`, `barcode_scanner_sheet.dart:193`.
- **Why It Happened:**
  Defensive try/catches were added to prevent crashes in edge cases, but without observability they hide real SQLite schema errors, auth token failures, and coaching bugs in production.
- **How to Fix It Properly:**
  Replace `catch (_) {}` with `catch (e, st)` logging via `developer.log(..., name: '...', error: e, stackTrace: st)` and reporting unexpected non-test failures in `data/` and `auth` to `FirebaseCrashlytics.instance.recordError(e, st, fatal: false)` (guarded so unit tests without Firebase initialized don't throw).

---

### `ISSUE-31` [`P2` · `TC-SEC-02`]: Stale Cached Auth Session on Remote Revocation (`AuthNotifier.checkCurrentUser`)
- **What Happened:**
  In `lib/presentation/providers/auth_providers.dart:134–143`, `checkCurrentUser()` updates state when `currentUser != null`, but does nothing when `_authRepo.getCurrentUser()` returns `null`.
- **Why It Happened:**
  Intended to preserve offline access, but Firebase Auth returns the cached `currentUser` offline; a `null` return indicates an explicitly signed-out or revoked session.
- **How to Fix It Properly:**
  When `state is AuthAuthenticated` and `_authRepo.getCurrentUser()` confirms `null` (not a `PlatformException`/network error), verify whether the session is genuinely signed out (e.g., via `authStateChanges().first` or a dedicated `isSignedOutConfirmed` check) and transition cleanly to `AuthUnauthenticated` without wiping local guest data unexpectedly, prompting re-auth for cloud sync.

---

### `ISSUE-32` [`P2` · `TC-SEC-03`]: 7 Screen/Card Files With Zero Direct Test Imports
- **What Happened:**
  Seven files under `lib/presentation/screens/` are not directly imported by any file in `test/`: `card_01_goal.dart`, `card_04_activity_training.dart`, `card_06_tdee_blueprint.dart`, `goal_selection_card.dart`, `macro_distribution_card.dart`, `physical_stats_card.dart`, `protein_preference_card.dart`.
- **Why It Happened:**
  Onboarding and Profile Targets tests only covered subsets of the wizard/cards.
- **How to Fix It Properly:**
  Add widget smoke + `2.0x` text-scale + `P · C · F` macro-order assertions for these 7 files inside `test/regression/wave_m6_audit_test.dart` alongside regression tests for `TC-FOOD-01`, `TC-A11Y-01`, `TC-A11Y-02`, `TC-MOT-01`, `TC-LAY-01`, and `TC-DATA-02`.

---

## 3. Execution Waves & Verification Checklist for Antigravity

### Wave M6a — `P0` Blockers & TalkBack Fixes
- [ ] `ISSUE-01` (`TC-FOOD-01`): Track exact `insertedIds` in `food_log_screen.dart` `_copyYesterdayEntries` Undo.
- [ ] `ISSUE-02` (`TC-A11Y-01`): Forward `onTap:` on `BestMatchFoodCard` outer `Semantics`.
- [ ] `ISSUE-06` (`TC-A11Y-02`): Fix `StagingPlateSheet` `Dismissible` `CustomSemanticsAction` + `GestureDetector` semantics, `MacroGaugeRing` tooltip reachability, `SiqueBouncy` inert `Semantics(button:)`, 4 unwrapped `GestureDetector`s, and `body_measurements_sheet.dart:124` tooltip.

### Wave M6b — Motion, Haptics, Lottie & SnackBar Unification
- [ ] `ISSUE-03` (`TC-FOOD-03`): Migrate all 24 raw `.showSnackBar(` calls to `showSiqueSnackBar()`.
- [ ] `ISSUE-04` (`TC-MOT-01`): Fix all 19 `SiqueBouncy` double-haptic sites.
- [ ] `ISSUE-05` (`TC-STRAT-01`): Complete `CheckinReviewSheet` inline `checkinCalibrated` accept ritual + 3-beat `SiqueEntrance` reveal.
- [ ] `ISSUE-18` (`TC-MOT-02`): Remove all 8 `BouncingScrollPhysics()` calls.
- [ ] `ISSUE-19` (`TC-MOT-03`): Fix `BarcodeReticleOverlay` reduced-motion scan line + add `BarcodeReticleState.notFound` shake & lock-on spring.
- [ ] `ISSUE-20` (`TC-MOT-04`): Fix `SiqueLottie` fill delegates + `didHaveMemoryPressure` cache eviction.
- [ ] `ISSUE-21` (`TC-MOT-05`): Unify 15 raw progress indicators + global `PageTransitionsTheme` / `SiquePageRoute`.

### Wave M6c — Design Taste, WCAG AA Contrast, 2.0x Scale & Edge-to-Edge
- [ ] `ISSUE-07` (`TC-A11Y-03`): Upgrade all 42+ `minHeight: 44` / `44×44` targets to `48dp`.
- [ ] `ISSUE-08` (`TC-A11Y-04`): Fix all 24+ Elevated Coral Rule violations (`sc.activeBlueText`).
- [ ] `ISSUE-09` (`TC-FOOD-05`): Fix all 4 `Fat`-before-`Carbs` macro-order inversions to `Protein · Carbs · Fat`.
- [ ] `ISSUE-10` (`TC-LAY-03`): Raise all 15 sub-11px fonts (`9px`/`10px`) to `>= 11px`.
- [ ] `ISSUE-11` (`TC-LAY-01`): Fix `FoodSearchScreen` `height: 58`, `StagingPlateSheet` `height: 50`, and fixed-height text wrappers for `2.0x` text scale.
- [ ] `ISSUE-12` (`TC-LAY-02`): Add `SafeArea(top: false)` / bottom inset clearance to all 12 uncovered `Scaffold` screens.
- [ ] `ISSUE-13` (`TC-A11Y-05`): Replace 10 `colorScheme.onPrimary` with `sc.buttonText`, fix Light `accentSoft` (`0x18C4163C`), remove `ProfileAvatarButton` glow shadow, tokenize `SiqueDialogHelper` barrier.
- [ ] `ISSUE-14` (`TC-STRAT-03`): Replace `'Bidirectional Smoothed'` with plain consumer copy and fix `v5.1.0` vs `5.0.0+46` version drift.
- [ ] `ISSUE-15` & `ISSUE-16` (`TC-FOOD-02`, `TC-FOOD-04`): Fix `FoodSearchScreen` staged-tap increment + back-press tray guard, and validate `StagingPlateSheet` recipe servings `>= 1`.
- [ ] `ISSUE-17` (`TC-STRAT-04`): Add `RefreshIndicator` to `StrategyScreen`.
- [ ] `ISSUE-22` (`TC-LAY-03`): Resolve all 108 `FontWeight.w800` sites (map to `w700`/`w900` or bundle `Inter-ExtraBold.ttf`).
- [ ] `ISSUE-23` (`TC-LAY-04`): Add `textInputAction` to all 34 inputs and `isDirty` `PopScope` guards to the 5 multi-field edit sheets.

### Wave M6d — Performance, Architecture, Crash Hardening & Regression Suite
- [ ] `ISSUE-24` (`TC-PERF-01`): Remove all 5 `shrinkWrap: true` lists.
- [ ] `ISSUE-25` (`TC-PERF-02`): Replace all 9 `MediaQuery.of(context)` calls with granular `*Of(context)` and eliminate `IntrinsicHeight` traps in `DashboardScreen` & `ScaffoldWithNavBar`.
- [ ] `ISSUE-26` (`TC-PERF-03`): Refactor all 4 `final WidgetRef ref` cards to `ConsumerWidget`.
- [ ] `ISSUE-27` & `ISSUE-28` (`TC-PERF-03`): Move the 5 `build()` SQLite reads behind Riverpod providers and move the 2 `addPostFrameCallback`s out of `build()`.
- [ ] `ISSUE-29` (`TC-DATA-02`): Replace all 23 throwing `DateTime.parse(...)` calls in `lib/domain/` with safe `DateTime.tryParse(...)`.
- [ ] `ISSUE-30` (`TC-DATA-03`): Add `developer.log` + non-fatal Crashlytics reporting to all 31 silent `catch (_) {}` blocks.
- [ ] `ISSUE-31` (`TC-SEC-02`): Reconcile confirmed `null` Firebase sessions in `AuthNotifier.checkCurrentUser()`.
- [ ] `ISSUE-32` (`TC-SEC-03`): Create `test/regression/wave_m6_audit_test.dart` covering `TC-FOOD-01`, `TC-A11Y-01`, `TC-A11Y-02`, `TC-MOT-01`, `TC-LAY-01`, `TC-DATA-02`, and the 7 untested screen/card files.

### Final Verification Commands
```bash
flutter analyze --no-pub
flutter test
```
