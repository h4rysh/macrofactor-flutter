# Sique v4.3.0 — Full Codebase Cleanup, Hardening & Catalog Overhaul Design

> **Baseline:** `main` @ `9cbb1e0` (`v4.2.0+43`)  
> **Date:** 2026-12-12  
> **Sources Unified:** [SIQUE_V4_2_0_MASTER_AUDIT_REPORT.md](../../SIQUE_V4_2_0_MASTER_AUDIT_REPORT.md) + 4 parallel specialist audits (Architecture & Layering, Silent Failures & Lifecycle, Security & Multi-Tenancy, Flutter Quality & Dead Code).

---

## 1. Intent & Why

Sique `v4.2.0` shipped Strategy Hub V2, Check-In V2, Kalman V5 step priors, and 57-template challenges, but accumulated severe structural debt alongside several release-blocking bugs:
- **Correctness & crash risks:** deactivated `BuildContext` pops, Check-In V2 mislabeling `Current Target` as `14d Avg Intake`, Check-In V1 vs V2 split-brain, 2.5x raw-mode calorie corruption on already-dry IFCT grains/lentils, `WhatIfEtaSimulator` sign/floor crashes, silent `default_oil_modifier` slug drops, UTC/DST calendar shifts, and missing `READ_HEALTH_DATA_HISTORY`.
- **Single-user data hygiene & security:** incomplete account deletion / sign-out cleanup, backup restore able to overwrite bundled catalog rows and inject arbitrary settings, missing Android 12+ D2D `dataExtractionRules`, unconfigured `proguard-rules.pro` for R8, and release CI fallback to `google-services.json.example` + ephemeral keystores.
- **Codebase sprawl:** 7 god files >800 LOC, 29 unreachable `lib/` files, synchronous SQLite reads inside `build()`, SQL writes inside read-only Riverpod providers, domain imports of `AppDatabase`/`sqlite3`, duplicated BMR/TDEE/Macro/ETA/Recomp math, and 28 test files exercising dead widgets while live v4 flows lack coverage.
- **Catalog & UI drift:** 1,108+ synthetic food clones polluting FTS5 rankings, 40+ missing everyday Indian/street/Indo-Chinese/Middle-Eastern dishes, 443 unused bundled SVGs, and 203 legacy `Apple*` UI usages diverging from Matte Obsidian tokens.

This design resolves **all** verified findings in one disciplined 5-Wave program targeting `v4.3.0`.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **Zero P0/P1 defects** across navigation context, Check-In V2 math, food logging/serving multipliers, Kalman V5 heteroscedastic/step state, Health Connect history, and Android home widget formatting.
2. **Firebase Auth & clean single-user-per-device lifecycle** (schema v8 preserved): wire real `firebase_core` + `firebase_auth` (Google Sign-In credential exchange, real `FirebaseAuth.instance.currentUser`, real `reauthenticateWithCredential` + `user.delete()`), require sign-in (remove Guest Mode), run full local DB/provider/custom-data/home-widget reset on both `signOut()` and `deleteAccount()`, and harden backup restore (catalog-poisoning protection + settings allowlist + off-thread JSON parse). SQLite remains the local cache ready for `cloud_firestore` bidirectional cloud sync in `v4.4.0`.
3. **Modular, layered architecture:** refactored source files below the 800-line soft ceiling, zero synchronous SQL reads in `Widget.build()`, zero SQL writes inside read-only providers, zero `lib/domain/` dependencies on `AppDatabase` or `sqlite3`, and a single source of truth for BMR, baseline TDEE, macro allocation, ETA projection, recomposition EWMA, and unit formatting.
4. **Dead code purged & tests aligned:** all 36 unreachable/retired `lib/` files removed (including `GoalQuestionnaireSheet` + `questionnaire_steps/*`), mocks/CLI moved out of `lib/`, stale golden failure PNGs removed, and clinical/simulation/widget tests migrated onto live `v4.3.0` components.
5. **Curated food catalog & search:** explicit `bundled_catalog_version` upgrade sync, synthetic clone deduplication without breaking historical logs, 60–80 curated Urban Indian/Street/Indo-Chinese/Middle-Eastern/Gym foods, token-level vernacular aliases, and pruned/mapped SVG assets.
6. **Matte Obsidian UI & UX parity:** zero `Apple*` primitives, unified `#FAFAFA`/`#09090B` primary CTAs, WCAG AA contrast, `>= 48dp` touch targets, adherence-neutral gauges/widgets, and complete Undo/stepper/onboarding UX fixes.

### Non-Goals
- **Multi-account concurrent switching on one device:** Explicitly rejected by user ("single user per device"). No schema v9 composite `(user_id, id)` primary-key migration or `AppDatabase.setUserId()` multi-tenant switching is in scope.
- **`cloud_firestore` bidirectional cloud sync:** Deferred to `v4.4.0`. `v4.3.0` wires `firebase_core` + `firebase_auth` cleanly on top of the refactored SQLite cache.
- **CodeScene MCP gates:** `@codescene/codehealth-mcp` is unavailable in this environment. Quality is gated by `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test --exclude-tags golden_macos`, and explicit file-size/layer checks.

