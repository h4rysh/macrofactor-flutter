# Sique Audit Remediation — Detailed Change Report

**Date:** 2026-12-21  
**Project:** `sique` (`com.h4rysh.sique`) · **Version:** `5.0.1+47`  
**Diff Summary:** **16 files changed** (`+342 / -75` lines across 14 Dart files + `pubspec.yaml`, plus `assets/database/foods_master.db` repaired & vacuumed).  
**Related Docs:**
- Audit Report: `docs/SIQUE_STATIC_AUDIT_REPORT.md`
- Implementation Plan: `docs/SIQUE_REMEDIATION_IMPLEMENTATION_PLAN.md`

---

## 1. Portion Defaults, Indian Serving Logic & Raw-Grain Math (`FIX-01`, `FIX-02`, `FIX-03`, `FIX-04`)

### What Changed
1. **`lib/domain/nutrition/portion_conversion_service.dart`**
   - Added `PortionConversionService.defaultPortionSettingSmart = 'Smart (Food Default)'`.
   - Updated `resolveInitialUnit()` to honor each food's own `isDefault` database unit first whenever `defaultPortionPreference` is `'Smart (Food Default)'` or unset, instead of blindly forcing `Grams` on every food.
   - Updated `buildEffectiveUnits()` with `_isScoopableOrLiquid(food)` so `Katori (150g)` and `Ladle (60g)` fallbacks are only injected for scoopable/liquid/semi-solid dishes (dals, curries, sabzis, rice, curd, soups, khichdi, raita, oats, etc.) and **never** for flatbreads, whole fruits, eggs, biscuits, snacks, or oils.
   - Tightened `isEligibleForRawGrainToggle()` with `_nonRawCompositeTokens` so cooked composite dishes (*Curd Rice*, *Egg Fried Rice*, *Veg Fried Rice*, *Oats Upma*, *Masala Oats*, *Dal Makhani*, *Rajma Masala*, *Green Beans*, *Biryani*, *Pulao*, etc.) no longer show a nonsensical `2.5× Raw` toggle.
   - Fixed `calculateAdjustedNutrition()` so when `isRaw == true`, the `2.5×` dry-grain multiplier applies **only** to the base food (computed at `OilModifier.standard`), and any extra `oilModifier` delta is added afterward—preventing added cooking oil from being multiplied by `2.5×`.
2. **`lib/presentation/screens/food_log_settings_screen.dart`**, **`food_log_screen.dart`**, **`food_search_screen.dart`**, **`staging_plate_sheet.dart`**
   - Changed all 6 default fallbacks for `db.getSetting('default_portion_unit', ...)` from `'Grams (g)'` to `'Smart (Food Default)'`, and added `'Smart (Food Default)'` as the top option in Food Log Settings.
3. **`lib/presentation/screens/plate_serving_sheet.dart`**
   - Added `_selectUnit(PortionUnit newUnit)` wired to both `IndianServingChips` and `PlateQuantityAndUnitRow`:
     - Switching `Grams → discrete unit` resets `_quantity` to `1.0` (eliminating the `100 Grams → 100 Rotis` bug).
     - Switching `discrete unit → Grams` converts to the exact gram equivalent (`(_quantity * oldUnit.gramsPerUnit).roundToDouble()`).
   - Added gram-unit smart initial quantity: if a food opens in `Grams` with `initialQuantity == 1.0` and no explicit `initialUnit`, it now starts at **`100g`** instead of `1g`.
   - Added a `_maxTotalGrams = 5000.0` safety cap via `_clampQuantity()` across direct typing, presets, steppers, and the math keyboard bar.

### Why
Every new user previously had `default_portion_unit` silently defaulted to `'Grams (g)'`, which overrode `foods_master.db`'s curated `1 Roti (35g)` / `1 Dosa` / `1 Idli` defaults and forced countable Indian foods into grams (and sometimes `1g`). Users also saw absurd units like *1 Ladle of Chapati*, could accidentally log *100 Rotis* when switching from grams, and could double-multiply cooking oil by `2.5×` on raw-grain toggles.

