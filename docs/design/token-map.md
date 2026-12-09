# Stitch tokens → Flutter theme

All 18 exports contain identical `tailwind-config` blocks. [Landing HTML](screens/landing/landing.html) is the reference. The export has no `DESIGN.md`. The F01 implementation will apply the mappings below in `lib/shared/themes/shad_theme.dart` for both `lightShadTheme` and `darkShadTheme`. Component classes in the export determine which roles are used on each screen.

## Colour roles

Use a `ShadColorScheme` for native roles and a Flutter `ThemeExtension` in `ShadThemeData.extensions` for the additional Stitch roles. Each row gives the two prefixed Tailwind values.

| Role | Light | Dark | Flutter destination |
|---|---|---|---|
| `primary` | `#004AC6` | `#B4C5FF` | colorScheme.primary and filled button background |
| `on-primary` | `#FFFFFF` | `#002A78` | colorScheme.primaryForeground and filled button text |
| `primary-container` | `#2563EB` | `#2563EB` | Theme extension, selected and accent fills |
| `on-primary-container` | `#EEEFFF` | `#EEEFFF` | Theme extension, text on primary-container |
| `secondary` | `#495C95` | `#B4C5FF` | colorScheme.secondary |
| `on-secondary` | `#FFFFFF` | `#182D63` | colorScheme.secondaryForeground |
| `secondary-container` | `#DBE1FF` | `#33467E` | colorScheme.accent and selected secondary surfaces |
| `on-secondary-container` | `#182D63` | `#DBE1FF` | colorScheme.accentForeground |
| `tertiary` | `#943700` | `#FFB596` | Theme extension, tertiary emphasis |
| `on-tertiary` | `#FFFFFF` | `#581E00` | Theme extension, content on tertiary |
| `tertiary-container` | `#FFDBCD` | `#7D2D00` | Theme extension, tertiary chip/surface |
| `on-tertiary-container` | `#360F00` | `#FFDBCD` | Theme extension, content on tertiary-container |
| `success` | `#0E7C4B` | `#6EE7B7` | Theme extension, success foreground or fill paired with on-success |
| `on-success` | `#FFFFFF` | `#003822` | Theme extension, content on success |
| `success-container` | `#D1FAE5` | `#065F46` | Theme extension, success chip/surface |
| `on-success-container` | `#064E3B` | `#D1FAE5` | Theme extension, content on success-container |
| `warning` | `#B45309` | `#FCD34D` | Theme extension, warning foreground or fill paired with on-warning |
| `on-warning` | `#FFFFFF` | `#451A03` | Theme extension, content on warning |
| `warning-container` | `#FEF3C7` | `#78350F` | Theme extension, warning chip/surface |
| `on-warning-container` | `#78350F` | `#FEF3C7` | Theme extension, content on warning-container |
| `error` | `#BA1A1A` | `#FFB4AB` | colorScheme.destructive and error emphasis |
| `on-error` | `#FFFFFF` | `#690005` | colorScheme.destructiveForeground |
| `error-container` | `#FFDAD6` | `#93000A` | Theme extension, error chip/surface |
| `on-error-container` | `#93000A` | `#FFDAD6` | Theme extension, content on error-container |
| `background` | `#FAF8FF` | `#11131B` | colorScheme.background; Material scaffold fallback |
| `on-background` | `#191B23` | `#E1E2ED` | colorScheme.foreground |
| `surface` | `#FAF8FF` | `#11131B` | Theme extension and Material surface; top-level visual surfaces |
| `surface-dim` | `#D9D9E5` | `#11131B` | Theme extension, dimmed surfaces |
| `surface-bright` | `#FFFFFF` | `#373942` | Theme extension, bright surfaces |
| `surface-container-lowest` | `#FFFFFF` | `#0C0E16` | Theme extension and colorScheme.card default |
| `surface-container-low` | `#F3F3FE` | `#191B23` | Theme extension, low panels and dark card override where specified |
| `surface-container` | `#EDEDF9` | `#1D1F27` | Theme extension and colorScheme.muted default |
| `surface-container-high` | `#E7E7F3` | `#282A32` | Theme extension and colorScheme.popover default |
| `surface-container-highest` | `#E1E2ED` | `#32343D` | Theme extension, highest-contrast inset surfaces |
| `on-surface` | `#191B23` | `#E1E2ED` | Theme extension and colorScheme.cardForeground / popoverForeground |
| `surface-variant` | `#DFE1F4` | `#434655` | Theme extension, alternate inset surfaces |
| `on-surface-variant` | `#434655` | `#C3C6D7` | Theme extension and colorScheme.mutedForeground |
| `outline` | `#737686` | `#8D90A0` | Theme extension and colorScheme.input fallback |
| `outline-variant` | `#C3C6D7` | `#434655` | Theme extension and colorScheme.border |
| `inverse-surface` | `#2E3039` | `#E1E2ED` | Theme extension, inverse surfaces |
| `inverse-on-surface` | `#F0F0FB` | `#2E3039` | Theme extension, content on inverse surfaces |
| `inverse-primary` | `#B4C5FF` | `#0053DB` | Theme extension, accent on inverse surfaces |

