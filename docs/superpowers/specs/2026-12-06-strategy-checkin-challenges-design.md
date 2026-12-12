# Sique Strategy Tab, All-Data Weekly Check-In & Check-In Challenges Design

**Date:** 2026-12-06  
**Status:** Approved (All Review Revisions Folded In)  
**Scope:** Multi-layer feature project (`lib/data/`, `lib/domain/`, `lib/presentation/`, `assets/`, `android/`, `docs/`)

---

## 1. Intent & Why

Sique's current Strategy tab and weekly check-in feel basic compared to MacroFactor because:
1. Weekly check-ins only adjust daily calories from two inputs (`expenditureKcal` and a boolean `silentRecompActive`), leaving nutrition quality, macro/fiber adherence, 36 micronutrients, full body measurements, workouts, steps, fasting, and challenge outcomes unused.
2. Strategy hides Goal Progress, Expenditure Analytics, Anthropometrics, and Lifestyle Telemetry behind settings sheets instead of presenting a clean, minimal coaching hub with drill-downs.
3. Weekly challenges run on a disconnected 7-day timer using abstract habit rules instead of rolling over inside every weekly check-in with concrete, diet-and-allergen-safe real-food prescriptions (`food_gap`) and goal-safe single-day wildcards (e.g., `800 kcal Spike Day`).

**Goal:** Build a zero-prompt, autonomous Multi-Signal Strategy & Weekly Check-In Engine anchored in physics-based TDEE (explicitly **excluding** fatigue, sleep, and water intake everywhere in Strategy, Check-In, and `ExpenditureKalmanV5`), upgrade weekly challenges to check-in-coupled **2 Diet/Allergen-Safe Food/Habit Gap Fixes + 1 Goal-Safe Wildcard**, add full **Check-In Revert** and **Excluded Day 1-Tap Override**, and rebuild `StrategyScreen` on Sique's polish design system into 3 clean cards with drill-down sheets.

---

## 2. Locked Product Decisions & Mandates

1. **Physics-Anchored TDEE + Multi-Signal Coaching Engine:** `ExpenditureKalmanV5` computes TDEE from energy balance (intake, trend weight, workout drift, feature-flagged Bayesian step prior, sodium/fasting observation variance). Remaining signals (macros, fiber, 36 micros + `micro_goals`, `oil_modifier`, meal timing, all 6 body circumferences + Navy BF%, workouts, steps, fasting, `day_notes`) drive macro/split adaptations, protein protection, excluded-day transparency, and weekly challenges.
2. **Complete Exclusion of Fatigue, Sleep & Water Intake (Strategy + Kalman V5):**
   - Remove `waterMl` / `mWater` / `_waterHistory7` completely from `ExpenditureKalmanV5` and remove `dailyWaterProvider` dependency from `expenditureStateProvider` and `weeklyChallengesProvider`.
   - Remove the Water pill from Strategy's `LifestyleTelemetryStrip` (only Training + Fasting telemetry remain in Strategy Settings; standalone Today/Dashboard water tracking remains untouched).
   - Remove `HealthDataType.SLEEP_SESSION` from `HealthConnectSyncAdapter._syncedTypes` & `_readPermissions`, remove `hc_last_sleep_h` persistence in `HealthSyncNotifier`, remove `android.permission.health.READ_SLEEP` from `android/app/src/main/AndroidManifest.xml`, and update `docs/PRIVACY.md` + `lib/domain/legal/legal_copy.dart` so privacy disclosures match actual Health Connect access.
   - Do **not** calculate fatigue scores, sleep metrics, or water challenges anywhere in Strategy or Check-In.
3. **Diet Tags, Allergen Tags, Unknown Semantics & Single-Ingredient Whole Foods (Blocker Fix):**
   - Add canonical **diet tags** (`vegan`, `vegetarian`, `egg`, `dairy`, `fish`, `meat`), **allergen tags** (`nuts`, `shellfish`, `gluten`, `soy`, `dairy`), `tags_verified` (`0 | 1`), and `is_single_ingredient` (`0 | 1`) to the `foods` catalog (`assets/database/foods_master.db`, `AppDatabase.inMemory()`, and v8 migration backfill).
   - **Unknown != None:** `diet_tags` and `allergen_tags` are **nullable (`NULL`)** when unverified (`tags_verified = 0`). Newly created custom foods and custom recipes default to unknown (`NULL`, `tags_verified = 0`). Whenever the user has **any allergy** or a **strict diet** (`vegan`, `pure_veg`, `eggetarian`), unknown/unverified foods are treated as **INCOMPATIBLE**.
   - **Canonical `dietType -> allowed tags` mapping:**
     - `vegan`: requires `|vegan|` & `tags_verified = 1` (forbids `egg`, `dairy`, `fish`, `meat`, unknown).
     - `pure_veg`: requires `|vegetarian|` & `tags_verified = 1` (dairy allowed; forbids `egg`, `fish`, `meat`, unknown).
     - `eggetarian`: requires `(|vegetarian|` OR `|egg|)` & `tags_verified = 1` (dairy & egg allowed; forbids `fish`, `meat`, unknown).
     - `non_veg` (and `standard`): all diets allowed; if user has allergies, still requires `tags_verified = 1` and empty allergen intersection.
   - Add user **allergies / exclusions** (`Set<String>` across `{nuts, shellfish, gluten, soy, dairy}`) to `user_profile`, `UserProfile`, `ProfileDao`, `BackupCodec`, and Diet Preferences UI, plus an in-app disclosure noting tags are automated best-effort classifications.
   - `food_gap` rules and challenge suggestions come **ONLY from single-ingredient whole foods (`is_single_ingredient = 1`)** and match strictly on **catalog `foodIds` or `allowedCategories`** (NEVER substring `food_name` matching).
4. **Zero Manual Prompts + Excluded-Day Override:** Check-in never asks diagnostic questions, yet excluded partial-log days are surfaced explicitly (`"N days excluded"`) in Driver Summary with a **1-tap `"Count as full day"` override** writing `day_completions[t] = 1`.
5. **Coached Adaptation Updates Profile Defaults + Rate-Consistent Deficit Reduction + Reversible Check-In:**
   - In `ProgramMode.coached`, `Accept & Update Program` updates daily calories plus bounded adaptations (workout-day sync, weekend shift, combined `Protein Protection & Deficit Reduction (-0.25%/wk)` when **14-day trend** loss velocity `> 1%/wk`, after >= 14 days from goal start / last diet break / refeed) and persists adapted `proteinPreference`, `distributionMode`, and `weeklyRateOfChangePct` onto `UserProfile`. Calories derive directly from the softened `weeklyRateOfChangePct` (so at 75 kg, `-0.25%/wk` shifts daily calories by `~206 kcal/day`, keeping rate and calories 100% consistent).
   - Toggling off any Coached chip inside `CheckinReviewSheet` recomputes targets live purely from precomputed frozen fields inside `CheckInRecommendationV2` (never reading background logs that arrived after opening).
   - `CheckinHistorySheet` supports **"Revert Last Check-In"** on the latest `coaching_check_ins` row with an explicit confirmation dialog warning that **new-week challenge progress will be discarded**, restoring prior `WeeklyMacroProgram`, `UserProfile`, and `weekly_challenges` (and making `isDue = true` again).
