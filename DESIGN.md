---
version: alpha
name: Slack Water
description: "A bright, instrument-like marine iOS style: warm paper-white canvas, one edge-to-edge tide curve filled with a pale-to-paler sea-blue wash, a single red 'now' dot riding the line, and plain white data cards beneath. Numbers are large neutral SF Pro with a prime mark for feet; time labels pair a semibold clock with a small AM/PM. One deep navy panel carries live conditions, and tiny green and sky chips colour-code wind and swell."
colors:
  primary: "#2C86E0"
  accent: "#E4493B"
  light:
    canvas: "#F4F4F1"
    surface: "#FFFFFF"
    ink: "#0E0F11"
    text: "#2A2C30"
    secondary: "#74777D"
    tertiary: "#A9ACB1"
    hairline: "#E2E2DE"
    blue: "#2C86E0"
    blue-tint: "#DCE9F5"
    curve: "#1D4FA6"
    curve-past: "#7098D4"
    fill-top: "#A8CDEA"
    fill-bottom: "#CFE3F2"
    navy: "#0D3B63"
    navy-deep: "#092C4C"
    now-red: "#E4493B"
    low-red: "#D9584C"
    high-blue: "#5C8FD6"
    wind-violet: "#5A2E96"
    wind-chip: "#8FDDB2"
    swell-chip: "#BDE3F8"
  dark:
    canvas: "#0B1118"
    surface: "#16202B"
    ink: "#F2F4F6"
    text: "#D9DEE3"
    secondary: "#8D97A2"
    tertiary: "#5D6772"
    hairline: "#25313D"
    blue: "#4A9DF0"
    blue-tint: "#18324D"
    curve: "#6FA8F5"
    curve-past: "#3D5F8F"
    fill-top: "#1C4A77"
    fill-bottom: "#12304F"
    navy: "#0D3B63"
    navy-deep: "#092C4C"
    now-red: "#F05A4C"
    low-red: "#E8695D"
    high-blue: "#7AA9EA"
    wind-violet: "#B79BEA"
    wind-chip: "#2F7A56"
    swell-chip: "#1F5878"
typography:
  figure: { fontFamily: SF Pro, fontSize: 62px, fontWeight: 500, lineHeight: 1.0, letterSpacing: -1.5px }
  temp: { fontFamily: SF Pro, fontSize: 38px, fontWeight: 400, lineHeight: 1.0 }
  section: { fontFamily: SF Pro, fontSize: 21px, fontWeight: 600, lineHeight: 1.2 }
  card-date: { fontFamily: SF Pro, fontSize: 19px, fontWeight: 600, lineHeight: 1.2 }
  time: { fontFamily: SF Pro, fontSize: 16px, fontWeight: 600, lineHeight: 1.2 }
  meridiem: { fontFamily: SF Pro, fontSize: 11.5px, fontWeight: 500, lineHeight: 1.2 }
  row: { fontFamily: SF Pro, fontSize: 16px, fontWeight: 400, lineHeight: 1.3 }
  cell: { fontFamily: SF Pro, fontSize: 14.5px, fontWeight: 500, lineHeight: 1.2 }
  meta: { fontFamily: SF Pro, fontSize: 13.5px, fontWeight: 400, lineHeight: 1.3 }
  button: { fontFamily: SF Pro, fontSize: 13px, fontWeight: 700, lineHeight: 1.0, letterSpacing: 0.4px }
  tab: { fontFamily: SF Pro, fontSize: 10.5px, fontWeight: 500, lineHeight: 1.0 }
rounded:
  chip: 5px
  control: 9px
  button: 7px
  map-button: 11px
  banner: 16px
  card: 18px
  sheet: 26px
  pill: 9999px
spacing:
  margin: 16px
  card-padding: 16px
  card-gap: 16px
  row-height: 40px
  chart-height: 300px
  top-bar: 48px
  tab-height: 58px
---

## Project overrides

TailMesh is a multi-platform Headscale control plane (iOS 26 / iPadOS 26 / macOS 26) managing Tailnet nodes, live route topology, Pre-Auth/API/OAuth credentials, HuJSON ACL policies, users, AI diagnostics, macOS menu bar companion, and Home/Lock Screen widgets. All existing features, sheets, navigation destinations, search bars, and 5-language localizations are preserved and dressed in Slack Water's exact tokens:

