# Sique Strategy Tab, All-Data Weekly Check-In & Check-In Challenges Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement the zero-prompt, multi-signal Strategy & Check-In engine, declarative 57-template diet/allergen-safe `2+1` check-in challenges, Bayesian step prior + Replay CLI, check-in revert, and minimal 3-card Strategy UI across 7+1 independently green commits on a feature branch.

**Architecture:** Schema v8 adds `daily_biometrics` (`steps`, `step_source` — computing `active_kcal` on read), nullable/verified `foods` diet & allergen tags + `is_single_ingredient` (preferring `ICMR-NIN IFCT 2017`/`ICMR_NIN_USDA` + category whitelist) + missing whole-food reference additions, `user_profile.allergies`, and check-in rollback snapshots; `ExpenditureKalmanV5` drops `waterMl`/`mWater`, adds autonomous partial-log protection and a feature-flagged Bayesian step prior; `CoachingEngine.evaluateWeeklyCheckInV2` + declarative `ChallengeTemplateCatalog` (`>=40` templates across `nutrient_gap`, `habit`, `wildcard`) produce deterministic (`fnv1a32`), frozen `CheckInRecommendationV2` snapshots rendered on Sique's `SiqueTonalCard`/`AppTheme` design system.

**Tech Stack:** Flutter 3.47.2 / Dart, Riverpod (`StateNotifierProvider`, `Provider`), `sqlite3` (local FTS5 + WAL), Android Health Connect (`package:health`), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-12-06-strategy-checkin-challenges-design.md`

---

## Global Constraints & Execution Conditions

- **Branching & Rollback Tag:** Tag current `main` commit first (`rollback-pre-strategy-v2`) and implement all commits on feature branch `feat/strategy-v2-checkin-challenges`.
- **Database & Backups:** `DatabaseMigrations.currentVersion = 8`; `BackupCodec.currentSchemaVersion = 8` (decode versions `1..8`, v7->v8 restore + v8 round-trip tested).
- **Explicit Exclusions:** Zero fatigue, sleep, or water calculations anywhere in Strategy, Check-In, `CoachingDataAggregator`, `ExpenditureKalmanV5`, or Challenges (`SLEEP_SESSION` & `READ_SLEEP` removed; `ChallengeType.hydrationHero` removed; `PRIVACY.md` + `LegalCopy` updated).
- **Unknown vs Verified Tags:** `diet_tags` & `allergen_tags` nullable (`NULL` = unknown); `tags_verified = 1` ONLY for rows classified confidently, ambiguous composites left `NULL`/`0`. Custom foods and recipes default to `NULL`/`0`. Treat `tags_verified = 0`/`NULL` as INCOMPATIBLE whenever `userAllergies.isNotEmpty` or strict diet (`vegan`, `pure_veg`, `eggetarian`).
- **Diet Mapping:** `vegan` -> `|vegan|`; `pure_veg` -> `|vegetarian|` (dairy ok, no egg); `eggetarian` -> `|vegetarian|` or `|egg|`; `non_veg`/`standard` -> all verified/compatible.
- **Single-Ingredient Food Prescriptions:** `source IN ('ICMR-NIN IFCT 2017','ICMR_NIN_USDA')` + whole-food category whitelist (`is_single_ingredient = 1`), matched strictly via `foodIds`/`allowedCategories` (no `food_name` keyword matching). Outcome-first pass: `nutrient >= 80% RDA OR >= k hint servings`. Never prescribe B12 for vegans, Vitamin D, Iodine, Sodium, Saturated Fat, Cholesterol, Omega-6; EPA/DHA fish-eating only.
- **Rate Floor Guard (`<= 0.5%/wk`):** If `weeklyRateOfChangePct > 0.5` and 14d trend loss > 1%/wk (outside 14d cooldowns), soften `-0.25%/wk` & derive calories directly from the softened rate; if `weeklyRateOfChangePct <= 0.5`, do NOT soften rate, leave calories unchanged, and emit `"Intake and weight trend disagree"` low-confidence notice.
- **Safety Flags & Replay Privacy:** Step prior ships default **`false`** until Phase 3 simulation & Replay CLI pass, then flips **`true`**. Extreme wildcards (`800 kcal Spike Day`, `20h Clean Fast Day`) sit behind `challenges_extreme_wildcards_enabled` (default `true`). Replay CLI reads user-supplied path; CI uses synthetic fixtures; export/personal paths in `.gitignore`.
- **Reviewer Gate & Clean Suite:** No existing test deleted/skipped/weakened; no new `// ignore` comments; goldens tagged CI-safe so macOS-rasterized goldens never break Linux CI; every reviewer runs `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, and `flutter test` itself and pastes raw output.

