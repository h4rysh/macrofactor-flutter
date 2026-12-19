---
name: Sique
description: Adherence-neutral Android nutrition coaching with monochrome ink surfaces and a single Vitality Coral-Red signal.
colors:
  vitality-coral-dark: "#FF375F"
  vitality-coral-text-dark: "#FF6482"
  vitality-coral-light: "#C4163C"
  obsidian-canvas: "#000000"
  obsidian-surface: "#1C1C1E"
  obsidian-elevated: "#2C2C2E"
  paper-canvas: "#F2F2F7"
  paper-surface: "#FFFFFF"
  paper-elevated: "#EBEBF0"
  ink-primary-dark: "#FFFFFF"
  ink-secondary-dark: "#A1A1AA"
  ink-muted-dark: "#98989D"
  ink-primary-light: "#000000"
  ink-secondary-light: "#55555A"
  ink-muted-light: "#636368"
  signal-success-dark: "#30D158"
  signal-success-light: "#166534"
  signal-warning-dark: "#FFD60A"
  signal-warning-light: "#92400E"
  signal-error-light: "#B91C1C"
typography:
  display:
    fontFamily: "Inter"
    fontSize: "32px"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.5px"
  headline:
    fontFamily: "Inter"
    fontSize: "24px"
    fontWeight: 700
    lineHeight: 1.3
    letterSpacing: "0px"
  title:
    fontFamily: "Inter"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: 1.4
    letterSpacing: "0px"
  body:
    fontFamily: "Inter"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0.25px"
  label:
    fontFamily: "Inter"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "0.5px"
  numeric-display:
    fontFamily: "Inter"
    fontSize: "36px"
    fontWeight: 700
    lineHeight: 1.2
    letterSpacing: "-0.5px"
    fontFeature: "tnum"
rounded:
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  xxl: "24px"
components:
  button-primary-dark:
    backgroundColor: "{colors.ink-primary-dark}"
    textColor: "{colors.obsidian-canvas}"
    rounded: "{rounded.lg}"
    padding: "12px 20px"
    height: "48px"
  button-primary-light:
    backgroundColor: "{colors.ink-primary-light}"
    textColor: "{colors.paper-surface}"
    rounded: "{rounded.lg}"
    padding: "12px 20px"
    height: "48px"
  button-coral-dark:
    backgroundColor: "{colors.vitality-coral-dark}"
    textColor: "{colors.obsidian-canvas}"
    rounded: "{rounded.lg}"
    padding: "12px 20px"
    height: "48px"
  button-coral-light:
    backgroundColor: "{colors.vitality-coral-light}"
    textColor: "{colors.paper-surface}"
    rounded: "{rounded.lg}"
    padding: "12px 20px"
    height: "48px"
  card-dark:
    backgroundColor: "{colors.obsidian-surface}"
    textColor: "{colors.ink-primary-dark}"
    rounded: "{rounded.lg}"
    padding: "16px"
  card-light:
    backgroundColor: "{colors.paper-surface}"
    textColor: "{colors.ink-primary-light}"
    rounded: "{rounded.lg}"
    padding: "16px"
  chip-default:
    backgroundColor: "{colors.obsidian-elevated}"
    textColor: "{colors.ink-primary-dark}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
  input-field:
    backgroundColor: "{colors.obsidian-elevated}"
    textColor: "{colors.ink-primary-dark}"
    rounded: "{rounded.md}"
    padding: "12px 16px"
---

# Design System: Sique

## Overview

**Creative North Star: "The Precision Instrument"**

Sique treats daily nutrition and metabolic coaching like a calibrated instrument rather than a noisy social tracker. Surfaces stay quiet and monochrome — pure OLED black in Dark Mode and soft grouped paper in Light Mode — so a single Vitality Coral-Red signal and crisp tabular numerals command attention without visual clutter or rainbow macro noise.

Every screen operates on strict restraint: one primary takeaway line, bold scannable metrics, tactile spring feedback, and adherence-neutral language that informs without lecturing. Decoration that does not clarify state, trend, or action is removed.

**Key Characteristics:**
- Monochrome Ink canvases (`#000000` Dark, `#F2F2F7` Light) paired with a single Vitality Coral-Red accent.
- Oversized tabular figures (`Inter`, `tnum`) for zero-jitter calories, weights, and macro deltas.
- Flat tonal elevation with hairline separation in Dark Mode and borderless floating cards in Light Mode.
- Consistent Android Material 3 ergonomics: 48dp touch targets, edge-to-edge safe areas, and predictive Back support.