6. **Frozen Snapshot & Deterministic FNV-1a Hashing:** `CheckinReviewSheet` freezes `CheckInRecommendationV2` (including `proposedChallenges`) upon opening and commits that exact frozen snapshot. Randomization uses explicit 32-bit FNV-1a hashing, never Dart `hashCode`.
7. **`Keep Current Program`, Manual Mode, Preview Mode & Wildcard Math:**
   - Tapping **`Keep Current Program`** retains existing calorie/macro/profile targets **only** — weekly `2+1` challenges still roll over to `proposedChallenges` and `lastCheckInDate` advances.
   - In **`ProgramMode.manual`**, calorie/macro targets stay locked (`calorieDelta = 0`), while weekly check-in activates every 7 days with primary CTA **`"Roll Over Weekly Challenges"`** (plus **`"Skip This Week"`** which advances `lastCheckInDate` without replacing active challenges).
   - Early `!isDue` opens in `CheckinReviewSheet` render in **strict read-only preview mode** (`Accept` / `Keep` disabled until due).
   - Pure bonus deficit wildcards (`800 kcal Spike Day`) leave the other 6 days untouched, auto-write `day_completions[t] = 1`, and are **excluded from the `±250 kcal` `Rebalance Week` trigger and remaining-day budget math**.
   - **Extreme Wildcards Flag:** Extreme wildcards (`800 kcal Spike Day`, `20h Clean Fast Day`) sit behind a single flag `challenges_extreme_wildcards_enabled` (default `true`) so they can be toggled or removed in one change.
8. **Clean Minimal 3-Card Strategy UI Built on Polish Design Tokens:** Use `AppColors`, `AppTypography`, `AppRadii`, `AppSpacing`, `SiqueTonalCard`, `SiqueBouncy`, and `AppTheme.darkTheme` component themes (`cardTheme`, `elevatedButtonTheme`, `outlinedButtonTheme`, `bottomSheetTheme`).

---

## 3. Non-Goals & Anti-Goals

- **Non-Goals:** Calculating fatigue, sleep, or water metrics anywhere in Strategy/Kalman/Check-In; adding manual check-in Q&A wizards; rewriting food search/diary UI.
- **Anti-Goals:**
  - False substring food matches (`eggplant` -> `egg`, `eggless` -> `egg`, `dairy-free` -> `dairy`).
  - Storing a stale denormalized `active_kcal` copy on `daily_biometrics` (`active_kcal` is always computed on read from `workout_sessions`).
  - Letting pedometer source switches (phone <-> watch) skew 21-day step baselines without resetting.
  - Letting `800 kcal Spike Day` savings cause `Rebalance Week` to suggest eating those calories back on remaining days.
  - Mutating frozen preview check-in proposals when concurrent logs arrive while the sheet is open.

---

## 4. Approaches Considered & Chosen

| Approach | Summary | Trade-Offs | Outcome |
|---|---|---|---|
| **Approach 1: Schema v8 + Unified Multi-Signal Pipeline** | Schema v8 adds `daily_biometrics` (`steps`, `step_source`), `foods` diet/allergen tags + `foods_master.db` backfill, `user_profile.allergies`, challenge `rule_kind`/`rule_payload`, and check-in rollback snapshots; removes water & sleep from Kalman/HC; feature-flagged Bayesian step prior + autonomous partial-log classifier; `CoachingEngine.evaluateWeeklyCheckInV2`; ID/category-matched `2+1` challenges; polished 3-card `StrategyScreen` + `MetabolicAnalyticsSheet` + frozen `CheckinReviewSheet` + History Revert. | Full multi-tenant SQL indexing, clean backup migration path (v7->v8 & v8 round-trip), strict catalog tag safety, and pure unit-testable domain math. | **Selected** |
| **Approach 2: Zero-Migration JSON in `app_settings`** | Serialize steps history and challenge/rollback data into `app_settings` JSON blobs. | Breaks per-user multi-tenancy (`app_settings` lacks `user_id`) and prevents catalog-level SQL diet/allergen filtering. | Rejected |
| **Approach 3: Post-Processing Only in `CoachingEngine`** | Leave `ExpenditureKalmanV5` untouched and apply step/partial-log adjustments weekly. | Expenditure trend charts remain blind to step priors and vulnerable to partial-log skew. | Rejected |

---

## 5. Author's Engineering Calls

- **Health Connect permissions `[Author's Call]`:** Remove `HealthDataType.SLEEP_SESSION` / `READ_SLEEP` cleanly while NOT adding `ACTIVE_CALORIES_BURNED` (`_syncedTypes = [WORKOUT, WEIGHT, STEPS]`), avoiding unwanted new Android permission prompts while reading multi-day steps (`step_source` tracked in `daily_biometrics`) and computing `active_kcal` on read from `workout_sessions`.
- **Check-In Revert behavior `[Author's Call]`:** Limited to the single most recent row in `coaching_check_ins`. Triggering Revert deletes that check-in row cleanly (making `isDue = true` again), restores `previous_program_json`, `previous_profile_json`, and `previous_challenges_json` atomically, and preserves actual historical `day_completions` food logs untouched.
- **2+1 Challenge `Swap` & cold-start seeding `[Author's Call]`:** Mid-week `Swap` preserves slot type (`food_gap`/`habit` swaps only for another `food_gap`/`habit`; `wildcard` swaps only for another goal-safe `wildcard`, unlimited swaps). New users or v7->v8 upgraders with `getActiveChallenges().isEmpty` auto-seed an initial `2+1` deck on first Strategy load until their first weekly check-in arrives.
- **Exclusion of wildcard deficit from `Rebalance Week` `[Author's Call]`:** Completed `800 kcal Spike Day` days count as 0 planned deviation in `ProgramAndSplitCard` and `CoachingEngine.rebalanceRemainingWeek`, preserving their pure bonus deficit effect.
- **Fix latent SQL column mismatch `[Author's Call]`:** Replace nonexistent `protein_per_100g` / `fiber_per_100g` columns in `ChallengeGenerationService.suggestFixingFoods` with real schema columns `foods.protein` / `foods.fiber` + `foods.diet_tags` & `foods.allergen_tags`.

---

## 6. Architecture & Data Layer (Schema v8)

### 6.1 Database Migration (`DatabaseMigrations.currentVersion = 8`)
Add idempotent v8 DDL in `lib/data/local/database_schema.dart` and `lib/data/local/database_migrations.dart`:

1. **`daily_biometrics` table** (multi-tenant daily step series; **no denormalized `active_kcal` column** — workout energy computed on read from `workout_sessions`):
   ```sql
   CREATE TABLE IF NOT EXISTS daily_biometrics (
     user_id TEXT NOT NULL DEFAULT 'default_user',
     date TEXT NOT NULL,           -- YYYY-MM-DD
     steps INTEGER,
     step_source TEXT NOT NULL DEFAULT 'health_connect',
     updated_at TEXT NOT NULL,
     PRIMARY KEY (user_id, date)
   );
   ```
