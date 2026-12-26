# Changelog

All notable changes to the **Sique** project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [5.2.0] - 2026-12-26

### 🚀 Platform Modernization, Slim APK & Security Testing
- **Dependency & Android Toolchain Modernization (`9bcbdc6`):** Migrated off EOL `sqlite3_flutter_libs` to `sqlite3 3.9.4` Native Assets (updating 266 `.dispose()` → `.close()` calls), bumped `compileSdk` to `37` and AGP to `9.1.1`, upgraded `health 14.0`, `share_plus 13.3`, `file_picker 13.6`, `flutter_local_notifications 23.2`, `firebase_*`, `flutter_svg 2.6`, and `mobile_scanner 7.5.1` — **eliminating all Kotlin Gradle Plugin (KGP) warnings**.
- **Slimmer APK via Unbundled ML Kit:** Enabled `dev.steenbakker.mobile_scanner.useUnbundled=true` so ML Kit downloads barcode models on demand via Google Play Services, shrinking the `arm64-v8a` release APK by **~5.5 MB**.
- **Google Sign-In 7 Credential Manager API (`ea2d110`):** Upgraded `google_sign_in` from `6.3.0` → `7.2.0` (`GoogleSignIn.instance`, explicit `initialize()`, `authenticate()`, `attemptLightweightAuthentication()`, and `GoogleSignInException` mapping).
- **Full Riverpod 3 Migration (`cff678c`):** Upgraded `flutter_riverpod` from `2.6.1` → `3.5.0` and migrated all 15 provider modules and test suites to `Notifier` / `NotifierProvider` with **zero `legacy.dart`, `StateNotifierProvider`, or `StateProvider` imports**.
- **Firestore Emulator Rules Suite & Hardened CI (`cc7b0d2`):** Added a 10-suite `@firebase/rules-unit-testing` suite (`firestore_rules_tests/`) validating auth, cross-tenant deny, catch-all deny, and schema bounds across `users/{uid}` and all 9 subcollections; upgraded CI & Release workflows to Java 21 + Android SDK 37, added coverage summaries, Firestore Emulator tests, and an Android debug smoke build job.

### 📦 Release Artifacts
- Verified **1,271 / 1,271 Flutter tests passing**, **10 / 10 Firestore Emulator security rules suites passing**, and `0` analyzer issues (`flutter analyze --no-pub --fatal-infos`).
- Published slim split-per-ABI APKs: `app-arm64-v8a-release.apk` (**32.7 MB**, down from 38.0 MB), `app-armeabi-v7a-release.apk` (**30.9 MB**, down from 34.6 MB), `app-x86_64-release.apk` (**34.3 MB**, down from 40.7 MB), and `sha256sum.txt`.

---

## [5.1.4] - 2026-12-26

### 🔥 Firebase Security, Crashlytics Hotfix & Cloud Sync Hardening
- **Live Toast Crash Fix (`sique_snackbar_helper.dart`):** Resolved the live `v5.1.2`/`v5.1.3` Crashlytics `FATAL` `RangeError` (`c8371f9518b2ea680e6af4f200972f49`) by snapshotting the toast list immutably during build and capturing `entry.id` per dismissal closure instead of indexing the mutable list.
- **Hardened Live Firestore Rules & Resiliency:** Pinned project binding via `.firebaserc` (`sique-app-harrish`), deployed the hardened 545-line `firestore.rules` to production, enabled Firestore delete protection (`DELETE_PROTECTION_ENABLED`), purged 3 stale Firebase Test Lab user trees, and closed 4 resolved legacy `v5.1.0`/`v5.1.1` Crashlytics issues.
- **Privacy-Safe Crashlytics Telemetry (`crashlytics_telemetry.dart`):** Added low-cardinality diagnostic context keys (`app_version`, `auth_mode`, `theme_mode`, `storage_mode`), SHA-256 hashed non-PII user IDs (`uid_<16 hex>`), operational breadcrumbs, startup DB-fallback reporting, and Cloud Sync non-fatal telemetry (`sync_op`, `firebase_code`) with friendly UI error messages.
- **Faster Daily-Bucket Cloud Sync:** Replaced full-history `getDayCompletions()` / `getAllDayNotes()` and dead workout-table scans inside `_pushDailyBucketNow` with bounded single-date SQLite lookups.
- **Automated Rules Contract Tests:** Added `firestore_rules_contract_test.dart` verifying every Dart Firestore serializer payload stays within its `firestore.rules` `hasOnly([...])` allow-list.

### 📦 Release Artifacts
- Verified **1,270 / 1,270 tests passing** and `0` analyzer issues (`flutter analyze --no-pub --fatal-infos`).
- Published slim split-per-ABI APKs: `app-arm64-v8a-release.apk` (**38.0 MB**), `app-armeabi-v7a-release.apk` (**34.6 MB**), `app-x86_64-release.apk` (**40.7 MB**), and `sha256sum.txt`.

---

## [5.1.3] - 2026-12-26

### 🐛 Accessibility, Touch Targets & Phone UX Bugfixes
- **Accessibility & Semantics:** Eliminated duplicate clickable/speakable semantics on `SiqueBouncy`, `SiqueButton`, `SiqueSwitchRow`, and `SearchFoodResultTile`; isolated `BestMatchFoodCard`'s quick-stage action node; added slider semantics (`Weight selector ruler`) to `SiqueWeightRuler`.
- **Touch Targets & Contrast:** Enforced `>= 48dp` minimum touch targets on food search rows, `SiqueSlidingSegment` (`height: 54`), quantity inputs, serving presets, and onboarding biometric unit toggles; raised Dark Mode focused input border, floating label, and selection handle contrast to `colors.activeBlueText` (`>= 4.5:1`).
- **Phone Layout & Keyboard UX:** Unfocused active inputs on onboarding step transitions and `PageView` swipes (preventing stuck numeric keyboards on Steps 4–7) and wrapped meal-slot chips in `QuickAddMacrosSheet` so `"Snacks & Drinks"` never clips on narrow screens.

