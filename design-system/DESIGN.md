<!-- gitfri-design-system: gitfri keeps this file in step with the project's styles. Edit the rules in gitfri (Theme → Design system), or delete this line to make the file yours. -->
# Final Table

The design system for this project. Use it for every screen, page and component: the styles below by name, the components where they fit, and the rules. Don't invent new colours, sizes, fonts or shadows; if something is missing, say so instead.

## Rules

Source of truth is the Flutter code in `lib/design_system/` (`AppColors`, `AppTypography`, `AppSpacing`, `AppDecorations`, components in `lib/design_system/components/`). These gitfri styles mirror it 1:1. If a value changes in Dart, change it here too.

### Theme
- Dark only ("Modern Dark"). Screens sit on `color.bg.primary` (#0C0C0C). Never use the legacy purple `PokerFriendTheme`.
- Brand accent is green `color.accent.primary` (#A3FF78). Use it for the primary action, the active/selected state and small highlights. Do not fill large areas with it.
- Teal #62E3BC is legacy brand colour: only for soft glows and background gradients.

### Colour roles
- Cards and inputs: `color.bg.surface`. Raised controls and icon tiles: `color.bg.elevated`.
- Text: white `color.text.primary`, secondary `color.text.secondary`. Text on white or on green: `color.text.inverse`.
- Outlines of unselected options: `color.border.strong`, 1px. Selected: `color.accent.primary` 1.5–2px + `color.accent.primary-tint` fill.
- Money: profit `color.money.profit`, loss `color.money.loss`. Never show profit/loss in the brand green.
- Red suits on white card faces: `color.card.face-red` (not accent.danger — fails contrast).
- Destructive actions: `color.accent.danger`.

### Typography
- IBM Plex Sans for all UI text. Roboto Mono for numbers, amounts, stacks, percentages, chart labels. Familjen Grotesk ONLY for the bankroll amount.
- Section headers: `section-header`, uppercase, lime green.
- Smallest size on content screens is 12px (`caption`, `data-mono-sm`).
- Use the named styles; no one-off sizes.

### Shape and spacing
- Spacing scale 4/8/12/16/20/24/32/40/48/64 (`spacing.*`). Screen side padding 24.
- Radius: chips 8, cards 12, info cards 16, dialogs and mode cards 24, buttons and pills 999.
- Glass cards: background blur 45, white 10% hairline border, semi-transparent fill.

### Components (reuse before building new)
- Buttons: `AppButton` / `PrimaryPillButton` (pill, radius 999), `OutlinedPillButton`, `DestructivePillButton`, `GlassyIconButton`, `BackButtonCircle`.
- Cards: `GlassyCard`, `InfoCard`. Lists: `StatListRow`, `ListSeparator`. Headers: `SectionHeader`, `PageHeader`, `TopNavBar`.
- Sheets: `AppSheet`. Pickers: `AppWheelPicker`. Tabs: `AnimatedSegmentedTabs`.
- ALL delete/destructive confirmations use `ConfirmDialog` (white card radius 24, blurred backdrop, outlined Cancel + solid action). Never a plain alert.

### Layout
- Designs are 390pt wide (iPhone) but must work on iPhone 11/13/16 Pro and Android: treat pixel sizes as proportions, not fixed values.
- Bottom CTAs sit above the safe area; the nav bar needs 120 of scroll clearance.

### UI text
- Every string is localized (11 locales). New copy in a design means new `.arb` keys.

## Colours

| Style | Value |
| --- | --- |
| `accent-danger` | #ff3b30 |
| `accent-info` | #007aff |
| `accent-primary` | #a3ff78 |
| `accent-primary-tint` | #a3ff781f |
| `accent-purple` | #763eed |
| `accent-teal` | #62e3bc |
| `accent-tertiary` | #ff8a54 |
| `bg-elevated` | #2c2c2e |
| `bg-inverse` | #ffffff |
| `bg-overlay` | #3a3a3c |
| `bg-paper` | #02050b |
| `bg-primary` | #0c0c0c |
| `bg-surface` | #161719 |
| `bg-surface-dark` | #101115 |
| `border-default` | #161719 |
| `border-light` | #b9b9b9 |
| `border-separator` | #1c1f21 |
| `border-strong` | #3a3a3c |
| `border-subtle` | #ffffff1a |
| `card-face` | #ffffff |
| `card-face-red` | #c62828 |
| `control` | #1c1c1c |
| `cta-soft` | #e0eee0 |
| `ft-accent` | #A3FF78 |
| `ft-bg` | #0C0C0C |
| `ft-border` | #3A3A3C |
| `ft-elevated` | #2C2C2E |
| `ft-surface` | #161719 |
| `ft-teal` | #62E3BC |
| `ft-text` | #FFFFFF |
| `ft-text-2` | #B9B9B9 |
| `money-loss` | #ff4444 |
| `money-profit` | #5ac95a |
| `money-warning` | #ffb74d |
| `range-allin` | #5e2b8f |
| `range-call` | #5bc873 |
| `range-fold` | #4a90e2 |
| `range-raise` | #f5923e |
| `teal` | #62e3bc |
| `text-disabled` | #8c8c8c |
| `text-inverse` | #0c0c0c |
| `text-muted` | #9a9a9a |
| `text-primary` | #ffffff |
| `text-secondary` | #b9b9b9 |

## Text styles

| Style | Font · size · weight · line height · letter spacing |
| --- | --- |
| `bankroll` | Familjen Grotesk · 40px · 600 · line 1 |
| `body-lg` | IBM Plex Sans · 17px · 400 · line 1.44 |
| `body-md` | IBM Plex Sans · 15px · 400 · line 1.47 |
| `body-sm` | IBM Plex Sans · 14px · 400 · line 1.44 |
| `body-sm-medium` | IBM Plex Sans · 13px · 500 · line 1.54 |
| `button` | IBM Plex Sans · 17px · 600 · line 1.2 · spacing -0.03em |
| `caption` | IBM Plex Sans · 12px · 500 · line 1.33 |
| `data-mono` | Roboto Mono · 15px · 600 · line 1.33 |
| `data-mono-sm` | Roboto Mono · 12px · 600 · line 1.33 |
| `ft-body` | IBM Plex Sans · 15px · 400 · line 1.5 · spacing -0.01em |
| `ft-button` | IBM Plex Sans · 16px · 600 · line 1.2 · spacing -0.01em |
| `ft-caption` | IBM Plex Sans · 13px · 400 · line 1.4 |
| `ft-eyebrow` | IBM Plex Sans · 12px · 600 · line 1.2 · spacing 0.1em |
| `ft-option` | IBM Plex Sans · 16px · 600 · line 1.3 · spacing -0.01em |
| `ft-title` | IBM Plex Sans · 30px · 600 · line 1.15 · spacing -0.02em |
| `label-lg` | IBM Plex Sans · 15px · 600 · line 1.33 · spacing -0.03em |
| `list-row` | IBM Plex Sans · 17px · 500 · line 1.44 |
| `monetary-lg` | Roboto Mono · 38px · 700 · line 1.1 |
| `onb-body` | Inter · 17px · 400 · line 1.5 · spacing -0.02em |
| `onb-title` | Figtree · 40px · 500 · line 1.1 · spacing -0.02em |
| `page-title` | IBM Plex Sans · 28px · 600 · line 1.2 · spacing -0.02em |
| `page-title-lg` | IBM Plex Sans · 32px · 700 · line 1.2 · spacing -0.02em |
| `section-header` | IBM Plex Sans · 12px · 600 · line 1.3 · spacing 0.08em |
| `title` | IBM Plex Sans · 17px · 600 · line 1.29 |

## Spacing

| Style | Value |
| --- | --- |
| `1` | 4px |
| `2` | 8px |
| `3` | 12px |
| `4` | 16px |
| `5` | 20px |
| `6` | 24px |
| `8` | 32px |
| `10` | 40px |
| `12` | 48px |
| `16` | 64px |

## Corners

| Style | Value |
| --- | --- |
| `full` | 999px |
| `lg` | 16px |
| `md` | 12px |
| `sm` | 8px |
| `xl` | 24px |

## Fonts

| Style | Value |
| --- | --- |
| `display` | Familjen Grotesk |
| `mono` | Roboto Mono |
| `sans` | IBM Plex Sans |

## Components

- **iOS Status Bar**: iOS status bar (iPhone 15/16 Pro, 390x54, dark content). Place at x0 y0 of a 390-wide screen, absolute.

## Using it

- The same styles as W3C design tokens: `design-system/tokens.json`.
- In gitfri designs, link a style instead of copying its value: `fill: "$colors.primary"`, `gap: "$spacing.md"`, `textStyle: "body"`.
- In code, use the project's theme names rather than raw values.
- Agents working through the gitfri MCP get all of this with `get_design_system`.