2. **`foods` catalog extensions (`diet_tags`, `allergen_tags`, `tags_verified`, `is_single_ingredient`):**
   - `ALTER TABLE foods ADD COLUMN diet_tags TEXT;` (nullable; `NULL` = unknown)
   - `ALTER TABLE foods ADD COLUMN allergen_tags TEXT;` (nullable; `NULL` = unknown, `''` = verified allergen-free)
   - `ALTER TABLE foods ADD COLUMN tags_verified INTEGER NOT NULL DEFAULT 0;` (`1` = verified)
   - `ALTER TABLE foods ADD COLUMN is_single_ingredient INTEGER NOT NULL DEFAULT 0;` (`1` = single-ingredient whole food eligible for `food_gap` suggestions)
   - Pipe-delimited canonical vocabulary when verified: diets `{|vegan|, |vegetarian|, |egg|, |dairy|, |fish|, |meat|}`, allergens `{|nuts|, |shellfish|, |gluten|, |soy|, |dairy|}`.
   - Tag confident rows (`tags_verified = 1`) in `assets/database/foods_master.db`, leave genuinely ambiguous composite rows `diet_tags = NULL, allergen_tags = NULL, tags_verified = 0`, add missing single-ingredient ICMR reference foods (`Whole Ragi / Finger Millet`, `Indian Oil Sardine`, `Indian Mackerel`, `Cane Jaggery`, plus normalized categories for `Boiled Egg Whole` & `Tofu Plain`), back-propagate tags & missing reference rows on v7->v8 upgrade, and export `test/fixtures/food_catalog_ground_truth.csv` (~200 foods) for owner verification. Newly added custom foods and custom recipes default to `diet_tags = NULL, allergen_tags = NULL, tags_verified = 0, is_single_ingredient = 0`.
3. **`user_profile` extension:**
   - `ALTER TABLE user_profile ADD COLUMN allergies TEXT NOT NULL DEFAULT '';`
4. **`weekly_challenges` extensions:**
   - `rule_kind TEXT NOT NULL DEFAULT 'habit'` (`'habit' | 'food_gap' | 'wildcard'`)
   - `rule_payload TEXT` (JSON rule spec: `food_gap` uses `foodIds: List<int>` and/or `allowedCategories: List<String>` + `minGrams`, zero `foodKeywords`; `wildcard` stores subtype key + numeric constraints).
5. **`coaching_check_ins` audit & revert extensions:**
   - `signal_summary_json TEXT`
   - `applied_modifications_json TEXT`
   - `previous_program_json TEXT`
   - `previous_profile_json TEXT`
   - `previous_challenges_json TEXT`

`BiometricsDao` scopes by `user_id` via `AppDatabase._wireDaoUserIds()`. `BackupCodec` (`lib/data/utils/backup_codec.dart`) bumps `currentSchemaVersion = 8`, supports `1..8`, serializes/restores all v8 fields, and cleanly restores v7 backups with safe defaults (`allergies = const {}`, `dailyBiometrics = const []`, `ruleKind = 'habit'`).

### 6.2 Deterministic Diet & Allergen Catalog Classifier (`FoodCatalogTagger`)
Whole-word, negation-aware classifier over `(name, aliases, category)`:
- Handles false friends & negations explicitly before triggering (`eggplant`, `egg fruit`, `eggless`, `no egg`, `dairy-free`, `non-dairy`, `vegan cheese`, `almond/oat/soy/coconut milk`, `peanut butter`, `gluten-free`, `soy-free`, `nut-free`, `mock meat/duck`, `soya chaap`).
- Combines category rules (`Meat & Poultry` -> `meat` unless explicitly egg; `Seafood`/`Seafood & Fish`/`Fish & Seafood` -> `fish` + shellfish scan -> `shellfish`; `Dairy & Raita`/`Dairy & Beverages`/`Dairy & Protein`/`dairy` -> plant-milk check first, else `vegetarian,dairy`; `Dairy & Eggs` -> split eggs vs dairy cleanly; `Dals & Lentils`/`Fruits & Produce`/`Vegetables`/`Raw Staples & Legumes` -> default `vegan,vegetarian` unless dairy/egg/meat tokens present). Confident-only verification: ambiguous multi-ingredient/restaurant rows remain `tags_verified = 0, diet_tags = NULL, allergen_tags = NULL` rather than guessing `none`.
- **Single-Ingredient Signal:** Primary signal is `source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')` combined with a verified whole-food category whitelist (`Fruits & Produce`, `Vegetables`, `Dals & Lentils`, `Raw Staples & Legumes`, `Millets & Grains`, `Nuts & Seeds`, `Dairy & Eggs`, `Seafood & Fish`, `Fish & Seafood`, `Seafood`, whole unflavored items in `Dairy & Beverages`, plus explicit single-ingredient exemptions like plain `Tofu (Firm Plain)` and `Boiled Egg Whole`), excluding cooked/recipe suffix variations and composite dishes (`poha`, `kurma`, `biryani`, `naan`, `cakes`, `dals with ghee`).
- **Missing Reference Foods Audit & Fix:** Verified `foods_master.db` already has `Tofu (Firm Plain)` (`ICMR_NIN_USDA`, id 5839 in `'Vegetarian Curries'`), `Spinach (Palak Raw)` (id 5251 in `'Fruits & Produce'`), `Boiled Egg Whole (Large)` (`ICMR-NIN IFCT 2017`, id 98 in `'Meat & Poultry'`), and `Salmon Fillet` (id 5685), while lacking single-ingredient `Ragi`, `Sardine`/`Mackerel`, and `Jaggery`. v8 adds missing ICMR-NIN reference rows (`Ragi / Finger Millet Whole`, `Indian Oil Sardine`, `Indian Mackerel`, `Cane Jaggery`), reclassifies `Boiled Egg Whole` (`Dairy & Eggs`) & `Tofu Plain` single-ingredient eligibility, and ensures vegan/vegetarian/eggetarian/non-veg diets all have valid single-ingredient hint foods (with habit fallback if allergies block every food for a nutrient).
- `FoodCatalogTagger.isCompatible(dietTags, allergenTags, tagsVerified, dietType, userAllergies)` enforces exact `dietType -> allowed tags` rules, rejects `tagsVerified != 1` / `NULL` whenever `userAllergies.isNotEmpty` OR strict diet (`vegan`, `pure_veg`, `eggetarian`), and enforces empty allergen intersection.

### 6.3 Health Connect Step Sync & Complete Sleep/Water Removal from Strategy/Kalman
- Remove `HealthDataType.SLEEP_SESSION` from `HealthConnectSyncAdapter._syncedTypes` and `_readPermissions`.
- Remove `<uses-permission android:name="android.permission.health.READ_SLEEP" />` from `android/app/src/main/AndroidManifest.xml`.
- Update `docs/PRIVACY.md` Section 3 and `lib/domain/legal/legal_copy.dart` to state exact Health Connect scopes (workouts, weight, steps, optional opt-in nutrition write-back — zero sleep access).
- Replace `fetchDailyStepsAndSleepHours` with `fetchDailyStepsRange(startTime, endTime)` returning daily `(steps, stepSource)` persisted into `daily_biometrics`. Remove all `hc_last_sleep_h` writes.
- Remove `waterMl`, `mWater`, `_waterHistory7` from `ExpenditureKalmanV5` and remove `dailyWaterProvider` listeners from `expenditureStateProvider` and `weeklyChallengesProvider`.

