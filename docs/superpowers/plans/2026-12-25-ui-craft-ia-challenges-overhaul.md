# UI Craft, IA Deduplication & Diet-Adaptive Challenges Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the P0 `SiqueThemeWipeHost` layout exception found on emulator, upgrade Light Mode to Crisp Ceramic / Porcelain craft across the app, eliminate duplicate navigation homes across Dashboard/Strategy/More, lightly trim Strategy clutter & fix the double-bordered challenge sheet, simplify Expenditure Settings with plain English while keeping the animated curve preview, and overhaul Weekly Challenges to 41 curated diet-adaptive nutrition templates (zero workouts/circumferences/trace-mineral spam, opt-in Extreme Wildcards kept).

**Architecture:** Execute inline on branch `feat/spatial-os-wave-1` (base `f95c51e`) with clean per-task commits, TDD verification on every task, and a fresh whole-branch `pro` code review + full test suite + release APK build at the end.

**Tech Stack:** Flutter 3.47.2 / Dart 3.13.2, `flutter_riverpod`, `sqlite3`, `flutter_test` (zero new dependencies).

## Global Constraints

- Zero new packages in `pubspec.yaml`; zero `Cupertino*` widgets; zero `// ignore:` comments in `lib/`.
- Matte Obsidian dark mode remains untouched; Light Mode gets **Crisp Ceramic / Porcelain** surface craft.
- Preserve SQLite storage values (`'Conservative'`, `'Standard'`, `'Dynamic'` for `expenditure_sensitivity`; keep legacy evaluator branches in `ChallengeRuleEvaluator` intact for any existing challenge rows from prior weeks).
- Do **not** modify `WeightTrendCard`'s empty state (`hasWeight == false`).
- Stage ONLY task-specific files (never stage `.agents/`, `skills-lock.json`, `docs/*AUDIT*`, `coverage/`, desktop generated registrants).
- Do **not** merge into `main` or push to `origin`.

## Review Focus

1. `SiqueThemeWipeHost` inner `Stack` above `MaterialApp` must never throw `AlignmentDirectional.resolve` on live theme switches or circular reveals. *(Pinned by Task 1.)*
2. `SiqueColors.light` token changes must preserve WCAG contrast and clean visual borders across `SiqueTonalCard`, `MoreScreen`, `QuickActionsSheet`, and the floating dock. *(Pinned by Task 2.)*
3. Removing `Log Weight`/`Quick Add` from Dashboard and `Profile & Targets` from More must leave every action reachable via exactly one clear home (`Center + FAB` for logging, `Strategy → ⚙️` for goals/targets, `More` for app/engine preferences). *(Pinned by Task 3.)*
4. Weekly Challenge detail sheet must render a single clean container border (no double-border frame) and Strategy must show zero `WORKOUT`/`REST` badges or `% conf` jargon. *(Pinned by Task 4.)*
5. Plain-English `Adaptation Pace` labels (`Slow` / `Balanced` / `Fast`) must persist the exact legacy SQLite keys (`'Conservative'` / `'Standard'` / `'Dynamic'`). *(Pinned by Task 5.)*
6. Zero workout, circumference, or obscure trace-mineral templates remain in `ChallengeCatalogDefinitions.all`, and all 6 new nutrition/hydration metrics evaluate PASS and FAIL accurately in SQLite. *(Pinned by Task 6.)*

## File Structure

| Task | Files |
|---|---|
| 1 | `lib/presentation/widgets/sique_theme_wipe.dart`, `test/presentation/widgets/sique_circular_reveal_rituals_test.dart` |
| 2 | `lib/presentation/theme/extensions/sique_colors.dart`, `lib/presentation/widgets/sique_tonal_card.dart`, `lib/presentation/screens/more_screen.dart`, `lib/presentation/screens/quick_actions_sheet.dart`, `lib/presentation/screens/scaffold_with_nav_bar.dart`, `test/presentation/widgets/light_mode_ceramic_surface_test.dart` |
| 3 | `lib/presentation/screens/dashboard_screen.dart`, `lib/presentation/screens/more_screen.dart`, `lib/presentation/screens/strategy_screen.dart`, `test/presentation/dashboard_test.dart`, `test/presentation/more_screen_test.dart`, `test/presentation/e2e_user_journey_test.dart`, `test/presentation/navigation_auth_adversarial_stress_test.dart` |
| 4 | `lib/presentation/widgets/strategy/goal_and_metabolic_hero_card.dart`, `lib/presentation/widgets/strategy/seven_day_distribution_chart.dart`, `lib/presentation/screens/strategy_screen.dart`, `lib/presentation/widgets/weekly_challenge_card.dart`, `test/presentation/widgets/strategy_declutter_test.dart` |
| 5 | `lib/presentation/screens/expenditure_settings_screen.dart`, `test/presentation/expenditure_settings_test.dart`, `test/presentation/more_screen_test.dart` |
| 6 | `lib/domain/algorithms/challenge_catalog_definitions.dart`, `lib/domain/algorithms/challenge_habit_calibrator.dart`, `lib/data/local/dao/challenge_rule_evaluator.dart`, `lib/data/local/dao/challenge_habit_wildcard_evaluator.dart`, `test/domain/challenge_catalog_coverage_test.dart`, `test/domain/challenges_v2_verification_test.dart`, `test/domain/challenge_generation_service_test.dart` |