### Anti-Goals
- Never break or orphan existing `food_logs.food_id` references when deduplicating synthetic catalog clones.
- Never delete or weaken test assertions; migrate clinical/algorithmic assertions to live equivalents.
- Never introduce `// ignore` comments (remove the existing `deprecated_member_use` ignore in `data_export_screen.dart`).
- Preserve all locked `v4.2.0` domain invariants: zero sleep/water/fatigue in Strategy/Coaching/Kalman/Challenges; conservative `NULL`/`0` unknown food tags for custom/unverified foods; CI-safe `@Tags(['golden_macos'])` separation; no personal data committed.

---

## 3. Approaches Considered & User Selection

| Option | Scope | Trade-Off |
| :--- | :--- | :--- |
| **Option A (Selected)** | **Full 5-Wave Vertical Cleanup & Hardening (`v4.3.0`)** | Largest scope, but resolves both functional/security blockers and the structural/catalog/UI root causes in one coherent sequence. |
| **Option B** | Two-Release Split (`v4.2.1` Bugs/Arch + `v4.3.0` Catalog/UI) | Smaller blast radius per release, same total effort, delays catalog/UI fixes. |
| **Option C** | Stabilization-Only (`v4.2.1`) | Fastest, but leaves god files, duplicated math, dead code, and catalog bloat intact. |

**Recorded Decisions (from Option A + `/grill-me`):**
- **Option A** with local static/test/structural gates and **single-user-per-device** isolation (retaining SQLite schema v8).
- **Firebase Auth (`v4.3.0`) → Firestore Sync (`v4.4.0`):** Wire `firebase_core` + `firebase_auth` in `v4.3.0`, remove Guest Mode, and make both `signOut()` and `deleteAccount()` wipe local SQLite/widget state and reset to `WelcomeScreen`.
- **Zero-Manual CI Secrets:** `.github/workflows/release.yml` fails fast if `KEYSTORE_*` or `GOOGLE_SERVICES_JSON_BASE64` is missing; at Gate 2, the agent uploads local `android/app/google-services.json` to `GOOGLE_SERVICES_JSON_BASE64` via `gh secret set` automatically.
- **Catalog & Assets:** Soft-hide 1,108+ synthetic clones from FTS5/search (preserving `food_logs.food_id`), seed 60–80 curated foods, prune ~410 unused SVGs to a mapped ~30–40 icon set.
- **Single Goal Editor:** Retire `GoalQuestionnaireSheet` + `questionnaire_steps/*` and route "Edit Goal" to `StrategySetupWizard`.
- **Matte Obsidian & Simulator:** Pure monochrome primary CTAs (`#FAFAFA` / `#09090B`; `#FF5722` strictly telemetry) and `WhatIfEtaSimulator` labeled **"Preview only"**.
- **Execution & Gate 2:** Subagent-driven wave-by-wave execution on `feat/v4.3-codebase-hardening`, pausing at Gate 2 before pushing/uploading `GOOGLE_SERVICES_JSON_BASE64`/tagging `v4.3.0`.

---

## 4. Detailed Wave Architecture

### Wave 1 — P0/P1 Correctness, Lifecycle, Security & Release Hardening
**Goal:** Eliminate every crash, math/data-corruption bug, silent failure, lifecycle leak, and security/release gap before refactoring structure.

1. **Navigation & `BuildContext` Safety**
   - `lib/presentation/screens/quick_actions_sheet.dart:185-188`: capture `final nav = Navigator.of(context); nav.pop(); WeightLogModal.show(nav.context);`.
   - `lib/presentation/widgets/food/micronutrient_breakdown_sheet.dart:59-61`: capture `final nav = Navigator.of(context); nav.pop(); nav.push(NutrientExplorerScreen.route());`.
   - `lib/presentation/screens/strategy_screen.dart:381-389`: capture `nav`, pop cleanly, then open `CollaborativeMacroEditorSheet` on `nav.context`.

2. **Check-In V2 Math, V1→V2 Unification & Simulator Fixes**
   - `lib/presentation/widgets/strategy/checkin_review_sheet.dart:422-438`:
     - Replace `rec.previousAverageCalories` under `'14d Avg Intake'` with actual observed intake (`rec.signalSummary.avgCalories7d` / exposed 14d avg from `CheckInSignalSummary`, showing `'Insufficient intake logs'` when `completeDays7d < 3`).
     - Replace `rec.calorieDelta / 7700.0 * 7.0` under `'Trend Weight Shift vs Target'` with actual observed weekly trend velocity (`rec.signalSummary.weeklyTrendVelocity14dPct`) compared against target rate, with fallback when `weighInCount14d < 3`.
   - Retire V1 `coachingCheckInStatusProvider` usage in `goal_and_metabolic_hero_card.dart:40` and `checkin_history_sheet.dart:73` — drive both from V2 status (`checkInRecommendationV2Provider` / lightweight V2 due state) so card readiness, countdown, and opened review sheet always match.
   - Fix `_WhatIfEtaSimulator` (`checkin_review_sheet.dart:841-850`): use `.abs()` on `profile.weeklyRateOfChangePct` before `.clamp(0.25, 1.50)` and `math.max(profile.calorieFloor, ...)` instead of `.clamp(floor, expenditure)` (deduplicated with `MetabolicAnalyticsSheet` in Wave 3 or immediately via shared helper).

