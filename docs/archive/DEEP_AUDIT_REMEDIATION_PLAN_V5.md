# Sique (`com.h4rysh.sique`) — Deep Architecture, Sync, Metabolic Engine & Security Remediation Plan (v5.0.0)

**Repository:** `/Users/harrish/Documents/antigravity/MF REA/app`  
**Audited Commit:** `d6c81da` (`docs(readme): update badges and highlights for v5.0.0 release`)  
**App Version:** `5.0.0+46` (`pubspec.yaml`)  
**Scope:** Cloud Firestore ↔ SQLite sync & multi-tenancy, `ExpenditureKalmanV5` / `ExpenditureSyncService` / `MacroAllocationService`, `BackupCodec` / `BackupCrypto`, `firestore.rules`, Android R8/ProGuard & native release hygiene, plus residual M6 performance/observability debt.  
**Audience:** Direct handoff specification for Antigravity (`agy`) agent execution.

---

## 0. Agent Execution Protocol (Read Before Editing)

1. **Preserve Verified Wins (Do NOT Regress):**
   - Keep `assets/database/foods_master.db` integrity intact (4,419 foods, 0 Atwater >50 kcal discrepancies, 0 duplicate names, 0 missing portions, 98.4% micronutrient coverage, 100% FTS5 parity).
   - Keep `0` `BouncingScrollPhysics`, `0` `colorScheme.onPrimary`, `0` raw `showSnackBar` outside `sique_snackbar_helper.dart`, `0` git-tracked secrets/keystores, and `0` `// ignore` suppressions in `lib/`.
   - Keep `ExpenditureKalmanV5`'s Huber-weighted Joseph-form covariance update and `_regularizeCovariance()` intact.
   - Keep `app_haptics.dart:50,57,64,71,83,95` try/catch no-ops intact (intentional headless-test / platform-channel guards).
2. **Execution Order & Verification Gate:**
   - Execute sequentially in 4 clean commits/waves:
     - **Wave D1 (`P0` Cloud Sync, Multi-Tenancy & Data Integrity)**
     - **Wave D2 (`P1` Metabolic Engine, Macro Math & Replay Performance)**
     - **Wave D3 (`P1` Firestore Rules, Crypto Offload & Android Release Hardening)**
     - **Wave D4 (`P2` Residual M6 Performance, Observability & Regression Suite)**
   - After each wave, run `flutter analyze --no-pub` and `flutter test`, and ensure all new regression tests in `test/regression/deep_audit_v5_test.dart` pass.

---

## 1. Issue Priority Matrix (17 Issues)