### 📦 Release Artifacts
- Verified **1,255 / 1,255 tests passing** and `0` analyzer issues (`flutter analyze --no-pub --fatal-infos`).
- Published slim split-per-ABI APKs: `app-arm64-v8a-release.apk` (**38.0 MB**), `app-armeabi-v7a-release.apk` (**34.6 MB**), `app-x86_64-release.apk` (**40.7 MB**), and `sha256sum.txt`.

---

## [5.1.2] - 2026-12-26

### 🔊 Tactile Haptics & Silence-First, Whisper-Quiet Audio
- **HAL-Calibrated Haptics (`SiqueHapticEngine.kt`):** Skipped deprecated `Settings.System.HAPTIC_FEEDBACK_ENABLED` gate on Android 13+ (API 33+) so `VibrationAttributes.USAGE_TOUCH` governs touch feedback natively; split `selection` (`TICK @ 0.75f`) from `detent` (`LOW_TICK @ 0.75f`); replaced weak `PRIMITIVE_THUD` on `heavy` and `warning` with `PRIMITIVE_CLICK`; widened `milestoneBloom` gaps to `65ms / 70ms`.
- **Full Tactile Button Coverage & User Control:** Added zero-paint `SiqueHapticSplashFactory` across Material `ElevatedButton`, `OutlinedButton`, `TextButton`, and `IconButton` themes (zero double-fires), finger-down press haptics on `SiqueButton` / center FAB, and a persistent **Haptic Feedback** toggle (`hapticsEnabledProvider`) under **More → Preferences**.
- **Silence-First, Whisper-Quiet Sound (`SiqueSoundEngine.kt`):** Kept audio strictly on `SiqueWeightRuler`, `log_food`, `weight_settle`, `barcode_lock`, `delete_undo`, `error_knock`, `milestone`, `theme_wipe`, and the Sound Effects preview tick. Added tiered gain (`0.10f`–`0.35f`), `STREAM_MUSIC` media-volume compensation (`>45%`), `0.50f` music ducking, Bluetooth A2DP/BLE detent suppression, and removed hard `SoundPool.stop()` clicks.
- **Hybrid 16-Asset 48 kHz Audio Bank (`tool/generate_sounds.py`):** Combined curated CC0 dry foley (`tool/foley_cc0/`, Kenney Interface Sounds) with 2nd-order RBJ biquad modal synthesis dropped an octave (`C4–G5`). Added matched round-robin takes (`detent_2/3`, `tick_2/3`) and enforced hard acoustic gates (`>6 kHz <= 1.4%`, `PhoneSpk` spread `4.85 dB`, peak spread `5.00 dB`, tails `<= -60.5 dBFS`, `198.7 KB` total).
- **Atomic `playPair` Bridge:** Added `com.h4rysh.sique/feedback` (`MainActivity.kt` + `AppFeedback.playPair`) so paired haptic + sound fire inside one native call.

### ✨ Fluid Spatial Food Search & Fast Pull-to-Refresh
- **Spatial Layer Rise (`SiquePageRoute.spatialRise`):** Replaced `FoodSearchScreen`'s rigid box-clip push with a fluid `320ms` vertical glide (`~8%` travel, `0.975 → 1.0` scale, `28px → 0px` corner morph) over a receding background screen via `SiqueSheetDepthScope`.
- **Frame-0 Browse Cache & Clean Handoff:** Added `defaultFoodBrowseProvider` warmed post-frame in `ScaffoldWithNavBar` so `FoodSearchScreen` renders immediately with zero spinner/isolate stutter (keyboard stays closed on open), and updated `QuickActionsSheet` to push before removing the sheet route.
- **Fast Dashboard Pull-to-Refresh:** Parallelized `HealthConnectSyncAdapter.fetchDailyStepsRange` in batches of 6 with `3s` per-day timeouts, added a `12s` `syncNow` timeout guard, refreshed local providers immediately when Health Connect isn't connected (`220ms` settle), and switched connected refreshes to an incremental `3–14` day window.

### 🧹 UI Simplification
- Removed `WhatIfEtaSimulator`, the legacy `TRAINING, FASTING & STEPS` telemetry card, and the `Send Test Notification` button.

### 📦 Release Artifacts
- Verified **1,255 / 1,255 tests passing** and `0` analyzer issues (`flutter analyze --no-pub --fatal-infos`).
- Published slim split-per-ABI APKs: `app-arm64-v8a-release.apk` (**38.0 MB**), `app-armeabi-v7a-release.apk` (**34.6 MB**), `app-x86_64-release.apk` (**40.7 MB**), and `sha256sum.txt`.

---

## [5.1.1] - 2026-12-26

### ✨ Spatial OS Motion & Tactile UI Craft
- **Spatial OS Motion System:** Added `SiqueSheetDepthHost` (3D page recession tracking sheet drag 1:1), `SiqueContainerRoute` container-morph transitions, radial `QuickActionsSheet` bloom, spring-animated `DateCarouselRibbon` & `SiqueSlidingSegment`, and generalized `SiqueCircularRevealHost` for theme switching, onboarding, and weekly check-ins.
- **Crisp Ceramic Light Mode:** Upgraded Light Mode surfaces to porcelain top-lit gradients with crisp outlines matching Dark Mode's dimensional depth.
- **IA Declutter & Diet-Adaptive Weekly Challenges:** Unified role-based homes across Dashboard, Strategy, and More; simplified `ExpenditureSettingsScreen` with a visual pace curve; overhauled Weekly Challenges to **41 diet-adaptive nutrition templates** with partial-deck auto-top-up.

