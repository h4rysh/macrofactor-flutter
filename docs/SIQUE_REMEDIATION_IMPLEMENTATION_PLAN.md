# Sique Audit Remediation — Implementation Plan

**Date:** 2026-12-21  
**Target Version:** `5.0.1+47` (`com.h4rysh.sique`)  
**Source Audits:** Static Code & Security Audit + Deep Product/Logic/Database Audit + Final Sweep

---

## Consolidated Issue Backlog & Execution Plan

| ID | Priority | Area | Problem | Planned Fix | Target File(s) |
| :--- | :---: | :--- | :--- | :--- | :--- |
| **FIX-01** | P0 | Portion Logic | Global `default_portion_unit` defaults to `'Grams (g)'` and overrides food-specific `is_default = 1` units (forcing Chapati/Idli/Dosa into Grams) | Add `'Smart (Food Default)'` as default preference; respect `isDefault` first unless user explicitly selects a global override | `lib/domain/nutrition/portion_conversion_service.dart`, `lib/presentation/screens/food_log_settings_screen.dart`, `food_log_screen.dart`, `food_search_screen.dart`, `staging_plate_sheet.dart` |
| **FIX-02** | P1 | Portion Logic | `Katori (150g)` & `Ladle (60g)` blindly injected onto every food (e.g., *1 Ladle of Chapati*, *1 Katori of Banana*) | Gate `Katori`/`Ladle` injection to scoopable/liquid/semi-solid foods only | `lib/domain/nutrition/portion_conversion_service.dart` |
| **FIX-03** | P1 | Portion Math | Raw-grain `2.5×` toggle misfires on composite dishes (*Curd Rice*, *Egg Fried Rice*, *Oats Upma*, *Green Beans*) and multiplies `oilModifier` by `2.5×` | Tighten eligibility to plain grains/legumes; scale base food by `2.5×` first and add oil delta after | `lib/domain/nutrition/portion_conversion_service.dart` |
| **FIX-04** | P1 | Serving UX | Switching unit (`100g` → `1 Roti`) leaves `_quantity = 100` (100 Rotis!); no upper clamp on `_quantity`; opening in Grams starts at `1g` | Rescale/reset quantity cleanly on unit switch (`Grams → Unit` = `1.0`; `Unit → Grams` = exact gram equivalent); default gram initial qty to `100g`; cap total grams at `5000g` | `lib/presentation/screens/plate_serving_sheet.dart` |
| **FIX-05** | P0 | Date Bounds & Kalman | Diary picker allows `2030`, batch copy/move allows `2035`, and Kalman replay loops up to `parsedDates.last` without capping to today | Cap diary & batch pickers to `today + 7 days`; clamp `ExpenditureReplayRunner` `latestDate` to `today` when replaying live DB logs | `lib/presentation/widgets/date_carousel_ribbon.dart`, `lib/presentation/widgets/food/batch_diary_toolbar.dart`, `lib/domain/algorithms/expenditure_replay_runner.dart` |
| **FIX-06** | P1 | Weight Bounds | Weight modal allows logging tomorrow (`now + 1 day`) | Cap `lastDate` to `DateTime(now.year, now.month, now.day)` | `lib/presentation/screens/weight_log_modal.dart` |
| **FIX-07** | P2 | Onboarding DOB | DOB picker allows selecting today (age 0) | Cap `lastDate` to 13 years ago (with safe `initialDate` clamp) | `lib/presentation/screens/onboarding/cards/card_02_biometrics.dart` |
| **FIX-08** | P0 | Quick Add Validation | Accepts negative macros (`-50g`), unlimited calories (`999,999 kcal`), and silent extreme calorie/macro mismatches | Reject negative values, cap `kcal <= 10000` & macros `<= 1000g`, and validate finite bounds | `lib/presentation/widgets/food/quick_add_macros_sheet.dart` |
| **FIX-09** | P0 | Recipe Validation | Recipe edit allows `0` or negative `servings` (NaN/Infinity division by zero); create/edit macros & `+` stepper uncapped | Clamp `servings` to `1..100` on both create & edit, clamp stepper to `0.5..50.0`, and validate non-negative/bounded macros | `lib/presentation/widgets/food/recipe_builder_sheet.dart` |
| **FIX-10** | P0 | Food DB Integrity | 6 cooking oil rows in `foods_master.db` have physically impossible `102–104g` fat / `918–936` kcal per 100g (`Snack Pack` / `Salted / Seasoned` oils) | Delete the 6 corrupted synthetic oil rows and verify FTS5 + foreign key integrity | `assets/database/foods_master.db` |
| **FIX-11** | P1 | Food DB Portions | 24 whole-fruit entries (*Banana*, *Apple*, *Mango*, *Orange*) default to `100g Serving` with no `1 Medium Piece` unit | Backfill `1 Medium Banana/Apple/Mango/Orange` as `is_default = 1` across those fruit rows | `assets/database/foods_master.db` |
| **FIX-12** | P1 | Backup Tenant & Copy | `DataExportScreen` omits `userId` on schema-v9 backup restore and shows stale `(v8)` badge | Pass signed-in `userId` into `restoreBackupIntoDatabase` and update badge to `(v9)` | `lib/presentation/screens/data_export_screen.dart` |
| **FIX-13** | P2 | Dependency Hygiene | `google_sign_in_platform_interface: any` unpinned in `pubspec.yaml` | Pin to caret constraint matching `pubspec.lock` | `pubspec.yaml` |

## Verification Plan
1. Inspect every modified Dart file for balanced braces, imports, strict Dart typing (`strict-casts` & `strict-raw-types`), and zero regressions in public method signatures used by tests.
2. Run SQLite integrity checks (`PRAGMA integrity_check`, zero `calories > 905`, zero `P+C+F > 105`, single `is_default = 1` per food, FTS5 row parity) on `assets/database/foods_master.db`.
3. Re-run the full static pattern audit across `lib/` and verify `git diff --stat`.
4. Author `docs/SIQUE_REMEDIATION_CHANGE_REPORT.md` documenting every change and rationale.