| ID | Severity | Wave | Domain | Summary |
| :--- | :---: | :---: | :--- | :--- |
| `DEEP-01` | `P0` | D1 | Cloud Sync | `CloudSyncController.syncNow()` pushes local cache before hydrating, overwriting remote meals on multi-device sync |
| `DEEP-02` | `P0` | D1 | Multi-Tenancy | `FirestoreUserRepository.hydrateLocalCache()` omits `userId: uid`, risking cross-tenant hydration race |
| `DEEP-03` | `P0` | D1 | Cloud Sync | `water_logs` completely omitted from Firestore sync; missing delete sync for custom foods, repeat items, and micro goals; `NutrientExplorerScreen` skips `syncMicroGoal` |
| `DEEP-04` | `P0` | D1 | Multi-Tenancy | Cross-device `custom_foods` negative-ID collisions in Firestore + `ProfileDao.clearUserData()` leaks custom foods (`id < 0`) across tenants |
| `DEEP-05` | `P1` | D1 | Data Integrity | 27 surviving throwing `DateTime.parse()` calls in `lib/data/` & `lib/presentation/` can roll back an entire hydration/backup transaction |
| `DEEP-06` | `P1` | D1 | Cloud Sync | `clearLocalPersistence()` calls `fs.terminate()` on the default `FirebaseFirestore.instance`, breaking same-process re-sign-in |
| `DEEP-07` | `P1` | D2 | Metabolic Engine | `ExpenditureSyncService.compute()` uses unsorted `weights.first` for BMR and `initialWeightKg` |
| `DEEP-08` | `P1` | D2 | Metabolic Engine | Same-day weigh-in divergence (`ExpenditureSyncService` last-wins vs. `WeightTrendV2Series` daily average) |
| `DEEP-09` | `P1` | D2 | Perf / Engine | Synchronous UI-isolate Kalman replay, per-day `DateFormat` allocation churn, unbounded date floor, and 90-fast / 500-record history caps |
| `DEEP-10` | `P1` | D2 | Metabolic Engine | `partialLogSuspect` days set `isComplete = true` and persist into `completedRecords` (`expenditure_history`) |
| `DEEP-11` | `P1` | D2 | Macro Math | `MacroAllocationService`: unused `isWorkoutDay`, keto carb-cap bypass in reconciliation loop, unguarded `calorieFloor > 6500` / `NaN` in `calculateDailyAverageCalories` |
| `DEEP-12` | `P1` | D3 | Security | `firestore.rules`: `users/{uid}` uses `hasAny` instead of `hasOnly`, and 8 subcollections lack schema/type/size validation |
| `DEEP-13` | `P2` | D3 | Release / Crypto | Verify R8/ProGuard keep rules for `mobile_scanner`/ML Kit, move `BackupCrypto.decryptBackup` `jsonDecode` into `Isolate.run`, update stale `4.3` version strings |
| `DEEP-14` | `P1` | D4 | Observability | 25 non-exempt silent empty `catch (_) {}` blocks across `data/`, `domain/`, and `presentation/` |
| `DEEP-15` | `P1` | D4 | Performance | 5 surviving `shrinkWrap: true` lists in modal sheets and banners |
| `DEEP-16` | `P1` | D4 | Performance | 8 surviving `IntrinsicHeight` layout traps (including `DashboardScreen` live sparklines & floating nav dock) |
| `DEEP-17` | `P2` | D4 | Design / Perf | Residual `FontWeight.w800` (`lib/main.dart:251`) and `MediaQuery.of(context)` (`lib/main.dart:358`) |

---

## 2. Detailed Issue Breakdown & Exact Fixes

### Wave D1 — `P0` Cloud Sync, Multi-Tenancy & Data Integrity

#### `DEEP-01` [`P0`]: Multi-Device Meal Loss in `CloudSyncController.syncNow()`
- **Target:** `lib/presentation/providers/cloud_sync_providers.dart:158–164`, `lib/data/repositories/firestore_user_repository.dart`, `lib/data/repositories/firestore_user_hydrator.dart`
- **What Happened:** `syncNow()` runs `pushAllFromLocalCache(uid, db)` *before* `hydrateLocalCache(uid, db)`. Because `daily_logs/{dateStr}` stores `foodLogs` as an array replaced wholesale by `SetOptions(merge: true)`, a second device with an empty or stale local day overwrites Device A's logged meals in Firestore, then pulls back its own overwritten snapshot.
- **How to Fix Properly:**
  1. Invert the order in `syncNow()` to **pull/merge first, then push**: fetch remote snapshot, merge per-date buckets without discarding newer remote entries (union `foodLogs` by deterministic composite key `(foodId, loggedAt.toIso8601String(), gramWeight)` or a persistent `clientUuid`, and compare `updatedAt` timestamps for scalar fields like `dayNote` / `dayComplete`), persist merged state atomically to SQLite, and only then push local-only/newer changes to Firestore.
  2. Never overwrite an existing non-empty remote `foodLogs` array with an empty local array unless an explicit local deletion tombstone exists for that `dateStr`.
  3. **Regression Test:** Simulate Device A pushing 2 meals for `2026-12-20`, then Device B (empty local DB) calling `syncNow()` — assert Device A's 2 meals survive in both SQLite and Firestore.