### 🔊 Precision Tactile Sound & Haptics Engine
- **Native Android `SoundPool` (`SiqueSoundEngine.kt`):** Shipped **12 bespoke 48 kHz C-pentatonic WAV cues** (`105.8 KB` total, generated by `tool/generate_sounds.py`) with IEC 61672 A-weighted calibration (`7.34 dB` phone-speaker spread), missing-fundamental harmonics for micro-speaker audibility, zero audio-focus hijack, and automatic muting in Silent, Vibrate, Android DND (`INTERRUPTION_FILTER_PRIORITY` / `NONE` / `ALARMS`), active voice/VoIP calls, and TalkBack.
- **Dart `AppSounds` Arbiter & Settings:** Added priority/cooldown arbitration, shared `32ms` detent throttle, `enableFeedback: false` on Material button themes, platform support guard, and a **Sound Effects** toggle under **More → Appearance**.
- **Cached `SiqueHapticEngine.kt`:** Cached `Vibrator`, hardware primitive support flags, and 250ms `HAPTIC_FEEDBACK_ENABLED` policy (invalidated on `onResume`) with `DEFAULT_AMPLITUDE` ERM motor fallbacks, and removed duplicate barcode-lock haptics.

### ⚡ Performance, Security & Accessibility Hardening
- **Cold-Start & SQLite Search Performance (`PERF-01`–`05`):** Parallelized `Firebase.initializeApp()` and `AppDatabase.open()` via `Future.wait`; added `PRAGMA temp_store = MEMORY` / `cache_size = -4000`; gated startup DDL checks behind `DatabaseMigrations` (`migrated` flag); removed DDL from `FoodDao` constructor and passed cached frequency maps into `query_only = ON` search worker isolates; bounded empty-query food browse via frequent IDs + BM25 FTS5 staples; wrapped `SiqueFrostedChrome` `BackdropFilter` in `RepaintBoundary`.
- **4-Wave Deep Audit & Review Remediation:** Hardened `firestore.rules`, aligned tenant scoping with idempotent `default_user` → account upgrade migration, guarded auth transitions against double wipes, fixed catalog upgrade SQL, eliminated `SiqueLottie` ticker/freeze bugs, removed double haptics, enforced WCAG AA Light Mode macro & dark-mode accent text contrast, edge-to-edge `SafeArea`, and 48dp touch targets (**1,245 / 1,245 tests passing**, `0` analyzer issues).
- **Slim Split-per-ABI Releases:** Published `app-arm64-v8a-release.apk` (**37.9 MB**), `app-armeabi-v7a-release.apk` (**34.5 MB**), `app-x86_64-release.apk` (**40.6 MB**), and `sha256sum.txt`.

---

## [5.0.3] - 2026-12-25

### 👤 Profile Hub Consolidation & UI Clarity
- **Unified Account & Profile Hub:** Consolidated **Health Connect Sync**, **Cloud Sync**, **Data Export & Diagnostics**, and **Delete Account & Data** under `AccountProfileScreen`; streamlined `MoreScreen` to focus cleanly on App Settings.
- **Signal Over Noise:** Trimmed redundant status pills (`SYNC ACTIVE`, `Connected`, `Idle`, `Synced`, `Preview only`) and verbose strategy metadata lines so primary metrics and actionable controls lead.
- **Live QA & Screenshot Fixes:** Fixed onboarding `Known Burn Override` sync mismatch after Step 7 sign-in, equalized `Live Adaptive State` card heights, removed `CheckinReviewSheet` insight truncation, aligned adherence-neutral challenge labels (`Consistent Logging`), softened Light Mode hero gradients and `Known Burn Override` input, and added `1px` `cardBorder` hairlines to Dark Mode legal dialogs.

### 🍛 Indian Food Intelligence & Catalog v3
- **Popularity-Ranked Default Browse:** Replaced alphabetical empty-query sorting with curated everyday Indian staples boosted by each user's own logging frequency across the full catalog.
- **Best-Match Indian Search Ranking:** Added canonical query-intent boosts (`coffee` → Filter Coffee, `tea` → Masala Chai, etc.) and synthetic variant clone demotion.
- **Fried-Dish Calibration & Context-Aware `0 Oil`:** Calibrated `Chicken 65` (`290 kcal / 19.0g fat`) and `Fried Momos (Veg)` (`285 kcal / 15.5g fat`) in `foods_master.db` with `currentCatalogVersion = 3` macro sync; added explicit `applyZeroOilAirFry` deduction (`-80 kcal / -8.9g fat` per 100g, clamped `>= 0`) when selecting `0 Oil` on deep-fried dishes in `PlateServingSheet`.

### ✨ Motion & Last 5% UX Craft
- **800ms Unified Animation Cooldown:** Added `AppMotion.replayCooldown` so deliberate Dark/Light circular wipes (`SiqueThemeWipeHost`) and tab re-entry entrances (`SiqueEntrance`) replay crisply while rapid spam taps remain instant.
- **Precision Micro-Details:** Added concentric corner radii (`AppRadii.concentricRadius`), corner-anchored origin-aware menus (`showSiqueOriginMenu`), 3-toast floating overlay stack with swipe-to-dismiss and dock clearance, carousel step depth (`SiqueCarouselPageItem`), in-place `NutritionSummaryBanner` energy-split expansion, unified routes, and zero-ripple touch with tactile springs.

### 🛡️ Security, Resilience & Test Coverage
- **Hardened Cloud & Tenant Isolation:** Tightened `firestore.rules`, disabled Firestore offline cache leak across accounts, enforced fail-closed auth & startup error boundaries, and verified mid-week rebalance energy conservation.
- **Expanded Verification:** Added `break-ui`, UX micro-detail, domain classifier, and uncovered flow tests (**1,150 / 1,150 passing**, **80.9% line coverage**).

