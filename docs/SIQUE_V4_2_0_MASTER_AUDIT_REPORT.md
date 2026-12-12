# Sique v4.2.0 (`macrofactor-flutter`) — Master QA, UI/UX, Food Catalog & Engineering Audit Report

> **Target Repo:** `https://github.com/h4rysh/macrofactor-flutter` (`MF REA/app`)  
> **Audited Ref:** `main` @ `9cbb1e0` (`version: 4.2.0+43`, Strategy Hub V2, Check-In V2 & 57-Template Challenges)  
> **Audit Date:** 2026-12-08  
> **Scope:** Full codebase inspection (221 Dart files under `lib/`), `assets/database/foods_master.db` (4,349 rows), 450 bundled food SVGs, SQLite v1→v8 migrations, Kalman V5 / Check-In V2 / Challenges engines, crypto/backup/CSV layers, and native Android Kotlin/Manifest/Gradle configuration.

---

## Executive Scorecard

| Audit Domain | Score | Summary |
| :--- | :---: | :--- |
| **1. Functional, Math & Data Integrity** | **7.0 / 10** | Strong Kalman V5 & rollback transaction architecture, but 6 P0 blockers: deactivated-context modal crash risk, Check-In V2 mislabeling *Current Target* as *14d Avg Intake*, 2.5× raw-mode calorie corruption on dry grains, missing `READ_HEALTH_DATA_HISTORY`, heuristic catalog sync skipping future DB upgrades, and incomplete account deletion reset. |
| **2. UI & Design Taste (Matte Obsidian)** | **6.5 / 10** | Solid token foundation, undermined by parallel `Apple*`/`Sique*` primitive systems, 3 conflicting primary CTA colors, missing `NoSplash.splashFactory`, full-sheet `BackdropFilter` abuse, hardcoded iOS/rainbow hexes, raw `🔥` emojis, WCAG AA SnackBar/dialog contrast failures, and 850ms stagger chains. |
| **3. UX, Onboarding & Service Recovery** | **7.2 / 10** | Good swipe-delete undo and search empty states, but onboarding Step 1 animates *backwards*, Card 7 Health Connect toggle defaults ON without requesting permissions, `Copy Yesterday` lacks Undo in 2 of 3 entry points, and `QuickAddMacrosSheet` overwrites manual calories. |
| **4. Food Catalog & Search (`foods_master.db`)** | **5.5 / 10** | **40+ everyday Indian/street/Indo-Chinese/Middle-Eastern dishes missing** (shawarma, chicken fried rice, kothu parotta, momos, alfaham, etc.), **26.2% synthetic variant clone bloat** (1,140/4,349 rows) breaking FTS5 rankings, and **443 of 450 bundled SVGs unused**. |
| **5. Performance, Lifecycle & Hygiene** | **7.0 / 10** | Synchronous SQLite reads inside hot `build()` methods (`FoodLogScreen`, `GoalAndMetabolicHeroCard`, `WeeklyChallengeCard`, `MetabolicAnalyticsSheet`), missing global `FlutterError.onError`/`ErrorWidget.builder`, and 12+ orphaned UI files. |
| **6. Security, Privacy, DB & Release** | **7.8 / 10** | Strong AES-256-GCM + PBKDF2 backup crypto (`Isolate.run`), v1→v8 WAL migrations, CSV formula-injection sanitizer, `allowBackup="false"`, and fail-fast release signing. Gaps: R8 shrinking disabled in `build.gradle.kts`, missing `READ_HEALTH_DATA_HISTORY`, and Android home widget prefs surviving account deletion. |

---

## 1. P0 Blockers (Must Fix Before Release)

### [P0-1] Deactivated `BuildContext` Crash Risk in `QuickActionsSheet`
- **Location:** `lib/presentation/screens/quick_actions_sheet.dart:174-177`
- **Issue:** Tapping **Log Scale Weight** calls `Navigator.pop(context);` and immediately calls `WeightLogModal.show(context);` using the already-popped sheet's `BuildContext`. Every other tile in the same file (`lines 88, 155, 191`) correctly captures `final nav = Navigator.of(context);` before popping.
- **Required Fix:** Capture `final nav = Navigator.of(context);`, call `nav.pop()`, then call `WeightLogModal.show(nav.context)`.

### [P0-2] `CheckinReviewSheet` Mislabels *Current Target* as *14d Avg Intake*
- **Location:** `lib/presentation/widgets/strategy/checkin_review_sheet.dart:293-310`
- **Issue:**
  1. Under **METABOLIC MATH BREAKDOWN**, the row labeled `'14d Avg Intake'` displays `${rec.previousAverageCalories.round()} kcal/day` — the exact same variable shown on `line 183` as `'Current Target'`.
  2. Directly below (`line 304`), `'Trend Weight Shift vs Target'` displays `rec.calorieDelta / 7700.0 * 7.0`, which converts the *recommended calorie adjustment* back to kg/wk instead of showing the user's actual observed weight-trend delta.