- **Primary Telemetry Curve**: Maps the edge-to-edge marine curve (`#1D4FA6` / `#7098D4` with `#A8CDEA → #CFE3F2` pale sea-blue wash and single `#E4493B` white-ringed live dot) onto the live Tailnet latency & availability profile on the `Nodes` cover view and the `WelcomeOnboardingView` cover.
- **Signature Deep Navy Panel**: Appears once as the primary Control Plane live-conditions slab at the top of `SystemAndUsersView` (and compactly as the macOS menu bar / sidebar header), using `#0D3B63 → #092C4C` with white numerals and `#7CC4F4` line glyphs.
- **Surface Discipline**: Warm paper canvas `#F4F4F1` (dark `#0B1118`), overlapping `#FAFAF8` (dark `#111A24`) 26pt sheet under hero curves, pure white `#FFFFFF` (dark `#16202B`) 18pt flat cards with 0.5pt `#E2E2DE` hairlines and subtle 7% black drop shadows. Zero rainbow rounded-square icon tiles (`SettingsIconBadge` eliminated) and zero nested cards.
- **Typography**: Single-family SF Pro (`monospacedDigit()` on all telemetry counters), with SF Mono strictly scoped to IPs, CIDRs, cryptographic keys, and HuJSON ACL code.

# Design System: Slack Water (iOS)

All dimensions are iOS points (front matter writes `px`; 1px = 1pt). Reference device: iPhone 17 Pro, 402pt wide.

## 1. Visual Theme & Atmosphere

Slack Water reads like a clean harbour-master's instrument printed on warm paper. The canvas is an off-white with a hint of warmth (`#F4F4F1`), never pure white, so that white cards lift from it with only a whisper of shadow. Almost all colour on a screen comes from the water itself: one **tide curve** that runs edge to edge, stroked in deep marine blue (`#1D4FA6`) and filled beneath with a wash that fades from `#A8CDEA` to `#CFE3F2`. The part of the day already lived is drawn in a lighter blue (`#7098D4`); the part to come is saturated.

On that curve sits the single hot element of the product: a **red "now" dot** (`#E4493B`) with a white ring. It is the only red on the screen apart from the tiny down-triangles that mark low tides. Everything else is neutral black type and grey metadata, so the eye lands on "where is the water right now" before anything else.

The second signature is the **navy conditions panel**: a deep `#0D3B63 → #092C4C` slab under a pale compass map, carrying white numerals and sky-blue line glyphs. It is the one dark object in a light app and appears once, on the weather overview.

**Key Characteristics:**
- Warm paper canvas `#F4F4F1`; white cards, 18pt radius, shadow `black 7% / r10 / y3`, 0.5pt 5% black edge
- Edge-to-edge tide curve, 3pt round stroke, two-tone (past light / future deep), pale blue gradient fill to the bottom
- Red now-dot with white ring; red is never used for buttons or text
- Giant neutral figure (62pt medium) with a prime mark, next to a 42pt pale-blue circle holding a blue direction arrow
- Time labels are always semibold clock + smaller medium AM/PM at 75% opacity

## 2. Color Palette & Roles

### Neutrals
- **Ink** `#0E0F11`: figures, dates, row values, icons in data rows.
- **Text** `#2A2C30`: eyebrows ("Today", "Thu"), date pill.
- **Secondary** `#74777D`: sub-lines, units, past times, row lead icons.
- **Tertiary** `#A9ACB1`: dimmed past cells, chevrons, coordinates.
- **Hairline** `#E2E2DE` at 0.5pt: row rules, strip dividers, top-bar and tab-bar edges.

### Water
- **Curve** `#1D4FA6` / **Curve past** `#7098D4`: tide line and extreme dots.
- **Fill** `#A8CDEA → #CFE3F2`: under-curve wash; the bottom tone also backs the sheet's rounded corners so no canvas shows through.
- **Navy** `#0D3B63 → #092C4C`: live-conditions panel only; glyphs on it are `#7CC4F4`, sub-labels white 62%.

### Accents
- **Blue** `#2C86E0`: interactive tint — top-bar glyphs, selected tab, UNLOCK and primary buttons, today dot, rain drop. **Blue tint** `#DCE9F5` backs the direction circle and status capsule.
- **Now red** `#E4493B`: the now-dot. **Low red** `#D9584C` / **High blue** `#5C8FD6`: 9pt triangles beside Low / High.
- **Wind violet** `#5A2E96` (lavender `#CDB8F2` on navy), **Wind chip** mint `#8FDDB2`, **Swell chip** sky `#BDE3F8`, **Sun** `#F4A72A`.