---

### Task 1: P0 `SiqueThemeWipeHost` Directionality Fix
- [ ] Add `textDirection: TextDirection.ltr` and `alignment: Alignment.topLeft` to the inner `Stack` inside `SiqueThemeWipeHost.build` (`lib/presentation/widgets/sique_theme_wipe.dart:218`).
- [ ] Add regression test in `test/presentation/widgets/sique_circular_reveal_rituals_test.dart` asserting `textDirection == TextDirection.ltr` on every `Stack` inside `SiqueThemeWipeHost` mounted above `MaterialApp`.
- [ ] Run format, analyze, and test; commit `fix(motion): add explicit textDirection to SiqueThemeWipeHost inner Stack`.

### Task 2: Crisp Ceramic / Porcelain Light Mode
- [ ] Update `SiqueColors.light` tokens (`#ECEEF2` canvas, `#FFFFFF` card, `#F1F3F7` elevated, `#D2D6DF` border, `#E9ECF2` chip bg, `#CFD4DF` chip border, `#E6F8F9FB` dock bg, `#D2D6DF` dock border, `#10000000` whisper shadow).
- [ ] Update `SiqueTonalCard` Light Mode to 3-stop porcelain gradient, `1.0px` border, bright white top specular rim, and tight contact shadow.
- [ ] Route `MoreScreen._buildInsetGroup`, `QuickActionsSheet` non-hero tiles/rows, and `ScaffoldWithNavBar` dock to match Crisp Ceramic craft in Light Mode.
- [ ] Add `test/presentation/widgets/light_mode_ceramic_surface_test.dart`, verify, and commit `style(ui): upgrade Light Mode to Crisp Ceramic porcelain gradient and crisp outline`.

### Task 3: Role-Based Information Architecture (Single Source of Truth)
- [ ] `DashboardScreen`: single clean full-width primary `+ Log Food` CTA below `MacroGaugeRing` (remove redundant `Log Weight` and `Quick Add` pills).
- [ ] `MoreScreen`: remove duplicate `Profile & Targets` row; rename `Expenditure & Weight Settings` to `Expenditure Settings` (`Starting burn, adaptation pace & steps`).
- [ ] `StrategyScreen`: add prominent `Profile & Targets` row inside `_openStrategySettingsSheet` opening `ProfileTargetsScreen`.
- [ ] Update impacted tests and commit `refactor(ux): unify role-based homes across Dashboard, Strategy, and More`.

### Task 4: Strategy Tab Light Trim, Spacing & Weekly Challenge Sheet Fix
- [ ] `GoalAndMetabolicHeroCard`: remove `$confPct% conf` label on `Adaptive Burn`.
- [ ] `SevenDayDistributionChart`: remove stale `WORKOUT` / `REST` pill and remove `'7-day total matches your weekly goal.'` filler row when `excludedWildcardSavingsKcal <= 0`.
- [ ] `StrategyScreen`: bump section spacing to `18dp` and bottom scroll padding to `120dp`.
- [ ] `WeeklyChallengesSection` / `WeeklyChallengeCard`: add `bool embedded = false`, eliminate double-border outer `Material` wrapper in detail sheet.
- [ ] Add `test/presentation/widgets/strategy_declutter_test.dart`, verify, and commit `style(strategy): trim jargon tags, refine spacing, and fix challenge sheet double border`.

### Task 5: Rethought Expenditure Settings Screen
- [ ] Remove `Live Adaptive State`, `Adherence Neutrality Guarantee`, and water-fluctuation lecture cards.
- [ ] Use `SiqueTonalCard` with plain-English labels: **Starting Daily Burn**, **Adaptation Pace** (**Slow**/`Conservative`, **Balanced**/`Standard`, **Fast**/`Dynamic`) keeping `_SensitivityCurvePainter`, and **Use Daily Step Count**.
- [ ] Update `expenditure_settings_test.dart` & `more_screen_test.dart`, verify, and commit `refactor(settings): simplify Expenditure Settings with plain English and visual pace curve`.

### Task 6: Diet-Adaptive Weekly Challenges Overhaul (41 Curated + Opt-In Extreme Wildcards)
- [ ] Purge workout, circumference, gimmick, and obscure trace-mineral templates from `ChallengeCatalogDefinitions.all`.
- [ ] Keep 11 meaningful nutrient gaps + 16 strong habits + 6 standard wildcards + 2 opt-in Extreme wildcards.
- [ ] Add 6 practical nutrition/hydration templates: `hab_anchor_dinner_protein`, `hab_lighter_dinner`, `hab_daily_hydration`, `hab_zero_liquid_calories`, `wc_protein_morning_early_night`, `wc_hydration_peak_day`.
- [ ] Implement corresponding calibration & SQLite evaluator metrics (preserving legacy evaluator cases for prior-week active rows).
- [ ] Update challenge coverage/verification/generation tests, verify, and commit `feat(challenges): overhaul weekly challenges to 41 diet-adaptive nutrition templates`.