- **Required Fix:** Expose and render actual `avgIntakeKcal14d` and observed `trendWeightShiftVsTargetKgPerWeek` from `rec.signalSummary` (with a clear `"Insufficient intake logs"` fallback when null).

### [P0-3] `PlateServingSheet` Raw-Mode 2.5× Multiplier Corrupts Already-Raw IFCT Foods
- **Location:** `lib/presentation/screens/plate_serving_sheet.dart:147-166, 261-271`
- **Issue:** `_isGrainOrLentil` matches any food containing `rice`, `dal`, `lentil`, `chana`, `rajma`, `beans`, or `oats`. Toggling **Raw** multiplies `caloriesPer100g` and all macros by `2.5x`. Many ICMR-NIN IFCT 2017 entries (e.g., dry oats, raw brown rice, dry moong dal) are *already* dry/raw (~340–380 kcal/100g), producing **~875–950 kcal/100g** (higher than pure fat).
- **Required Fix:** Only display/apply the cooked→raw 2.5× toggle when `widget.food.caloriesPer100g < 220` (or the food explicitly denotes cooked/boiled preparation).

### [P0-4] `AndroidManifest.xml` Missing `READ_HEALTH_DATA_HISTORY` (Silently Breaks 90-Day Sync)
- **Location:** `android/app/src/main/AndroidManifest.xml:11-17` vs `lib/presentation/screens/health_sync_settings_screen.dart:163-166`
- **Issue:** `HealthSyncSettingsScreen` lets users select **30 Days** or **90 Days** (`hc_trailing_days`), but `AndroidManifest.xml` does not declare `android.permission.health.READ_HEALTH_DATA_HISTORY`. Without it, Android Health Connect silently caps reads to 30 days prior to initial permission grant.
- **Required Fix:** Add `<uses-permission android:name="android.permission.health.READ_HEALTH_DATA_HISTORY" />` to `AndroidManifest.xml` and request historical read permission when 90-day sync is chosen.

### [P0-5] Existing Users Will Never Receive Updated `foods_master.db` on App Upgrade
- **Location:** `lib/data/local/app_database.dart:415-443`
- **Issue:** `_syncBundledMasterCatalogIfStale()` skips merging the bundled `foods_master.db` whenever `foodCount >= 2400 && nutrientFactCount > 0 && barcodeCount >= 20 && verifiedTagCount > 0 && refRowCount == 4 && eggCategoryFixed == 1`. Any future catalog update (adding shawarma/chicken fried rice, deduplicating clones, updating icons/tags) will be **completely ignored** for existing installs.
- **Required Fix:** Track an explicit integer `bundled_catalog_version` in `app_settings` (e.g., `const int currentCatalogVersion = 2;`), compare it on startup, and merge/sync/rebuild FTS5 cleanly whenever `storedVersion < currentCatalogVersion`.

### [P0-6] Account Deletion Leaves User on `MoreScreen` & Retains Home Widget / Custom Data
- **Locations:**
  - `lib/presentation/screens/auth/delete_account_dialog.dart:35-40`
  - `lib/presentation/providers/auth_providers.dart:200-217`
  - `lib/data/local/dao/profile_dao.dart:371-394`
  - `android/app/src/main/kotlin/com/h4rysh/sique/SiqueMacroWidgetProvider.kt`
- **Issue:**
  1. On successful `deleteAccount()`, `DeleteAccountDialog` only calls `Navigator.of(context).pop(true)`, dropping the user back onto `MoreScreen` with a wiped profile instead of resetting routes to `WelcomeScreen`.
  2. `AuthNotifier._invalidateUserDataProviders()` does not clear `plateStagingProvider`, `fastingSessionProvider`, `weeklyMacroProgramProvider`, `weeklyChallengesProvider`, or `bodyMeasurementsProvider`.
  3. `ProfileDao.clearAllData()` preserves user-created custom foods (`id < 0` / non-bundled `source`) and `barcode_cache`.
  4. Android `sique_macro_widget_prefs` SharedPreferences is never cleared, leaving deleted calorie/macro numbers visible on the home screen widget.
- **Required Fix:** Navigate via `Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false)`, clear all in-memory providers, wipe custom user foods + `barcode_cache`, and expose a `clearMacros` MethodChannel call to reset `SiqueMacroWidgetProvider`.

---

## 2. P1 High-Severity Functional & Logic Bugs

### [P1-1] Food Entry Edit Deletes & Re-Inserts (Data Loss & ID Mutation)
- **Location:** `lib/presentation/screens/food_log_screen.dart:118-137`
- **Issue:** `_onEntryTap` edits an entry by calling `removeEntry(entry.id)` followed by `addEntry(...)`. If `addEntry` throws, the meal is permanently deleted; otherwise its row ID mutates.
- **Required Fix:** Implement an atomic `updateFoodLog(...)` in `FoodDao` and `DailyFoodLogsNotifier`.