### 6.4 Unified All-Data Aggregator (`CoachingDataAggregator`)
Pure read-only aggregator over `7d`, `14d`, and `21d` emitting `AllDataWeeklySnapshot`:
- `food_logs`, `foods`, `day_completions`, `repeat_items`, `custom_recipes`: daily macro/fiber series, Weekday (`Mon–Thu`) vs Weekend (`Fri–Sun`) intake delta, `oil_modifier` stats, late-night frequency, 30d compatible food affinities, logging adherence `%`.
- `food_nutrients`, `nutrient_definitions`, `micro_goals`: coverage-gated (`>=60%` kcal, `>=3` logged days) top deficits (excluding `Sodium=4`, `Omega-6=30`, `Saturated Fat=31`, `Cholesterol=32`; tracking high sodium solely for bloat variance).
- `weight_logs` + `WeightTrendV2Series`: 7d/14d trend velocity (`kg/wk` & `% bw/wk`), weigh-in count.
- `body_measurements` + `AnthropometricService`: all 6 circumferences, Navy/logged `body_fat_pct`, WHtR, `silentRecompActive`.
- `workout_sessions`: `activeKcal` computed **on read**, sessions/min, active weekdays `{1..7}`, 7d vs 21d load delta.
- `daily_biometrics`: 7d vs 21d daily `steps` & `stepSource`.
- `fasting_sessions`, `day_notes` (local keyword context flags), `weekly_challenges`, `coaching_check_ins`.

---

## 7. Algorithm Specification

### 7.1 Stage A: Autonomous Day Classifier & Excluded-Day Transparency
Classify each day $t$:
1. **`wildcardChallengeDay`**: Intake matches active/completed `wildcard` criterion (e.g., `kcal_cap` in `[250, cap + 150]`). Treated as **`isComplete = true`, `isLogged = true`**.
2. **`intentionalFast`**: Completed `>=18h` fast overlaps $t$ with `0` intake and `day_completions[t] != false`. Treated as `isLogged = true`, `hadExtendedFast = true` (`mFast = 1.50`).
3. **`completeLogged`**: `day_completions[t] == true` OR (`!isToday` AND intake >= `0.50 * rollingMean14` AND (`mealsLogged >= 2` OR intake >= `800 kcal`)).
4. **`partialLogSuspect`**: `!isToday` AND `0 < intake < 0.45 * rollingMean14` AND `mealsLogged <= 1` AND NOT `wildcardChallengeDay` AND `day_completions[t] != true`. Treated as `isLogged = false` (`isPartialLog = true`) in Kalman.
5. **`unlogged`**: Today (unless marked complete) or zero intake without qualifying fast.

Expose all `partialLogSuspect` entries in `ExpenditureDriverSummary.excludedPartialDays` (`date`, `calories`, `reason`), displayed in UI with a **1-tap `"Count as full day"` override** writing `day_completions[user_id, date] = 1`.

### 7.2 Stage B: Feature-Flagged Bayesian Step-Informed NEAT Prior (`ExpenditureKalmanV5`)
Gated by `bool enableStepPrior` (`app_settings['expenditure_step_prior_enabled']` — **shipped default `false` in Phase 3 until all 100+ simulation & 14-day replay tests pass, then flipped to default `true`**):
1. **Source-Change Baseline Reset:** Whenever `input.stepSource != null && _prevStepSource != null && input.stepSource != _prevStepSource`, clear `_stepsHistory21` immediately before computing averages.
2. **Bayesian Prior Inside `_performTimeUpdate` (Not Post-Hoc Additive):**
   - Active only when `enableStepPrior == true`, `>= 5/7` recent days and `>= 10/21` baseline days have steps, and `|avgSteps7 - avgSteps21| > 1200`.
   - Prior mean drift added inside Kalman transition $\hat{E}_{t+1|t} = \hat{E}_{t|t} + \mu_{\text{step}, t}$: $\mu_{\text{step}, t} = \text{clamp}(\frac{\Delta s}{1000} \cdot 28 \cdot \frac{W}{70} \cdot 0.35 / 7, -6.0, +6.0)$ kcal/day (halved when `workoutLoadDelta` already has same sign).
   - **Simultaneous Variance Increase:** $q_{E, \text{step}} = q_E \cdot (1.0 + \text{clamp}(|\Delta s| / 4000.0, 0.0, 0.8))$ so intake-vs-weight likelihood dominates quickly if steps were pure noise and adapts faster if truly informative.

### 7.3 Stage C: `CoachingEngine.evaluateWeeklyCheckInV2` & Frozen Modification Branches
Returns `CheckInRecommendationV2` containing:
- Default recommendation + precomputed **toggleable adaptation variants** (`proteinProtectionEnabled`, `workoutSyncEnabled`, `weekendShiftEnabled`) so toggling chips in `CheckinReviewSheet` recomputes calories/macros/days **purely inside the frozen object** with zero live-provider reads!
- **Combined `Protein Protection & Deficit Reduction (-0.25%/wk)` rule (14d Trend + Cooldown + Rate Floor Guarded):** Guarded so it **NEVER fires** during the first 14 days of a goal/program (`currentDate - createdAt < 14d`) OR within 14 days after a Diet Break / Refeed / Reverse-Diet transition. Using the **14-day smoothed trend velocity**, when `goalType == GoalType.fatLoss` and trailing 14-day loss velocity `> 1.0% bw/week`:
  - **If `profile.weeklyRateOfChangePct > 0.5`:** **BOTH** step `proteinPreference` up 1 tier (toward `2.0–2.4 g/kg`) **AND** soften `weeklyRateOfChangePct` by `0.25%/wk` (min `0.25%/wk`). Recommended daily calories derive directly from `calculateDailyAverageCalories` with the softened rate (relaxing the `+150 kcal` ramp clamp specifically for this step, clamped at `expenditureKcal`), keeping profile rate and program calories 100% consistent.
  - **If `profile.weeklyRateOfChangePct <= 0.5`:** Do **NOT** soften the rate and leave calories unchanged; emit a low-confidence `"Intake and weight trend disagree"` notice prompting data check without coercion (still allow `proteinPreference` protection step up if `< 2.0 g/kg`).
  - If protein compliance `< 85%` or limb circumferences dip at `<= 1.0%/wk` (after cooldowns), bump `proteinPreference` tier alone.
- **`Manual` mode:** Locks targets (`calorieDelta = 0`, no profile edits), sets `isDue = daysSinceCheckIn >= 7` for `2+1` challenge rollover.
- **Accept vs Keep:**
  - `Accept & Update Program`: saves updated `UserProfile` (`proteinPreference`, `distributionMode`, `weeklyRateOfChangePct`), saves `WeeklyMacroProgram`, inserts `CoachingCheckIn` with pre-check-in rollback JSON, and commits frozen `proposedChallenges`.
  - `Keep Current Program`: retains prior `UserProfile` & `WeeklyMacroProgram` calories/macros unchanged, inserts `CoachingCheckIn(isAccepted: false)` advancing `lastCheckInDate`, and still rolls challenges over to frozen `proposedChallenges`.

### 7.4 Stage D: Template-Driven Check-In Challenges (`2 + 1` Generator & Catalog)
Replaces the hardcoded `generateAdaptiveChallengesV2` branches with a **declarative template-driven generator** (`ChallengeTemplate` data definitions across `nutrient_gap`, `habit`, and `wildcard`, >= 40 templates total, >= 6 eligible per `goal x diet` combination — see **§11 Challenge Catalog Appendix**):

