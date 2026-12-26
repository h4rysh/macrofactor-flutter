# Sique Deep Product, Logic, Data & Static Code Audit

**Date:** 2026-12-21  
**Project:** `sique` (`com.h4rysh.sique`) · **Version:** `5.0.1+47` · **Git HEAD:** `6f39f7c`  
**Scope:** End-to-end static audit covering **product & domain logic**, **Indian/global portion UX**, **`foods_master.db` nutrition integrity** (4,419 foods / 12,116 portion units), **date/time & numeric guardrails**, **Kalman expenditure & coaching math**, **sync/backup data integrity**, and **Android/Firestore security**.  
> **Note:** Live `flutter analyze` / `flutter test` execution was skipped because `/Users/harrish/development/flutter` is outside the connected folder. Every finding below is verified directly against source files, SQLite tables, and `coverage/lcov.info`.

---

## Executive Summary

Sique's engineering hygiene is strong (0 `print`, 0 `// ignore:`, 0 `TODO`/`FIXME`, 0 leaked controllers, strict `firestore.rules`, hardened `AndroidManifest.xml`, 88.7% tracked coverage). However, an in-depth product and domain-logic audit uncovered **18 real-world bugs and UX flaws**—including the exact root causes behind **chapati defaulting to grams**, **logging food into 2030/2035**, **impossible >100g-fat oils in the database**, **2.5× oil double-multiplication**, **recipe division-by-zero**, and **unbounded calorie/weight/date inputs that can corrupt the Kalman expenditure engine**.

| Severity | Count | Highlights |
| :--- | :---: | :--- |
| **P0 — Critical Logic / Data Bugs** | 5 | Out-of-the-box `Grams (g)` override breaking all countable foods; 2030/2035 future logs forcing Kalman replay to simulate years of empty days; physically impossible 104g-fat/100g oils in `foods_master.db`; recipe edit allowing `<= 0` servings (NaN/Infinity); negative & unbounded Quick Add macros |
| **P1 — High Product / UX Logic Flaws** | 7 | Blind `Katori (150g)` & `Ladle (60g)` injection on every food; switching units without rescaling quantity (`100g` → `100 Rotis`); raw-grain `2.5×` toggle firing on cooked dishes & multiplying added oil by `2.5×`; tomorrow weight logging (`now + 1 day`); `userId` omitted on schema-v9 backup restore; unbounded food quantity input; synthetic catalog bloat & missing fruit piece units |
| **P2 — Medium / Low Polish & Hygiene** | 6 | Age-0 DOB picker; hardcoded `250g/serving` on custom recipes; stale `(v8)` backup badge; unpinned `any` dev dependency; `w900` vs `w700` alignment; coverage & large-file hotspots |

---

## P0 — Critical Product, Logic & Data Integrity Bugs

### 1. Why Chapati (and Every Countable Food) Defaults to Grams Out of the Box
- **Locations:**
  - `lib/presentation/screens/food_log_screen.dart:137`
  - `lib/presentation/screens/food_search_screen.dart:82, 251, 297`
  - `lib/presentation/screens/food_log_settings_screen.dart:27`
  - `lib/presentation/widgets/food/staging_plate_sheet.dart:115`
  - `lib/domain/nutrition/portion_conversion_service.dart:149-161`
- **Root Cause:** Every call site reads `db.getSetting('default_portion_unit', 'Grams (g)')`. Then `PortionConversionService.resolveInitialUnit()` checks `if (pref.contains('gram'))` **before** respecting the food's own `is_default = 1` unit from `foods_master.db`.
- **User Impact:** Even though `foods_master.db` already marks `1 Roti (35g)` as `is_default = 1` for Chapati, `1 Dosa (80g)` for Dosa, and `1 Piece (45g)` for Idli, **every new user gets forced into `Grams (1.0g)` for every single food**. Worse, `plate_serving_sheet.dart:43` defaults `initialQuantity = 1.0`, so opening Chapati can start at **1 gram (2.6 kcal)** instead of **1 Roti (35g)**.
- **Fix:** Default `default_portion_unit` to `'Smart (Food Default)'` (respecting `is_default = 1` per food first), and only apply a global unit override when the user explicitly opts into it—or default `initialQuantity` to `100` whenever the resolved unit is `Grams (1g)`.

### 2. Future Food Logs Allowed Until 2030 & 2035 — AND They Corrupt the Kalman Replay Loop
- **Locations:**
  - `lib/presentation/widgets/date_carousel_ribbon.dart:83` (`lastDate: DateTime(2030)`)
  - `lib/presentation/widgets/food/batch_diary_toolbar.dart:32, 85` (`lastDate: DateTime(2035)`)
  - `lib/domain/algorithms/expenditure_replay_runner.dart:195, 252` (`final latestDate = parsedDates.last; while (!cursor.isAfter(latestDate))`)