### [P1-2] Onboarding Card 7 Health Connect Switch Defaults ON Without Requesting Permissions
- **Location:** `lib/presentation/screens/onboarding/cards/card_07_save_strategy.dart:33, 211`
- **Issue:** `_healthConnectEnabled` defaults to `true`, so the switch renders ON, but `requestPermissions()` is only called inside `onChanged`. Leaving it ON and tapping *Enter Sique Dashboard* never prompts for Health Connect permissions.
- **Required Fix:** Default `_healthConnectEnabled` to `false` (reflecting actual `syncState.hasPermissions`), or trigger `requestPermissions()` before finishing if enabled.

### [P1-3] Onboarding Step 1 Progress Bar Animates Backwards
- **Location:** `lib/presentation/screens/onboarding/onboarding_flow_screen.dart:344`
- **Issue:** `TweenAnimationBuilder` tweens from `begin: 0.22` to `end: (_currentStep + 1) / 7 = 0.1428` on Step 1, visually shrinking the progress bar backwards.
- **Required Fix:** Compute `progress = (_currentStep + 2) / (_totalSteps + 1)` so Step 1 starts at **25%** (Goal Gradient Effect) and advances smoothly to 100%.

### [P1-4] Android Home Screen Widget Shows Negative Calories When Over Target
- **Location:** `android/app/src/main/kotlin/com/h4rysh/sique/SiqueMacroWidgetProvider.kt:85-86`
- **Issue:** When `caloriesRemaining < 0`, the widget displays `"-240 kcal left"` and `"P -12g · C -30g · F -5g"`.
- **Required Fix:** When `kcal < 0`, display `"+${-kcal} kcal over"` (adherence-neutral) and clamp remaining macros or format excess cleanly (`+${-m}g`).

### [P1-5] `SiqueBouncy` Delays `onTap` by 80ms, Fires Haptics on Cancelled Taps & Drops Focus Support
- **Location:** `lib/presentation/widgets/sique_bouncy.dart:51-90`
- **Issue:**
  1. `_releaseWithDwell` delays `widget.onTap` inside an `80ms` `Timer` and uses `DateTime.now()` instead of `clock.now()` (causing sluggish taps and flaky fake-async widget tests).
  2. `_handleTapDown` triggers `AppHaptics.lightImpact()` on finger down even if the user scrolls away and cancels the tap.
  3. Lacks `FocusableActionDetector` and keyboard focus highlight ring (which `AppleBouncy` has).
- **Required Fix:** Invoke `widget.onTap` immediately on `TapUp`, fire haptics on `TapUp`, use `clock.now()`, and port `FocusableActionDetector` from `AppleBouncy`.

### [P1-6] `PlateServingSheet` & `StagingPlateSheet` Step by `0.5` for `Grams`
- **Locations:** `lib/presentation/screens/plate_serving_sheet.dart:621-698`, `lib/presentation/widgets/food/staging_plate_sheet.dart:244`
- **Issue:** Incrementing/decrementing gram units by `0.5g` makes adjusting 100g → 150g require 100 taps.
- **Required Fix:** Use unit-aware step sizes (`isGrams ? 10.0 : 0.5`, min `isGrams ? 5.0 : 0.25`).

### [P1-7] `StrategyScreen` First-Run Banner Doesn't Reactively Dismiss
- **Location:** `lib/presentation/screens/strategy_screen.dart:151`
- **Issue:** `db.getSetting('strategy_program_finalized', 'false')` is read synchronously inside `build()` without watching a Riverpod provider.
- **Required Fix:** Watch a dedicated `strategyFinalizedProvider` or settings revision provider that updates when `StrategySetupWizard` / onboarding finalizes.

### [P1-8] `ExpenditureKalmanV5` Mutates Sodium History on Incomplete Days
- **Location:** `lib/domain/algorithms/expenditure_kalman_v5.dart:211-222, 332-345`
- **Issue:** `_computeHeteroscedasticR(input)` appends to `_sodiumHistory14` and updates `_prevSodiumMg` *before* the `if (!input.isDayComplete) return;` guard. Re-processing an incomplete day mutates sodium history.
- **Required Fix:** Only mutate `_sodiumHistory14` and `_prevSodiumMg` when `input.isDayComplete` is true (use read-only sodium lookup for incomplete-day measurement updates).

### [P1-9] `BackupCodec` Defaults Missing `iconSvg` to Non-Existent `'i10.svg'`
- **Location:** `lib/data/utils/backup_codec.dart:288, 336`
- **Issue:** Both `foodLogFromMap` and `foodFromMap` default missing `iconSvg` to `'i10.svg'`, which does not exist in `assets/foods/` and isn't in `FoodSvgIcon`'s remap map.
- **Required Fix:** Default to `'i1.svg'`.

---