3. **Food, Serving, Oil & Kalman/Challenge Accuracy**
   - `lib/presentation/screens/plate_serving_sheet.dart:122-132, 185-203`: gate the 2.5x Raw toggle and multiplier behind `widget.food.caloriesPer100g < 220` and exclude prepared/fried/sweet items (`halwa`, `vada`, `poli`, `khichdi`, `raw ` prefix) so dry IFCT grains/lentils are never inflated to ~900 kcal/100g.
   - `lib/presentation/screens/food_log_screen.dart:142-150`: implement atomic `FoodDao.updateFoodLog(...)` + `DailyFoodLogsNotifier.updateEntry(...)` instead of delete + re-insert.
   - `lib/presentation/providers/app_providers.dart:311`: pass `iconSvg: food.iconSvg` instead of `food.category`.
   - `lib/domain/models/oil_modifier_display.dart:87-103` & preference writers (`card_05_diet_preferences.dart`, `indian_dietary_step.dart`, `food_log_settings_screen.dart`): canonicalize persistence to `'none' | 'low' | 'standard' | 'extra'` and accept legacy `'light'`, `'heavy'`, `'generous'`, and long label strings in `fromPreferenceSetting()`.
   - `lib/data/utils/backup_codec.dart:376,434` & `lib/domain/models/food_models.dart:280`: change missing `iconSvg` fallback `'i10.svg'` → `'i1.svg'`.
   - Fold in `v4.2.0` minor review items:
     - `lib/domain/algorithms/expenditure_kalman_v5.dart`: move `_sodiumHistory14` / `_prevSodiumMg` mutation inside `input.isDayComplete` (use read-only lookup on incomplete days) and reset `_lastMuStepKcal` / `_lastQeStepExtra` on early return (`line 248-250`).
     - `lib/data/local/dao/challenge_nutrient_evaluator.dart:193-196`: compute serving counts from `gram_weight / expGrams` for non-gram units (`tsp`/`tbsp`).
     - `lib/data/local/dao/challenge_rule_evaluator.dart:534-585`: respect explicit `day_completions` `is_complete = 0` exclusions when evaluating `spike_800_kcal_day` / `fast_20h_completed`.

4. **Firebase Auth, Destructive Sign-Out / Delete Lifecycle, Home Widget & Backup Hardening**
   - **Real Firebase Auth (`firebase_core` + `firebase_auth`):** Add `firebase_core` & `firebase_auth` to `pubspec.yaml`, initialize Firebase in `main.dart` (gracefully supporting unit/widget tests via `FirebaseAuthRepository` injection), exchange `GoogleSignInAuthentication` tokens via `GoogleAuthProvider.credential(...)`, read live `FirebaseAuth.instance.currentUser` in `getCurrentUser()`, and remove Guest Mode (`continueAsGuest()` and guest entry points in `WelcomeScreen` / `AuthGateScreen`).
   - **Destructive `signOut()` & `deleteAccount()` (`UserSessionResetCoordinator`):** Both `signOut()` and `deleteAccount()` wipe all local SQLite tables, custom foods (`id < 0`), `barcode_cache`, `sique_exports` temp files, invalidate all user-scoped Riverpod providers, clear Android `sique_macro_widget_prefs` via `clearMacros` MethodChannel, and reset navigation to `WelcomeScreen` (`rootNavigator: true`). Update `GoogleAccountCard` Sign Out confirmation dialog to warn clearly that local data on this device will be cleared (with an export-backup reminder until `v4.4.0` Firestore cloud sync ships).
   - **Real Firebase Re-Auth & Account Deletion:** `DeleteAccountDialog` requires explicit confirmation and `FirebaseAuthRepository.deleteAccount()` performs `user.reauthenticateWithCredential(...)` + `user.delete()` + GoogleSignIn disconnect before wiping local data.
   - `android/app/src/main/kotlin/com/h4rysh/sique/SiqueMacroWidgetProvider.kt:85-88`: when `kcal < 0`, render `"+${-kcal} kcal over"` and format negative macro remainders as `"+${-m}g"` (adherence-neutral, no negative signs).
   - `lib/presentation/screens/data_export_screen.dart` & `lib/data/utils/backup_codec.dart`:
     - In `restoreBackupIntoDatabase`: force `cf.id < 0` (assign fresh negative IDs if needed) so user backups can **never** overwrite bundled catalog rows (`id > 0`) or strip allergen tags; filter `appSettings` through an explicit restore allowlist (excluding `bundled_catalog_version`, `gemini_api_key`, etc.).
     - Move `BackupCodec.decodeAndValidate` + `isEncryptedEnvelope` JSON parsing into `Isolate.run`, enforce `maxJsonBytes` and per-collection size caps inside `BackupCodec`, clamp numeric values (`isFinite` + physiological bounds), and validate `sourceUrl` (`http`/`https`).
   - `lib/data/services/open_food_facts_service.dart:49-60`: use streamed `http.Request('GET', uri)..followRedirects = false` and abort if `statusCode != 200`, `contentLength > 512 * 1024`, or streamed bytes exceed 512 KB. Validate `https://` URI scheme in `GoogleAccountCard` and `ProfileAvatarButton` before `Image.network`.
   - Logging & privacy hygiene: redact PII in `UserAccount.toString()` / `AuthState.toString()`, replace all 14 `debugPrint` calls (`health_connect_sync_adapter.dart`, `google_auth_service.dart`, `app_lifecycle_sync_observer.dart`) with `developer.log`, sanitize raw `$e` in UI SnackBars (`data_export_screen.dart`, `auth_gate_screen.dart`), and replace `Share.shareXFiles` + `// ignore: deprecated_member_use` with `SharePlus.instance.share(ShareParams(...))` checking `ShareResultStatus`.