#### `DEEP-02` [`P0`]: Tenant-Scoping Race in `FirestoreUserRepository.hydrateLocalCache()`
- **Target:** `lib/data/repositories/firestore_user_repository.dart:412`
- **What Happened:** `hydrateLocalCache` invokes `applyCloudSnapshotToDatabase(db, snapshot)` without passing `userId: uid`, falling back to `db.currentUserId`. Any async race during sign-in or account switching hydrates cloud records into `'default_user'` or the prior tenant.
- **How to Fix Properly:**
  1. Change line 412 to `applyCloudSnapshotToDatabase(db, snapshot, userId: uid);`.
  2. Guard `hydrateLocalCache` against empty or `'guest'` `uid` at the top of the method.
  3. **Regression Test:** Set `db.currentUserId = 'default_user'`, call `applyCloudSnapshotToDatabase(db, snapshot, userId: 'uid_alice')`, and verify all hydrated rows belong to `'uid_alice'` with zero rows written to `'default_user'`.

#### `DEEP-03` [`P0`]: Missing `water_logs` Sync, Missing Delete Tombstones & Unwired Micro-Goal Sync
- **Target:**
  - `lib/data/repositories/firestore_user_repository.dart`
  - `lib/data/repositories/firestore_user_hydrator.dart`
  - `lib/presentation/providers/cloud_sync_providers.dart`
  - `lib/presentation/screens/nutrient_explorer_screen.dart:344, 359`
  - `firestore.rules`
- **What Happened:**
  1. `water_logs` is absent from `buildDailyBucketMap`, `pushDailyBucket`, `pushAllFromLocalCache`, and `_hydrateDailyLogs` — all hydration logs are dropped on cloud restore.
  2. `UserCloudRepository` lacks `deleteCustomFood`, `deleteRepeatItem`, and `deleteMicroGoal`, so locally deleted items resurrect on next hydrate.
  3. `NutrientExplorerScreen` writes/deletes `micro_goals` directly on `db.diaryToolsDao` without calling `ref.read(cloudSyncStateProvider.notifier).syncMicroGoal(...)` / `deleteMicroGoal(...)`.
- **How to Fix Properly:**
  1. Add `List<WaterLog> waterLogs = const []` to `pushDailyBucket`, `buildDailyBucketMap`, `pushAllFromLocalCache` (grouped by `date`), and `_hydrateDailyLogs` (upsert per date inside the hydration transaction).
  2. Add `deleteCustomFood({required String uid, required String docId})`, `deleteRepeatItem({required String uid, required String id})`, and `deleteMicroGoal({required String uid, required int nutrientId})` to `UserCloudRepository`, `FirestoreUserRepository`, `NoopUserCloudRepository`, and `CloudSyncController`, and invoke them from every local deletion site.
  3. Wire `NutrientExplorerScreen:344` to `cloudSyncStateProvider.notifier.deleteMicroGoal(item.nutrientId)` and `line 359` to `cloudSyncStateProvider.notifier.syncMicroGoal(item.nutrientId, v)`.

#### `DEEP-04` [`P0`]: Cross-Device `custom_foods` ID Collisions & Local Tenant Leak
- **Target:** `lib/data/repositories/firestore_user_repository.dart:367, 505`, `lib/data/repositories/firestore_user_hydrator.dart:129–187`, `lib/data/local/dao/profile_dao.dart:317–385`
- **What Happened:**
  1. Firestore `custom_foods` docs are keyed by local SQLite integer ID (`doc('${food.id}')`, negative sequential integers `-1, -2, ...`). Two offline devices creating custom foods both generate `-1` and overwrite each other.
  2. `ProfileDao.clearUserData(targetUserId)` omits `foods WHERE id < 0` and `portion_units WHERE food_id < 0`, leaking custom foods across local accounts on the same device.