## 3. Food Catalog & Search UX Overhaul (`assets/database/foods_master.db`)

### 3.1 Missing Everyday Indian, Street, Indo-Chinese & Middle-Eastern Foods (40+ Confirmed Gaps)
Direct SQLite audit of all **4,349 rows** in `foods_master.db` confirmed **0 matches** for:
- **Middle-Eastern, Grill & Wraps:** `shawarma` (chicken roll / plate / rumali / kubboos), `alfaham` / `al faham`, `grill chicken`, `mandi`, `kathi roll`, `chicken roll`, `egg roll`, `paneer roll`, `frankie`, `wrap`, `falafel`, `hummus`, `fried chicken`, `chicken 65`, `haleem`, `rumali roti`.
- **Indo-Chinese & Fast Casual:** `chicken fried rice`, `egg fried rice`, `veg fried rice`, `schezwan fried rice`, `hakka noodles`, `schezwan noodles`, `chicken noodles`, `gobi manchurian`, `veg manchurian`, `chilli chicken`, `chilli paneer`, `momos` (steamed / fried / tandoori), `spring roll`, `maggi`.
  - Currently, searching **`"noodles"`** returns only `Idiyappam (String Hoppers)` and `Namkeen Sev (Besan Crisps)`.
  - Currently, searching **`"hakka"`** returns **`Tomato (Tamatar)`** (substring match inside Tamil alias `"thakkali"`).
- **South Indian, Bakery & Daily Staples:** `kothu parotta` (chicken / egg / veg), `egg puff`, `bonda`, `bajji`, `rajma chawal`, `sandwich` (grilled veg / chicken / club), `pasta`, `brown bread`, `ice cream`, `milkshake`, `coke` / `pepsi`, `biscuit`, `dark chocolate`, `protein bar`, and plain `peanut butter` (currently buried behind `Banana Peanut Butter Mass Shake` rows).

**Action:** Curate and seed a verified **60–80 dish Urban Indian / Street / Indo-Chinese / Middle-Eastern / Gym Staples Pack** into `foods_master.db` with realistic `portion_units` (`1 roll`, `1 plate`, `1 piece`, `1 bowl`, `100g`), accurate macros, vernacular aliases, and verified `diet_tags` / `allergen_tags`. Bump `bundled_catalog_version` so existing installs receive it.

### 3.2 Deduplicate 26.2% Synthetic Variant Bloat (`1,140 / 4,349` Rows)
`foods_master.db` contains **1,140 rows** with synthetic size/prep suffixes (`Fresh ·`: 250, `Regular Serving`: 195, `Extra Protein`: 175, `Low Oil / Air-Fried`: 175, `Large / Double`: 173, `- Standard`: 108, `Light / Diet Prep`: 50, `Mini / Small`: 30, `Small / Half`: 27).
- **Observed FTS5 Ranking Failures:**
  - `"chicken"` → Top 4 results are 4 identical `Chicken Methi` regional clones (`North / South / East / West Style`, all `175 kcal, 18.5g P`) above `Chicken Breast` and `Chicken Curry`.
  - `"dosa"` → Top 5 results are 5 `Set Dosa / Sponge Dosa` clones (`Standard`, `Large / Double`, `Mini / Small`, `With Butter / Ghee`, identical `179 kcal/100g`) before `Masala Dosa`.
  - `"biryani"` → Top 6 results omit `Chicken Biryani` entirely because of `Regular Serving` clones of Mutton/Egg/Prawn Biryani.
  - Absurd synthetic rows exist (e.g., `Dominos Margherita Slice (Fresh · Low Oil / Air-Fried)`).
- **Action:** Remove synthetic serving-size (`Mini / Small`, `Small / Half`, `Large / Double`, `Regular Serving`), oil (`Low Oil / Air-Fried`), and duplicate regional style clones—relying on `PortionUnit` and `OilModifier` in `PlateServingSheet` instead—while preserving any existing food IDs referenced by user `food_logs` via migration/remap or soft-hiding from search.

### 3.3 Asset Bloat: 443 of 450 Bundled Food SVGs Are Unused
- `assets/foods/` ships **450 SVG files**, yet `foods_master.db` only assigns **10 distinct `icon_svg` values** (`i2.svg`: 2,100 foods / 48%; `i14.svg`: 924; `i1.svg`: 372; plus `veg`, `meat`, `grain`, `dairy`, `i8.svg`, `i9.svg`, `i11.svg` which remap to 5 SVGs).
- **Action:** Either map food categories to a curated ~25–40 SVG set and delete the remaining ~410 unused SVGs from `assets/foods/` to cut APK/AAB size, or assign distinct SVGs across categories.