## Review Focus

1. **Unknown custom/recipe food safety:** Unverified custom food (`tags_verified = 0`, `NULL` tags) excluded for `vegan`, `pure_veg`, `eggetarian`, or any `userAllergies` non-empty user (Tasks 1.1, 5a, 5b).
2. **Impossible Diet × Allergy Fallback Never Empty:** Extreme restrictions (e.g. `vegan` + `nuts` + `soy` + `gluten`) yield `2+1` via habit fallbacks, never an empty deck (Task 5b).
3. **Protein Protection `<= 0.5%/wk` & 14d Cooldowns:** Rapid scale loss (`>1%/wk`) in first 14d, within 14d of Diet Break/Refeed, or when already `<= 0.5%/wk` keeps rate/calories unchanged (`"Intake and weight trend disagree"` shown when `<= 0.5%/wk`) (Task 4.1).
4. **Pedometer Source Switch & Zero-Calorie Spike Guard:** Switching `stepSource` clears 21d baseline with zero spike (Task 3.1/3.2); `<250 kcal` or incomplete day cannot pass `800 kcal Spike Day` (Task 5b).
5. **Frozen Preview Concurrency & Revert Warning:** Post-open food logs don't mutate committed targets/`proposedChallenges`; Revert warns explicitly that new-week challenge progress is discarded (Task 6.3).

---

## Pre-Flight: Tag Rollback & Branch
- [ ] **Step 0:** Run `git tag rollback-pre-strategy-v2 && git checkout -b feat/strategy-v2-checkin-challenges` in `app/`.

---

## Stage 1 (Commit 1): Schema v8, Catalog Tags & Reference Foods, Sleep/Water Removal, Privacy, Backup & Aggregator

### Task 1.1: `FoodCatalogTagger`, Reference Whole Foods Audit & Ground-Truth CSV
**Files:**
- Create: `lib/domain/nutrition/food_catalog_tagger.dart`
- Create: `scripts/tag_foods_catalog.dart` (seeds missing single-ingredient ICMR reference foods, tags confident rows `tags_verified = 1`, leaves ambiguous rows `NULL`, reports exact counts of verified, single-ingredient, and unknown rows, and generates `test/fixtures/food_catalog_ground_truth.csv`)
- Modify/Asset: `assets/database/foods_master.db`
- Create: `test/fixtures/food_catalog_ground_truth.csv` (~200 hand-verified rows: `poha`, `kurma`, `biryani`, `naan`, `cakes`, `dals with ghee`, `eggplant`, `eggless`, `dairy-free`, single-ingredient whole foods, ambiguous rows)
- Test: `test/data/food_catalog_ground_truth_test.dart`

**Interfaces:**
- Produces:
  - `class FoodTagResult { const FoodTagResult({this.dietTags, this.allergenTags, required this.tagsVerified, required this.isSingleIngredient}); ... }`
  - `FoodCatalogTagger.classify({required String name, String aliases = '', required String category, required String source}) -> FoodTagResult`
  - `FoodCatalogTagger.isCompatible({String? dietTags, String? allergenTags, required int tagsVerified, required String dietType, required Set<String> userAllergies}) -> bool`