- **How to Fix Properly:**
  1. Key Firestore `custom_foods` documents by `food.uuid` (ensure custom foods generate a stable collision-free UUID like `custom_${DateTime.now().microsecondsSinceEpoch}_${randomHex}` at creation). Keep backward-compatible read support in `_hydrateCustomFoods` for legacy numeric doc IDs.
  2. Add a `created_by_user_id` (or `user_id`) column to `foods` via Migration v9 (nullable for bundled catalog rows, populated for custom foods where `id < 0`), filter `getCustomFoods()` by `effectiveUserId`, and delete tenant-owned custom foods + their `portion_units` inside `ProfileDao.clearUserData(targetUserId)`.

#### `DEEP-05` [`P1`]: 27 Surviving Throwing `DateTime.parse()` Calls in `lib/data/` & `lib/presentation/`
- **Target:**
  - `lib/data/utils/backup_codec.dart:499, 564`
  - `lib/data/utils/backup_codec_mappers.dart:11, 28, 85, 104, 105, 107, 163, 164`
  - `lib/data/local/app_database_coaching.dart:211, 218`
  - `lib/data/local/coaching_data_aggregator.dart:473`
  - `lib/data/local/dao/challenge_habit_wildcard_evaluator.dart:375`
  - `lib/data/local/dao/food_dao_mappers.dart:77`
  - `lib/data/local/dao/weight_dao.dart:112, 135, 160, 184`
  - `lib/data/local/dao/workout_dao.dart:221, 222, 227`
  - `lib/presentation/providers/expenditure_sync_service.dart:143`
  - `lib/presentation/providers/strategy_providers.dart:672`
  - `lib/presentation/screens/quick_actions_sheet.dart:466`
  - `lib/presentation/screens/weight_log_modal.dart:220, 283`
- **What Happened:** One corrupted timestamp in any Firestore doc or backup record throws `FormatException` inside `applyCloudSnapshotToDatabase`, rolling back the entire SQLite hydration transaction.
- **How to Fix Properly:**
  1. Replace all 27 `DateTime.parse(...)` calls with `DateTime.tryParse(...)` + safe fallback (skipping malformed records in hydrator/DAO loops with `developer.log` instead of crashing the whole batch).
  2. **Verification:** `grep -rn "DateTime\.parse(" lib/` must return **0** matches.

#### `DEEP-06` [`P1`]: `FirebaseFirestore.terminate()` Mid-Session Reuse Risk
- **Target:** `lib/data/repositories/firestore_user_repository.dart:543–560`
- **What Happened:** `clearLocalPersistence()` calls `await fs.terminate(); await fs.clearPersistence();` on `FirebaseFirestore.instance`. Signing back in during the same process can throw `The client has already been terminated`.
- **How to Fix Properly:**
  1. Do not call `fs.terminate()` on routine sign-out when the user can immediately sign back in within the same process; rely on SQLite tenant isolation (`clearUserData` / `userId` scoping) and Firestore's own auth-token cache isolation.
  2. Reserve `terminate()` + `clearPersistence()` strictly for full account deletion, and track a `_terminated` flag so any subsequent call gracefully re-fetches or logs instead of throwing uncaught errors.

---

### Wave D2 — `P1` Metabolic Engine, Macro Math & Replay Performance

#### `DEEP-07` [`P1`]: Unsorted `weights.first` Bug in `ExpenditureSyncService.compute()`
- **Target:** `lib/presentation/providers/expenditure_sync_service.dart:117–128, 179–196`
- **What Happened:** `compute()` scans `weights` to find `earliestDate`, yet seeds `computeBlendedBmr`, `initialWeightKg`, and `earliestIsFirstWeight` from `weights.first`. Descending or unsorted input silently uses the wrong weight for BMR and drops `initialWeightKg` to `null`.
- **How to Fix Properly:** Track `var earliestWeight = weights.first;` inside the `for (final w in weights)` scan whenever `d.isBefore(earliestDate)`, and use `earliestWeight.weightKg` and `earliestWeight.date` for `earliestIsFirstWeight`, `bmr`, and `initialWeightKg`.