### 3.4 Search, Alias & Filter UX Fixes
- **Token-Level Vernacular Aliases (`lib/presentation/widgets/food_search_indian_staples.dart:102`):** Upgrade `IndianFoodAliases.resolveAlias(query)` from exact full-string lookup to per-token translation (e.g., `"boiled anda"` → `"boiled egg"`, `"kozhi biryani"` → `"chicken biryani"`, `"chicken chawal"` → `"chicken rice"`), and include regional aliases for `parotta`, `shawarma`, `kothu`, `chai`, `curd`.
- **Normalize `region` Column & Add Filters:** Consolidate 16 inconsistent region strings (`North Indian` / `North India` / `North`, `South Indian` / `South India` / `South`, `Pan-Indian` / `India`) and add `Street Food` and `Indo-Chinese` filter pills in `FoodSearchScreen`.
- **Fix Empty-Query Sort (`lib/data/local/dao/food_dao.dart:519`):** Order `searchFoodsFiltered('')` by `is_verified DESC, name ASC` instead of `id ASC`.
- **De-Clutter `SearchFoodResultTile` (`lib/presentation/widgets/food/search_food_result_tile.dart:54-75`):** Replace the 5 bordered colored `AppleBadge` pills per row with one clean tabular macro line (`240 kcal · 18P · 22C · 8F`) + optional single verified/density micro-tag.
- **Fix Staged Checkmark Tap (`lib/presentation/screens/food_search_screen.dart:77, 650`):** Show a staged quantity badge (`2×`) or open `StagingPlateSheet` when tapping an already-staged item instead of silently duplicating it.

---

## 4. UI & Design Taste Audit (Matte Obsidian Enforcement)

### 4.1 Eliminate Dual `Apple*` / `Sique*` Primitive Systems & iOS Cosplay
- **Migrate & Delete Legacy `Apple*` Files:** Replace all usages of `AppleBouncy`, `AppleTactileCard`, `AppleGlassCard`, `AppleBadge`, `AppleSheetGrabber`, `AppleStaggeredEntrance`, `apple_skeleton.dart`, and `apple_skeleton_shimmer.dart` with unified `SiqueBouncy` (after fixing P1-5), `SiqueTonalCard`, `SiqueSheetGrabber`, `SiqueEntrance`, and `SiqueShimmer`.
- **Add `NoSplash.splashFactory` (`lib/presentation/theme/app_theme.dart:64`):** Set `splashFactory: NoSplash.splashFactory` and `highlightColor: Colors.transparent` globally in `AppTheme.darkTheme`.
- **Remove Platform Leaks:**
  - Replace `Switch.adaptive` with a unified native Matte Obsidian `Switch` / `SiqueSwitch` in `strategy_screen.dart:429`, `health_sync_settings_screen.dart:396`, `card_06_tdee_blueprint.dart:195`, and `card_07_save_strategy.dart:206`.
  - Remove `CupertinoPageTransitionsBuilder` (`app_theme.dart:261-262`) and unused `cupertino_icons: ^1.0.8` (`pubspec.yaml`).
  - Add explicit `SegmentedButtonThemeData` and `ChipThemeData` to `AppTheme.darkTheme` so `MoreScreen` (`line 154`) and `StrategyScreen` (`line 456`) stop inheriting default M3 styling.

### 4.2 Color Discipline, Primary CTA Unification & Contrast Fixes
- **Unify Surface Tokens (`lib/presentation/theme/tokens/app_colors.dart:14-30`):** Align canvas (`#09090B`), card (`#111115`), elevated (`#191920`), and hairline (`rgba(255,255,255,0.065)`) consistently (removing the `#0B0B0E` vs `#09090B` split).
- **Unify Primary CTAs to `#FAFAFA` / `#09090B`:** Update `AppTheme.darkTheme.elevatedButtonTheme`, `StrategyScreen` (`Refigure Split`, `Start Strategy Setup`), `GoalAndMetabolicHeroCard` (`Weekly Check-In Ready`), `FoodLogScreen` empty state (`Log Food`), and `HealthSyncSettingsScreen` (`Grant Read Permissions`, `Retry`) to use `AppColors.buttonBackground` / `AppColors.buttonText`. Reserve `AppColors.calories` (`#FF5722`) strictly for calorie telemetry.
- **Remove Hardcoded iOS & Rainbow Colors:**
  - Replace `0xFF34C759`, `0xFFFF9500`, `0xFFFF453A` in `health_sync_settings_screen.dart:62, 205-228, 418` and `data_export_screen.dart:506` with `AppColors.success` / `AppColors.warning` / `AppColors.errorText`.
  - Replace the 5 hardcoded Material rainbow hexes in `weekly_challenge_card.dart:102-119` and purple hexes in `timeline_hour_slot.dart:134-142` with restrained design-system tokens.
  - Replace hardcoded `0xFFFAFAFA` / `0xFF09090B` in `quick_actions_sheet.dart:558, 567` with `AppTheme.buttonBackground` / `AppTheme.buttonText`.
