# Sique v4.4.0 — Cloud Firestore User Data, Security Rules & Crashlytics Design

> **Baseline:** `main` @ `a43d076` (`v4.3.0+44`)  
> **Date:** 2026-12-12  

---

## 1. Intent & Goals
Complete Sique's Firebase transition on top of `v4.3.0`'s modular architecture:
1. **Cloud Firestore User Persistence & Offline Cache:** Persist all user data under `users/{uid}/...` with Firestore's built-in offline persistence so food logs, weights, profile, programs, check-ins, workouts, steps, recipes, and challenges survive sign-out and device switches seamlessly.
2. **Read-Only SQLite Food Catalog:** Keep `foods_master.db` strictly for the 4,419-row food catalog, FTS5 search, 36 micronutrients, and `barcode_cache`. Keep an in-sync local cache hydrated on sign-in so Kalman V5, Check-In V2, and Riverpod selectors execute at 0ms synchronous latency.
3. **Zero Legacy SQLite Migration:** No existing production users — clean cut to Firestore.
4. **Firebase Crashlytics & Strict Security Rules:** Wire `firebase_crashlytics` into `lib/main.dart` global error boundaries and Android Gradle; add strict `firestore.rules` (owner-only `request.auth.uid == uid`, deny-all default) and `firestore.indexes.json`.
5. **Non-Destructive Cloud Sign-Out vs Full Cloud+Auth Deletion:**
   - `signOut()`: clears local cache, Riverpod providers, Android home widget (`clearMacros`), and `FirebaseFirestore.instance.clearPersistence()`, while **preserving** the user's cloud data in Firestore, then routes to `WelcomeScreen`.
   - `deleteAccount()`: deletes all subcollections + root `users/{uid}` document in Firestore, wipes local cache/widget/providers, re-authenticates & deletes the Firebase Auth user, and routes to `WelcomeScreen`.

---

## 2. Day-Bucketed Firestore Schema (`users/{uid}/...`)

- **`users/{uid}`** (Root Document):
  - `profile` (serialized `UserProfile.toMap()`)
  - `settings` (allowlisted user settings map)
  - `activeProgram` (`WeeklyMacroProgram.toJson()`)
  - `onboardingCompleted` (`bool`)
  - `updatedAt` (server timestamp / ISO-8601)
- **`users/{uid}/daily_logs/{YYYY-MM-DD}`** (Day-Bucketed Document — 5–10x fewer reads for Kalman V5 & Check-In V2):
  - `date` (`YYYY-MM-DD`)
  - `foodLogs` (`List<Map<String, dynamic>>`)
  - `dayComplete` (`bool?`)
  - `dayNote` (`String?`)
  - `steps` (`int?`), `stepSource` (`String?`)
  - `fastingSessions` (`List<Map<String, dynamic>>`)
  - `workouts` (`List<Map<String, dynamic>>`)
  - `updatedAt`
- **Dedicated Subcollections under `users/{uid}/`:**
  - `weight_logs/{YYYY-MM-DD}`
  - `body_measurements/{id}`
  - `check_ins/{id}`
  - `weekly_challenges/{id}`
  - `custom_recipes/{id}`
  - `custom_foods/{id}`
  - `repeat_items/{id}`
  - `micro_goals/{id}`

---

## 3. Architecture & Waves
- **Wave 1:** `firebase_crashlytics` Gradle plugin + `main.dart` fatal/async error reporting, `firestore.rules`, `firestore.indexes.json`, `firebase.json`, ProGuard keep rules, and optional CLI rule deployment.
- **Wave 2:** `UserCloudRepository` (`FirestoreUserRepository` + `NoopUserCloudRepository`), `cloudSyncStateProvider` / `CloudSyncController`, hydration on sign-in, write-through hooks across all notifiers, non-destructive `signOut()` cloud preservation + `GoogleAccountCard` copy update, full `deleteAccount()` Firestore subtree wipe, Cloud Sync status UI + `"Sync Now"` in `AccountProfileScreen`, and unit/widget tests.
- **Release (`v4.4.0+45`):** Full `dart format`, `flutter analyze --fatal-infos`, `flutter test --exclude-tags golden_macos`, `flutter build apk --release`, parallel code + security review, merge to `main`, tag `v4.4.0`, and push.