Contrast: Ink on Canvas 17.4:1; Secondary on Surface 4.6:1; white on Navy 11.6:1. Tertiary is for decorative or past data only.

## 3. Typography & Hierarchy

| Role | Font | Size | Weight | Use |
|---|---|---|---|---|
| Figure | SF Pro | 62pt | 500, −1.5 tracking | Current tide height |
| Temp | SF Pro | 36–38pt | 400 | Air temperature on weather cards |
| Section | SF Pro | 21pt | 600 | "Next 14 days", station name (22pt) |
| Card date | SF Pro | 19pt | 600 | "Dec 2" under a 15pt regular eyebrow |
| Time | SF Pro | 16pt / 11.5pt | 600 / 500 | Clock + meridiem pair |
| Row | SF Pro | 16pt | 400 | Tide table |
| Cell | SF Pro | 14.5pt | 500 (400 when past) | Forecast grid values |
| Meta | SF Pro | 13.5pt | 400 | Sub-lines, banner copy |
| Button | SF Pro | 13pt | 700, +0.4 | "UNLOCK" (only all-caps string) |

Principles: one family, weight carries hierarchy. Feet use the prime `′`, degrees `°`, no spelled-out units next to figures. Tabular values use `.monospacedDigit()`. Sentence case everywhere except the unlock button.

## 4. Component & Surface Craft

- **Top bar**: 48pt, canvas colour, 0.5pt hairline below. Blue list glyph left, semibold station name with grey chevron centred, blue ellipsis-circle right.
- **Now header**: figure + 42pt blue-tint circle (bold blue arrow up/down) + two-line state. A short inset hairline, then a four-part strip (sun, wind dart, waves, water temp) split by 16pt vertical rules.
- **Tide table card**: 16pt radius, 40pt rows, three columns — time, triangle + High/Low, right-aligned height.
- **Sheet**: 26pt top corners, `#FAFAF8`, overlaps the chart by 18pt with an upward blue-tinted shadow.
- **Plus banner**: `#EAF1F8`, 16pt radius, crown line glyph, title + one-line pitch, solid blue 34pt button with 7pt radius.
- **Day card**: header (eyebrow, date, 40pt moon phase disc), mini curve band, then a white panel with 14pt top corners sliding over the blue.
- **Tab bar**: flat `#F8F8F5`, hairline top, outline glyphs in `#8C8F94`, selected filled glyph + label in blue.

## 5. Layout, Spacing & Rhythm

- Screen margin 16pt (14pt on the weather list); card padding 16–18pt; gap between cards 16pt.
- The chart ignores margins and bleeds to both edges; cards never do.
- Cover order: date pill → figure → strip → 300pt chart → sheet. The chart reserves 74pt above the highest point for labels and 112pt below the lowest for the fill and axis. The hour axis sits 36–54pt above the chart's bottom edge so the sheet's 18pt overlap never covers its labels; the compact feed chart (132pt) keeps 44pt under the lowest point so the low-tide time label clears the table panel.
- Forecast grid: 36pt lead column for row icons, then seven equal columns; rows 24–30pt, grouped by 0.5pt rules (sky/temp, wind, sea).

## 6. Data, Media & Interactive States

- **Curve**: cosine-eased between extremes, sampled every 12 minutes; dots 5pt radius, past dots `#8FAEDD`.
- **Now marker**: 7.5pt white ring, 5.5pt red core; height label above-left, time on a 55% white 7pt chip below.
- **Past data**: times and cells drop to Secondary/Tertiary and regular weight; chips drop to 40–50% opacity.
- **Wind chip**: mint opacity scales with speed (0.45 + 0.05 × mph, capped at 1).
- **Pressed**: buttons dim to 85%; cards do not scale. **Selected**: white thumb or blue tint, never an outline.

## 7. Do's & Don'ts

**Do**
- Let the tide curve run edge to edge and keep its fill the largest colour area on screen.
- Keep exactly one red now-dot per chart.
- Pair every clock time with a smaller AM/PM.
- Dim what has already happened today.

**Don't**
- Don't use pure white for the canvas or add gradients to cards.
- Don't colour body text blue or red; blue is for interaction, red is for now and lows.
- Don't introduce a display or serif face; hierarchy is size and weight only.
- Don't use real chart branding, map logos or the reference app's name anywhere.