- **Fix WCAG AA Contrast Failures:**
  - `checkin_review_sheet.dart:366, 424`: Remove `backgroundColor: AppColors.calories` from SnackBars (3.1:1 contrast fails WCAG AA 4.5:1); use default `AppColors.cardElevated`.
  - `delete_account_dialog.dart:64, 114`: Style destructive button with `AppColors.errorText` + `AppColors.buttonText` instead of white text on `#FF5722`.
- **Fix Destructive Action Semantics:** Change `Delete All My Data` (`more_screen.dart:268`) and `Delete Weight Log` (`weight_log_modal.dart:245, 456`) from `AppTheme.calories` to `AppColors.errorText`. Change `TimelineFoodCard` swipe-delete (`timeline_food_card.dart:62`) from `AppTheme.protein` to `AppColors.errorText` and add a `'Delete'` label.
- **Remove Full-Sheet `BackdropFilter`s & Translucent Cards:**
  - Strip `BackdropFilter(sigma: 25)` from full modal sheets in `quick_actions_sheet.dart:123, 430` (`QuickActionsSheet` & `DayNoteSheet`), `goal_questionnaire_sheet.dart:229`, and `food_detail_modal.dart:165` (delete `FoodDetailModal` as dead code). Keep blur strictly on floating chrome (`ScaffoldWithNavBar`, `PersistentSearchBar`, `SiqueFrostedChrome`).
  - Remove `.withValues(alpha: 0.85–0.90)` on card backgrounds in `dashboard_screen.dart:371`, `macro_gauge_ring.dart:44`, and `expenditure_card.dart:36`.

### 4.3 Typography, Adherence-Neutrality, Layout & Accessibility
- **Strip Raw `🔥` Emojis:** Remove `'🔥'` from `nutrition_summary_banner.dart:55`, `timeline_food_card.dart:116`, and `timeline_hour_slot.dart:152`; use `'kcal'` or monochrome vector icons.
- **Enforce `FontFeature.tabularFigures()` Everywhere Numbers Change:** Add to `_WhatIfEtaSimulator` (`checkin_review_sheet.dart:476`), `_BestMatchFoodCard` (`food_search_screen.dart:775-803`), `PlateServingSheet` sticky CTA (`line 858`), `Card07SaveStrategy` (`lines 112, 391`), `TimelineHourSlot` subtotals (`lines 150-176`), `DateCarouselRibbon` day numbers (`line 231`), `StagingPlateSheet` (`lines 222, 301`), `QuickAddMacrosSheet` inputs, and `BarcodeScannerSheet` (`line 301`).
- **Fix Adherence-Neutrality Regressions:**
  - `macro_gauge_ring.dart:57, 247`: Change `Curves.easeOutBack` (950ms) to `Curves.easeOutCubic` (450ms) so hitting 100% doesn't overshoot into the overflow arc; paint the overflow arc in `AppTheme.calmOverBudget` (`#818CF8`) instead of `AppTheme.neutralInfo` (Carbs cyan).
  - `dashboard_screen.dart:362-366`: Make Energy Balance `SURPLUS` color and helper copy goal-aware (never amber warning / `"lean tissue accrual"` during Fat Loss).
- **Flatten Card-in-Card Clutter (`goal_and_metabolic_hero_card.dart`):** Replace 6 nested bordered `cardElevated` sub-boxes inside `SiqueTonalCard` with clean hairline dividers and typographic spacing.
- **Eliminate Sluggish Staggers:** Remove `AppleStaggeredEntrance` from `MoreScreen` (9 tiles / ~850ms delay + duplicate `index: 4`) and cap `DashboardScreen` / `StrategyScreen` entrance to `<= 200ms` total.
- **Enforce `>= 48dp` Touch Targets & Clean Semantics:** Fix `TimelineHourSlot` empty capsules (`28dp` → `48dp`), `DashboardScreen` quick pills (`44dp`) & avatar (`36dp` wrapper → `48dp` hit area), `PersistentSearchBar` trailing icons (`44dp` → `48dp`), `GoalAndMetabolicHeroCard` & `WeeklyChallengeCard` pills (`44dp` → `48dp`), `MetabolicAnalyticsSheet` close (`44dp` → `48dp`), and `main.dart` volatile-banner dismiss (`36dp` → `48dp`). Remove nested `ProfileAvatarButton.onTap` inside `more_screen.dart:289`.
- **Copy & Icon Polish:** Replace ASCII `'->'` in `strategy_screen.dart:401-403` with a trailing `Icons.arrow_forward_rounded`; change `PersistentSearchBar` Quick Add icon from `Icons.restaurant_menu_rounded` to `Icons.bolt_rounded`; standardize primary CTAs to sentence case.

---

## 5. UX Flows & Service Recovery Improvements