#### `DEEP-08` [`P1`]: Same-Day Weigh-In Divergence (`ExpenditureSyncService` vs. `WeightTrendV2Series`)
- **Target:** `lib/presentation/providers/expenditure_sync_service.dart:112–115`
- **What Happened:** `weightsByDate` uses a map comprehension (last-write-wins), whereas `WeightTrendV2Series.compute()` averages multiple weigh-ins on the same calendar day. Dual manual + Health Connect weigh-ins cause the Trend Weight card and Kalman engine to disagree.
- **How to Fix Properly:** Group `weights` by `yyyy-MM-dd` and compute the arithmetic mean of finite positive `weightKg` values per day before feeding `weightsByDate` into the Kalman loop.

#### `DEEP-09` [`P1`]: Synchronous UI-Isolate Replay, `DateFormat` Churn, Unbounded Floor & Fast History Caps
- **Target:** `lib/presentation/providers/expenditure_sync_service.dart:114, 143, 200, 245–374, 394`, `lib/data/repositories/firestore_user_repository.dart:451, 474, 487`
- **What Happened:**
  1. `DateFormat('yyyy-MM-dd')` is instantiated fresh on every iteration of the day-by-day `while` loop (`line 246`).
  2. A single backdated Health Connect or epoch-1970 record causes `while (!iterDate.isAfter(targetEndDate))` to spin for 20,000+ synchronous iterations on the UI isolate.
  3. `_extractFastOverlapMaps` hard-caps `getRecentFasts(limit: 90)`, causing historical TDEE to retroactively drift once a user logs >90 fasts; `pushAllFromLocalCache` similarly caps fasts (`500`), challenges (`500`), and measurements (`5000`).
- **How to Fix Properly:**
  1. Hoist a single fast `String _formatYmd(DateTime d)` helper (`'${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'`) — zero `DateFormat` allocations inside loops.
  2. Clamp `earliestDate` to a sane lower bound (e.g., no earlier than `max(DateTime(2015, 1, 1), targetEndDate.subtract(const Duration(days: 1825)))`) so corrupted epoch dates cannot freeze the UI thread.
  3. Add range-scoped DAO queries (`getFastsInRange(earliestDate, targetEndDate)` / unpaginated export cursors for `pushAllFromLocalCache`) to eliminate silent history truncation.