---

## [5.0.2] - 2026-12-22

### ✨ UI Polish & 102-Fix Remediation Sweep
- **Tactile 3D Card Depth & Layout Polish:** Lifted dark canvas (`#09090B`), added top-lit surface gradients, 2-layer drop shadows, and specular rim highlights to `SiqueTonalCard`; tightened bottom dock pill spacing; centered `+ Log Food` hero CTA; unified meal/hour food rows into grouped cards.
- **Nutrition & Catalog Integrity:** Gated oil/ghee modifier off beverages, fruits, nuts, and Indian sweets; fixed true `4P/4C/9F` macro percentages and canonical `P · C · F` ordering; fixed `100g` gram defaults and `foods_master.db` icon/category consistency (`4,413` foods).
- **Lifecycle & Input Hardening:** Fixed popped-context snackbar calls, added controller disposal guards and decimal-comma normalization with finite bounds, migrated `DateTime.now()` to `clockProvider`, unified `DayNoteSheet`, and added drag-to-dismiss keyboard behavior across input sheets.

---

## [5.0.1] - 2026-12-20

### 🎨 Pure Paper & Obsidian UI & Motion Polish
- Shipped dual-theme Pure Paper & Obsidian palette, spring-based micro-interactions, Lottie micro-celebrations, accessibility contrast fixes, and deep static audit remediation across `lib/` and `test/`.

---

## [4.4.0] - 2026-12-12

### ☁️ Cloud Firestore User Data, Security Rules & Crashlytics
- **Day-Bucketed Cloud Firestore Repository (`users/{uid}/...`):** Added `FirestoreUserRepository`, `FirestoreUserHydrator`, and `CloudSyncController` (`cloud_sync_providers.dart`) with Firestore offline persistence (`Settings(persistenceEnabled: true)`), day-bucketed `daily_logs/{YYYY-MM-DD}` documents (`foodLogs`, `dayComplete`, `dayNote`, `steps`, `stepSource`, `fastingSessions`, `workouts`), and 8 subcollections (`weight_logs`, `body_measurements`, `check_ins`, `weekly_challenges`, `custom_recipes`, `custom_foods`, `repeat_items`, `micro_goals`).
- **Live Write-Through & Multi-Device Hydration:** Wired debounced write-through sync across profile, food logs, weights, macro programs, check-ins, challenges, recipes, workouts, Health Connect sync, notes/repeats, and settings; wired automatic hydration on startup (`checkCurrentUser()`) and `signInWithGoogle()` before emitting `AuthAuthenticated`; added Cloud Sync status row and manual **Sync Now** action to `GoogleAccountCard`.
- **Safe Non-Destructive Sign-Out vs Full Cloud+Auth Deletion:** `signOut()` cancels pending sync timers, wipes local cache/providers/home widget, and terminates/clears Firestore local persistence while preserving Firestore cloud data; `deleteAccount()` re-authenticates via Firebase Auth first, deletes the entire `users/{uid}` Firestore subtree, deletes the Firebase Auth user, and wipes local cache/widget.
- **Firebase Crashlytics & Deployed Rules:** Wired `firebase_crashlytics` (`!kDebugMode`) into `main.dart` global error boundaries and Android Gradle (`com.google.firebase.crashlytics`); created and deployed owner-only `firestore.rules` and `firestore.indexes.json` to `sique-app-harrish`.

---

## [4.3.0] - 2026-12-12

### 🛡️ Wave 1 — Correctness, Firebase Auth, Lifecycle & Release Security
- **P0/P1 Bug Fixes:** Fixed deactivated `BuildContext` navigation in `QuickActionsSheet`, `MicronutrientBreakdownSheet`, and `StrategyScreen`; fixed Check-In V2 `Metabolic Math Breakdown` (`avgCalories14d` & observed trend velocity vs target) and retired V1 `coachingCheckInStatusProvider`; gated `PlateServingSheet` 2.5x Raw multiplier to `< 220 kcal/100g` cooked items; made food log edits atomic via `FoodDao.updateFoodLog`; fixed `addEntry` `iconSvg`, `OilModifierDisplay` slug canonicalization, `'i1.svg'` fallback, Kalman V5 incomplete-day sodium/step state, and spoon/exclusion challenge evaluators.
- **Firebase Auth & Single-User Wipe:** Wired `firebase_core` + `firebase_auth` (`GoogleAuthProvider.credential`, live `currentUser`, `reauthenticateWithCredential` + `user.delete()`), removed Guest Mode, made both `signOut()` and `deleteAccount()` wipe local SQLite + custom foods (`id < 0`) + `barcode_cache` + providers + Android home widget (`clearMacros`), and formatted negative widget remainders adherence-neutrally (`+X kcal over`).
- **Security, Reliability & Android R8:** Added `ProfileDao` `sqlite3_stmt` `try/finally` disposal, guarded `ROLLBACK`s, `mounted` checks across async dialogs, `Isolate.run` backup decoding + custom-food `id < 0` + `appSettings` allowlist + physiological clamping, streamed `OpenFoodFactsService` (`followRedirects = false`), PII-redacted `toString()`, `clockProvider` / local calendar arithmetic, `READ_HEALTH_DATA_HISTORY`, `data_extraction_rules.xml`, `proguard-rules.pro` with R8 enabled, global `FlutterError` / `ErrorWidget.builder` boundaries, and fail-fast SHA-pinned `release.yml`.