- **Onboarding Card 6 → Card 7 Alignment:** Remove the redundant 48px calorie hero from Card 7 (focus Card 7 cleanly on saving/syncing), or display `widget.program.dailyAverageCalories` instead of `monday.calories` so Workout-Shifted programs don't contradict Card 6.
- **Complete Undo Coverage:** Add 5-second Undo SnackBars to:
  - `FoodLogScreen` empty-state **Copy Yesterday** (`food_log_screen.dart:410`)
  - `QuickActionsSheet` **Copy Yesterday** (`quick_actions_sheet.dart:54`)
  - `WeeklyChallengeCard` **Swap** & **Not for me** when `currentValue == 0` (`weekly_challenge_card.dart:393, 434`)
  - `StagingPlateSheet` decrement-to-zero item removal
- **Fix `QuickAddMacrosSheet` (`lib/presentation/widgets/food/quick_add_macros_sheet.dart:39-189`):**
  - Initialize `_nameCtrl` empty with `hintText: 'e.g., Chicken Shawarma'` (fall back to `'Quick Add Macros'` on submit).
  - Track `_userEditedCalories` so `_recalcKcalIfAuto()` stops overwriting manually entered calories.
  - Add a `MealType` selector pill row.
- **Upgrade `StagingPlateSheet`:** Allow tapping any staged item to open `PlateServingSheet` to edit its portion unit or oil modifier.
- **Add Manual "Sync Now" Button to `HealthSyncSettingsScreen`:** Trigger sync when switching `30 Days ↔ 90 Days` or via an explicit button (not only on error).
- **`BarcodeScannerSheet` Polish (`lib/presentation/widgets/food/barcode_scanner_sheet.dart:70, 123`):** Log packaged foods with `OilModifier.none` instead of `OilModifier.standard`, and reset `_lastScannedCode` on failed lookups so rescanning works.
- **`MetabolicSeriesChart` Scrubbing UX (`lib/presentation/widgets/charts/metabolic_series_chart.dart:102-117`):** Add a subtle `×` chip on the scrubbed readout so users know how to clear the pinned cursor, and replace `InkWell` with `SiqueBouncy` on `30D / 90D / ALL`.
- **Deduplicate `WhatIfEtaSimulator`:** Consolidate `CheckinReviewSheet._WhatIfEtaSimulator` and `MetabolicAnalyticsSheet.WhatIfEtaSimulator` into one shared widget, and clearly label it as *"Preview only"* (or add an *"Apply pace"* action).

---

## 6. Architecture, Performance, Reliability & Release Readiness

### Performance & Reliability
1. **Move Synchronous SQLite Reads Out of `build()` into Memoized Riverpod Providers:**
   - `food_log_screen.dart:283-289`: `db.getFoodLogsForDate(yesterdayStr)` & `db.foodDao.getDailyCalorieTotals()`
   - `goal_and_metabolic_hero_card.dart:57`: `db.biometricsDao.getStepsRange(...)`
   - `weekly_challenge_card.dart:131, 294`: `WholeFoodHintService.suggestFixingFoods(...)` & `db.challengesDao.getDailyCompletionDots(...)`
   - `metabolic_analytics_sheet.dart:53, 73`: `db.biometricsDao.getStepsRange(...)` & `db.fastingDao.getRecentFasts(...)`