1. **6-Step Generator Pipeline (Deterministic FNV-1a Seeded):**
   - **Step 1 (Context):** 14–21d `AllDataWeeklySnapshot`, `UserProfile` (`goalType`, `dietType`, `allergies`), flags (`challenges_extreme_wildcards_enabled`, default `true`), retired template IDs (`"Not for me"`), and last 4 weeks of challenge history (`completed`, `failed`, `dismissed`).
   - **Step 2 (Eligibility Filter):** Drop templates missing required telemetry/coverage (`steps` >= 5/7d, `nutrient_gap` >= 3 logged days & >= 60% kcal coverage), excluded goals/diets/allergens, `"Not for me"` retired IDs, disabled extreme flags, or retired by 2 consecutive failures (4-week cooldown).
   - **Step 3 (Instantiate & 65–80% Calibration):**
     - `days_hit`: baseline success share `p` over last 14d -> `requiredDays = clamp(round(7 * p) + 1, 3, 6)`.
     - `threshold` (fiber/protein/steps): `baselineMean + 0.5 * spread`, capped at healthy target (`25–30g` fiber, protein goal, `10,000` steps).
     - Feedback staircase: 2 consecutive completions raises step `+1`; 1 failure lowers step `-1` (allowing 1 retry); 2 consecutive fails retires template for 4 weeks.
     - **Nutrient Food Prescription:** For any eligible nutrient (`>= 25%` deficit below `micro_goals` or sex RDA), pick up to 3 diverse-class verified single-ingredient foods (`source IN ('ICMR-NIN IFCT 2017', 'ICMR_NIN_USDA')` + whole-food whitelist, `FoodCatalogTagger.isCompatible = true`), computing `k = ceil(clamp(gap, 15%, 50% RDA) / perServing)` capped by per-class gram limits (e.g. nuts <= 35g, seeds <= 25g) and calories (`<= 250 kcal` & `<= 12%` daily target). Rank by `0.5 * gapShare + 0.2 * nutrientPerKcal + 0.2 * familiarity(1.3x if logged 30d) + 0.1 * variety`. If no food fits caps, skip nutrient; if no nutrient fits, fall back to `habit` templates (never an empty deck!).
     - **Nutrient Rules:** Never prescribe foods for **B12 in `vegan`**, **Vitamin D**, or **Iodine**; exclude **Sodium (4), Saturated Fat (31), Cholesterol (32), Omega-6 (30)**; restrict **Omega-3 EPA/DHA (28, 29)** strictly to fish-eating diets (`non_veg`/`standard`, respecting `shellfish` allergy if only shellfish qualifies).
   - **Step 4 (Score):** `score = 100 * severity + 20 * novelty + 15 * familiarity - 40 * recentRepeat - 25 * recentlyDismissed`.
   - **Step 5 (Select 2+1 Under Diversity Rules):** Pick top **2 gap-fix** (`nutrient_gap` / `habit`) + **1 wildcard**, enforcing: `<= 1` challenge per signal, `<= 1` food-prescription gap unless both `> 40%` shortfall, no repeat within 2 weeks (except single retry), wildcard subtype never repeated within 2 weeks, and Week 1 easy anchor (`weigh_in_cadence` / `complete_day_logging`).
   - **Step 6 (Render & Freeze):** Neutral, non-shaming title/description stored with explicit `fnv1a32` seed inside `CheckInRecommendationV2.proposedChallenges`.
2. **Pass Rules & Removed Hydration:**
   - **Remove `ChallengeType.hydrationHero`** and all water challenge fallbacks completely (legacy persisted rows decode safely without crashing active/history views).
   - **Outcome-first `nutrient_gap` pass rule:** A day counts if `daily_nutrient >= 80% RDA` **OR** user logged `>= k` servings of any attached hint food (`food_logs.food_id IN hintFoodIds` — zero `food_name` keyword matching!).
   - **`wildcard` pass rules:** Evaluate `single_day` / `distinct_count` / `event_count` (`800 kcal Spike Day` requires `250 <= kcal <= 800 AND protein >= 50g` and auto-sets `day_completions[d] = 1`; `20h Clean Fast Day` requires `fasting_sessions >= 20h`). Extreme wildcards respect `challenges_extreme_wildcards_enabled` (default `true`).
3. **`"Not for me"` & Slot-Preserving `Swap`:**
   - **`Not for me`:** Retires `template_id` in user-scoped settings (`retired_challenge_templates`) until reset in Settings, and immediately refills that slot via the same slot kind.
   - **`Swap`:** Temporarily excludes the current template for this week without retiring permanently, preserving slot kind (`gap <-> gap`, `wildcard <-> wildcard`).

---

## 8. Strategy Tab, Frozen Check-In & History Revert UI

Built strictly on `AppColors`, `AppTypography`, `AppRadii`, `AppSpacing`, `SiqueTonalCard`, `SiqueBouncy`, and `AppTheme.darkTheme` component themes:
1. **`StrategyScreen` (3 Cards Only):**
   - **Card 1 — `GoalAndMetabolicHeroCard`:** Goal pill + ETA + trajectory bar (`Start -> Trend -> Target`) + live Burn (`kcal · conf%`) + excluded-day/step signal pill -> opens **`MetabolicAnalyticsSheet`** (interactive `MetabolicSeriesChart`, Driver Summary with `"N days excluded"` + **1-tap `"Count as full day"` override**, `AnthropometricsCard`, `WhatIfEtaSimulator`, Training/Fasting telemetry without Water). Dedicated bottom button launches `CheckinReviewSheet`.
   - **Card 2 — `ProgramAndSplitCard`:** Mode/Style badges + Avg kcal + `[P] [F] [C]` pills + Edit button (Dietary Preferences now includes Allergies multi-select chips `{Nuts, Shellfish, Gluten, Soy, Dairy}` and a best-effort tag notice) + 7-Day Planned-vs-Logged bar chart with 1-tap `Rebalance Week` pill (excluding completed `800 kcal` wildcard bonus savings from `±250 kcal` deviation).
   - **Card 3 — `WeeklyChallengesSection`:** Check-in coupled `2+1` cards with `"Foods that fix this"` (displaying up to 3 single-ingredient distinct-class hints + best-effort tag disclaimer), `WILDCARD` accent badge, 7-day dot strip, 1-tap `Swap` (slot-preserving), and `"Not for me"` (retires template until reset in Settings).
2. **Frozen `CheckinReviewSheet` (`ConsumerStatefulWidget`):** Freezes `CheckInRecommendationV2` in `initState`; shows Driver Summary (with excluded days count), combined toggleable Coached chip(s) (including `Intake and weight trend disagree` low-confidence notice when `rate <= 0.5%/wk` and 14d loss > 1%/wk), last-week challenge score, exact frozen `proposedChallenges`, read-only footer when `!isDue`, and `Manual` mode CTAs (`"Roll Over Weekly Challenges"` / `"Skip This Week"`).
3. **`CheckinHistorySheet` Revert & Settings Reset:** Adds **"Revert Last Check-In"** button on the latest entry when rollback snapshot exists, showing an explicit confirmation dialog warning that **new-week challenge progress will be discarded**, restoring exact prior program, `UserProfile` fields, and active challenges and returning `isDue = true`. Adds `"Reset Retired Challenges"` button inside Program & Goal Settings.