### 🧹 Wave 2 — Dead Code Purge & Test Suite Alignment
- Removed **38** dead/retired `lib/` files (legacy 24-step onboarding, `GoalQuestionnaireSheet` + 6 `questionnaire_steps/*` routed to `StrategySetupWizard`, dead fasting/water/V1 Strategy widgets, `GoogleAuthServiceImpl`, `ExpenditureKalmanV4`), moved `MockAuthService` & `MockHealthSyncAdapter` to `test/mocks/`, removed `test/presentation/goldens/failures/`, and migrated clinical Age 18+ / BMI < 18.5 / Kalman V5 / live sheet & `FirebaseAuthRepository` tests.

### 🏗️ Wave 3 — Architecture, Provider Graph & Domain Math Unification
- Split `app_providers.dart` (1,281 → 17 LOC) into 6 scoped provider modules + `ExpenditureSyncService` (zero SQL writes in read-only providers) and split `coaching_engine.dart` (1,349 → 160 LOC) into `MacroAllocationService`, `WeeklyProgramBuilder`, `WeeklyCheckInEngine`, and `WeeklyCheckInHelpers`.
- Extracted `BackupExportRepository` from `DataExportScreen`, moved all synchronous `build()` DB reads into `ui_query_providers.dart`, eliminated `db.rawDb` & `SqliteException` from `lib/presentation/`, and unified `BmrCalculator`, `BaselineTdeeEstimator`, `GoalEtaCalculator`, `RecompositionAnalyzer`, `WhatIfEtaSimulator` (*"Preview only"*), `UnitFormatter`, and `MealType.forHour`.

### 🍛 Wave 4 — Food Catalog v2 & SVG Overhaul (`foods_master.db`)
- Replaced heuristic catalog sync with explicit `bundled_catalog_version = 2` in `app_settings`.
- Soft-hid `1,474` synthetic variant clones (`is_verified = -1`) from search/FTS5 while preserving historical `food_logs.food_id` resolution, seeded **+70** everyday Urban Indian / Street / Indo-Chinese / Middle-Eastern / Gym foods (`4,419` total), normalized `region` tags + added `Street Food` / `Indo-Chinese` filters, upgraded `IndianFoodAliases.resolveAlias` to per-token translation, de-cluttered `SearchFoodResultTile` with staged `2×` badges, and pruned **420** unused SVGs down to **30** mapped icons (`-578 KiB` APK).

### ✨ Wave 5 — Matte Obsidian UI & UX Polish
- Upgraded `SiqueBouncy` (instant `TapUp` callback/haptics, `clock.now()`, `FocusableActionDetector`), migrated all `Apple*` primitives to `Sique*`, removed `cupertino_icons` / `Switch.adaptive` / `🔥` emojis / full-sheet `BackdropFilter`s, enforced `#FAFAFA`/`#09090B` primary CTAs, WCAG AA SnackBar/dialog contrast, `FontFeature.tabularFigures()`, `>= 48dp` tap targets, and goal-aware Energy Balance.
- Fixed Onboarding Step 1 progress (`>= 25%`) + Card 7 `dailyAverageCalories` & Health Connect toggle (`false`), added Undo coverage (`Copy Yesterday`, `WeeklyChallengeCard` Swap/Not-for-me, in-sheet `StagingPlateSheet` decrement-to-zero), locked manual kcal + `MealType` selector in `QuickAddMacrosSheet`, added `10g` gram steppers + tap-to-edit staged items, fixed `BarcodeScannerSheet` (`OilModifier.none` + rescan), added `Sync Now` in `HealthSyncSettingsScreen`, added `×` scrub-clear chip in `MetabolicSeriesChart`, and merged alias search results cleanly.

---

## [4.2.0] - 2026-12-07

### 🧠 Adaptive Strategy Hub V2 & All-Data Weekly Check-In
- **Multi-Signal `CoachingEngine.evaluateWeeklyCheckInV2`**: Aggregates 7d/14d/21d/30d nutrition (macros, fiber, 36 micronutrients), causal trend weight velocity, 6 body circumferences + Navy BF%/WHtR, on-read `workout_sessions` `activeKcal`, `daily_biometrics` steps, fasting, `day_notes`, `repeat_items`, and 14d cooldowns (`CoachingDataAggregator` / `AllDataWeeklySnapshot`).
- **Protein Protection & Rate-Floor Guard (`<= 0.5%/wk`)**: Outside 14d goal-start and post-Diet-Break/Refeed cooldowns, rapid scale loss (`> 1.0%/wk` 14d smoothed trend) softens `weeklyRateOfChangePct` by `0.25%/wk` and derives daily calories directly from the softened rate while stepping up `proteinPreference`. When `weeklyRateOfChangePct <= 0.5`, keeps rate and calories unchanged and surfaces a low-confidence `"Intake and weight trend disagree"` notice.
- **Frozen Check-In Review & Full Revert**: `CheckinReviewSheet` freezes `CheckInRecommendationV2` (and `fnv1a32`-seeded `proposedChallenges`) on open so concurrent background logs cannot mutate committed targets, supports read-only `!isDue` previews and `Manual` rollover/skip CTAs, and `CheckinHistorySheet` adds `"Revert Last Check-In"` with a warning that new-week challenge progress is discarded.

### 📈 Kalman V5: Autonomous Day Classifier, Bayesian Step Prior & Replay CLI
- **Partial-Log Protection & 1-Tap Override**: `DayIntakeClassifier` distinguishes `completeLogged`, `partialLogSuspect`, `intentionalFast`, `wildcardChallengeDay`, and `unlogged`, shielding TDEE from forgotten partial logs while exposing `"N days excluded"` with a 1-tap `"Count as full day"` override (`day_completions[t] = 1`).
- **Bayesian Step-Informed NEAT Prior**: Models step deltas inside `_performTimeUpdate` with automatic 21-day baseline reset on `stepSource` switches, validated via 120-run seeded pure-noise & step-shift simulations and `bin/replay_expenditure.dart` (14d out-of-sample weight prediction MAE/RMSE CLI).