2. **Add Global Error Boundaries (`lib/main.dart`):** Wire `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and a calm Matte Obsidian `ErrorWidget.builder`. Sanitize raw exception text in `DatabaseErrorFallbackApp` so internal paths aren't shown in release builds.
3. **Use `clockProvider` in `CheckinHistorySheet` (`checkin_history_sheet.dart:69`):** Replace `DateTime.now()` with `ref.watch(clockProvider)()`.

### Dead Code & Cleanup
- Delete 10 orphaned legacy onboarding files: `lib/presentation/screens/onboarding/steps/step_01_health_connect.dart` through `step_23_medical_disclaimer.dart` (only `step_24_program_ready.dart` is referenced).
- Delete orphaned `lib/presentation/screens/food_detail_modal.dart` (0 external references).
- Delete dead `Positioned(bottom: 0, child: SizedBox(height: 110))` in `lib/presentation/screens/food_log_screen.dart:519-524`.
- Update stale `User-Agent` in `lib/data/services/open_food_facts_service.dart:49` from `SiqueNutrition/3.1` to `SiqueNutrition/4.2`.

### Security & Release Build
- **Enable R8 Shrinking (`android/app/build.gradle.kts:80-89`):** Add `isMinifyEnabled = true`, `isShrinkResources = true`, and `proguardFiles(...)` to the `release` buildType.
- **Optional Crypto Hardening (`lib/data/utils/backup_crypto.dart`):** Raise default PBKDF2 iterations toward `210,000+` for new encrypted backups (retaining `minIterations = 10000` for backward decryption) and bind canonical envelope metadata as AES-GCM `aad`.
- **Verified Passing Controls (Keep Intact):** AES-256-GCM + PBKDF2 in `Isolate.run`, 18-table `BackupCodec` with range clamping, `CsvSanitizer` formula-injection guards, SQLite WAL/FK/transactional v1→v8 migrations, `allowBackup="false"`, `usesCleartextTraffic="false"`, and fail-fast release signing.

---

## 7. Phased Execution Checklist for Antigravity

### Phase 1 — P0 Correctness & Release Blockers
- [ ] Fix `QuickActionsSheet` popped `BuildContext` before `WeightLogModal.show` (`quick_actions_sheet.dart:174`)
- [ ] Fix `CheckinReviewSheet` `'14d Avg Intake'` and `'Trend Weight Shift vs Target'` real signal values (`checkin_review_sheet.dart:293-310`)
- [ ] Guard `PlateServingSheet` 2.5× raw-mode multiplier with `caloriesPer100g < 220` (`plate_serving_sheet.dart:147-166`)
- [ ] Add `READ_HEALTH_DATA_HISTORY` to `AndroidManifest.xml`
- [ ] Replace heuristic `_syncBundledMasterCatalogIfStale` with explicit `bundled_catalog_version` (`app_database.dart:415`)
- [ ] Fix `DeleteAccountDialog` / `AuthNotifier` / `ProfileDao` / `SiqueMacroWidgetProvider` full wipe + route reset to `WelcomeScreen`
- [ ] Fix `SiqueMacroWidgetProvider.kt` negative over-target calorie formatting
- [ ] Fix `FoodLogScreen._onEntryTap` atomic SQL `UPDATE` instead of delete+insert
- [ ] Fix `ExpenditureKalmanV5` sodium history mutation on incomplete days + `BackupCodec` `'i10.svg'` → `'i1.svg'`

### Phase 2 — Food Catalog & Search Overhaul
- [ ] Deduplicate 1,140 synthetic variant rows in `foods_master.db` and normalize `region` strings
- [ ] Seed 60–80 missing Indian/street/Indo-Chinese/Middle-Eastern/gym foods (shawarma, chicken/egg/veg/schezwan fried rice, hakka/schezwan noodles, kothu parotta, momos, alfaham, grill chicken, chicken 65, chilli chicken, manchurian, rolls/frankie, egg puff, maggi, plain peanut butter, protein bar, etc.) with realistic `portion_units` and bump `bundled_catalog_version`
- [ ] Upgrade `IndianFoodAliases` to token-level replacement and add `Street Food` / `Indo-Chinese` filters
- [ ] Fix `FoodDao.searchFoodsFiltered('')` sort order (`is_verified DESC, name ASC`)
- [ ] Clean `SearchFoodResultTile` badge soup into one tabular macro line + staged count badge on `+`
- [ ] Prune ~410–443 unused SVGs from `assets/foods/` or map categories properly

### Phase 3 — UI & Design Taste Unification (Matte Obsidian)
- [ ] Upgrade `SiqueBouncy` (instant `onTap`, `TapUp` haptics, `clock.now()`, `FocusableActionDetector`), migrate all `Apple*` usages, and delete `apple_*.dart`
- [ ] Add `NoSplash.splashFactory`, `SegmentedButtonThemeData`, and `ChipThemeData` to `AppTheme.darkTheme`; remove `Switch.adaptive`, `CupertinoPageTransitionsBuilder`, and `cupertino_icons`
- [ ] Standardize all primary CTAs to `#FAFAFA` / `#09090B`; fix WCAG AA contrast on Check-In SnackBars and `DeleteAccountDialog`
- [ ] Replace hardcoded iOS/rainbow hexes, destructive orange styling, full-sheet `BackdropFilter`s, translucent card backgrounds, and raw `🔥` emojis
- [ ] Fix `MacroGaugeRing` curve (`easeOutCubic`) & overflow color (`calmOverBudget`), Energy Balance goal-awareness, `GoalAndMetabolicHeroCard` nesting, `MoreScreen` stagger removal, `tabularFigures()`, and `>= 48dp` tap targets

### Phase 4 — UX Polish, Performance, Cleanup & Verification
- [ ] Fix Onboarding Step 1 backwards progress bar, Card 6→7 calorie alignment, and Card 7 Health Connect permission toggle
- [ ] Fix `QuickAddMacrosSheet` (empty label hint, manual calorie lock, meal selector), `StagingPlateSheet` (tap-to-edit + gram steppers), `BarcodeScannerSheet` (`OilModifier.none` + rescan reset), and missing Undo SnackBars
- [ ] Move synchronous `build()` DB queries into memoized Riverpod providers and deduplicate `WhatIfEtaSimulator`
- [ ] Wire global `FlutterError.onError` / `PlatformDispatcher.instance.onError` / `ErrorWidget.builder` in `main.dart`
- [ ] Delete 10 orphaned onboarding step files + `FoodDetailModal` + dead `FoodLogScreen` placeholder; enable R8 in `build.gradle.kts`
- [ ] Run `flutter analyze && flutter test` and verify zero issues and 100% test pass rate