**Mapping assumptions.** Shad defaults for card, popover, muted, accent and outline are proposed defaults. Exported surface pairings control component overrides such as the neutral outlined secondary CTA. Use `primary` for Shad `ring` and derive Shad `selection` from `primary-container` with a tested opacity, since the export defines neither role. The exported primary button pairs have contrast ratios of 7.51:1 in light and 7.72:1 in dark. The primary-container pair is 4.54:1 in both themes at full opacity. Verify actual rendered combinations, especially overlays and opacity variants. Map route colour and map styling require a separate contrast check against the map, since the exported map image has no route-colour token. No shared shadow/elevation values are defined in the config. Translate screen-level Tailwind shadows and custom values into component styles when needed, with light/dark appearance and contrast verified in F01.

## Spacing and shape

| Token | Logical px | Destination |
|---|---|---|
| Spacing `xs / sm / md / lg / xl / 2xl / 3xl` | 4 / 8 / 12 / 16 / 24 / 32 / 48 | Theme extension for padding and gaps. Apply to the Shad button, input and card component themes and shared widgets |
| Numeric Tailwind spacing | 4 per unit | Same extension for reused numeric values. Honor screen-specific arbitrary values where layout requires them |
| Radius `sm / DEFAULT / md / lg / xl / full` | 8 / 12 / 12 / 16 / 24 / 9999 | `ShadThemeData.radius` = 12. Theme extension and component themes for 8 px compact controls, 16/24 px cards/sheets per reference and pill shapes for `full` |
| Interactive minimum | 48 | Shared control constraints. Visual glyphs and chips may be smaller inside their hit area |

## Typography

Bundle Plus Jakarta Sans for display/headline/title, Instrument Sans for body/label/caption and Source Code Pro for mono (plates and OTP digits). Map `lineHeight` to Flutter `TextStyle.height = lineHeight / fontSize`. Letter spacing is in logical px and weights are Flutter `FontWeight`. Use `ShadTextTheme` for its corresponding slots and the extension for distinct roles without a Shad slot.

| Token | Size / line height | Letter spacing | Weight | Destination |
|---|---|---|---|---|
| `display-lg` | 36 / 44 | -0.5 | 700 | h1Large |
| `display-lg-mobile` | 30 / 36 | -0.4 | 700 | h1 |
| `headline-lg` | 28 / 34 | -0.3 | 700 | h2 |
| `headline-md` | 22 / 28 | -0.2 | 700 | h3 |
| `title-lg` | 18 / 24 | -0.1 | 600 | h4 |
| `title-md` | 16 / 22 | 0 | 600 | extension titleMd |
| `body-lg` | 16 / 24 | 0 | 400 | lead |
| `body-md` | 14 / 20 | 0 | 400 | p |
| `label-lg` | 14 / 20 | 0.1 | 600 | extension labelLg and button labels |
| `label-md` | 12 / 16 | 0.2 | 600 | extension labelMd and chips |
| `caption` | 11 / 14 | 0.2 | 500 | extension caption |
| `mono-md` | 14 / 20 | 0.4 | 600 | extension monoMd |

The export supplies a separate mobile display size but no switch point in the token block. Use the mobile size in its mobile layouts and preserve text scaling. Translate any screen-specific tracking classes as local role overrides in the theme.

## Motion

Store shared durations and curves in the theme extension and have the corresponding controls, sheets and confirmations read them. Respect reduced-motion settings. Durations apply wherever the corresponding interaction is used. The export defines no global navigation duration, sheet snap positions or marker pulse timing.

| Role | Duration / delay | Flutter curve |
|---|---|---|
| `state-change` | 100 ms / 0 ms | `Cubic(0, 0, 0.58, 1)` for CSS ease-out |
| `toggle-slide` | 180 ms / 0 ms | `Cubic(0.2, 0, 0, 1)` |
| `sheet-snap` | 280 ms / 0 ms | `Cubic(0.2, 0, 0, 1)` |
| `confirmation-reveal` | 320 ms / 0 ms | `Cubic(0.2, 0, 0, 1)` |