---

## 2. Date Bounds & Kalman Replay Protection (`FIX-05`, `FIX-06`, `FIX-07`)

### What Changed
1. **`lib/presentation/widgets/date_carousel_ribbon.dart`**
   - Replaced `lastDate: DateTime(2030)` with `today + 7 days` (allowing up to a week of meal prep while eliminating multi-year future logging), and guarded `initialDate` against exceeding `lastDate`.
2. **`lib/presentation/widgets/food/batch_diary_toolbar.dart`**
   - Replaced both `lastDate: DateTime(2035)` calls (copy-to-date and move-to-date) with the same `today + 7 days` cap.
3. **`lib/domain/algorithms/expenditure_replay_runner.dart`**
   - Clamped `latestDate` to `today` whenever `parsedDates.last` is in the future and `earliestDate` is on or before `today`.
4. **`lib/presentation/screens/weight_log_modal.dart`**
   - Changed `lastDate: now.add(const Duration(days: 1))` to `DateTime(now.year, now.month, now.day)` (today) with a safe `initialDate` guard.
5. **`lib/presentation/screens/onboarding/cards/card_02_biometrics.dart`**
   - Changed DOB picker `lastDate: now` to `DateTime(now.year - 13, now.month, now.day)` (with `initialDate` clamped) so users can no longer pick today's date (age 0).

### Why
Allowing diary entries in 2030/2035 caused `ExpenditureReplayRunner`'s day-by-day `while (!cursor.isAfter(latestDate))` loop to simulate 1,400–3,200+ empty future days, drifting TDEE estimates and bloating daily expenditure history. Allowing tomorrow's scale weight distorted `WeightTrendV2` smoothing, and allowing age-0 DOB picks created pointless invalid biometric states.

---

## 3. Input Validation & Crash Prevention (`FIX-08`, `FIX-09`)

### What Changed
1. **`lib/presentation/widgets/food/quick_add_macros_sheet.dart`**
   - Added explicit rejection for negative values (`kcal < 0 || p < 0 || c < 0 || f < 0`) and realistic upper bounds (`kcal <= 10000`, `protein/carbs/fat <= 1000g`) with clear inline validation messages.
2. **`lib/presentation/widgets/food/recipe_builder_sheet.dart`**
   - Clamped `servings` to `1..100` on **both** recipe creation and recipe edit (fixing the division-by-zero `Infinity`/`NaN` bug when editing servings to `0` or a negative number).
   - Clamped recipe creation macros (`kcal` `0..50000`, `P/C/F` `0..5000g`) and capped the logging `+` serving stepper at `50.0` servings.

### Why
Uncapped or negative nutrition inputs corrupt daily charts, macro rings, and Kalman intake classification, and `servings <= 0` on recipe edit produced `NaN`/`Infinity` in `caloriesPerServing`.

---

## 4. `foods_master.db` Data Integrity & Fruit Portion Backfill (`FIX-10`, `FIX-11`)

### What Changed (`assets/database/foods_master.db`)
1. **Removed 6 physically impossible oil rows** (`id`s `5610, 5613, 5624, 5627, 5638, 5641` — synthetic `Snack Pack` and `Salted / Seasoned` variants of Extra Virgin Olive Oil, Virgin Coconut Oil, and Kachi Ghani Mustard Oil that had **918–936 kcal and 102–104g fat per 100g**) along with their `portion_units` and `food_nutrients` rows.
2. **Backfilled natural piece defaults for 18 whole-fruit entries** (*Banana*, *Yelakki Banana*, *Apple*, *Mango*, *Orange*) that previously defaulted to `100g Serving` (`1 Medium Banana (100g)`, `1 Small Yelakki Banana (60g)`, `1 Medium Apple (150g)`, `1 Medium Mango (200g)`, `1 Medium Orange (130g)`).
3. Ran `VACUUM` and verified: `PRAGMA integrity_check = ok`, `total_foods = fts_foods = 4,413`, `0` impossible rows, `0` foods missing a default unit, `0` foods with duplicate default units.