#### `DEEP-10` [`P1`]: Partial-Log Persistence Semantics in `ExpenditureSyncService`
- **Target:** `lib/presentation/providers/expenditure_sync_service.dart:344–349, 371`
- **What Happened:** `partialLogSuspect` days are masked as unlogged inside `ExpenditureKalmanV5`, yet `isComplete` evaluates to `true` for `partialLogSuspect`, persisting them into `completedRecords` (`expenditure_history`).
- **How to Fix Properly:** Confirm and align `isComplete` with `isLogged`: either exclude `partialLogSuspect` from `completedRecords` (or mark `isComplete` based on `explicitComplete != false && !isToday`, keeping Kalman's internal partial-log masking explicit via `isPartialLog: true`, and document the invariant with a dedicated unit test).

#### `DEEP-11` [`P1`]: `MacroAllocationService` Edge Cases (Keto Cap, Unused Param, Clamp Guards)
- **Target:** `lib/domain/algorithms/macro_allocation_service.dart:19–56, 71, 116–131, 200–220`
- **What Happened:**
  1. `isWorkoutDay` (`line 71`) is accepted on `computeDayMacros` and never used.
  2. For `MacroProgramStyle.keto`, the reconciliation loop (`line 206`) increments `c += 1.0` without honoring `carbCap = 35.0`, allowing keto carbs to exceed 35g on high-calorie budgets.
  3. `calculateDailyAverageCalories` (`line 55`) does not guard `!expenditureKcal.isFinite` or `profile.calorieFloor > 6500.0` before `.clamp(profile.calorieFloor, 6500.0)`.
- **How to Fix Properly:**
  1. Guard `final safeExpenditure = expenditureKcal.isFinite && expenditureKcal > 0 ? expenditureKcal : 2000.0;` and `final safeFloor = profile.calorieFloor.isFinite ? profile.calorieFloor.clamp(800.0, 6500.0) : 1200.0;`.
  2. In the reconciliation loop (`line 206`), respect `carbCap` when `style == MacroProgramStyle.keto` (or `lowCarb` without `carbShareOverride`): when `c >= carbCap` and `diff > 2.0`, allocate residual calories to fat (`f += 1.0`) or protein instead of breaching the keto carb ceiling.
  3. Either remove dead `isWorkoutDay` or apply a subtle carb/fat shift on workout days if intended by the strategy spec.

---

### Wave D3 — `P1` Security, Firestore Rules & Android Release Hardening

#### `DEEP-12` [`P1`]: Tighten Schemaless `firestore.rules`
- **Target:** `firestore.rules:16–58`
- **What Happened:** `users/{uid}` uses `hasAny(...)` instead of `hasOnly(...)`, and 8 subcollections (`daily_logs`, `body_measurements`, `check_ins`, `weekly_challenges`, `custom_recipes`, `custom_foods`, `repeat_items`, `micro_goals`) permit arbitrary schemaless writes with no field/size checks.
- **How to Fix Properly:**
  1. Change `users/{uid}` `create, update` to validate `request.resource.data.keys().hasOnly(['profile', 'settings', 'activeProgram', 'onboardingCompleted', 'updatedAt'])`.
  2. Add lightweight type and size guards to subcollections:
     - `daily_logs/{dateId}`: `request.resource.data.keys().hasOnly(['date', 'foodLogs', 'waterLogs', 'dayComplete', 'dayNote', 'steps', 'stepSource', 'fastingSessions', 'workouts', 'updatedAt'])` and `(!('foodLogs' in request.resource.data) || request.resource.data.foodLogs.size() <= 200)`.
     - `micro_goals/{docId}`: `request.resource.data.target is number && request.resource.data.target > 0 && request.resource.data.target <= 100000`.
     - Cap string/list sizes on `custom_recipes`, `custom_foods`, `body_measurements`, `check_ins`, `weekly_challenges`, `repeat_items` so no single compromised client can write multi-megabyte junk payloads.

#### `DEEP-13` [`P2`]: ProGuard / R8 ML Kit Verification, Crypto `jsonDecode` Offload & Version Hygiene
- **Target:**
  - `android/app/proguard-rules.pro`
  - `lib/data/utils/backup_crypto.dart:116–164`
  - `lib/data/services/open_food_facts_service.dart:49`
- **How to Fix Properly:**
  1. Add explicit R8 keep rules for `mobile_scanner` / ML Kit barcode scanning (`-keep class dev.steenbakker.mobile_scanner.** { *; }`, `-keep class com.google.mlkit.vision.barcode.** { *; }`), update the header from `v4.3.0` to `v5.0.0`, and smoke-test barcode scanning on a minified release APK (`flutter build apk --release`).
  2. Move `jsonDecode` + `base64Decode` in `BackupCrypto.decryptBackup()` inside `Isolate.run(...)` so decrypting multi-megabyte `.sique.enc` archives never janks the UI thread.
  3. Update `OpenFoodFactsService` User-Agent header from `SiqueNutrition/4.3` to `SiqueNutrition/5.0` (or bind to a shared `AppVersion` constant).

---

### Wave D4 — `P2` Residual M6 Performance, Observability & Regression Suite

#### `DEEP-14` [`P1`]: 25 Non-Exempt Silent Empty `catch (_) {}` Blocks
- **Target (25 sites — leave `app_haptics.dart:50,57,64,71,83,95` untouched):**
  - `lib/data/local/app_database.dart:706, 713, 750`
  - `lib/data/local/app_database_coaching.dart:154, 188`
  - `lib/data/local/coaching_data_aggregator.dart:322`
  - `lib/data/local/coaching_snapshot_builders.dart:705`
  - `lib/data/local/dao/biometrics_dao.dart:153`
  - `lib/data/local/dao/challenge_rule_evaluator.dart:653, 723`
  - `lib/data/local/dao/challenges_dao.dart:152, 251, 615`
  - `lib/data/local/dao/expenditure_dao.dart:101`
  - `lib/data/local/dao/fasting_dao.dart:70`
  - `lib/data/local/dao/food_dao.dart:682, 709`
  - `lib/data/repositories/firebase_auth_repository.dart:238`
  - `lib/domain/algorithms/week_rebalance_helper.dart:141, 186`
  - `lib/domain/algorithms/whole_food_hint_service.dart:513`
  - `lib/domain/models/weekly_challenge_model.dart:121`
  - `lib/presentation/providers/expenditure_sync_service.dart:580`
  - `lib/presentation/providers/strategy_providers.dart:522`
  - `lib/presentation/screens/data_export_screen.dart:140`
- **How to Fix Properly:** Replace each `catch (_) {}` with `catch (e, st)` calling `developer.log(..., name: '<ClassName>', error: e, stackTrace: st)` and, for `data/` + `auth` failures, a guarded non-fatal `FirebaseCrashlytics.instance.recordError(e, st, fatal: false)` helper (no-op when `Firebase.apps.isEmpty`).

#### `DEEP-15` [`P1`]: 5 Surviving `shrinkWrap: true` Lists
- **Target:**
  - `lib/presentation/widgets/food/recipe_builder_sheet.dart:479`
  - `lib/presentation/widgets/food/micronutrient_breakdown_sheet.dart:88`
  - `lib/presentation/widgets/food/day_note_banner.dart:222`
  - `lib/presentation/widgets/food/staging_plate_sheet.dart:356`
  - `lib/presentation/widgets/strategy/checkin_history_sheet.dart:202`
- **How to Fix Properly:** Convert each sheet/banner list to `CustomScrollView` + `SliverList.builder` (or `Expanded` + `ListView.builder` inside a height-bounded sheet) and verify `grep -rn "shrinkWrap:\s*true" lib/` returns **0**.

#### `DEEP-16` [`P1`]: 8 Surviving `IntrinsicHeight` Layout Traps
- **Target:**
  - `lib/presentation/screens/dashboard_screen.dart:328` (wraps live sparklines — highest perf impact)
  - `lib/presentation/screens/scaffold_with_nav_bar.dart:169` (floating nav dock)
  - `lib/presentation/screens/quick_actions_sheet.dart:151, 212`
  - `lib/presentation/screens/onboarding/auth_gate_screen.dart:105`
  - `lib/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart:379`
  - `lib/presentation/widgets/workout_stats_hero_grid.dart:111, 122`
- **How to Fix Properly:** Replace `IntrinsicHeight` with consistent `ConstrainedBox(constraints: BoxConstraints(minHeight: ...))` or unified card flex geometry, and wrap the floating nav dock's `BackdropFilter` in a `RepaintBoundary`.

#### `DEEP-17` [`P2`]: Residual `lib/main.dart` Token & MediaQuery Stragglers
- **Target:** `lib/main.dart:251` (`FontWeight.w800`), `lib/main.dart:358` (`MediaQuery.of(context)`)
- **How to Fix Properly:** Replace `FontWeight.w800` at `lib/main.dart:251` with `FontWeight.w700` (or `w900` per `DESIGN.md`), and migrate `MediaQuery.of(context)` at `lib/main.dart:358` to granular `MediaQuery.textScalerOf(context)` / `MediaQuery.copyWith` only where required.

---

## 3. Execution Checklist & Regression Test Suite (`test/regression/deep_audit_v5_test.dart`)

### Wave D1 — Cloud Sync & Multi-Tenancy
- [ ] `DEEP-01`: Pull-and-merge before push in `CloudSyncController.syncNow()`; prevent empty-day overwrite of remote `foodLogs`.
- [ ] `DEEP-02`: Pass `userId: uid` explicitly in `FirestoreUserRepository.hydrateLocalCache()`.
- [ ] `DEEP-03`: Sync `water_logs` in `daily_logs`, add `deleteCustomFood`/`deleteRepeatItem`/`deleteMicroGoal`, and wire `NutrientExplorerScreen`.
- [ ] `DEEP-04`: Key Firestore `custom_foods` by UUID + tenant-scope custom foods in SQLite & `ProfileDao.clearUserData()`.
- [ ] `DEEP-05`: Replace all 27 `DateTime.parse()` calls across `lib/data/` and `lib/presentation/`.
- [ ] `DEEP-06`: Remove unsafe mid-session `fs.terminate()` on routine sign-out.

### Wave D2 — Metabolic Engine & Macro Math
- [ ] `DEEP-07`: Track `earliestWeight` in `ExpenditureSyncService.compute()` instead of `weights.first`.
- [ ] `DEEP-08`: Average same-day weigh-ins in `ExpenditureSyncService.compute()`.
- [ ] `DEEP-09`: Eliminate per-day `DateFormat` allocation, clamp `earliestDate` floor, and replace 90-fast / 500-record caps with range queries.
- [ ] `DEEP-10`: Align `partialLogSuspect` persistence semantics in `ExpenditureSyncService`.
- [ ] `DEEP-11`: Fix keto carb-cap bypass, `calculateDailyAverageCalories` clamp/NaN guards, and dead `isWorkoutDay` param.

### Wave D3 — Security & Release Hardening
- [ ] `DEEP-12`: Tighten `firestore.rules` (`hasOnly` on root + subcollection key/type/size validation).
- [ ] `DEEP-13`: Add ML Kit/`mobile_scanner` ProGuard rules, offload `BackupCrypto.decryptBackup` `jsonDecode`, update `4.3` version strings.

### Wave D4 — Residual M6 Perf, Observability & Tests
- [ ] `DEEP-14`: Replace all 25 non-exempt `catch (_) {}` blocks with `developer.log` + guarded Crashlytics reporting.
- [ ] `DEEP-15`: Remove all 5 `shrinkWrap: true` lists.
- [ ] `DEEP-16`: Remove all 8 `IntrinsicHeight` traps and add `RepaintBoundary` around the frosted dock.
- [ ] `DEEP-17`: Clean up `lib/main.dart:251` (`w800`) and `lib/main.dart:358` (`MediaQuery.of`).
- [ ] Create `test/regression/deep_audit_v5_test.dart` covering:
  1. Multi-device `syncNow()` preserving remote meals (`DEEP-01`).
  2. `applyCloudSnapshotToDatabase(..., userId: uid)` tenant isolation (`DEEP-02`).
  3. `water_logs` round-trip hydration + custom food UUID/tenant isolation (`DEEP-03`, `DEEP-04`).
  4. Malformed ISO timestamps in backup/cloud snapshots not crashing hydration (`DEEP-05`).
  5. Unsorted `weights` + multiple same-day weigh-ins parity between `WeightTrendV2Series` and `ExpenditureSyncService` (`DEEP-07`, `DEEP-08`).
  6. Backdated 1970 entry bounded-loop safety (`DEEP-09`).
  7. Keto `<= 35g` carb cap preservation on high-calorie budgets + `calorieFloor > 6500` / `NaN` safety (`DEEP-11`).

### Final Verification Commands
```bash
flutter analyze --no-pub
flutter test
grep -rn "DateTime\.parse(" lib/
grep -rn "shrinkWrap:\s*true" lib/
grep -rn "IntrinsicHeight" lib/
grep -rn "FontWeight\.w800" lib/
```