- [ ] **Step 1: Write failing tests in `test/data/food_catalog_ground_truth_test.dart`** verifying:
  - `FoodCatalogTagger.isCompatible` exact `dietType` mapping (`vegan = |vegan|`, `pure_veg = |vegetarian|`, `eggetarian = |vegetarian| or |egg|`, `non_veg = all`) & `tagsVerified = 0`/`NULL` rejection on strict diets or any allergy.
  - ~200-row ground-truth CSV assertions (false friends `eggplant`/`eggless`/`dairy-free`, composites `poha`/`kurma`/`biryani`/`naan`/`cakes`/`dals with ghee` flagged `isSingleIngredient = 0`, missing reference additions present: Whole Egg in `Dairy & Eggs`, Tofu single-ingredient, Ragi Whole Grain/Flour, Indian Oil Sardine, Indian Mackerel, Spinach raw plain, Cane Jaggery).
- [ ] **Step 2: Run test to verify failure** -> `flutter test test/data/food_catalog_ground_truth_test.dart`
- [ ] **Step 3: Implement `FoodCatalogTagger` & `scripts/tag_foods_catalog.dart`**, run the script to update `assets/database/foods_master.db` + generate `test/fixtures/food_catalog_ground_truth.csv`, log verified/single-ingredient/unknown counts, and explicitly flag the CSV for owner manual review.
- [ ] **Step 4: Run test to verify pass** -> `flutter test test/data/food_catalog_ground_truth_test.dart` -> PASS.

### Task 1.2: Schema v8 Migration, Backfill & `BiometricsDao`
**Files:**
- Modify: `lib/data/local/database_schema.dart`, `lib/data/local/database_migrations.dart`, `lib/data/local/app_database.dart` (wire `BiometricsDao`, add v8 `foods` columns in `inMemory()`, sync v8 catalog tags & reference rows onto upgraded `<v8` persistent DBs)
- Create: `lib/data/local/dao/biometrics_dao.dart`
- Modify: `lib/data/local/dao/food_dao.dart` (custom foods insert `diet_tags=NULL, allergen_tags=NULL, tags_verified=0, is_single_ingredient=0`)
- Test: `test/data/database_migrations_test.dart`

- [ ] **Step 1: Write failing migration/DAO tests** verifying v7->v8 migration creates `daily_biometrics` (NO `active_kcal` column), nullable `foods` tag columns, `user_profile.allergies`, `weekly_challenges` metadata, `coaching_check_ins` rollback columns, custom food `NULL`/unverified defaults, and `BiometricsDao` tenant isolation.
- [ ] **Step 2: Run test to verify failure** -> `flutter test test/data/database_migrations_test.dart`
- [ ] **Step 3: Implement v8 schema/migration, `BiometricsDao`, custom-food `NULL` defaults, and catalog tag backfill**
- [ ] **Step 4: Run test to verify pass** -> `flutter test test/data/database_migrations_test.dart` -> PASS.

### Task 1.3: Models (`UserProfile.allergies`, Rollback JSON, `WeeklyChallengeModel`) & `BackupCodec` v8
**Files:**
- Modify: `lib/domain/models/user_profile.dart`, `lib/data/local/dao/profile_dao.dart`
- Modify: `lib/domain/models/macro_program.dart`, `lib/data/local/app_database_coaching.dart`
- Modify: `lib/domain/models/weekly_challenge_model.dart`, `lib/data/local/dao/challenges_dao.dart`
- Modify: `lib/data/utils/backup_codec.dart`, `lib/presentation/screens/data_export_screen.dart`
- Test: `test/data/backup_codec_test.dart`

- [ ] **Step 1: Write failing tests in `test/data/backup_codec_test.dart`** (`v7_backup_restores_into_v8`, `v8_backup_round_trip_with_biometrics_allergies_and_rollback_snapshots`).
- [ ] **Step 2: Run test to verify failure**
- [ ] **Step 3: Implement model/DAO/BackupCodec v8 updates**
- [ ] **Step 4: Run test to verify pass** -> `flutter test test/data/backup_codec_test.dart` -> PASS.