---

## 5. Backup Tenant Isolation, Copy & Dependency Hygiene (`FIX-12`, `FIX-13`)

### What Changed
1. **`lib/presentation/screens/data_export_screen.dart`**
   - Imported `auth_providers.dart` and passed the active signed-in `userId` (`currentUserProvider.googleUserId`) into `BackupExportRepository.restoreBackupIntoDatabase(..., userId: activeUserId)` so restored custom foods are properly tenant-scoped under SQLite schema v9.
   - Updated the stale Full Backup card badge from `'Complete schema snapshot (v8)'` to `'Complete schema snapshot (v9)'`.
2. **`pubspec.yaml`**
   - Pinned `google_sign_in_platform_interface: ^2.5.0` (matching `pubspec.lock`) instead of `any`.

---

## 6. Verification Status & Next Step on Your Machine

- **Completed and verified:**
  - **`flutter analyze --no-pub --fatal-infos`:** **Passed — `No issues found!`** (after removing unused `auth_providers.dart` in `data_export_screen.dart` and unused `dart:math` in `recipe_builder_sheet.dart`).
  - **SQLite integrity (`assets/database/foods_master.db`):** `PRAGMA integrity_check = ok`, `4,413` foods with 100% FTS5 parity, `0` impossible nutrition rows, `0` foods missing a default unit, `0` duplicate defaults.
  - **Existing test compatibility scan:** `0` assertions in `test/` depend on the old `'Grams (g)'` default, `DateTime(2030)`, or `(v8)` badge text.
- **Blocked by sandbox policy (`flutter test`):**
  - Running `flutter test` requires binding a `127.0.0.1` loopback socket (`RequiresNetworkAccess: true`), which is policy-blocked in this environment. Run `flutter test` locally in your terminal inside `MF REA/app` to execute the full test suite.

---

## 7. Pass 2 — Workouts, Health Connect & Navigation UX Cleanup

- **`lib/presentation/screens/account_profile_screen.dart`**: Removed `WorkoutStatsHeroGrid`, `WorkoutConsistencyTracker`, `RecentWorkoutsFeed`, `PhysicalStatsSummaryCard`, and `HealthConnectSyncCard`; streamlined to `GoogleAccountCard()` only.
- **`lib/presentation/widgets/google_account_card.dart`**: Removed duplicate `Health Connect Sync` switch row while preserving Google Sign-In/Sign-Out + Cloud Sync.
- **`lib/presentation/screens/food_log_settings_screen.dart`**: Removed misplaced `_buildHealthConnectSyncCard()`.
- **`lib/presentation/screens/strategy_screen.dart`**: Removed duplicate bottom `Program & Goal Settings` `OutlinedButton.icon` (already in the top AppBar).
- **`lib/presentation/screens/quick_actions_sheet.dart`**: Renamed `"Packaged & OCR"` → `"Packaged foods"`.
- **`lib/presentation/screens/more_screen.dart` & `lib/presentation/screens/about_screen.dart`**: Updated stale `'v5.0.0 • Adaptive Nutrition'` → `'v5.0.1 • Adaptive Nutrition'`.

---

## 8. Test Updates & Final Verification

- Updated `test/presentation/account_profile_screen_test.dart` and `test/presentation/account_profile_adversarial_stress_test.dart` for the streamlined `AccountProfileScreen` and standalone workout widget harness.
- Updated `test/regression/wave1a_hardening_regression_test.dart` (narrowed `'2.5'` to `'2.5x'`), `test/presentation/navigation_auth_adversarial_stress_test.dart` (mounted `HealthConnectSyncCard` directly and asserted absence in `FoodLogSettingsScreen`), and `test/services/m2_sique_adversarial_challenger_test.dart` (derived `fakeNow` from current calendar date).
- **Final checks:**
  - `flutter analyze --no-pub --fatal-infos` → `No issues found!`
  - `flutter test` → **1,108 passed, 0 failed**, with zero `lib/` regressions.