5. **Reliability, SQLite Handles, `mounted` Guards & Date/Clock Hygiene**
   - `lib/data/local/dao/profile_dao.dart`: wrap every `_db.prepare` statement (`saveAccountSession`, `getAccountSession`, `saveDateOfBirth`, `getDateOfBirth`) in `try { ... } finally { stmt.dispose(); }`; log unexpected `SqliteException`s instead of silent `catch (_) {}`.
   - Guard `ROLLBACK;` inside `try/catch` in `data_export_screen.dart:198` and `recipes_dao.dart:162`.
   - Remove silent empty-set fallback in `AppDatabase._getTableColumns` (`app_database.dart:298-305`) so `PRAGMA` errors propagate accurately.
   - Add `mounted` / `context.mounted` guards after `await` in `recipe_builder_sheet.dart:544`, `data_export_screen.dart:559` (+ `_restoreFromBackupContent:457`), `google_account_card.dart:262`, and `card_02_biometrics.dart:105`.
   - Wrap `TextEditingController` disposal in `try/finally` across `recipe_builder_sheet.dart`, `staging_plate_sheet.dart`, and `data_export_dialogs.dart`; close `FirebaseAuthRepository._authStateController` via `dispose()` + `ref.onDispose`.
   - Replace `Future.delayed` in `food_log_screen.dart:174-185` with cancellable `Timer`s + `AppHaptics`.
   - Fix UTC `.toIso8601String()` calendar-date slicing (`backup_codec.dart:304`, `data_export_screen.dart:92,254`, `weekly_challenge_model.dart:262-263`, `challenges_dao.dart:88-89,468-469,716`) and DST `Duration(days: N)` lookbacks (`challenges_dao.dart:607`, `health_sync_providers.dart:266`, `goal_and_metabolic_hero_card.dart:61`, `metabolic_analytics_sheet.dart:54`, `card_03_weight_pacing.dart:146`) to use local calendar arithmetic `DateTime(y, m, d - N)` and `DateFormat('yyyy-MM-dd')`.
   - Wire `clockProvider` / `clock.now()` into `AppLifecycleSyncObserver`, `HealthSyncNotifier`, `CheckinHistorySheet`, `FastingSessionNotifier.startFast`, `WorkoutStats.fromSessions`, `WorkoutConsistencyTracker`, `FoodSearchScreen`, `QuickAddMacrosSheet`, `ChallengeSlotReplacer`, `CoachingEngine`, and `ExpenditureDao.isDayComplete`.

6. **Android Permissions, D2D Backup, R8 & Error Boundaries**
   - `android/app/src/main/AndroidManifest.xml`: add `android.permission.health.READ_HEALTH_DATA_HISTORY` and request historical permission when 90-day sync is selected; add `android:dataExtractionRules="@xml/data_extraction_rules"` + `android:fullBackupContent="@xml/backup_rules"` excluding databases, sharedprefs, and files from D2D & cloud transfer.
   - `android/app/build.gradle.kts` + new `android/app/proguard-rules.pro`: explicitly configure `isMinifyEnabled = true`, `isShrinkResources = true`, and verified keep rules for `MainActivity`, `SiqueMacroWidgetProvider`, `GeneratedPluginRegistrant`, `googlesignin`, `health`, `sqlite3_flutter_libs`, `filepicker`, and `share`.
   - `.github/workflows/release.yml` & `build.gradle.kts`:
     - **CI & Local Smoke Gate:** In `.github/workflows/release.yml`, fail immediately on `v*` tag releases if `KEYSTORE_BASE64` / signing secrets or `GOOGLE_SERVICES_JSON_BASE64` are missing (never synthesize an ephemeral keystore or copy `google-services.json.example` in tag releases). At Gate 2 (before tagging `v4.3.0`), the agent uploads local `android/app/google-services.json` to GitHub secret `GOOGLE_SERVICES_JSON_BASE64` via `gh secret set` automatically. In `android/app/build.gradle.kts`, restrict `google-services.json.example` auto-copy to non-release tasks unless `-PallowDummyReleaseConfig=true` is passed for local R8/APK verification in Gate 5.
   - `lib/main.dart`: wire `FlutterError.onError`, `PlatformDispatcher.instance.onError`, calm Matte Obsidian `ErrorWidget.builder`, and sanitized `DatabaseErrorFallbackApp` messaging.

