# Privacy & Data Sovereignty Policy

**Sique** is designed around a local-first architecture with optional owner-scoped cloud sync for signed-in users.

## 1. Local-First SQLite Storage & Owner-Scoped Cloud Sync
- **Food Logs & Nutrition**: All meal logs, portion sizes, customized recipes, and nutritional aggregations are stored in your device's local SQLite database for offline access.
- **Scale Weight Logs & History**: Body weight readings (manual and synchronized from Google Health Connect) are stored locally in SQLite.
- **Expenditure History & Metabolic State**: Kalman filter states, trend weights, and daily expenditure estimates are computed on-device and stored locally in SQLite.
- **Owner-Scoped Cloud Firestore Sync**: When you sign in with Google, your records sync to your private `users/{uid}` Cloud Firestore subtree protected by strict owner-only security rules (`firestore.rules`) so you can back up and restore across devices. Firestore on-disk persistence is disabled so SQLite remains the sole local cache.
- **Crash Diagnostics**: Release builds report crash diagnostics via Firebase Crashlytics to improve stability. We do not sell or monetize your personal health or nutrition data.

## 2. Authentication & Account Credentials
- Authentication is handled through Firebase Authentication and Google OAuth.
- Account identity metadata (user ID, email address, display name) is used solely to authenticate your session and isolate your `users/{uid}` cloud subtree.

## 3. Google Health Connect Integration
- When granted permission by the user, Sique interacts with Android Health Connect locally to read **exercise/workout sessions**, **smart scale body weight readings**, and **daily steps**.
- Sique does **not** request permission for or read **sleep** data from Health Connect.
- Sique does not write to external health platforms unless you explicitly enable optional nutrition summary write-back (`WRITE_NUTRITION`).

## 4. Data Export & Deletion
- **Data Export**: Users can export their entire local database to encrypted (`.sique.enc`) or plaintext JSON and CSV files at any time via the Settings & Data Management screen.
- **Local & Cloud Data Erasure**: Users can permanently delete their account and wipe all cloud (`users/{uid}`) and local database tables, cached preferences, residual export files, and home-widget macros directly from Settings (with provider-aware re-authentication to prevent accidental loss).