### Task 1.4: Remove `SLEEP_SESSION`, Kalman/Strategy Water & `hydrationHero` Prep; Update Manifest & Privacy Docs
**Files:**
- Modify: `lib/data/services/health_connect_sync_adapter.dart` (drop `SLEEP_SESSION`; add `fetchDailyStepsRange`), `lib/domain/services/health_sync_adapter.dart`, `lib/data/services/mock_health_sync_adapter.dart`, `lib/presentation/providers/health_sync_providers.dart` (persist steps to `BiometricsDao`, stop `hc_last_sleep_h`)
- Modify: `android/app/src/main/AndroidManifest.xml` (remove `READ_SLEEP`)
- Modify: `docs/PRIVACY.md` & `lib/domain/legal/legal_copy.dart` (update Health Connect scopes)
- Modify: `lib/domain/algorithms/expenditure_kalman_v5.dart` (remove `waterMl`/`mWater`/`_waterHistory7`), `lib/presentation/providers/app_providers.dart`, `lifestyle_providers.dart`, `lib/presentation/widgets/strategy/lifestyle_telemetry_strip.dart` (remove Water pill)
- Test: `test/presentation/health_sync_providers_test.dart`, `test/presentation/sec_legal_remediation_test.dart`

- [ ] **Step 1: Write failing tests** for `SLEEP_SESSION` removal, manifest `READ_SLEEP` absence, `PRIVACY.md` disclosure, `BiometricsDao` step sync, and Strategy telemetry strip omitting Water.
- [ ] **Step 2: Run test to verify failure**
- [ ] **Step 3: Implement removals and privacy updates**
- [ ] **Step 4: Run test to verify pass** -> PASS.

### Task 1.5: `CoachingDataAggregator` (`AllDataWeeklySnapshot`) & Commit 1
**Files:**
- Create: `lib/domain/models/all_data_snapshot.dart`
- Create: `lib/data/local/coaching_data_aggregator.dart` (on-read `workout_sessions` `activeKcal`, 14d/7d macros/fiber/36 micros/measurements/steps/fasting/notes, zero sleep/water/fatigue)
- Test: `test/data/coaching_data_aggregator_test.dart`

- [ ] **Step 1: Write failing tests in `test/data/coaching_data_aggregator_test.dart`**
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `AllDataWeeklySnapshot` and `CoachingDataAggregator`**
- [ ] **Step 4: Run full gate (`dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test`)** -> PASS.
- [ ] **Step 5: Commit 1**
  ```bash
  git add -A && git commit -m "feat(strategy-v2): schema v8, catalog diet/allergen tags, sleep/water cleanup, and all-data aggregator"
  ```

---

## Stage 2 (Commit 2): Autonomous Day Classifier & Excluded-Day Transparency

### Task 2.1: `DayIntakeClassifier`, Driver Summary & 1-Tap Override Wiring
**Files:**
- Create: `lib/domain/algorithms/day_intake_classifier.dart`
- Modify: `lib/domain/algorithms/expenditure_kalman_v5.dart` (`isPartialLog`, `ExcludedDayRecord`, `ExpenditureDriverSummary`)
- Modify: `lib/presentation/providers/app_providers.dart` (`expenditureDriverSummaryProvider`, `overrideExcludedDayComplete(String dateStr)`)
- Test: `test/domain/day_intake_classifier_test.dart`

- [ ] **Step 1: Write failing simulation tests in `test/domain/day_intake_classifier_test.dart`** covering `wildcardChallengeDay`, `intentionalFast`, `completeLogged`, `partialLogSuspect`, and explicit `day_completions[t] = 1` override re-classifying day & removing from `excludedPartialDays`.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `DayIntakeClassifier`, Kalman `isPartialLog` handling, and driver provider override**
- [ ] **Step 4: Run `dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test`** -> PASS.
- [ ] **Step 5: Commit 2**
  ```bash
  git add -A && git commit -m "feat(kalman): autonomous day classifier, partial-log protection, and excluded-day override"
  ```