---

### Wave 2 — Dead Code Purge & Test Suite Alignment
**Goal:** Remove all 36 unreachable/retired `lib/` files, move test-only helpers out of `lib/`, and align `test/` with live `v4.3` production code.

1. **Delete Dead / Retired `lib/` Files (36 total)**
   - Legacy 24-step onboarding & retired `GoalQuestionnaireSheet`: `lib/presentation/screens/onboarding/steps/step_01_health_connect.dart` through `step_23_medical_disclaimer.dart` (10 files), `onboarding_step_scaffold.dart`, unwrap `step_24_program_ready.dart` from `Card07SaveStrategy`, plus `lib/presentation/screens/goal_questionnaire_sheet.dart` and all 6 `lib/presentation/screens/questionnaire_steps/*` files (routing "Edit Goal" in `StrategyScreen` & `GoalAndMetabolicHeroCard` to `StrategySetupWizard`).
   - Dead fasting/hydration UI & service chain: `lifestyle_telemetry_strip.dart`, `fasting_clock_widget.dart`, `fasting_service.dart`, `water_dial_widget.dart`, plus unused `dailyWaterProvider` (keep `WaterDao`/`FastingDao` data-layer support for `BackupCodec` legacy restore compatibility).
   - Dead Strategy V1 & food widgets: `food_detail_modal.dart`, `meal_section.dart`, `portion_selector_dialog.dart`, `coaching_checkin_card.dart`, `macro_program_hero_card.dart`, `metabolic_command_header.dart`, `sique_error_state.dart`, `sique_page_route.dart`, `apple_skeleton.dart`, `apple_skeleton_shimmer.dart`, and unused `SiqueSegmentedControl`/`SiqueStepper` in `sique_controls.dart`.
   - Dead Auth & Kalman V4: port any missing `PlatformException` (`kSignInCanceledError`, `DEVELOPER_ERROR` 10, `serverClientId`) guards from `GoogleAuthServiceImpl` to `FirebaseAuthRepository`, then delete `google_auth_service.dart`, `auth_service.dart`, and `_AuthServiceAdapter`/`authServiceProvider`; split `DailyExpenditureInput` & `ExpenditureState` into `expenditure_models.dart` and delete dead `ExpenditureKalmanV4` class; prune dead providers (`loggingStreakProvider`, `hevyWorkoutsCountProvider`, `isAuthenticatedProvider`, `healthSyncProvider`).
   - Relocate test-only `mock_auth_service.dart` & `mock_health_sync_adapter.dart` to `test/mocks/`, and move `expenditure_replay_runner.dart` to `tool/` (updating `test/domain/expenditure_replay_test.dart` import or exporting a pure library under `tool/`/`lib/` if Dart package rules require — **Author Call:** keep `expenditure_replay_runner.dart` in `tool/` or `lib/domain/algorithms/`? Dart `test/` cannot import `tool/` unless via relative path, whereas `lib/` is cleanly importable; **Decision:** move `MockAuthService` & `MockHealthSyncAdapter` into `test/mocks/`, and move `ExpenditureReplayRunner` to `bin/replay_expenditure.dart` or keep pure domain logic in `lib/domain/algorithms/` only if needed by CLI — better: keep `ExpenditureReplayRunner` in `test/helpers/` or `tool/` using relative import from `test/domain/expenditure_replay_test.dart`, so zero test/CLI runners bloat `lib/`).

2. **Test Cleanup & Coverage Migration**
   - Delete `test/presentation/goldens/failures/` (16 stale PNGs, ~1.65 MB).
   - Migrate Age 18+ lock and BMI < 18.5 clinical guardrail tests from deleted `Step03Dob`/`Step15TargetWeight` onto live `Card02Biometrics` and `Card03WeightPacing`.
   - Migrate `expenditure_kalman_simulation_test.dart` and `expenditure_kalman_adversarial_stress_test.dart` onto `ExpenditureKalmanV5`.
   - Add unit tests for `FirebaseAuthRepository` (sign-in, cancel, sign-out, delete re-auth) and widget tests for active food/nutrient/measurement sheets (`MicronutrientBreakdownSheet`, `NutrientExplorerScreen`, `RecipeBuilderSheet`, `StagingPlateSheet`, `QuickAddMacrosSheet`, `DayNoteAndRepeatsBanner`).
   - Replace `Future.delayed` / wall-clock `DateTime.now()` flakiness in modified/migrated tests with `clockProvider` overrides.

---

### Wave 3 — Architecture, Provider Graph & Domain Math Unification
**Goal:** Eliminate all 7 god files (>800 LOC), circular provider barrels, read-provider SQL writes, `build()` SQL reads, domain→SQLite leaks, and divergent math formulas.