### 🎯 Declarative 57-Template Weekly Challenges & Diet/Allergen Safety
- **Schema v8 & Food Catalog Tagging**: Added `diet_tags`, `allergen_tags`, `tags_verified`, and `is_single_ingredient` to `foods` (`4,349` rows: `1,049` verified, `161` single-ingredient, `3,300` conservative unknown `NULL`, plus seeded ICMR reference foods `Whole Ragi`, `Indian Oil Sardine`, `Indian Mackerel`, `Cane Jaggery`), canonical `dietType` + `UserProfile.allergies` filtering, and `BackupCodec` v8 (`1..8` restore).
- **57-Template Calibrated Generator (`2+1`) & Outcome-First Evaluators**: Replaced `hydrationHero` with 57 declarative templates (`24` `nutrient_gap`, `21` `habit`, `12` `wildcard`) calibrated to 65–80% attainability (`[3, 6]` days), outcome-first passing (`>= 80% RDA OR >= k hint servings`), `800 kcal Spike Day` `[250, 950]` + `day_completions[t] = 1` auto-mark, `"Not for me"` retirement + settings reset, and slot-preserving `Swap`.
- **Minimal 3-Card Strategy Hub & Privacy Cleanup**: Rebuilt Strategy on `SiqueTonalCard`/`AppTheme` tokens (`GoalAndMetabolicHeroCard`, `ProgramAndSplitCard`, `WeeklyChallengeCard` deck, `MetabolicAnalyticsSheet`), added `Rebalance Week` wildcard bonus exclusion, and removed `SLEEP_SESSION` / `READ_SLEEP` + Kalman/Strategy water telemetry.

### ✅ Verification
- `dart format --output=none --set-exit-if-changed .` — **0** formatting diffs (`333` files)
- `flutter analyze --fatal-infos` — **0** warnings/infos
- `flutter test` — **1,013 / 1,013** tests passing (macOS goldens tagged `@Tags(['golden_macos'])`, Linux CI configured with `--exclude-tags golden_macos`)

---

## [4.1.0] - 2026-11-27

### 🛡️ Reliability, Security & Domain Integrity Hardening (Waves 1–5)
- **Encrypted & Atomic Backup Pipeline**: Added authenticated backup validation (`BackupCodec` / `BackupCrypto`), CSV formula-injection escaping (`CsvSanitizer`), transactional SQLite restore with rollback, and post-restore Riverpod provider invalidation across units, food logs, settings, workouts, and challenges.
- **Database, DAO & Validation Safety**: Hardened parameterized queries, foreign/user-scoped isolation, DST-safe calendar arithmetic, single-source `DomainValidator` bounds on targets/weights/portions/custom micro goals, and `wave5_audit_regression_test.dart` coverage.
- **Algorithmic & Sync Correctness**: Hardened `ExpenditureKalmanV4` / `ExpenditureKalmanV5`, `WeightTrendV2`, `CoachingEngine`, `AnthropometricService`, `ChallengeGenerationService`, `HealthConnectSyncAdapter`, `OpenFoodFactsService`, and Android `SiqueMacroWidgetProvider` updates.

### ✨ UI/UX, Apple HIG & WCAG 2.1 AA Overhaul (Waves 1–4)
- **Design Tokens & Accessibility**: Added high-contrast text-role tokens (`activeBlueText`, `errorText`), aligned display typography weights to declared Inter font weights (`w400`–`w700`/`w900`), enforced `>= 44dp` interactive hit targets across chips/buttons/steppers/dock controls, and respected `MediaQuery.disableAnimationsOf(context)` across custom transitions and controls.
- **Dashboard, Charts & Strategy UX**: Added `MMM d` axis labels, Y-axis range bounds, target line labels, persistent touch scrub with `SemanticsService` announcements, ultra-compact (`320x568`) responsive layout fixes (`MetabolicCommandHeader`, `StrategySetupWizard`), confirmation dialogs for destructive resets/swaps (`WaterDialCard`, `FastingClockCard`, `WeeklyChallengeCard`), and unstacked sheet flows.
- **Food Diary, Modals & Biomarkers**: Fixed AM/PM timestamps and intuitive swipe-to-duplicate colors in `TimelineFoodCard`, added keyboard-safe scroll + `SafeArea` + inline validation + safe `StatefulWidget` controller disposal (`_DayNoteDialog`, `_DialogControllerScope`), added close/confirm controls in `BarcodeScannerSheet`, `BatchDiaryToolbar`, `StagingPlateSheet`, and `RecipeBuilderSheet`, and added empty/error states in `NutrientExplorerScreen`.
- **Onboarding, Auth & Export UX**: Persisted Card 2 unit toggles directly to `useImperialUnitsProvider`, fixed step progress math and `GoalQuestionnaireSheet` cancel/preservation semantics (`millet`, `poha_upma`, `heavy`, activity multiplier), surfaced Google Sign-In `AuthLoading`/`AuthError` feedback, and wired Health Connect & export busy-state indicators.

### ✅ Verification
- `dart format --output=none --set-exit-if-changed .` — **0** formatting issues (`291` files)
- `flutter analyze --fatal-infos` — **0** warnings/infos
- `flutter test` — **904 / 904** tests passing (including updated presentation goldens & `wave5_audit_regression_test.dart`)

---

## [4.0.1] - 2026-11-26