---

## Stage 3 (Commits 3 & 3b): Bayesian Step Prior (Flagged Off -> Validated -> Enabled) & Replay CLI

### Task 3.1: Feature-Flagged Bayesian Step-Informed NEAT Prior (Shipped Default OFF)
**Files:**
- Modify: `lib/domain/algorithms/expenditure_kalman_v5.dart` (`bool enableStepPrior = false`, `int? steps`, `String? stepSource`, 21d buffer reset on `stepSource` change, prior drift `mu_step` + `qE_step` inside `_performTimeUpdate`)
- Modify: `lib/presentation/providers/app_providers.dart` (`exp_step_prior_enabled` default `'false'`), `lib/presentation/screens/expenditure_settings_screen.dart` (Step Prior toggle)
- Test: `test/domain/expenditure_step_prior_test.dart`

- [ ] **Step 1: Write failing tests** for default-OFF parity, Bayesian prior mean+variance time-update, and `stepSource` switch 21d baseline reset.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement Bayesian step prior (default `false`), source reset, and Settings toggle**
- [ ] **Step 4: Run full gate (`dart format`, `flutter analyze --fatal-infos`, `flutter test`)** -> PASS.
- [ ] **Step 5: Commit 3**
  ```bash
  git add -A && git commit -m "feat(kalman): feature-flagged Bayesian step-informed NEAT prior with source-change reset"
  ```

### Task 3.2: 100+ Run Seeded Simulation, "Replay My Data" CLI, `.gitignore` & Flip Default ON
**Files:**
- Create: `lib/domain/algorithms/expenditure_replay_runner.dart` & `bin/replay_expenditure.dart` (reads user-supplied JSON export path; reports 14d out-of-sample weight-change MAE/RMSE with vs without step prior)
- Modify: `.gitignore` (add `exports/`, `personal_data/`, `*.sique.json`, `*.sique.enc`)
- Create: `test/domain/expenditure_replay_test.dart` (synthetic fixtures only, 0 real user data)

- [ ] **Step 1: Write failing simulation & replay tests in `test/domain/expenditure_replay_test.dart`**:
  - `pure_noise_steps_do_not_degrade_tdee_100_runs` (100+ seeded runs, ±3000 noise).
  - `informative_step_shift_converges_faster_100_runs` (100+ seeded runs, +5000 steps / +150 kcal TDEE).
  - `synthetic_14d_out_of_sample_weight_replay` verifying `ExpenditureReplayRunner` metrics with vs without step prior.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `ExpenditureReplayRunner`, `bin/replay_expenditure.dart`, and `.gitignore` rules**
- [ ] **Step 4: Run `flutter test test/domain/expenditure_step_prior_test.dart test/domain/expenditure_replay_test.dart`** -> PASS!
- [ ] **Step 5: Flip default `exp_step_prior_enabled` from `'false'` -> `'true'`** now that all Phase 3 simulations & 14d replay tests passed, run full `dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test`, and Commit 3b:
  ```bash
  git add -A && git commit -m "feat(kalman): add 14d replay CLI, verify 100-run step simulations, and enable step prior"
  ```

---

## Stage 4 (Commit 4): `CoachingEngine.evaluateWeeklyCheckInV2`, `<=0.5%/wk` Disagreement Guard & Revert

### Task 4.1: Multi-Signal Coaching V2 + 14d Cooldowns + Frozen Branch Recompute
**Files:**
- Create: `lib/domain/models/check_in_v2_models.dart`
- Modify: `lib/domain/algorithms/coaching_engine.dart` (`evaluateWeeklyCheckInV2`, `withModifications`)
- Test: `test/domain/coaching_v2_test.dart`