1. **Riverpod Graph & Provider De-Spaghettification**
   - Split `lib/presentation/providers/app_providers.dart` (1,241 LOC) into:
     - `core_providers.dart` (`databaseProvider`, `clockProvider`, `selectedDateProvider`, `userDataEpochProvider`)
     - `profile_providers.dart` (`userProfileProvider`, `useImperialUnitsProvider`)
     - `food_log_providers.dart` (`dailyFoodLogsProvider`, `dailyNutritionSummaryProvider`, `recentLoggedFoodsProvider`, `dailyMicronutrientsProvider`)
     - `expenditure_providers.dart` (`expenditureStateProvider`, `expenditureDriverSummaryProvider`, `expenditureHistorySeriesProvider`)
     - `weight_providers.dart` (`weightLogsProvider`, `weightTrendSeriesProvider`, `goalEtaProjectionProvider`)
   - Remove circular barrel re-exports (`app_providers.dart:15-22`).
   - Move SQL writes (`DELETE FROM expenditure_history`, `db.saveExpenditures`) out of read-only `_computeExpenditureAndDrivers` into an explicit `ExpenditureSyncService` invoked on log/weight/biometric/workout mutations and sync.
   - Fix reactivity gaps:
     - `recentLoggedFoodsProvider`: watch `foodLogsRevisionProvider` / `userDataEpochProvider` (remove `expenditureSettingsRevisionProvider`).
     - `weeklyChallengesProvider`: also listen to `fastingSessionProvider`, `biometricsRevisionProvider`, `dayCompletionsProvider`, `challengeSettingsRevisionProvider`, `userProfileProvider`, `weeklyMacroProgramProvider`.
     - `HealthSyncNotifier.syncNow`: trigger `weeklyMacroProgramProvider.notifier.regenerateFromProfile` when new weights are synced.
     - Eliminate Profile ↔ MacroProgram ping-pong write loop via a single `StrategyCoordinator` (non-overlapping write ownership).

2. **Domain Math & Engine Modularization**
   - Split `coaching_engine.dart` (1,346 LOC) into focused domain services: `MacroAllocationService` (extract shared deficit-redistribution helper), `WeeklyProgramBuilder`, `MidWeekRebalancer`, and `WeeklyCheckInEngine` (single source of truth for onboarding preview, fallbacks, and active targets).
   - **Canonical `BaselineTdeeEstimator` Formula:** Standardize on the active 7-card onboarding formula (`onboarding_flow_screen.dart:223-248`: `BmrCalculator.mifflinStJeor` × activity multiplier `1.20 / 1.35 / 1.50 / 1.70` + `exerciseBoost` `0 / +100 / +220 / +350` kcal from weekly workout days), replacing the hardcoded `1.35` in `strategy_setup_wizard.dart` and duplicate BMR math in `expenditure_kalman_v5.dart`.
   - Centralize `GoalEtaCalculator` (remove inline formulas in `weight_trend_card.dart`, `card_03_weight_pacing.dart`, and deduplicate `WhatIfEtaSimulator` between `checkin_review_sheet.dart` and `metabolic_analytics_sheet.dart`, labeled clearly as **"Preview only"**).
   - Centralize `RecompositionAnalyzer` (remove 3 duplicate waist-EWMA loops in `lifestyle_providers.dart`, `app_providers.dart`, `coaching_snapshot_builders.dart`).
   - Replace 5 manual `2.20462*` conversions with `UnitFormatter` and centralize `_mealTypeForHour` (3 copies).

3. **Layer Boundaries & `build()` Performance**
   - Extract `BackupExportRepository` / `DataRestoreUseCase` out of `DataExportScreen` (805 LOC).
   - Refactor `CoachingDataAggregator` (819 LOC) to delegate SQL queries to DAOs and move food-token lists into `domain/nutrition/`.
   - Modularize `food_search_screen.dart` (973 LOC), `checkin_review_sheet.dart` (906 LOC), and `plate_serving_sheet.dart` (887 LOC) so all refactored files stay under 800 LOC.
   - Remove `AppDatabase` / `sqlite3` / `Row` imports from `lib/domain/` via abstract read ports (`FoodHintCatalogPort`, `WildcardChallengeQueryPort`) and DAO `fromRow` mappers; move `HomeWidgetSyncService` implementation to `lib/data/services/` (interface in `domain/services/`).
   - Remove `db.rawDb` and `SqliteException` from `lib/presentation/` (`app_providers.dart`, `strategy_providers.dart`, `challenge_slot_replacer.dart`, `data_export_screen.dart`, `nutrient_explorer_screen.dart`, `auth_providers.dart`, `health_sync_providers.dart`, `workout_providers.dart`).
   - Move all 8 synchronous `build()` DB reads into memoized Riverpod providers (`food_log_screen.dart`, `goal_and_metabolic_hero_card.dart`, `weekly_challenge_card.dart`, `metabolic_analytics_sheet.dart`, `nutrient_explorer_screen.dart`, `seven_day_distribution_chart.dart`, `day_note_banner.dart`, `onboarding_coordinator.dart`, plus reactive `strategyFinalizedProvider` in `strategy_screen.dart:161`).
   - Narrow `DashboardScreen` / `FoodLogScreen` `ref.watch` scope into leaf `Consumer` cards, move `HomeWidgetSyncService` sync into `ref.listen`, add `ValueKey(hour)` on `TimelineHourSlot`, use `ListView.builder` in `NutrientExplorerScreen`, hoist `DateFormat('MMM d')`, and share bounds computation in `MetabolicSeriesChart`.