### 🔧 Fixes & UX Polish
- **Google Sign-In**: Registered debug and permanent release keystore SHA-1 certificates in Firebase (`sique-app-harrish`), populated `google-services.json` Android/Web OAuth clients, and replaced raw `PlatformException` details with a clean user-facing message.
- **Health Connect Auto-Sync**: Removed manual "Sync Now" buttons across Profile, Health Sync Settings, and Food Log Settings in favor of silent automatic background/app-open sync, and added a 1-line Google Fit → Health Connect setup tip when 0 workouts are detected.
- **Weight Log → Profile Sync**: Invalidated `userProfileProvider` immediately on weight log/delete and Health Connect weight sync so Profile & Targets and macro targets update right away.
- **UI Decluttering & Plain Language**:
  - Removed the AI Describe meal feature and all Gemini API key prompts.
  - Replaced user-facing technical jargon across all screens with clear, human-friendly copy.
  - Decluttered Dashboard (removed extra Water/Fasting strip) and Food Log (removed duplicate sticky macro bar and defaulted empty hourly slots to hidden).
  - Streamlined Strategy into a clean 3-tier layout with a first-run **Start Strategy Setup** prompt and moved secondary controls into a **Program & Goal Settings** sheet.
  - Added canonical **Best Match** ranking and a highlighted hero card with food artwork at the top of Food Search.

---

## [4.0.0] - 2026-11-26

### 🚀 Major Milestone: Sique v4 — Multi-Modal Intelligence, Diary Power-Tools & 36 Biomarkers
Version 4.0.0 introduces multi-modal Kalman V5 expenditure estimation, a redesigned 3-Tier Strategy Command Center, Schema v7 diary power-tools, a 36-biomarker Nutrient Explorer, an expanded 4,345-food catalog, and a native Android Home Screen Macro Widget.

### 🧠 Multi-Modal Strategy & Adaptive Intelligence
- **`ExpenditureKalmanV5`**: Fuses `WorkoutDao` 7d vs 21d training-volume drift ($\beta_{\text{comp}} = 0.60$, $\pm 120$ kcal clamp), heteroscedastic observation noise $R_t \in [0.36, 1.25]$ driven by hydration swings, lag-1 sodium spikes, and $\ge 18\text{h}$ fasts, plus Katch-McArdle + Mifflin-St Jeor BMR blending.
- **3-Band `GoalEtaCalculator`**: Projects `Optimistic`, `Expected`, and `Conservative` goal dates with singularity-guarded Recomp Waist-to-Goal ETA fallback.
- **Mid-Week Rebalancer & What-If Simulator**: Added `CoachingEngine.rebalanceRemainingWeek` and an interactive pace slider inside `CheckinReviewSheet`.
- **3-Tier Strategy Tab**: Refactored `StrategyScreen` around `MetabolicCommandHeader`, `WeeklyChallengesSection`, and `LifestyleTelemetryStrip`.
- **Closed-Loop Challenges V2 (`DeficitMiningV2`)**: 6-table deficit mining with $\ge 75\%$ sparse micronutrient coverage gating, cumulative protein targets, 7-day dot strips, "Foods that fix this", and Swap autonomy.

### ⚡ Diary Power-Tools & Schema v7
- **Database Schema v7 & `BackupCodec` v7**: Added `repeat_items`, `day_notes`, `micro_goals`, `cooked_weight_g` on `custom_recipes`, and 36 seeded `nutrient_definitions`.
- **Logging Speed**: Added inline Math Keyboard (`+ - * /`), Quick-Add Macros, 1-tap Daily Repeat Items (`+ Repeat`), Day Notes, Batch Copy/Move/Delete toolbar, Fasting-Window timeline pills, and Recipe Edit with cooked weight scaling.

### 🔬 36-Biomarker Explorer, Label OCR & 4,345-Food Catalog
- **Nutrient Explorer (`NutrientExplorerScreen`)**: Rolling `7d/14d/30d` averages, coverage transparency, top food contributors, and custom `micro_goals`.
- **Nutrition Label OCR (`NutritionLabelOcrParser`)**: Offline FSSAI/FDA label parser fallback in `BarcodeScannerSheet`.
- **Catalog Expansion**: Compiled `foods_master.db` to **4,345 foods**, **11,933 portion units**, **43,367 micronutrient facts**, and **77 pre-cached barcodes**.

### 📱 Android Home Widget, Two-Way Health Connect & Opt-In AI
- **Android Home Widget (`SiqueMacroWidgetProvider`)**: Live remaining-macros widget synced from today's diary totals.
- **Two-Way Health Connect**: Added Steps & Sleep reading and opt-in Nutrition write-back toggle in `HealthSyncSettingsScreen`.
- **Opt-In Gemini AI Describe**: Added `AiDescribeMealSheet` (user-supplied API key, excluded from backup exports).
- **Verified**: `0` analyzer issues (`--fatal-infos`), `896` passing tests, and signed/release APK verified.

---

## [2.0.0] - 2026-10-25

### 🚀 Major Milestone: Sique Master Remediation & Autonomous Evolution
Version 2.0.0 represents a complete architectural transformation and rebrand into **Sique** (`com.h4rysh.sique`), establishing adherence-neutral metabolic intelligence, 100% on-device data sovereignty, and a production-grade cleanroom engineering standard.

### 🧠 Metabolic & Expenditure Intelligence
- **Joint-State Kalman Expenditure Filter V4 (`ExpenditureKalmanV4`)**:
  - Implemented 2D discrete-time state vector $\mathbf{x}_t = [W_t, E_t]^T$ simultaneously estimating true underlying trend weight ($W_t$ in kg) and daily Total Daily Energy Expenditure ($E_t$ in kcal/day).
  - Thermodynamic conservation matrix with human tissue energy density constant ($7700\text{ kcal/kg}$).
  - Robust Huber-clipped innovation variance ($S = H P H^T + R$) at $3\sigma$ ($k=3.0$), shielding expenditure estimates from biological water fluctuations and measurement noise.
  - 14-day rolling mean intake imputation with process noise augmentation $((0.15 \times \bar{I}_{14})/7700)^2$ for missing logging days.
  - Adaptive regularity guard pausing updates when $>3$ of trailing 7 days lack food records.
  - Frozen legacy V3 baseline in `test/algorithms/legacy_v3_baseline_test.dart` and removed V3 from production code.
  - Verified across 8 canonical Monte Carlo simulation scenarios (100 runs each) in `test/algorithms/expenditure_kalman_simulation_test.dart`.