- [ ] **Step 1: Write failing tests in `test/domain/coaching_v2_test.dart`**:
  - 75 kg `-0.25%/wk` rate-derived calorie calculation (`~+206 kcal/day`), rate & profile consistent.
  - `weeklyRateOfChangePct <= 0.5` with `14d loss > 1%/wk`: rate unchanged, calories unchanged, `intakeWeightDisagreementNotice` non-null (`"Intake and weight trend disagree"`).
  - 14d goal-start & post-diet-break/refeed cooldowns block deficit reduction.
  - `Manual` mode locks targets (`calorieDelta == 0`) while setting `isDue == true` at 7d; frozen `withModifications(...)` toggles cleanly without external reads.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `check_in_v2_models.dart` and `evaluateWeeklyCheckInV2`**
- [ ] **Step 4: Run test -> PASS** (`flutter test test/domain/coaching_v2_test.dart`).

### Task 4.2: Check-In Persistence, `Keep` vs `Accept`, Manual Mode & Check-In Revert
**Files:**
- Modify: `lib/presentation/providers/strategy_providers.dart` (`applyCheckInV2`, `declineCheckInV2`, `rolloverManualChallengesCheckIn`, `revertLastCheckIn`)
- Modify: `lib/data/local/app_database_coaching.dart` (persist audit/rollback JSON + `deleteCoachingCheckIn`)
- Test: `test/presentation/check_in_revert_test.dart`

- [ ] **Step 1: Write failing integration tests in `test/presentation/check_in_revert_test.dart`** verifying `applyCheckInV2` updates `UserProfile` (`proteinPreference`, `distributionMode`, `weeklyRateOfChangePct`), `declineCheckInV2` retains targets & rolls challenges, `Manual` mode CTAs work cleanly, and `revertLastCheckIn` restores exact pre-check-in program, `UserProfile`, and prior challenges while resetting `isDue = true`.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement Commit & Revert provider + DAO methods**
- [ ] **Step 4: Run full gate (`dart format`, `flutter analyze --fatal-infos`, `flutter test`)** -> PASS.
- [ ] **Step 5: Commit 4**
  ```bash
  git add -A && git commit -m "feat(coaching): multi-signal check-in v2, 0.5% rate floor guard, and check-in revert"
  ```

---

## Stage 5 (Commits 5a & 5b): Template-Driven Challenge Catalog, Generator & Evaluators

### Task 5a: Declarative 57-Template Catalog, 6-Step Generator Pipeline & Hydration Removal
**Files:**
- Create: `lib/domain/models/challenge_template_spec.dart` (declarative metadata model: `id`, `family`, `titleTemplate`, `descriptionTemplate`, `ruleKind`, `metric`, `params`, `dataNeeds`, `eligibleGoals`, `eligibleDiets`, `isExtreme`, `week1Anchor`)
- Create: `lib/domain/algorithms/challenge_catalog_definitions.dart` (**57 declarative templates**: 24 `nutrient_gap` + 21 `habit` + 12 `wildcard` — zero engine switches to add more!)
- Modify: `lib/domain/models/weekly_challenge_model.dart` (remove `hydrationHero`; safe decode fallback for legacy archived rows; add `templateId`, `ruleKind`, `rulePayload`, `hintFoodIds`)
- Modify: `lib/domain/algorithms/challenge_generation_service.dart` (replace `generateAdaptiveChallengesV2` with 6-step pipeline: eligibility -> 65–80% calibration + staircase + single-ingredient ICMR/category-whitelist food prescription [`<= 3` distinct classes, `<= 250 kcal`, `<= 12%` target] -> scoring -> diversity `2+1` selection -> FNV-1a render/freeze; nutrient blacklists: never vegan B12, Vit D, Iodine, Sodium, Sat Fat, Cholesterol, Omega-6; EPA/DHA fish-only; `challenges_extreme_wildcards_enabled` flag)
- Modify: `test/domain/challenge_generation_service_test.dart`, `test/domain/phase_b_c_overhaul_test.dart`, `test/domain/wave5_audit_regression_test.dart` (update hydration-removal assertions cleanly without reducing test count)
- Test: `test/domain/challenge_catalog_coverage_test.dart`