---

### Wave 4 — Food Catalog & Search Overhaul (`assets/database/foods_master.db`)
**Goal:** Deliver high-signal search rankings, zero missing daily staples, verified tags, and lean SVG assets without breaking existing user logs.

1. **Deterministic Catalog Versioning (`app_database.dart`)**
   - Replace `_syncBundledMasterCatalogIfStale` row-count heuristics with explicit `bundled_catalog_version` integer in `app_settings` (`currentCatalogVersion = 2`).
   - On upgrade (`storedVersion < currentCatalogVersion`), attach bundled DB, `INSERT OR IGNORE` new foods/portion_units/nutrients/barcodes, back-propagate updated `category`, `region`, `icon_svg`, `aliases`, `diet_tags`, `allergen_tags`, `tags_verified`, `is_single_ingredient`, and search-visibility status onto matching bundled rows (`id` + `uuid`), rebuild `foods_fts`, and persist `bundled_catalog_version = 2`.

2. **Safe Deduplication of 1,108+ Synthetic Variant Clones**
   - **Author Call on Safe Deduplication:** Instead of hard-`DELETE`ing synthetic clone rows (which could break `food_logs.food_id` joins on existing installs), mark synthetic suffix clones (`Fresh ·`, `Regular Serving`, `Extra Protein`, `Low Oil / Air-Fried`, `Large / Double`, `- Standard`, `Light / Diet Prep`, `Mini / Small`, `Small / Half`) as excluded from `foods_fts` and search queries (via `is_verified = -1` or a dedicated `exclude_from_search` / FTS trigger filter, or remap bundled catalog IDs only in `foods_master.db` while keeping fallback `getFoodById` resolution). Verify zero regressions on `test/fixtures/food_catalog_ground_truth.csv` and all 57-template challenge diet/allergen tests.

3. **Curated 60–80 Missing Foods Pack & Search UX**
   - Seed verified **Urban Indian / Street / Indo-Chinese / Middle-Eastern / Gym Staples** (`shawarma`, `alfaham`, `grill chicken`, `mandi`, `kathi/egg/paneer rolls`, `frankie`, `falafel`, `hummus`, `chicken 65`, `chilli chicken/paneer`, `gobi/veg manchurian`, `chicken/egg/veg/schezwan fried rice`, `hakka/schezwan/chicken noodles`, `momos`, `spring roll`, `maggi`, `kothu parotta`, `egg puff`, `bonda`, `bajji`, `rajma chawal`, `grilled sandwiches`, `pasta`, `brown bread`, `ice cream`, `milkshake`, `dark chocolate`, `plain peanut butter`, `protein bar`, etc.) with realistic `portion_units`, vernacular aliases, and verified `diet_tags`/`allergen_tags` (reusing `FoodCatalogTagger` rules + updating ground-truth verification).
   - Normalize 16 inconsistent `region` strings and add `Street Food` + `Indo-Chinese` filter pills in `FoodSearchScreen`.
   - Upgrade `IndianFoodAliases.resolveAlias` (`food_search_indian_staples.dart:102`) to per-token translation (`boiled anda` → `boiled egg`, `kozhi biryani` → `chicken biryani`, `chicken chawal` → `chicken rice`).
   - Fix `FoodDao.searchFoodsFiltered('')` sort order to `is_verified DESC, name ASC`.
   - De-clutter `SearchFoodResultTile` (one clean tabular macro line + optional single verified micro-tag) and show staged quantity badge (`2×`) on `FoodSearchScreen` instead of silently duplicating on tap.

4. **SVG Asset Pruning**
   - Map food categories cleanly to a curated ~30–40 SVG set in `assets/foods/` and delete the remaining ~410 unused SVGs to reduce APK/AAB binary size (ensuring all `FoodSvgIcon` mappings and `i1.svg` fallback resolve cleanly).

---

### Wave 5 — Matte Obsidian UI & UX Polish
**Goal:** Complete visual system unification, accessibility, and interaction polish.

1. **Unified `Sique*` Design System & Theme Hygiene**
   - Upgrade `SiqueBouncy` (`sique_bouncy.dart`): invoke `onTap` immediately on `TapUp`, fire haptics on `TapUp` (never on cancelled taps), use `clock.now()`, and port `FocusableActionDetector` from `AppleBouncy`.
   - Migrate all 203 `Apple*` usages to `Sique*`, then delete `apple_tactile_card.dart` and `apple_sheet_grabber.dart`.
   - Update `AppTheme.darkTheme`: set `splashFactory: NoSplash.splashFactory`, `highlightColor: Colors.transparent`, explicit `SegmentedButtonThemeData` and `ChipThemeData`; replace `Switch.adaptive` with Matte Obsidian `Switch`; remove `CupertinoPageTransitionsBuilder` and unused `cupertino_icons` dependency; prune unused tokens in `app_spacing.dart`, `app_radii.dart`, `app_colors.dart`, `app_typography.dart`, `app_motion.dart`.