### 🎯 Coaching Engine & Target Reactivity
- **Instant Target Propagation**: Wired `userProfileProvider` to immediately recompute and persist 7-day macro targets upon modifications to `goalType`, `currentWeightKg`, `targetWeightKg`, `weeklyRateOfChangePct`, or `proteinPreference`.
- **7-Day Dynamic Calorie Shifting**: Added support for *Even Allocation* and *Shifted Workout Days* ($+9\%$ energy surplus on training days, compensated on rest days) while strictly preserving physiological daily calorie floors.
- **Macronutrient Rebalancing**: Standardized calorie math to reconcile protein ($4\text{ kcal/g}$), carbohydrate ($4\text{ kcal/g}$), and dietary fat ($9\text{ kcal/g}$) within integer rounding bounds.

### 📱 User Interface & Onboarding Flow
- **23-Step Modular Onboarding**:
  - Implemented 23 decoupled step screens under `lib/presentation/screens/onboarding/steps/`, each strictly adhering to the $<800$ line maintainability ceiling.
  - Clinical and ethical guardrails: mandatory Age $\ge 18$ validation lock and BMI $\ge 18.5$ aggressive deficit warning.
  - Segmented progress bar, custom Apple-styled tactile cards, and intermediate SQLite auto-save.
- **Direct Numeric Serving Input**:
  - Created `PortionSelectorDialog` with a validated direct numeric `TextFormField` (> 0) alongside tactile steppers across all logging views.
- **SSOT Nutrition Math**:
  - Established `FoodItem.calculateNutrition` as the single source of truth across search, plate sheets, and detail modals.
  - Linear, non-negative scaling for cooking oil modifiers (`lowOil`, `standard`, `halfTsp`, `oneTsp`, `oneTbsp`).
- **Foreground Midnight Rollover**:
  - Added periodic foreground timer in `AppLifecycleSyncObserver` advancing `selectedDateProvider` only when actively viewing today.

### 🔒 Privacy, Security & Data Sovereignty
- **Dedicated Firebase Authentication**:
  - Provisioned dedicated Firebase project `sique-app-harrish` (`com.h4rysh.sique`).
  - Isolated authentication operations behind an abstract `AuthRepository` interface (`FirebaseAuthRepository` for production, `FakeAuthRepository` for testing).
  - Provider-aware re-authentication distinguishing Email/Password and Google OAuth tokens.
  - Provider badges: `Guest Mode` (Warning), `Google Account` (Active Blue), `Email Account` (Success Green).
  - Complete local data wipe on account deletion: `ProfileDao.clearAllData()` wipes user logs and settings, resets `sqlite_sequence`, clears `SharedPreferences`, preserves the food catalog, and reactively invalidates Riverpod caches.
  - Reusable `AuthLegalFooter` providing modal access to Privacy Policy and Medical Disclaimer dialogs.
- **100% On-Device Data Sovereignty**:
  - All dietary logs, body weights, and metabolic states stay strictly in local SQLite. Cloud sync of health data is excluded.

### 🍛 Food Catalog & Full-Text Search
- **500+ Indian Staple Nutrition Catalog**:
  - Compiled 514 verified Indian foods into `assets/data/indian_food_catalog.json` and SQLite database `assets/database/foods_master.db`.
  - 887 authentic regional portion units (*katori*, *roti*, *ladle*, *cups*, *pieces*) with ICMR-NIN IFCT nutritional grounding.
  - High-performance SQLite FTS5 search with prefix matching, operator escaping, and sub-millisecond execution.

### 🗄️ Database Architecture & Migrations
- **Modular Data Access Objects (DAOs)**:
  - Extracted `FoodDao`, `WeightDao`, `ProfileDao`, `WorkoutDao`, `ExpenditureDao`, and `SettingsDao` from monolithic storage classes.
  - Implemented atomic `PRAGMA user_version` migrations, SQLite WAL mode, foreign keys, and `busy_timeout = 5000;`.
  - Replaced silent error swallowing with typed exceptions (`SqliteException`, `FormatException`, `PlatformException`).

### 🛠️ Tooling, Dependencies & CI/CD
- **Dependency Optimization**: Pruned 37 obsolete dependencies (`drift`, `rive`, `uuid`, `http`, etc.).
- **Strict Static Analysis**: Enabled `strict-casts: true` and `strict-raw-types: true` in `analysis_options.yaml`.
- **Automated Testing Suite**: 577 / 577 tests passing with 0 analyzer warnings and clean formatting.
- **GitHub Actions Release Pipeline**: Configured tag-triggered release workflow (`v*`) generating signed release APKs and SHA-256 checksums.

---

## [1.7.0] - 2026-10-20
- Metabolic engine hardening and multi-day sparse weigh-in expenditure distribution.
- Bidirectional weight trend smoothing V2 with dynamic $\Delta t$ scaling.
- Source tracking (`manual` vs `health_connect`) with manual entry protection.

## [1.6.0] - 2026-10-18
- Apple HIG tactile micro-interactions and liquid glass frosted surfaces.
- Concentric radial macro gauges and numerical odometer tweens.

## [1.5.0] - 2026-10-18
- Strategy Coaching Engine with 3 coaching modes and 5 nutritional macro styles.
- Strict 7-day caloric conservation algorithms.
