# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Health-conscious Android users tracking daily nutrition and body weight — spanning Indian regional meals and global diets — who want accurate, non-judgmental calorie and macro targets without red-alert guilt or calorie-shaming.

## Product Purpose

Sique is an adherence-neutral metabolic coaching app that adapts weekly calorie and macro targets from real food logs and smoothed scale weight trends using a Kalman expenditure model. Success means users stay consistent with logging and weekly check-ins without feeling penalized for high-calorie days.

## Positioning

Local-first SQLite privacy paired with a verified Indian (ICMR-NIN IFCT 2017) and global food catalog, Kalman-adaptive TDEE coaching, and personalized weekly micro-challenges — engineered natively for Android Material 3 and Google Health Connect.

## Operating Context

Daily mobile food logging (timeline, search, barcode scan, nutrition-label OCR, recipes, quick-add), morning scale weight check-ins, weekly Strategy check-in reviews, and background Health Connect workout and weight sync.

## Capabilities and Constraints

- Flutter / Dart Android application (`com.h4rysh.sique`, package version `5.0.0+46`, v5.1 UI redesign).
- Local-first SQLite v8 persistence with optional Google Sign-In, Firestore cloud sync, and encrypted backup/restore.
- Google Health Connect read integration for workouts and scale weight.
- Zero hardcoded secrets and zero `// ignore` analyzer suppressions in `lib/`.
- Native Android ergonomics: `>=48dp` touch targets, edge-to-edge safe areas, and predictive Back (`PopScope`) across multi-step flows.

## Brand Commitments

- **Name:** Sique
- **Voice:** Calm, adherence-neutral, plain consumer language. No shaming, no streaks-guilt messaging, and no internal Bayesian/engineering jargon on primary screens.
- **Asset:** Existing `SiqueLogoMark` (`lib/presentation/widgets/sique_logo_mark.dart`) and bundled `Inter` typeface (`assets/fonts/Inter-*.ttf`).

## Evidence on Hand

- 1,069 passing automated unit/widget/integration tests and refreshed real-icon golden previews under `test/presentation/goldens/`.
- Technical and UX documentation: `docs/UI_UX_AUDIT.md`, `docs/PRIVACY.md`, `docs/ALGORITHMS.md`, `docs/ARCHITECTURE.md`, and `docs/TEXT_SCALING.md`.
- No published user testimonials, ratings, or press quotes exist — never fabricate them.

## Product Principles

1. **Adherence-neutral coaching over guilt** — Report data calmly without red warnings or shaming missed targets.
2. **Precision numbers over verbose prose** — Lead with clear, scannable tabular metrics and a single crisp takeaway line.
3. **Local-first privacy & user control** — Keep user nutrition data on-device by default with transparent sync and export controls.
4. **Native Android ergonomics** — Meet 48dp touch targets, edge-to-edge insets, predictive Back, and Health Connect conventions.
5. **Calm resilience at every edge** — Maintain legibility across light/dark modes, 320px narrow screens, and up to 2.0x text scaling.

## Accessibility & Inclusion

- WCAG 2.1 AA contrast (`>=4.5:1` for normal text, `>=3.0:1` for large text and UI components) in both Light and Dark appearances.
- TalkBack labels, roles, and selected/disabled states on every interactive control without pruning tap actions.
- Touch targets `>=48dp` on Android (`>=44pt` baseline across shared widgets).
- Full `MediaQuery.disableAnimationsOf(context)` reduced-motion parity.
- Dynamic Type scaling up to `2.0x` without clipped labels or `RenderFlex` overflows.