---

## 9. Staged Delivery Plan (Passing Increments)

Each commit below must independently pass `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, and `flutter test`:
1. **Commit 1:** Schema v8 (`daily_biometrics` without `active_kcal`, `foods.diet_tags`/`allergen_tags`/`tags_verified`/`is_single_ingredient` + deterministic `FoodCatalogTagger` + `foods_master.db` confident tagging, ambiguous `NULL`, & missing ICMR whole-food reference additions + v8 backfill + `~200-food` ground-truth CSV export + `.gitignore` replay exports, `user_profile.allergies`, check-in rollback columns), `BackupCodec` v8 + v7->v8 compatibility, `BiometricsDao`, `CoachingDataAggregator`, remove `SLEEP_SESSION` & water from Kalman/Strategy + update `AndroidManifest.xml`, `docs/PRIVACY.md`, `LegalCopy`.
2. **Commit 2:** Autonomous Day Classifier + Partial-log protection + excluded-day driver summary & 1-tap `day_completions[t] = 1` override wiring.
3. **Commit 3 (+ 3b enablement):** Feature-flagged Bayesian Step-Informed NEAT prior (shipped default **`false`**) + source-change 21d reset + 100+ run seeded Monte Carlo simulation tests + **Replay My Data CLI (`bin/replay_expenditure.dart`) & 14-day out-of-sample error test**; flip default to `true` once Phase 3 simulation & replay tests pass.
4. **Commit 4:** `CoachingEngine.evaluateWeeklyCheckInV2` (14d trend Protein Protection + `-0.25%/wk` rate-consistent deficit reduction + `<= 0.5%/wk` low-confidence trend disagreement notice + 14d start/refeed cooldowns, `UserProfile` updates, `Manual` mode check-in, frozen `CheckInRecommendationV2` recomputation, History Revert logic).
5. **Commit 5a (Generator + Templates + Catalog Data):** Declarative 57-template `ChallengeCatalog` (`>=40` across `nutrient_gap`, `habit`, `wildcard`), 6-step FNV-1a template pipeline with 65–80% calibration & diversity rules, single-ingredient whole-food prescription (`source IN ('ICMR-NIN IFCT 2017','ICMR_NIN_USDA')` + whitelist, <= 3 diverse hints), removal of `hydrationHero`, `challenges_extreme_wildcards_enabled` flag, nutrient exclusion rules (B12 vegan, Vit D, Iodine, Sodium, Sat Fat, Cholesterol, Omega-6, EPA/DHA fish-only), and verified missing reference food report.
6. **Commit 5b (Evaluators, `Not for me`, `Swap` & Verification Tests):** Outcome-first `ChallengesDao` evaluators (`nutrient >= 80% RDA OR >= k hint servings`, `distinct_count`, `event_count`, `single_day`, `weekly_total`), `"Not for me"` template retirement + Settings reset, slot-preserving `Swap`, determinism, never-empty fallback on all `dietType x allergy`, 65–80% calibration simulation, 26-week diversity simulation (<= 25% share, 2-week cooldown), per-template evaluability tests, and `>= 6` template coverage gate per `goal x diet`.
7. **Commit 6:** Minimal 3-card `StrategyScreen` + `MetabolicAnalyticsSheet` + Planned-vs-Logged chart + frozen `CheckinReviewSheet` + `CheckinHistorySheet` Revert button & warning dialog + Allergy chips & best-effort tag disclaimer UI + `Not for me` & Reset Retired settings + Linux-safe CI golden handling on `SiqueTonalCard`/`AppTheme` polish tokens.

---

## 10. Verification Standard (Mandatory)

1. **Step-Informed Prior Simulation Tests (`100+` seeded runs):**
   - Pure-noise steps (`±3000` zero-mean): estimated TDEE RMSE/MAE with `enableStepPrior = true` is not worse than `enableStepPrior = false`.
   - Informative step shift (`+5000` steps/day -> `+150 kcal/day` TDEE): `enableStepPrior = true` converges within `50 kcal` strictly faster than `enableStepPrior = false`.
   - Step source switch: resetting 21-day baseline emits zero spurious TDEE spike.
   - **Replay My Data CLI & Test (`bin/replay_expenditure.dart` + `test/domain/expenditure_replay_test.dart`):** Replays exported weight + intake + steps history through `ExpenditureKalmanV5` and reports 14-day out-of-sample weight-change prediction error with vs without step prior.
2. **Autonomous Day Classifier Simulation Tests:** Multi-day simulations validating `wildcardChallengeDay`, `intentionalFast`, `completeLogged`, `partialLogSuspect`, and `day_completions[t] = 1` override.
3. **200-Food Hand-Verified Ground-Truth CSV + Exhaustive Diet x Allergen Fallback Matrix Test:** Generate and verify the `~200-food` CSV ground-truth suite (`poha`, `kurma`, `biryani`, `naan`, `cakes`, `dals with ghee`, `eggplant`, `eggless`, `dairy-free`, unknown custom foods), assert 0 violations across every `dietType x allergen` combination, and verify **every combination still produces a non-empty `2+1` deck (falling back cleanly to `habit` challenges when zero food prescriptions fit)**.
4. **Template Generator Pipeline, Calibration, Diversity & Coverage Gate Tests:**
   - **Determinism & Shape:** Identical context + FNV-1a seed yields identical `2+1` deck; Week 1 new user anchors cleanly.
   - **Calibration (65–80%):** Simulated users receive `requiredDays` in `[3, 6]` and achieve `65–80%` completion across multi-week runs.
   - **26-Week Diversity Simulation:** Zero templates appear in `> 25%` of weeks, zero repeats within 2 weeks (except single retry), wildcard subtype never repeats within 2 weeks.
   - **Per-Template Evaluability & Coverage Gate:** Every single template has synthetic pass/fail log tests, and a coverage suite asserts **`>= 6` eligible templates for every `goal x diet` combination** across the catalog.
5. **Coaching V2 Rate Consistency, `<= 0.5%/wk` Trend Disagreement, 14-Day Cooldowns & Frozen Preview Tests:** Verify 75 kg `-0.25%/wk` rate-derived calorie calculation (`~206 kcal/day`), `<= 0.5%/wk` unchanged calories + `"Intake and weight trend disagree"` notice, 14-day cooldowns, and post-open food log concurrency freeze.
6. **Backup v7->v8 & v8 Round-Trip Tests:** Import a schema v7 JSON payload into v8 `AppDatabase`, plus full v8 encode/decode/restore round-trip across `daily_biometrics`, `allergies`, `diet_tags`/`allergen_tags`/`tags_verified`, `rule_payload`, and rollback snapshots.
7. **Revert Check-In Integration Test:** Apply a check-in mutating `WeeklyMacroProgram`, `UserProfile`, and `weekly_challenges`, confirm revert dialog warning that new-week challenge progress is discarded, and verify exact restoration.
8. **Full CI Gate:** `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, full `flutter test`, and Linux-CI-safe Strategy golden/text-scaling checks (zero weakened tests, zero new `// ignore`).