- [ ] **Step 1: Write failing tests in `test/domain/challenge_catalog_coverage_test.dart`**:
  - Verify `>= 40` declarative templates in catalog (expected: 57), **`>= 6` eligible templates for EVERY `goalType x dietType` combination**, neutral wording check, nutrient blacklists enforced (B12 excluded for `vegan`, Vit D & Iodine excluded everywhere, EPA/DHA fish-only), hydration absent.
  - Report verified diets/nutrients having valid whole-food hints vs falling back to habits.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `ChallengeTemplateSpec`, 57-template catalog, 6-step calibrated generator, `hydrationHero` removal**
- [ ] **Step 4: Run full gate (`dart format`, `flutter analyze --fatal-infos`, `flutter test`)** -> PASS.
- [ ] **Step 5: Commit 5a**
  ```bash
  git add -A && git commit -m "feat(challenges): 57-template declarative catalog, calibrated 6-step generator, and hydration removal"
  ```

### Task 5b: Outcome-First Evaluators, `"Not for me"`, `Swap` & Full Simulation/Matrix Verification
**Files:**
- Modify: `lib/data/local/dao/challenges_dao.dart` (evaluators for outcome-first `nutrient >= 80% RDA OR >= k hint servings`, `distinct_count`, `event_count`, `single_day`, `weekly_total`, `800 kcal Spike Day` `day_completions[t] = 1` auto-mark)
- Modify: `lib/presentation/providers/lifestyle_providers.dart` (`rolloverForCheckIn`, `notForMeChallenge` storing retired template ID + slot refill, slot-preserving `swapChallenge`, `resetRetiredTemplates`)
- Test: `test/domain/challenges_v2_verification_test.dart`

- [ ] **Step 1: Write comprehensive failing verification tests in `test/domain/challenges_v2_verification_test.dart`**:
  1. **Determinism & Shape:** Same inputs & `fnv1a32` seed -> identical `2+1`; Week 1 new user anchors cleanly.
  2. **Diet × Allergy Matrix + Never-Empty Fallback:** Run generator across EVERY `dietType × allergen` combination over all verified rows in `foods_master.db` + synthetic `NULL` custom rows; 0 violations AND even maximum exclusions fall back to habits cleanly (**never empty**).
  3. **65–80% Calibration Simulation:** Multi-user baseline simulation -> calibrated `requiredDays` in `[3, 6]` and simulated completion rate lands in `65–80%`.
  4. **26-Week Diversity Simulation:** Run 26 check-in weeks across synthetic profiles -> no template exceeds `25%` share, zero repeats within 2 weeks (except single retry), wildcard subtype never repeats within 2 weeks.
  5. **All-57-Template Evaluability Suite:** Dedicated synthetic pass & fail log test for EVERY single template ID in the catalog, plus `"Not for me"` retirement & slot-preserving `Swap`.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement `ChallengesDao` evaluators and `WeeklyChallengesNotifier` actions**
- [ ] **Step 4: Run full gate (`dart format`, `flutter analyze --fatal-infos`, `flutter test`)** -> PASS.
- [ ] **Step 5: Commit 5b**
  ```bash
  git add -A && git commit -m "feat(challenges): outcome-first evaluators, Not-for-me retire, Swap, and 26-week diversity verification"
  ```

---

## Stage 6 (Commit 6): Minimal 3-Card Strategy UI, Frozen Check-In Sheet, History Revert & Polish Tokens

### Task 6.1: `GoalAndMetabolicHeroCard` & `MetabolicAnalyticsSheet`
**Files:**
- Create: `lib/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart`
- Create: `lib/presentation/widgets/strategy/metabolic_analytics_sheet.dart` (`MetabolicSeriesChart`, All-Signal Driver Summary with `"N days excluded"` + **1-tap `"Count as full day"` override**, `AnthropometricsCard`, `WhatIfEtaSimulator`, Training/Fasting telemetry without Water)
- Test: `test/presentation/strategy_hero_analytics_test.dart`