- **Root Cause:** Not only can users pick dates up to **2030** in the diary carousel and copy/move meals up to **2035** in the batch toolbar (two conflicting arbitrary years!), `ExpenditureReplayRunner` iterates day-by-day up to `parsedDates.last` without clamping to `today`.
- **User Impact:** A single meal accidentally logged or copied to 2030/2035 causes the Kalman expenditure engine to replay **1,400–3,200+ empty future days**, polluting daily expenditure history and degrading TDEE estimates and replay performance.
- **Fix:** Cap diary/meal-planning date pickers to `today.add(const Duration(days: 7))` (or `today` if meal-prepping isn't supported), unify `date_carousel_ribbon.dart` and `batch_diary_toolbar.dart` on a single shared constant, and **hard-clamp `latestDate` to `today`** inside `expenditure_replay_runner.dart`.

### 3. Physically Impossible Nutrition Data in `foods_master.db` (104g Fat per 100g!)
- **Location:** `assets/database/foods_master.db` (`foods` table)
- **Verified Offending Rows (6 oils exceed 100g fat / 900 kcal per 100g):**
  - `#5610 Olive Oil (Extra Virgin) (Salted / Seasoned)` — **936 kcal, 104.0g fat / 100g**
  - `#5613 Olive Oil (Extra Virgin) (Snack Pack)` — **918 kcal, 102.0g fat / 100g**
  - `#5624 Coconut Oil (Virgin) (Salted / Seasoned)` — **936 kcal, 104.0g fat / 100g**
  - `#5627 Coconut Oil (Virgin) (Snack Pack)` — **918 kcal, 102.0g fat / 100g**
  - `#5638 Mustard Oil (Kachi Ghani) (Salted / Seasoned)` — **936 kcal, 104.0g fat / 100g**
  - `#5641 Mustard Oil (Kachi Ghani) (Snack Pack)` — **918 kcal, 102.0g fat / 100g**
- **Root Cause:** A synthetic food-variant generator blindly multiplied pure oils (100g fat = 900 kcal) by `1.04` ("Salted / Seasoned") and `1.02` ("Snack Pack"), producing both impossible physics and nonsensical items ("Snack Pack of Mustard Oil").
- **Fix:** Remove synthetic `Snack Pack` / `Salted / Seasoned` variants from cooking oils and enforce a DB build-time assertion: `protein + carbs + fat <= 100.0` and `calories <= 900.0`.

### 4. Quick Add Macros Accepts Negative Numbers, Absurd Calorie Outliers, & Contradictory Math
- **Location:** `lib/presentation/widgets/food/quick_add_macros_sheet.dart:90-120`
- **Root Cause:** Validation is only `if (kcal <= 0 && p <= 0 && c <= 0 && f <= 0)`.
- **User Impact:**
  - Entering `kcal = 500`, `protein = -50` passes validation and logs **negative protein**.
  - Entering `999,999 kcal` or `50,000g protein` passes with **no upper bound**, breaking daily charts, weekly averages, and Kalman intake classification.
  - Entering `kcal = 100` with `P = 100g, C = 100g, F = 100g` (1,700 kcal of macros) saves silently with zero mismatch warning.
- **Fix:** Reject any negative macro/calorie input (`< 0`), enforce sane upper caps (e.g., `kcal <= 10000`, `macros <= 1000g`), and warn or auto-reconcile when entered calories diverge sharply from `4P + 4C + 9F`.

### 5. Editing a Custom Recipe Allows `0` or Negative Servings (Division-by-Zero Risk)
- **Location:** `lib/presentation/widgets/food/recipe_builder_sheet.dart:638`
- **Root Cause:** On recipe creation (line 249), servings are clamped with `math.max(1, ...)`, but on **recipe edit** (line 638):
  ```dart
  servings: int.tryParse(servingsCtrl.text) ?? recipe.servings,
  ```
  Entering `0` or `-2` parses as a valid `int` and saves `servings = 0`, causing `caloriesPerServing` (`totalCalories / servings`) to yield `Infinity` / `NaN`. Additionally, `kcal`, `p`, `c`, `f` (lines 250–253) have no negative or upper-bound validation, and the `+` serving stepper (line 357) has no upper cap.
- **Fix:** Clamp `servings` to `1..100` on both create and edit, clamp serving stepper to `0.5..50`, and validate non-negative/bounded macros.

---

## P1 — High-Priority Product & UX Logic Flaws

### 6. Blind Injection of `Katori (150g)` & `Ladle (60g)` onto Every Single Food
- **Location:** `lib/domain/nutrition/portion_conversion_service.dart:100-115`
- **Finding:** `buildEffectiveUnits()` unconditionally appends `Katori (150g)` and `Ladle (60g)` to **every food** if not already listed—regardless of category.
- **User Impact:** Users are offered **"1 Ladle of Chapati (60g)"**, **"1 Katori of Banana (150g)"**, **"1 Ladle of Marie Biscuit"**, and **"1 Katori of Boiled Egg"**.
- **Fix:** Only inject `Katori` and `Ladle` for scoopable/liquid/semi-solid categories (dals, curries, sabzis, rice, curd, soups, khichdi, raita, gravies)—never for flatbreads, whole fruits, eggs, snacks, biscuits, or oils.

### 7. Switching Portion Units Does Not Rescale Quantity (`100g` → `100 Rotis`!)
- **Location:** `lib/presentation/screens/plate_serving_sheet.dart:476-477`
- **Finding:**
  ```dart
  onUnitSelected: (unit) {
    setState(() => _selectedUnit = unit);
  }
  ```
- **User Impact:** If a user types `100` while on `Grams` and then taps `1 Roti (35g)` or `1 Katori (150g)`, `_quantity` stays **`100`**, immediately jumping the meal to **100 Rotis (3.5 kg / ~9,200 kcal)** or **100 Katoris (15 kg)**!
- **Fix:** When switching between `Grams (1g)` and a discrete unit (or vice versa), either reset quantity to `1.0` (discrete) / `100.0` (grams) or convert proportionally (`(oldQty * oldGrams) / newGrams`).

### 8. Raw Grain `2.5×` Toggle Fires on Cooked Composite Dishes & Multiplies Added Oil by `2.5×`
- **Location:** `lib/domain/nutrition/portion_conversion_service.dart:12-32, 57-80`
- **Finding 1 (Over-broad eligibility):** `isEligibleForRawGrainToggle()` matches any food `< 220 kcal/100g` containing `rice`, `dal`, `oats`, `beans`, `chana`, `rajma`, or `lentil`. That falsely triggers on **Curd Rice (135 kcal)**, **Egg Fried Rice (168 kcal)**, **Veg Fried Rice (152 kcal)**, **Oats Upma (120 kcal)**, **Masala Oats (135 kcal)**, **Dal Makhani**, **Rajma Masala**, and **Green Beans**—none of which have a meaningful "2.5× raw dry weight" state.
- **Finding 2 (Double-multiplied oil math):** `calculateAdjustedNutrition()` calls `food.calculateNutrition(..., oilModifier: oilModifier)` **first**, and then multiplies the entire result by `2.5` when `isRaw == true`. Selecting "Extra Oil" + "Raw" multiplies the added cooking oil by **2.5×**!
- **Fix:** Restrict the raw toggle to plain unseasoned grains/legumes (e.g., `is_single_ingredient == 1` or an explicit allowlist), and apply `oilModifier` **after** the raw-grain scaling (or disable oil modifier when logging raw dry weight).

### 9. Weight Logging Allows Logging Tomorrow's Body Weight
- **Location:** `lib/presentation/screens/weight_log_modal.dart:285`
- **Finding:** `lastDate: now.add(const Duration(days: 1))` lets users record a scale weight for **tomorrow**.
- **User Impact:** You cannot weigh yourself in the future; a tomorrow entry distorts `WeightTrendV2` forward-backward smoothing and weekly check-in deltas.
- **Fix:** Change `lastDate` to `now` (today).

### 10. Food Quantity Input Has No Upper Bound
- **Location:** `lib/presentation/screens/plate_serving_sheet.dart:195-201, 498, 505`
- **Finding:** `_quantity` is parsed and stored with zero upper clamp. A single stray digit (`1000` Rotis or `50000` grams) logs tens of thousands of calories silently.
- **Fix:** Enforce a reasonable upper cap (e.g., `maxTotalGrams = 5000g` or `maxCalories = 10000 kcal` per single log entry) with an inline validation message.

### 11. Synthetic Catalog Bloat & Missing Piece Units on Common Fruits (`foods_master.db`)
- **Location:** `assets/database/foods_master.db`
- **Finding:** Over **900+ rows** are auto-generated synthetic permutations (`Home Style`: 302, `Half Portion`: 195, `Large / Double`: 173, `High-Yield Strain`: 66, `Organic / Local Cultivar`: 66, `Snack Pack`: 66, `Mini / Small`: 30).
  - Searching `Banana`, `Apple`, `Mango`, `Orange`, or `Pineapple` surfaces **24+ countable fruit rows** (`#4999`, `#5009`, `#5010`, `#5027`, `#5041`, `#5097`, etc.) whose default unit is **`100g Serving`** and whose only other units are **`Handful / Tablespoon (25g)`** and **`Medium Katori (150g)`**—with **no `1 Medium Banana / Apple / Orange` unit**!
  - Users also see bizarre results like `Pineapple (Snack Pack)` and `Apple (High-Yield Strain / Trim)`.
- **Fix:** Prune or demote synthetic `High-Yield Strain` / `Organic / Local Cultivar` / `Snack Pack` variants in search ranking, and backfill `1 Medium Piece` default units for all whole fruits.

### 12. Backup Restore Omits `userId` on Schema v9 Tenant-Scoped Restore
- **Location:** `lib/presentation/screens/data_export_screen.dart:291-294`
- **Finding:** `_restoreFromBackupContent` calls `BackupExportRepository.restoreBackupIntoDatabase(ref.read(databaseProvider), decoded)` without passing the active signed-in `userId`, even though schema v9 scopes custom foods by `created_by_user_id`.
- **Fix:** Pass the current authenticated UID (when signed in) into `restoreBackupIntoDatabase` and add a regression test.

---

## P2 — Medium / Low Polish, Validation & Technical Hygiene

13. **Onboarding DOB Picker Allows Age 0 (`lib/presentation/screens/onboarding/cards/card_02_biometrics.dart:108-109`):** `firstDate: DateTime(1920), lastDate: now` lets users pick today's date (age 0) before the `_isAdult` check triggers. Setting `lastDate: DateTime(now.year - 13, now.month, now.day)` (or `-18` to match your `_isAdult => _age >= 18` guardrail) prevents pointless invalid picks.
14. **Hardcoded `250g/serving` on Custom Recipes (`lib/presentation/widgets/food/recipe_builder_sheet.dart:260, 271`):** Every newly created custom recipe assumes `totalWeightG = 250.0 * servings` regardless of whether it's a 30g laddoo or a 600g biryani. Prompt for optional total cooked weight or compute it from ingredients.
15. **Stale Schema Version Copy (`lib/presentation/screens/data_export_screen.dart:425`):** Badge text still reads `'Complete schema snapshot (v8)'` on a schema v9 database.
16. **Unpinned Dev Dependency (`pubspec.yaml:53`):** `google_sign_in_platform_interface: any` should be pinned to a caret range.
17. **Typography Weight Alignment (10 `FontWeight.w900` usages):** `DESIGN.md:168` allows `w700` or `w900` (bundling `Inter-Black.ttf`, 335 KB) and has 0 `w800` violations. If you want a strict `w700` cap, update those 10 call sites and drop `Inter-Black.ttf` to save ~335 KB.
18. **Coverage, File-Size & Repo Hygiene:**
    - Lowest-covered files in `coverage/lcov.info` (88.7% overall): `lib/main.dart` (36.4%), `food_models.dart` (46.6%), `food_log_screen.dart` (48.9%), `quick_actions_sheet.dart` (63.6%), `auth_providers.dart` (67.7%), `health_sync_providers.dart` (73.5%).
    - Largest files (>800 LOC): `weekly_challenge_card.dart` (1,121), `firestore_user_repository.dart` (910), `app_database.dart` (877), `food_dao.dart` (854), `challenges_dao.dart` (817).
    - Repo hygiene: `main` is 1 commit ahead of `origin/main` (`6f39f7c`); stray 0-byte files (`150.0`, `5400`) in parent `MF REA/`.

---

## Verified Clean Checks (Zero Issues Found)
- **Security:** `AndroidManifest.xml` (`allowBackup=false`, `usesCleartextTraffic=false`, Health Connect Android 13 & 14+ aliases), `build.gradle.kts` (`minSdk=26`, minify & shrink enabled), and `firestore.rules` (284 lines, strict `isOwner(uid)` + schema validators + default-deny) all pass.
- **Code Hygiene:** `0` `print()`/`debugPrint()`, `0` `// ignore:`, `0` `TODO`/`FIXME`, `0` deprecated `.withOpacity()`, `0` sub-`11px` fonts, `0` `BouncingScrollPhysics`, `0` hardcoded secrets/HTTP URLs, `0` leaked controllers/timers/subscriptions.
- **Adherence-Neutrality Copy:** No guilt/shame/punitive copy found in UI strings (only positive adherence-neutral messaging like `"No food guilt"` and `"Overeating never lowers your burn estimate"`).
- **Water Logging:** Properly bounded in `water_dao.dart:29` (`amountMl <= 0 || amountMl > 10000`).
