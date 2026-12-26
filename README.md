# Sique

<div align="center">

**Adaptive Metabolic Intelligence & Local-First Nutrition Engine**

[![CI](https://github.com/h4rysh/sique/actions/workflows/ci.yml/badge.svg)](https://github.com/h4rysh/sique/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/h4rysh/sique?style=flat-square&color=C4163C&label=Release)](https://github.com/h4rysh/sique/releases/latest)
![Flutter](https://img.shields.io/badge/Flutter-3.47+-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.7+-0175C2?style=flat-square&logo=dart&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-1%2C255%20Passing-2EA44F?style=flat-square)
![Analysis](https://img.shields.io/badge/Analysis-0%20Issues-2EA44F?style=flat-square)
![SQLite](https://img.shields.io/badge/SQLite-v10%20WAL%20%2B%20FTS5-003B57?style=flat-square&logo=sqlite&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-555555?style=flat-square)

<br/>

Sique is an adherence-neutral nutritional coaching and metabolic expenditure app built with Flutter, Riverpod 2, SQLite WAL/FTS5, and native Android `SoundPool` & `VibrationEffect` engines. It models your true daily energy expenditure without guilt, red warning banners, or punitive adjustments.

<br/>

[**Download v5.1.2 APK (38.0 MB)**](https://github.com/h4rysh/sique/releases/latest) · [**Documentation**](docs/README.md) · [**Algorithms**](docs/ALGORITHMS.md) · [**Architecture**](docs/ARCHITECTURE.md) · [**Design System**](DESIGN.md) · [**Privacy**](docs/PRIVACY.md) · [**Changelog**](CHANGELOG.md)

</div>

---

## App Showcase

<div align="center">

| Dashboard (Obsidian Dark) | Dashboard (Ceramic Light) | Strategy (Obsidian Dark) | Strategy (Ceramic Light) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/dashboard_dark.png" width="200" alt="Sique Dashboard Dark Mode"/> | <img src="docs/screenshots/dashboard_light.png" width="200" alt="Sique Dashboard Light Mode"/> | <img src="docs/screenshots/strategy_dark.png" width="200" alt="Sique Strategy Dark Mode"/> | <img src="docs/screenshots/strategy_light.png" width="200" alt="Sique Strategy Light Mode"/> |

</div>

---

## Highlights

| Capability | Implementation |
|---|---|
| **Metabolic Intelligence** | **`ExpenditureKalmanV5`** — 2D joint-state Kalman filter estimating true weight and daily TDEE with Huber `3σ` outlier clipping, autonomous day classification, Bayesian step prior, and 14-day rolling mean imputation. |
| **Weight Trend Smoothing** | **`WeightTrendV2`** — Dual-pass causal + zero-phase EWMA smoothing with dynamic `Δt` scaling and median absolute deviation (MAD) biological noise envelope. |
| **Spatial OS Motion & Dual Theme** | **Matte Obsidian Dark** & **Crisp Ceramic Light** themes with 3D sheet depth host (`SiqueSheetDepthHost`), fluid `SiquePageRoute.spatialRise` Food Search glide with frame-0 preloaded browse, container-morph transitions, circular theme/onboarding/check-in reveals, WCAG AA contrast, and 48dp touch targets. |
| **Native Sound & Haptics** | **Zero-dependency Android engines** — HAL-calibrated `SiqueHapticEngine.kt` (API 33+ `USAGE_TOUCH`, `SiqueHapticSplashFactory` across Material buttons, `Haptic Feedback` toggle) + silence-first, whisper-quiet `SiqueSoundEngine.kt` (`SoundPool`, 16 × 48 kHz CC0 foley & RBJ modal WAVs with `>6 kHz < 3%`, tiered gain + media-volume compensation + BT A2DP detent guard) + atomic `AppFeedback.playPair`. |
| **Indian & Global Food Catalog** | **4,413 curated foods** (`foods_master.db`) with offline SQLite FTS5 BM25 search, vernacular alias translation, regional portion units (*katori*, *roti*, *ladle*, grams), context-aware oil/ghee & air-fry modifiers, 36 micronutrients, and offline barcode caching. |
| **Adaptive Coaching & Challenges** | **7-card clinical onboarding** (Age ≥ 18 & BMI ≥ 18.5 guardrails), energy-conserving 7-day Even vs. Shifted macro targets, frozen weekly check-ins with full revert, and **41 diet-adaptive weekly challenge templates**. |
| **Local-First Sovereignty** | **SQLite v10 WAL** as single source of truth, optional owner-scoped Cloud Firestore sync protected by strict `firestore.rules`, AES-GCM encrypted backups, and one-tap complete cloud + local erasure. |
| **Ecosystem Integrations** | **Google Health Connect** two-way sync (parallelized step aggregation, incremental 3–14d pull-to-refresh with timeout guards, and manual-entry conflict protection) and a native Android **home-screen macro widget**. |

---

## System Architecture

Sique follows **Clean Architecture** with unidirectional data flow orchestrated by **Flutter Riverpod 2**:

```mermaid
graph TD
    subgraph Presentation ["Presentation Layer (Flutter + Riverpod 2)"]
        Screens["Screens & Modals"]
        Motion["Spatial OS Motion & Dual-Theme Design System"]
        Feedback["AppFeedback, AppSounds & AppHaptics"]
        Providers["Scoped StateNotifiers & Query Providers"]
    end

    subgraph Domain ["Domain Layer (Pure Dart)"]
        Kalman["ExpenditureKalmanV5"]
        Trend["WeightTrendV2"]
        Coach["CoachingEngine & MacroAllocationService"]
        Challenges["Diet-Adaptive Weekly Challenges (41 Templates)"]
        Ranker["FoodSearchRanker & Nutrition Math"]
    end

    subgraph Data ["Data Layer (Local-First + Cloud)"]
        SQLite[("SQLite v10 (WAL + FTS5)")]
        DAOs["Modular DAOs (Food, Weight, Profile, Challenges, Water, Fasting...)"]
        Firestore["FirestoreUserRepository (Owner-Scoped, Cache Disabled)"]
        Backup["BackupExportRepository (AES-GCM)"]
        HC["HealthConnectSyncAdapter"]
    end

    subgraph Android ["Native Android Host (Kotlin)"]
        SoundPool["SiqueSoundEngine.kt (SoundPool, 48 kHz)"]
        Haptics["SiqueHapticEngine.kt (VibrationEffect.Composition)"]
        Widget["SiqueMacroWidgetProvider.kt"]
    end

    Screens --> Providers
    Screens --> Motion
    Screens --> Feedback
    Providers --> Domain
    Providers --> Data
    DAOs --> SQLite
    Firestore --> DAOs
    Backup --> DAOs
    HC --> DAOs
    Feedback --> SoundPool
    Feedback --> Haptics
    Providers --> Widget
```

---

## Core Science: Adherence-Neutral Nutrition

Traditional diet apps punish users with red warning banners or arbitrary calorie penalties when daily intake fluctuates. **Sique rejects punitive tracking.** Human metabolism follows energy conservation:

$$\Delta \text{Energy Stored} = \text{Energy Intake} - \text{Energy Expenditure}$$

- **`ExpenditureKalmanV5`** (`lib/domain/algorithms/expenditure_kalman_v5.dart`) tracks true body weight and TDEE jointly, clipping acute sodium/glycogen water spikes at `3σ`, shielding expenditure from suspect partial logs, and pausing updates during extended logging gaps.
- **`WeightTrendV2`** (`lib/domain/algorithms/weight_trend_v2.dart`) separates real tissue change from ±2.5 kg daily fluid noise using dynamic-interval dual-pass EWMA smoothing and MAD envelopes.
- **Strict 7-Day Energy Conservation** — whether you pick Even or Training-Shifted targets across Balanced, Low Fat, Low Carb, Keto, or High Protein styles, the weekly calorie sum always equals `7 × dailyAverageCalories` inside physiological safety floors.

Full mathematical derivations and simulation proofs live in [**docs/ALGORITHMS.md**](docs/ALGORITHMS.md).

---

## Precision Tactile Sound & Haptics

Sique pairs every tactile gesture with restrained, Swiss-watch audio and haptic cues — with **zero new pub dependencies**:

- **12 bespoke 48 kHz WAV cues (`105.8 KB` total)** generated reproducibly by [`tool/generate_sounds.py`](tool/generate_sounds.py) using unified C-pentatonic tuning, IEC 61672 A-weighted loudness calibration (`7.34 dB` phone-speaker spread), missing-fundamental harmonics for micro-speaker audibility, and post-window DC blocking.
- **`SiqueSoundEngine.kt`** uses Android `SoundPool` (`USAGE_MEDIA` + `CONTENT_TYPE_SONIFICATION`) with 6-voice polyphony, priority tiers, monophonic voice-stealing, **zero audio-focus hijack** (music & podcasts keep playing), and automatic muting for **Silent, Vibrate, DND (`INTERRUPTION_FILTER_PRIORITY` / `NONE` / `ALARMS`), active calls, and TalkBack**.
- **`SiqueHapticEngine.kt`** caches `Vibrator` and hardware primitive capabilities once on first use, caches `HAPTIC_FEEDBACK_ENABLED` for 250ms, and falls back to `DEFAULT_AMPLITUDE` durations on budget ERM motors.

---

## Getting Started

### Prerequisites
- **Flutter SDK** `^3.47.0`
- **Dart SDK** `^3.7.0`
- **Java** JDK 17 or 21
- **Android SDK** API Level 34+ (`minSdk 26`)

### Local Setup
```bash
git clone https://github.com/h4rysh/sique.git
cd sique

# Copy the placeholder Google Services config for local debug builds
cp android/app/google-services.json.example android/app/src/debug/google-services.json

flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
flutter run
```

### Slim Release Builds
```bash
# Recommended per-ABI APKs (~37.9 MB arm64-v8a)
flutter build apk --release --split-per-abi

# Signed Play Store App Bundle
flutter build appbundle --release
```

Prebuilt signed APKs and SHA-256 checksums are published on the [**Releases page**](https://github.com/h4rysh/sique/releases/latest):

| File | ABI | Size | Notes |
|---|---|---|---|
| `app-arm64-v8a-release.apk` | `arm64-v8a` | **37.9 MB** | Recommended for modern Android phones |
| `app-armeabi-v7a-release.apk` | `armeabi-v7a` | **34.5 MB** | Older 32-bit Android devices |
| `app-x86_64-release.apk` | `x86_64` | **40.6 MB** | Emulators & x86_64 devices |

---

## Testing & Verification

Sique ships with **1,245 passing automated tests** covering:
- **Algorithmic benchmarks:** 8 Monte Carlo scenarios for Kalman expenditure convergence, water shocks, sparse weigh-ins, missing intake imputation, and strict temporal causality.
- **Database & sync resilience:** SQLite v10 migrations, FTS5 search & alias ranking, catalog upgrades, multi-tenant scoping, tombstone conflict resolution, and AES-GCM backup encryption.
- **UI, motion & accessibility:** Spatial OS motion primitives, reduced-motion guards, `AppSounds` priority/cooldown arbiter, WCAG AA contrast verification, golden baselines, and end-to-end user journeys.

```bash
flutter test --reporter=compact
flutter test test/algorithms/expenditure_kalman_simulation_test.dart
flutter test test/presentation/app_sounds_test.dart
```

---

## Repository Layout

```
├── android/app/src/main/
│   ├── kotlin/com/h4rysh/sique/   # MainActivity, SiqueSoundEngine, SiqueHapticEngine, MacroWidget
│   └── res/raw/                   # 12 × 48 kHz studio WAV sound assets (105.8 KB)
├── assets/
│   ├── database/foods_master.db   # 4,413 Indian & global foods (SQLite + FTS5)
│   ├── foods/                     # 30 mapped SVG food category icons
│   ├── fonts/                     # Bundled Inter font family
│   └── lottie/                    # Pure-Dart Lottie micro-celebrations
├── docs/                          # Core specs, guides, README index & archive/
├── lib/
│   ├── data/                      # AppDatabase, migrations, DAOs, Firestore, backups, Health Connect
│   ├── domain/                    # Pure Dart algorithms, nutrition math, models, repository contracts
│   └── presentation/              # Dual-theme system, Spatial OS motion, Riverpod providers, screens
├── tool/generate_sounds.py        # Reproducible Python stdlib DSP sound generator
├── firestore.rules                # Strict owner-only Cloud Firestore security rules
└── test/                          # 1,245 unit, widget, golden, simulation & stress tests
```

---

## Documentation & Community

- **Documentation Hub:** [docs/README.md](docs/README.md)
- **Design System:** [DESIGN.md](DESIGN.md) · **Product Principles:** [PRODUCT.md](PRODUCT.md)
- **Release History:** [CHANGELOG.md](CHANGELOG.md)
- **Contributing:** [CONTRIBUTING.md](CONTRIBUTING.md) · **Code of Conduct:** [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) · **Security:** [SECURITY.md](SECURITY.md)
- **License:** [MIT License](LICENSE)