- [ ] **Step 1: Write failing widget test** -> Run -> FAIL.
- [ ] **Step 2: Implement both widgets strictly on `SiqueTonalCard`, `SiqueBouncy`, `AppColors`, `AppTypography`, `AppRadii`, `AppSpacing`**
- [ ] **Step 3: Run widget test** -> PASS.

### Task 6.2: `ProgramAndSplitCard`, Allergy/Reset Settings & Challenge `"Not for me"` UI
**Files:**
- Modify: `lib/presentation/widgets/strategy/seven_day_distribution_chart.dart` (Planned-vs-Logged overlay + `Rebalance Week` pill excluding completed wildcard bonus savings)
- Create: `lib/presentation/widgets/strategy/program_and_split_card.dart`
- Modify: `lib/presentation/screens/onboarding/cards/card_05_diet_preferences.dart`, `lib/presentation/screens/strategy_screen.dart` (Allergy multi-select chips, `"Reset Retired Challenges"` button, `"Reset"` & best-effort tag notice)
- Modify: `lib/presentation/widgets/weekly_challenge_card.dart` (remove `hydrationHero` switch arm; add up to 3 diverse hint foods + best-effort notice in sheet, `WILDCARD` accent badge, slot-preserving `Swap`, `"Not for me"` button)
- Test: `test/presentation/strategy_split_allergy_test.dart`

- [ ] **Step 1: Write failing widget test** -> Run -> FAIL.
- [ ] **Step 2: Implement UI updates cleanly with 44dp hit targets**
- [ ] **Step 3: Run widget test** -> PASS.

### Task 6.3: Frozen `CheckinReviewSheet`, `CheckinHistorySheet` Revert, Strategy Golden & Final Gate
**Files:**
- Modify: `lib/presentation/screens/strategy_screen.dart` (minimal 3-card hub + `SiqueTonalCard`/`AppTheme` polish tokens)
- Modify: `lib/presentation/widgets/strategy/checkin_review_sheet.dart` (`ConsumerStatefulWidget` freezing `CheckInRecommendationV2` in `initState`, read-only `!isDue` preview, `Intake and weight trend disagree` low-confidence banner, toggleable Coached chips recomputing frozen object, `Manual` CTAs `"Roll Over Weekly Challenges"` / `"Skip This Week"`)
- Modify: `lib/presentation/widgets/strategy/checkin_history_sheet.dart` (`"Revert Last Check-In"` button + dialog warning **new-week challenge progress will be discarded**)
- Modify/Verify: `test/presentation/strategy_v2_checkin_ui_test.dart`, `test/presentation/text_scaling_test.dart`, `test/presentation/goldens/strategy_golden_test.dart` (tag `@Tags(['golden_macos'])` if regenerated on macOS and keep CI green without failing Linux diff, or verify CI match cleanly!)

- [ ] **Step 1: Write failing widget tests in `test/presentation/strategy_v2_checkin_ui_test.dart`** covering:
  - Frozen recommendation ignores concurrent background food log.
  - Read-only preview when `!isDue`, `Manual` CTAs, `<= 0.5%/wk` disagreement notice.
  - Revert dialog warning copy & state restoration.
  - `"Not for me"` card retirement & settings reset.
  - Compact `320px` / `1.5x` text-scale overflow check.
- [ ] **Step 2: Run test -> FAIL**
- [ ] **Step 3: Implement 3-card `StrategyScreen`, frozen `CheckinReviewSheet`, and `CheckinHistorySheet` Revert**
- [ ] **Step 4: Handle `strategy_golden_test.dart` safely for Linux CI + run full `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, and `flutter test`** -> ALL PASS.
- [ ] **Step 5: Commit 6**
  ```bash
  git add -A && git commit -m "feat(strategy-ui): minimal 3-card Strategy hub, frozen check-in sheet, Not-for-me, and history revert"
  ```