## Colors

Monochrome neutral surfaces anchor both themes so Vitality Coral-Red acts as a surgical signal for active focus, primary moments, and live metabolic progress.

### Primary
- **Vitality Coral-Red (Dark)** (`#FF375F`): Primary active accent, rings, sparklines, and filled CTA surfaces on OLED dark backgrounds.
- **Vitality Coral Text (Dark)** (`#FF6482`): Accessible small-text coral for labels, links, and `SnackBar` actions on `#1C1C1E` and `#2C2C2E` surfaces (`4.91:1` on `#2C2C2E`).
- **Vitality Coral-Red (Light)** (`#C4163C`): Text-safe deep crimson accent across `#FFFFFF`, `#F2F2F7`, and `#EBEBF0` (`>=5.01:1`).

### Neutral
- **Obsidian Canvas / Surface / Elevated** (`#000000` / `#1C1C1E` / `#2C2C2E`): Dark-mode root canvas, card container, and elevated input/track/chip layer.
- **Paper Canvas / Surface / Elevated** (`#F2F2F7` / `#FFFFFF` / `#EBEBF0`): Light-mode grouped background, floating white card, and elevated input/track/chip layer.
- **Ink Primary / Secondary / Muted (Dark)** (`#FFFFFF` / `#A1A1AA` / `#98989D`): Dark-mode text hierarchy (`>=4.85:1` across dark surfaces).
- **Ink Primary / Secondary / Muted (Light)** (`#000000` / `#55555A` / `#636368`): Light-mode text hierarchy (`>=5.03:1` across light surfaces).

### Semantic Signals
- **Signal Success** (`#30D158` Dark / `#166534` Light): Positive attainment (`>=80%` nutrient goals), accepted check-ins, and verified sync states.
- **Signal Warning** (`#FFD60A` Dark / `#92400E` Light): Cautionary icon/accent markers only (never as a solid background with `textPrimary`).
- **Signal Error (Light)** (`#B91C1C`): Validation errors and destructive confirmations on light surfaces (Dark Mode uses `#FF6482`).

### Named Rules
**The Single-Signal Rule.** Reserve Vitality Coral-Red for active state, live progress, and high-value primary moments — never scatter competing rainbow colors across macros or chrome.

**The Elevated Coral Rule.** On dark elevated surfaces (`#2C2C2E`) or translucent coral tints, always render small text, links, and `SnackBar` actions in Vitality Coral Text (`#FF6482`), never `#FF375F` (`3.96:1` fails AA).

**The Ink-on-Coral Rule.** Always pair filled Vitality Coral-Red CTAs with `sc.buttonText` — pure black (`#000000`, `5.96:1`) on Dark `#FF375F` and pure white (`#FFFFFF`, `5.95:1`) on Light `#C4163C`.

## Typography

**Display / Body / Numeric Font:** `Inter` (bundled locally in `assets/fonts/Inter-*.ttf`: weights `400`, `500`, `600`, `700`, `900`). Note: avoid `FontWeight.w800` until an ExtraBold asset is bundled; use `700` (Bold) or `900` (Black) for deterministic rendering.

### Hierarchy
- **Numeric Display** (`700`, `36px`, `1.2` line-height, `-0.5px` tracking, `tnum`): Hero calorie readouts and primary check-in deltas.
- **Display** (`700`, `32px`, `1.25` line-height, `-0.5px` tracking): Welcome and splash headlines.
- **Headline** (`700`, `24px`, `1.3` line-height, `0px` tracking): Screen titles and major card headers.
- **Title** (`600`, `18px`, `1.4` line-height, `0px` tracking): Card titles, modal headers, and dialog headings.
- **Body** (`400`, `14px`, `1.5` line-height, `0.25px` tracking): Standard descriptions, subtexts, and form inputs.
- **Label** (`600`, `12px`, `1.25` line-height, `0.5px` tracking): Chips, tags, compact metadata, and nav labels (`11px` absolute minimum floor; never `9px`/`10px`).

## Layout

Built on a strict 4/8dp spacing rhythm (`4`, `8`, `12`, `16`, `20`, `24`) with `16px` standard horizontal screen gutters and card padding. Bottom sheets cap at `640px` width on tablets and `88%` of available viewport height (accounting for soft-keyboard insets) so headers never collide with the status bar.