---

## 11. Challenge Catalog Appendix (57 Declarative Templates)

Each template is defined declaratively via `ChallengeTemplateSpec` (`id`, `family`, `titleTemplate`, `rule`, `parameters & calibration`, `dataNeeds`, `eligibleGoals/diets`, `flags`, `exampleCard`):

### A. Nutrient Gap Family (`nutrient_gap`, 24 Templates)
All share outcome-first pass rule **`nutrient >= 80% RDA OR >= k servings of any hint food` on `N` days** (`days_hit`, calibrated `requiredDays = clamp(round(7*p)+1, 3, 6)`), single-ingredient ICMR/category-whitelisted hints (`<= 3` classes, `<= 250 kcal`, `<= 12%` kcal target), and require `>= 3 logged days & >= 60% kcal coverage`.

| ID | Family | Title Template | Rule | Parameters & Calibration | Data Needs | Eligible Goals / Diets | Flags | Example Card |
|---|---|---|---|---|---|---|---|---|
| `ng_iron` | `nutrient_gap` | `Close Iron Gap ({k} {unit} on {n}d)` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, 15–50% RDA/serving | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add 1 serving palak or moong on 4d` |
| `ng_calcium` | `nutrient_gap` | `Close Calcium Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, food cap <= 250 kcal | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have 1 serving ragi or tofu on 4d` |
| `ng_potassium` | `nutrient_gap` | `Boost Potassium Intake` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add 1 banana or guava on 5d` |
| `ng_vitamin_c` | `nutrient_gap` | `Vitamin C Produce Boost` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have amla, orange or guava on 5d` |
| `ng_vitamin_b12` | `nutrient_gap` | `Close Vitamin B12 Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / **`pure_veg,eggetarian,non_veg` (NO vegan)** | `diet_safe,no_vegan_b12` | `Eat 2 whole eggs or curd on 4d` |
| `ng_magnesium` | `nutrient_gap` | `Magnesium Mineral Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, nuts cap <= 35g | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have ~25g almonds or spinach on 4d` |
| `ng_zinc` | `nutrient_gap` | `Close Zinc Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, seeds cap <= 25g | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add pumpkin seeds or lentils on 4d` |
| `ng_folate` | `nutrient_gap` | `Folate (B9) Greens Boost` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add 150g spinach or chana on 4d` |
| `ng_vitamin_a` | `nutrient_gap` | `Close Vitamin A Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have carrots, spinach or mango on 4d` |
| `ng_vitamin_e` | `nutrient_gap` | `Vitamin E Recovery Intake` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, nuts/seeds cap | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add ~25g almonds or sunflower seeds on 4d` |
| `ng_vitamin_k` | `nutrient_gap` | `Vitamin K Leafy Greens` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add cooked greens on 4d` |
| `ng_vitamin_b1` | `nutrient_gap` | `Thiamine (B1) Whole-Food Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have whole legumes or oats on 4d` |
| `ng_vitamin_b2` | `nutrient_gap` | `Riboflavin (B2) Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have curd or eggs or almonds on 4d` |
| `ng_vitamin_b3` | `nutrient_gap` | `Niacin (B3) Support` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have roasted peanuts or fish on 4d` |
| `ng_vitamin_b6` | `nutrient_gap` | `Vitamin B6 Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have banana or chickpea/chicken on 4d` |
| `ng_choline` | `nutrient_gap` | `Close Choline Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Eat 2 whole eggs (or tofu/soya) on 4d` |
| `ng_phosphorus` | `nutrient_gap` | `Phosphorus Density Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have paneer, lentils or fish on 4d` |
| `ng_copper` | `nutrient_gap` | `Copper Trace Mineral Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, nuts cap | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have cashews, sesame or chickpeas on 4d` |
| `ng_manganese` | `nutrient_gap` | `Manganese Whole-Grain Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have ragi, oats or pineapple on 4d` |
| `ng_selenium` | `nutrient_gap` | `Close Selenium Gap` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Have eggs, fish or sunflower seeds on 4d` |
| `ng_omega3_ala` | `nutrient_gap` | `Plant Omega-3 (ALA) Fix` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]`, seeds <= 25g | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add 1 tbsp chia or flax seeds on 5d` |
| `ng_omega3_epabha` | `nutrient_gap` | `Marine Omega-3 (EPA/DHA)` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[2..3]` | Food logs + micros >=60% | All goals / **`non_veg` (fish-eating only)** | `fish_only,allergen_safe` | `Have 1 serving sardine or salmon on 2d` |
| `ng_essential_aminos` | `nutrient_gap` | `Leucine & Lysine Floor` | `days_hit` >= 80% RDA or `k` hint servings | `n` in `[3..6]` | Food logs + micros >=60% | All goals / All verified diets | `diet_safe,allergen_safe` | `Add tofu, paneer or rajma+rice on 4d` |
| `ng_protein_shortfall_food` | `nutrient_gap` | `Protein Gap Food Boost` | `days_hit` >= protein floor or `k` hints | `n` in `[3..6]` when P < 85% | 3+ logged days | All goals / All verified diets | `diet_safe,allergen_safe` | `Add 150g paneer or 3 eggs on 4d` |