2. **Color Discipline, Contrast, Typography & Touch Targets**
   - Unify surface tokens (`#09090B` / `#111115` / `#191920`).
   - Standardize all primary CTAs to `AppColors.buttonBackground` (`#FAFAFA`) / `AppColors.buttonText` (`#09090B`), reserving `AppColors.calories` (`#FF5722`) strictly for calorie telemetry.
   - Replace hardcoded iOS/rainbow hexes (`health_sync_settings_screen.dart`, `data_export_screen.dart`, `weekly_challenge_card.dart`, `timeline_hour_slot.dart`, `quick_actions_sheet.dart`) with design-system tokens.
   - Fix WCAG AA contrast on all orange SnackBars (`checkin_review_sheet.dart`, `account_profile_screen.dart`, `data_export_screen.dart`, `auth_gate_screen.dart`) and `DeleteAccountDialog`; switch destructive actions (`more_screen.dart`, `weight_log_modal.dart`, `timeline_food_card.dart` swipe-delete + `'Delete'` label) to `AppColors.errorText`.
   - Strip full-sheet `BackdropFilter(sigma: 25)` from `QuickActionsSheet` and `DayNoteSheet`; remove translucent `.withValues(alpha: 0.85–0.90)` card backgrounds (`dashboard_screen.dart`, `macro_gauge_ring.dart`, `expenditure_card.dart`).
   - Strip raw `🔥` emojis (`nutrition_summary_banner.dart`, `timeline_food_card.dart`, `timeline_hour_slot.dart`); enforce `FontFeature.tabularFigures()` on all dynamic numbers; fix `MacroGaugeRing` (`Curves.easeOutCubic` 450ms, `calmOverBudget` `#818CF8` overflow arc); make Energy Balance `SURPLUS` color/copy goal-aware; flatten 6 nested sub-boxes in `GoalAndMetabolicHeroCard`; remove `MoreScreen` 850ms stagger and cap entrance animations `<= 200ms`; enforce `>= 48dp` tap targets everywhere (`TimelineHourSlot`, `DashboardScreen`, `PersistentSearchBar`, `GoalAndMetabolicHeroCard`, `WeeklyChallengeCard`, `MetabolicAnalyticsSheet`, `main.dart` volatile-banner dismiss); fix `'->'` ASCII arrow and `Quick Add` icon (`Icons.bolt_rounded`).

3. **UX Flows & Service Recovery**
   - Onboarding: fix Step 1 progress bar (`(_currentStep + 2) / (_totalSteps + 1)` → 25% start to 100%), align Card 6→7 calorie display (`dailyAverageCalories`), default Card 7 Health Connect toggle to `false` (reflecting `syncState.hasPermissions`, or request before finishing if enabled).
   - Undo coverage: add 5-second Undo SnackBars on `FoodLogScreen` & `QuickActionsSheet` **Copy Yesterday**, `WeeklyChallengeCard` **Swap** & **Not for me** when `currentValue == 0`, and `StagingPlateSheet` decrement-to-zero.
   - `QuickAddMacrosSheet`: empty `_nameCtrl` with `'e.g., Chicken Shawarma'` hint (defaulting to `'Quick Add Macros'` on submit), `_userEditedCalories` lock, and `MealType` selector pills.
   - `PlateServingSheet` & `StagingPlateSheet`: unit-aware gram steppers (`10g`, min `5g`) and tap-to-edit staged items in `PlateServingSheet`.
   - `BarcodeScannerSheet`: `OilModifier.none` default and reset `_lastScannedCode` on failed lookup.
   - `HealthSyncSettingsScreen`: explicit **Sync Now** button + auto-sync when switching `30 ↔ 90` days.
   - `MetabolicSeriesChart`: add `×` clear chip on pinned scrub readout and `SiqueBouncy` on `30D / 90D / ALL`.

---

## 5. Verification, Branching & Commit Strategy

- **Branching:** Work on `feat/v4.3-codebase-hardening` branched from `main` @ `9cbb1e0` (after tagging `rollback-pre-v4.3`).
- **Commit Cadence:** 1–2 atomic commits per Wave (Waves 1–5) + final release prep (`v4.3.0+44`).
- **Mandatory Per-Wave Gates:**
  1. `dart format --output=none --set-exit-if-changed .`
  2. `flutter analyze --fatal-infos`
  3. `flutter test --exclude-tags golden_macos`
  4. Parallel specialist review (`code-reviewer` + `flutter-reviewer` + `security-reviewer` on Waves 1 & 3)
  5. Release APK smoke check (`flutter build apk --release` with `-PallowDummyReleaseConfig=true` / CI config check) after Wave 1 (R8) and Wave 4 (catalog + pruned SVGs).
- **Gate 2:** Pause before pushing to GitHub, uploading `GOOGLE_SERVICES_JSON_BASE64` via `gh secret set`, merging to `main`, and tagging `v4.3.0`.