Canonical macro display order across Dashboard, Food Log, and Strategy is **`Protein · Carbs · Fat`**. All scrollable tab bodies clear both system safe areas and the floating bottom navigation dock.

## Elevation & Depth

Sique uses flat tonal layering rather than heavy Material drop shadows.
- **Light Mode:** Borderless crisp white cards (`#FFFFFF`) float over the grouped paper canvas (`#F2F2F7`) with an ultra-subtle ambient shadow (`0 2px 8px rgba(0, 0, 0, 0.04)`).
- **Dark Mode:** Elevated obsidian cards (`#1C1C1E`) sit on pure OLED black (`#000000`) framed by a delicate hairline border (`rgba(255, 255, 255, 0.12)`).
- **Tracks & Dividers:** Always use `cardElevated` (`#2C2C2E` Dark / `#EBEBF0` Light) for unfilled progress tracks and bar backgrounds — never call `.withValues(alpha:)` on translucent `cardBorder`.

## Shapes

- **Small (`8px` radius):** Micro tags, badges, and inline status pills.
- **Medium (`12px` radius):** Form inputs, segmented controls, and compact action tiles.
- **Large (`16px` radius):** Standard content cards, dialogs, and primary buttons.
- **Extra Large (`20px` radius):** Bottom sheet top corners and hero modal containers.
- **Pill (`999px` radius):** Filter chips, date pills, and primary rounded CTAs.

## Components

- **Primary Button (Monochrome):** Solid ink button (`#FFFFFF` / `#000000`) for primary screen flows and continuation. Rounded corners (`16px` radius), minimum `48px` height, `12px 20px` padding, bold label; disabled state drops to `cardElevated` with `textMuted`.
- **Vitality Coral CTA:** Reserved for high-impact conversion or setup moments (`Start Strategy Setup`, `Accept Check-In`). Filled `#FF375F` (Dark) / `#C4163C` (Light) with `sc.buttonText` ink (`#000000` / `#FFFFFF`), `48px` minimum height.
- **Tonal Card:** Flat content module with `16px` radius and `16px` internal padding (`#1C1C1E` with hairline border in Dark; `#FFFFFF` floating in Light).
- **Chip / Filter Pill:** Pill-shaped (`999px` radius) selection control with `4px 12px` padding and `44–48px` accessible tap target. Tinted selected states must pair with `activeBlueText` (`#FF6482` Dark / `#C4163C` Light) or `showCheckmark: false`.
- **Input Field:** Filled elevated surface (`#2C2C2E` Dark / `#EBEBF0` Light), `12px` radius, `12px 16px` padding, `1.5px` coral focus ring, and inline `errorText` feedback.
- **Navigation Dock:** Floating frosted bottom bar (`4` tabs + center `+` primary action) respecting system gesture insets and exposing accessible tap actions on every item.

## Do's and Don'ts

### Do:
- **Do** use `sc.buttonText` on every filled Vitality Coral-Red button (`#000000` Dark, `#FFFFFF` Light).
- **Do** use `#FF6482` (`activeBlueText`) for small coral text, links, and `SnackBar` actions on dark `#2C2C2E` surfaces.
- **Do** apply `FontFeature.tabularFigures()` (`tnum`) to all numeric readouts, deltas, macros, and timers.
- **Do** keep `Protein · Carbs · Fat` column order identical across Dashboard, Food Log, and Strategy.
- **Do** constrain every modal bottom sheet to `maxWidth: 640`, `SafeArea(top: false)`, and keyboard-aware `maxHeight`.
- **Do** honor `MediaQuery.disableAnimationsOf(context)` in every custom animation and transition.

### Don't:
- **Don't** use `#FF375F` for small text on `#2C2C2E` (`3.96:1` fails WCAG AA).
- **Don't** hardcode `Colors.white`, `Colors.black`, or raw `Color(0x...)` hex values inside screens or widgets.
- **Don't** put `excludeSemantics: true` around an interactive widget without forwarding `onTap`/`onLongPress`.
- **Don't** call `.withValues(alpha:)` on translucent `cardBorder` for progress tracks or dividers.
- **Don't** render disabled buttons using low-alpha coral with `buttonForeground` ink (~`1.6:1` unreadable).
- **Don't** ship micro-badges smaller than `11px`, raw enum/slug text (like `POHA_UPMA`), or em-dash + arrow CTAs (`— 2 min →`).