### B. Habit & Macro Family (`habit`, 21 Templates)
| ID | Family | Title Template | Rule | Parameters & Calibration | Data Needs | Eligible Goals / Diets | Flags | Example Card |
|---|---|---|---|---|---|---|---|---|
| `hab_protein_anchor` | `habit` | `Protein Anchor ({target}g/day)` | `days_hit` `protein >= target` | `n = clamp(round(7*p)+1, 3, 6)` | 3+ logged days | All / All | `none` | `Hit 145g protein on 5 days` |
| `hab_protein_volume` | `habit` | `Cumulative Protein ({total}g/wk)` | `weekly_total` `SUM(protein) >= total` | `total = clamp(1.15*avgP*7, 0.6*7*P, 7*P)` | 3+ logged days | All / All | `none` | `Reach 925g total protein this week` |
| `hab_fiber_staircase` | `habit` | `Fiber Staircase ({g}g on {n}d)` | `days_hit` `fiber >= g` | `g = clamp(round(avg+4), 18, 30)`, `n` in `3..6` | 3+ logged days | All / All | `none` | `Reach 22g fiber on 4 days` |
| `hab_produce_booster` | `habit` | `Daily Produce Booster` | `days_hit` >= 2 produce servings | `n = clamp(round(7*p)+1, 3, 6)` | 3+ logged days | All / All | `none` | `Log produce on 5 days` |
| `hab_weigh_in_cadence` | `habit` | `Morning Weigh-In Cadence ({n}d)` | `event_count` weigh-in logs >= `n` | `n = clamp(prev + 1, 3, 6)` | Scale logs | All / All | `week1_anchor` | `Log 4 morning weigh-ins this week` |
| `hab_training_consistency` | `habit` | `Training Consistency ({n}x)` | `event_count` workouts >= 20m | `n = clamp(prev + 1, 2, planned)` | Workout schedule | All / All | `none` | `Complete 3 planned workouts` |
| `hab_night_cap_tamer` | `habit` | `Kitchen Closed After 9 PM` | `days_hit` zero snacks >= 21:00 | `n` in `[3..6]` when late snacks >= 2d | Timestamped logs | All / All | `none` | `Keep 5 evenings clear after 9 PM` |
| `hab_waist_checkin` | `habit` | `30-Sec Waist Check-In` | `event_count` waist log >= 1 | Fixed `1` log; max 1/wk | >7d since waist log | All / All | `none` | `Log 1 waist measurement this week` |
| `hab_calorie_window` | `habit` | `Calorie Window (±7%)` | `days_hit` complete `kcal` in `[0.93T, 1.07T]` | `n` in `[3..6]`, complete days only | 3+ logged days | All / All | `none` | `Land within ±7% target on 4 complete days` |
| `hab_complete_day_logging` | `habit` | `Complete-Day Logging ({n}d)` | `days_hit` `is_complete = 1` | `n = clamp(prev + 1, 3, 6)` | Any | All / All | `week1_anchor` | `Complete all meals on 5 days` |
| `hab_logging_streak` | `habit` | `Steady Logging Streak ({n}d)` | `days_hit` consecutive logged days | `n` in `[3..6]` | Any | All / All | `week1_anchor` | `Log meals on 4 days in a row` |
| `hab_protein_every_meal` | `habit` | `Protein at Every Meal` | `days_hit` >= 3 meals with >= 20g P | `n` in `[3..6]` | 3+ logged days, timestamps | All / All | `none` | `Hit 20g+ protein in 3 meals on 4 days` |
| `hab_protein_first_breakfast` | `habit` | `Protein-First Breakfast` | `days_hit` >= 25g P before 11:00 | `n` in `[3..6]` | 3+ logged days, timestamps | All / All | `none` | `Log 25g+ protein before 11 AM on 4d` |
| `hab_vegetable_variety` | `habit` | `Vegetable Variety ({n} kinds)` | `distinct_count` Vegetables category | `n = clamp(prev + 2, 3, 7)` (default 5) | 3+ logged days | All / All | `none` | `Log 5 distinct vegetables this week` |
| `hab_fruit_variety` | `habit` | `Fruit Variety ({n} kinds)` | `distinct_count` Fruits category | `n = clamp(prev + 1, 2, 5)` (default 3) | 3+ logged days | All / All | `none` | `Log 3 different whole fruits this week` |
| `hab_fiber_every_meal` | `habit` | `Fiber With Every Meal` | `days_hit` >= 3 meals with >= 6g fiber | `n` in `[3..6]` | 3+ logged days | All / All | `none` | `Include 6g+ fiber in 3 meals on 4d` |
| `hab_home_style_oil_week` | `habit` | `Homestyle Oil Consistency` | `days_hit` only `none`/`light`/`standard` oil | `n` in `[3..6]` | 3+ logged days (`oil_modifier`) | All / All | `none` | `Use homestyle or light oil on 5 days` |
| `hab_steady_weekend` | `habit` | `Steady Weekend Pace` | `days_hit` Fri-Sun kcal within ±10% Mon-Thu | Fixed 3d weekend check | >= 15% weekend overshoot | All / All | `none` | `Keep Fri-Sun within 10% of weekday avg` |
| `hab_steps_streak` | `habit` | `Daily Steps Streak ({steps})` | `days_hit` `steps >= target` | `target = min(10000, round(avg21*1.12))`, `n` 3..6 | >= 5/7d step history | All / All | `none` | `Hit 8,500 steps on 5 days` |
| `hab_workout_log_streak` | `habit` | `Active Movement Days ({n}d)` | `event_count` distinct workout dates | `n = clamp(prev + 1, 2, 6)` | Workout logs | All / All | `none` | `Log an active session on 3 days` |
| `hab_full_measurement_day` | `habit` | `Full Body Check-In` | `event_count` all 6 circumferences | Fixed `1` log; max 1/30d | >30d since full scan | All / All | `none` | `Update all 6 body measurements once` |

### C. Wildcard Family (`wildcard`, 12 Templates — Single-Day Window)
| ID | Family | Title Template | Rule | Parameters & Calibration | Data Needs | Eligible Goals / Diets | Flags | Example Card |
|---|---|---|---|---|---|---|---|---|
| `wc_zero_added_oil_day` | `wildcard` | `Zero Added Oil Clean Day` | `single_day` `kcal>=700`, `oil='none'` | Fixed 1 day | Food logs | All / All | `none` | `Log 1 full day with zero added oil` |
| `wc_protein_surge_day` | `wildcard` | `Protein Surge Day ({pct}% P)` | `single_day` `protein >= 1.25 * target` | Fixed 1 day | Food logs | All / All | `none` | `Reach 125% of protein target in 1 day` |
| `wc_whole_food_fiber_day` | `wildcard` | `Whole-Food 30g Fiber Day` | `single_day` `fiber >= 30g` | Fixed 1 day | Food logs | All / All | `none` | `Hit 30g+ dietary fiber in 1 day` |
| `wc_perfect_day` | `wildcard` | `Precision Target Day` | `single_day` kcal ±5%, P>=100%, Fib>=25g | Fixed 1 day | Food logs | All / All | `none` | `Hit ±5% kcal, 100% P & 25g fiber in 1d` |
| `wc_rainbow_plate_day` | `wildcard` | `Rainbow Plate Day (5+ Produce)` | `single_day` >= 5 distinct veg/fruit | Fixed 1 day | Food logs | All / All | `none` | `Eat 5 different fruits/veggies in 1 day` |
| `wc_try_new_vegetable_day` | `wildcard` | `Try a New Vegetable` | `single_day` veg not in past 30d logs | Fixed 1 day | Any | All / All | `week1_easy` | `Log a fresh vegetable new to your month` |
| `wc_step_burst_day` | `wildcard` | `Step Burst Day ({steps})` | `single_day` `steps >= min(12000, best*1.1)` | Fixed 1 day | >= 5/7d steps | Fat Loss / All | `none` | `Hit 12,000 steps in a single day` |
| `wc_spike_800_kcal_day` | `wildcard` | `800 kcal Spike Day` | `single_day` `250<=kcal<=800`, `P>=50g` | Fixed 1d; sets `day_completions[t]=1` | Active cut | **Fat Loss ONLY** / All | `extreme` | `One 800 kcal high-protein spike day` |
| `wc_clean_fast_20h_day` | `wildcard` | `20h Clean Fast Day` | `event_count` fast >= 20h completed | Fixed 1 fast | Active cut | **Fat Loss ONLY** / All | `extreme` | `Complete one 20-hour fast this week` |
| `wc_workout_carb_refuel_day` | `wildcard` | `Workout Carb Refuel Day` | `single_day` `kcal >= 1.15T` on lift day | Fixed 1 day | Workout schedule | **Maintenance, Muscle Gain** / All | `none` | `Fuel 115% target on a workout day` |
| `wc_steps_10k_day` | `wildcard` | `10k Recovery Walk Day` | `single_day` `steps >= 10000` | Fixed 1 day | >= 5/7d steps | **Maintenance, Muscle Gain** / All | `none` | `Reach 10,000 steps on any 1 day` |
| `wc_protein_first_feast_day` | `wildcard` | `Protein-First Surplus Day` | `single_day` >=30g meal 1 & 125% P day | Fixed 1 day | Food logs + timestamps | **Muscle Gain ONLY** / All | `none` | `30g+ P breakfast + 125% daily P day` |

