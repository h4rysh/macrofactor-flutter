# Security Policy

## Supported Versions

We actively maintain and provide security updates for the current major release of **Sique**:

| Version | Supported          |
| ------- | ------------------ |
| 5.1.x   | :white_check_mark: |
| < 5.1.0 | :x:                |

---

## 🔒 Data Sovereignty & Storage Architecture

Sique is designed with a local-first security architecture and optional owner-scoped cloud sync:

1. **Local-First SQLite + Owner-Scoped Cloud Firestore Sync**:
   - All nutritional intake records, body weight readings, and metabolic expenditure state estimations are stored in local SQLite database files on the user's device.
   - When signed in with Google, records are synced to the user's private `users/{uid}` Cloud Firestore subtree protected by strict owner-only security rules (`firestore.rules`). Firestore on-disk caching is disabled so SQLite remains the sole local cache.
   - Release builds report crash diagnostics via Firebase Crashlytics.
2. **Provider-Aware Authentication**:
   - Identity verification is managed via Google Sign-In and Firebase Authentication through an abstract `AuthRepository`.
3. **Complete Cloud & Local Data Wipe**:
   - Executing "Delete Account / Wipe All Data" deletes the user's `users/{uid}` Cloud Firestore subtree, deletes the Firebase Auth account, purges all local SQLite user tables, wipes `SharedPreferences`, clears residual export files and home-widget macros, and invalidates in-memory Riverpod provider state. The bundled food catalog is preserved.

---

## Reporting a Vulnerability

If you discover a security vulnerability or sensitive information disclosure in Sique, please notify the maintainer privately:

- **Email**: `harrishgayathri@gmail.com`
- Please include:
  - Description of the vulnerability and potential attack vector.
  - Minimal reproducible example or steps to reproduce.
  - Affected platform (Android, iOS, etc.) and application version.

We strive to acknowledge receipt of security reports within 48 hours and release patches in an expedited manner. Please refrain from publicly disclosing the issue until a patch has been published.
