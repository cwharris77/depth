---
name: depth
description: Interactive NFL depth chart viewer — rosters rendered as living formations on a broadcast-dark field
colors:
  bg: "#15161a"
  bg-page: "#15161a"
  accent: "#FFFFFF"
  on-accent: "#15161a"
  switch-on: "#D50A0A"
  text-primary: "#f0f4ff"
  text-secondary: "#dfe5f0"
  text-muted: "#A5ACAF"
  text-faint: "#8a9199"
  text-faintest: "#868d95"
  danger: "#ff6b6b"
  danger-on: "#2a0e0e"
  surface-card: "#1a1e23"
  surface-card-dense: "rgba(255,255,255,0.03)"
  surface-raised: "rgba(255,255,255,0.05)"
  surface-input: "rgba(255,255,255,0.06)"
  surface-chip: "rgba(255,255,255,0.07)"
  surface-chip-hover: "rgba(255,255,255,0.12)"
  surface-navy: "rgba(30,32,38,0.8)"
  surface-menu: "#212434"
  border-subtle: "rgba(255,255,255,0.06)"
  border-default: "rgba(255,255,255,0.08)"
  border-strong: "rgba(255,255,255,0.10)"
  border-input: "rgba(255,255,255,0.14)"
  border-drawer: "#2d333d"
  field-green: "#2d5a1b"
  field-green-deep: "#1e3d10"
  field-line: "rgba(255,255,255,0.15)"
  scrimmage-blue: "#2d6fe0"
  status-rookie: "#4fc3f7"
  status-injured: "#ef5350"
  scrim: "rgba(0,0,0,0.6)"
  scrim-light: "rgba(0,0,0,0.5)"
  focus-ring: "rgba(255,255,255,0.3)"
typography:
  display:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "60px"
    fontWeight: 900
    lineHeight: 1
    letterSpacing: "-0.03em"
  headline:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "24px"
    fontWeight: 900
    lineHeight: "1.25"
    letterSpacing: "-0.01em"
  body:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "12px"
    fontWeight: 400
  label:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "11px"
    fontWeight: 600
  caption:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "10px"
    fontWeight: 500
  micro:
    fontFamily: "Geist Sans, Arial, sans-serif"
    fontSize: "9px"
    fontWeight: 400
rounded:
  full: "9999px"
  card: "24px"
  track: "16px"
  control: "12px"
  control-sm: "8px"
spacing:
  xs: "6px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
components:
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.control}"
    padding: "12px 20px"
    typography: "{typography.body}"
  button-secondary:
    backgroundColor: "{colors.surface-input}"
    textColor: "{colors.text-secondary}"
    rounded: "{rounded.control}"
    padding: "12px 20px"
  button-ghost:
    backgroundColor: "transparent"
    textColor: "{colors.text-muted}"
    rounded: "{rounded.control}"
    padding: "12px 20px"
  input:
    backgroundColor: "{colors.surface-input}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.control}"
    padding: "12px 16px"
  card:
    backgroundColor: "{colors.surface-card}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.card}"
    padding: "16px"
  chip-active:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.full}"
    padding: "6px 12px"
  chip-inactive:
    backgroundColor: "{colors.surface-chip}"
    textColor: "{colors.text-secondary}"
    rounded: "{rounded.full}"
    padding: "6px 12px"
---

# Design System: depth

## Overview

**Creative North Star: "The Broadcast Booth"**

depth's visual language is a dark broadcast control room. The chrome stays quiet and consistent — charcoal surfaces, translucent white-alpha fills, hairline borders — so team color is always the loudest thing on screen. Every surface is built from a small set of translucent layers stacked on a near-black ground; depth comes from alpha values, not from paint or drop shadows.

The system is compact and instrument-panel dense. Text is small by design (the entire UI chrome type scale spans 9–13 px), borders are white alpha at 6–14%, and controls are pill-shaped with tight radii. The goal is to vanish: the field, the roster, the team identity — those are the content. The interface is a frame that earns its darkness by never competing with what it holds.

Mobile-first is the structural reality. The full layout is a single column with bottom-sheet navigation; only at the xl breakpoint (1280 px) does the page expand into a viewport-height three-column grid (team rail · content · context panel). Touch targets, hit-slop, and one-handed reach govern every interaction surface.

**Key Characteristics:**
- Two-tier color system: team brand colors for identity surfaces, curated legible accents for interactive content
- Translucent white-alpha surfaces and hairline borders instead of solid fills and drop shadows
- Compact micro type scale (9–13 px) with generous touch targets (44 pt minimum)
- Pill-shaped controls with fill-based state changes, never bouncy or decorative
- Dark-first with WCAG-AA-tested contrast on every curated color pair
- The field itself is the visual anchor: a green gradient with white-alpha yard lines and a blue scrimmage line

## Colors

The palette is a near-black chrome ramp accented by white, with team color injected at runtime through a separate two-tier system (brand-true primaries on large surfaces, curated uiAccent pairs for legible text and interactive elements).

### Primary

- **White** (#FFFFFF): The one interactive accent for UI chrome — input focus rings, active chips, button fills, progress indicators. Its rarity is structural: it appears only on active or focused elements against the dark ground, never as decoration.
- **On Accent** (#15161a): Text and icon color when rendered on a white fill.
- **Switch On** (#D50A0A): The on track of a switch, the one red in the chrome. White would hide the knob.

### Tertiary

Signal colors that communicate status without competing with team color:

- **Danger** (#ff6b6b): Destructive actions — delete confirmation buttons, error states, injured-status badges. Its on-color is #2a0e0e.
- **Rookie Blue** (#4fc3f7): Roster status indicator for rookie players.
- **Injured Red** (#ef5350): Doubtful, out and injured reserve players.
- **Injury tag** (iOS): warning yellow (#f5b942) when questionable or day-to-day, injured red otherwise, the same for every team. A healthy player has none. A player listed Out or on injured reserve drops behind everyone else at the position, so the next one is shown as the starter; a saved custom order still wins.

### Neutral

The chrome ramp — every surface, border, and text color in the UI, all built from near-black with subtle white-alpha layering:

- **Chrome Ground** (#15161a): Base for all UI chrome primitives (chips, inputs, cards, drawers). Distinct from the page ground.
- **Page Ground** (#15161a): The deepest background — body, PWA chrome, mobile browser theme.
- **Surface Card** (#1a1e23): Cards and elevated panels.
- **Surface Card Dense** (rgba(255,255,255,0.03)): Dense/nested card variant.
- **Surface Raised** (rgba(255,255,255,0.05)): Faint fill for rows, subtle cards.
- **Surface Input** (rgba(255,255,255,0.06)): Input and select backgrounds.
- **Surface Chip** (rgba(255,255,255,0.07)): Inactive chips, icon button backgrounds.
- **Surface Chip Hover** (rgba(255,255,255,0.12)): Chip hover state.
- **Surface Navy** (rgba(30,32,38,0.8)): Opaque slate overlay — end zones, semi-transparent panels.
- **Surface Menu** (#212434): Popover and overflow menu background.
- **Text Primary** (#f0f4ff): Primary text on dark surfaces.
- **Text Secondary** (#dfe5f0): Secondary text — descriptions, inactive chips.
- **Text Muted** (#A5ACAF): Tertiary text — labels, captions, icon buttons at rest.
- **Text Faint** (#8a9199): Section headers, stat labels.
- **Text Faintest** (#868d95): Overlines, micro-labels.
- **Border Subtle** (rgba(255,255,255,0.06)): Lightest hairline — dense cards.
- **Border Default** (rgba(255,255,255,0.08)): Standard card borders.
- **Border Strong** (rgba(255,255,255,0.10)): Dividers, menu edges, field yard lines.
- **Border Input** (rgba(255,255,255,0.14)): Input borders at rest.
- **Border Drawer** (#2d333d): Navigation drawer border.
- **Scrim** (rgba(0,0,0,0.6)): Modal backdrop.
- **Scrim Light** (rgba(0,0,0,0.5)): Player dot resting shadow.

Field and broadcast colors (not chrome — part of the field experience):

- **Field Green** (#2d5a1b): The field surface — gradient from deep to mid green.
- **Field Green Deep** (#1e3d10): Top/bottom edge of field gradient.
- **Field Line** (rgba(255,255,255,0.15)): Yard lines and hash marks.
- **Scrimmage Blue** (#2d6fe0): Line of scrimmage — solid blue, matching TV broadcast overlays.

### Named Rules

**The Two-Voice Rule.** Team brand colors (primary, secondary, accent) speak on identity surfaces — field tint, header band, dot fills, uniform panels. Curated legible accents (uiAccent, onAccent) speak on everything that must be read on dark. Never style interactive chrome with a raw brand hex; never paint identity surfaces with UI chrome gray.

**The Translucency Rule.** Depth on flat chrome comes from white-alpha fills layered on the charcoal ground (3% → 14% → navy 80%), not from solid color steps or drop shadows. Surfaces are differentiated by opacity, not by hue.

## Typography

**Display Font:** Geist Sans (system sans-serif fallback)
**Body Font:** Geist Sans (with Geist Mono available for monospaced contexts)
**Numeral Font:** Anton — used exclusively for uniform-figure jersey numerals and the ghost watermark, loaded as a Google Font.

**Character:** Compact and instrument-panel dense. The type scale is deliberately small (9–13 px for all chrome labels) because the content — field, roster, team identity — should dominate the visual hierarchy, not UI text.

### Hierarchy

- **Display** (900 weight, 60px, line-height 1, letter-spacing -0.03em): Ghost jersey number watermark in the player card — a giant translucent numeral behind the player identity. Used only in PlayerCardHeader.
- **Headline** (900 weight, 24px, line-height ~1.25, letter-spacing -0.01em): Player name in the card header. Tight tracking, high weight for impact at a moderate size.
- **Title** (700 weight, 13px): Emphasized labels — Badge status text.
- **Body** (400 weight, 12px): Standard chrome text — menu items, pills, coachmarks, chip labels.
- **Label** (600 weight, 11px): Default small UI labels — tabs, tooltips, active chip text.
- **Caption** (500 weight, 10px): Section labels, stat headers, menu meta text.
- **Micro** (400 weight, 9px): Smallest text — overlines, compact micro-labels.

### Named Rules

**The Five-Step Rule.** Every chrome label at or below 13 px takes one of the five scale steps (micro / caption / label / body / title). Same-purpose text always uses the same token — never pick an arbitrary size per component. This prevents near-identical pills from disagreeing on label size.

## Layout

Mobile-first single column is the structural default. Content fills the viewport width; padding and rhythm come from Tailwind spacing tokens (6 / 8 / 12 / 16 / 20 px steps). Card padding is 16 px; button padding is 12 px vertical × 20 px horizontal; chip padding is 6 px × 12 px.

At the xl breakpoint (≥1280 px), the team page transforms into a viewport-height three-column grid: 232 px team rail, fluid main content, optional 348 px context panel — capped at 1600 px total width. Below xl, the rail and panel are CSS-hidden (not removed from DOM) so the prerendered HTML is correct at every width with no JavaScript layout switch. The interim state for non-shell pages (loading skeletons, some sub-routes) uses a centered 720 px column.

Per-unit label visibility uses content-dependent breakpoints, not screen width alone: offense labels appear at ≥720 px (OL dots are shoulder-to-shoulder), defense at ≥520 px (more spread), special teams always visible (few dots, no collision). Labels are viewport-height-clamped (`clamp(6px, 1.1dvh, 8px)`) so they shrink ahead of colliding when the field's available height shrinks.

## iOS window sizes and iPhone Duo

iPhone Duo is a design target for every iOS screen, not a later adaptation. Design for the window's size, never the device model or orientation: the same app window is a narrow phone when closed, a near-square large display when open, and a partial window when half open.

- Decide each new or changed screen's layout for the closed, open and half-open states before building it.
- A screen may not depend on an orientation lock. Locks apply only to phone-sized windows, so the layout must also work when the window is large or the lock is ignored.
- Use the extra width when open (both sides of a two-sided view, a second column); do not stretch the phone layout across it.
- Keep content clear of safe areas, including vertical bars, and keep scroll position and selection when the window changes size.

Release verification is in [SHIPPING.md](SHIPPING.md) → iPhone Duo check.

## Information hierarchy

Depth is not a minimalist product; it is a casual-fan-first product with a deep reference layer. Every information-heavy surface declares one job and follows **overview → evidence → reference**.

- **Overview:** Answer the fan's immediate question in the first viewport. On the team page, that is who is on the field. On an analytical surface, it is the one verified story that explains why a player, game, or season matters.
- **Evidence:** Show two or three facts that substantiate the overview. Pair raw numbers with plain-language, source-backed context when it changes their meaning.
- **Reference:** Put exhaustive tables, full season ledgers, career history, and secondary detail behind an explicit lens, destination, or collapsed section. They stay easy to reach without competing with the overview.

A screen may add another destination when that produces a clearer question-and-answer relationship. Avoid forcing complete information into one scroll view. Preserve the broadcast-booth visual world: team identity and the field or jersey carry emotion; analytical chrome remains quiet; raw measurement recedes until the fan asks for it.

**Narrative integrity rule.** Contextual claims must be verifiable, relevant to the comparison, and clearly scoped. “Most by a Ram since 2018” needs the underlying season/game data; do not substitute vague superlatives or an arbitrary historical comparison.

## Elevation & Depth

The system is nearly shadowless. Chrome is flat by default — depth is conveyed entirely through translucent white-alpha surfaces layered on the charcoal ground. Drop shadows are reserved for physically floating elements: player dots resting on the field (`0 2px 8px rgba(0,0,0,0.5)`), the toggle thumb (`0 1px 2px rgba(0,0,0,0.35), 0 1px 1px rgba(0,0,0,0.2)`), and focus rings (`0 0 0 3px rgba(255,255,255,0.3)`). Overlays use a scrim (`rgba(0,0,0,0.6)`) rather than elevation.

The panel gradient (`linear-gradient(180deg, #1c1e24 0%, #15161a 100%)`) is used on both mobile bottom sheets and the desktop aside panel, creating a subtle vertical depth cue without a shadow.

### Shadow Vocabulary

- **Dot Rest** (`0 2px 8px rgba(0,0,0,0.5)`): Player dots on the field — establishes physical distance from the green surface.
- **Dot Selected** (`0 0 0 3px rgba(uiAccent, 0.4)`): Glowing halo around the selected player dot — structural, not decorative; communicates selection state at a glance.
- **Thumb** (`0 1px 2px rgba(0,0,0,0.35), 0 1px 1px rgba(0,0,0,0.2)`): Toggle thumb — subtle lift to communicate the draggable affordance.
- **Focus Ring** (`0 0 0 3px rgba(255,255,255,0.3)`): Keyboard focus indicator on inputs and interactive elements — accent-tinted glow.

### Named Rules

**Shadow Means Floating.** A shadow is never decoration. It appears only on elements that are physically above another surface (dots on the field, thumb on the track, focus ring above the input). Chrome surfaces at rest are always flat.

## Shapes

Two shape families, governed by surface size: circles for small interactive elements, rounded rectangles for larger surfaces. Radius scales inversely with the surface it belongs to — the smaller the element, the rounder the corner.

**Circles** (rounded-full): Player dots (30 px), avatar frames, icon buttons (36 px), toggles (40 × 24 px), active chips, all badges, filter pills. Circles are the system's smallest interactive elements and share a single radius: fully round.

**Rounded rectangles**, decreasing by surface area:
- **Card** (24 px / rounded-3xl): Settings cards, player card container, nested list backgrounds.
- **Track** (16 px / rounded-2xl): Segmented control track, toggle track.
- **Control** (12 px / rounded-xl): Buttons (md), inputs, segmented control items (md).
- **Control-sm** (8 px / rounded-lg): Buttons (sm), segmented control items (sm).

**Borders** are always 1 px solid, always white alpha, differentiated by opacity not width:
- 6% — dense/nested surfaces
- 8% — standard card borders
- 10% — dividers, menu edges, field markings
- 14% — input borders (heavier to define the field)

### Named Rules

**The Hairline Rule.** Borders are always white alpha at 1 px. Emphasis is encoded in opacity (6% → 14%), never in width or color. A thicker border is a layout error.

## Components

### Buttons

Precise instrument controls — rare in this UI, used only for true actions (primary CTAs, destructive confirms, ghost closes). Fill-based state changes; no hover choreography.

- **Shape:** 12 px radius (md) / 8 px radius (sm)
- **Primary:** White fill (#FFFFFF), on-accent text (#15161a), bold 14 px. Active = the fill itself.
- **Secondary:** Translucent white (6%) fill, secondary text, 14% white-alpha border. For cancel/alternative actions.
- **Ghost:** Transparent background, muted text. For close buttons, tertiary actions.
- **Danger:** Red fill (#ff6b6b), danger-on text (#2a0e0e). Destructive confirmation.
- **Danger-outline:** Transparent with 40% danger border. Open danger zone.
- **Disabled:** 60% opacity, default cursor. No visual affordance beyond the dimming.
- **Sizes:** md (px-5 py-3, 12 px vertical × 20 px horizontal), sm (px-3.5 py-2.5, 10 px × 14 px).

### Chips / Filter Pills

Full-round capsules for filtering and selection. Always in horizontally scrollable rows on mobile.

- **Active:** Accent fill (or team uiAccent on team-specific surfaces), on-accent text, semibold 12 px. No border.
- **Inactive:** White-alpha fill (7%), secondary text, regular weight 12 px. No border.
- **Hover:** Fill deepens to 12% white alpha.

### Segmented Control

Pill-tab group for switching between options (offense/defense/special, seasons, roster/schedule/stats).

- **Track:** White-alpha fill (7%), 16 px radius, 4 px internal padding, flex gap.
- **Item (md):** 12 px radius, 6 px × 10 px padding, bold 12 px.
- **Item (sm):** 8 px radius, 4 px × 8 px padding, bold 10 px.
- **Active:** Fill color (white default, or team brand color via activeColor prop), on-accent text.
- **Inactive:** Transparent — text on the track fill.

### Card

Generic surface panel for settings, nested lists, and content containers.

- **Corner:** 24 px radius.
- **Background:** Surface card (#1a1e23); dense variant uses 3% white alpha.
- **Border:** 1 px solid, 8% white alpha (standard) or 6% (dense).
- **Padding:** 16 px default; tight variants apply via className.
- **Shadow:** None — flat surface, per Shadow Means Floating.

### Input

Single style text input — translucent fill, hairline border, glow focus.

- **Background:** Surface input (6% white alpha).
- **Border:** 1 px solid, 14% white alpha at rest; swaps to accent + glow on focus.
- **Radius:** 12 px.
- **Padding:** 12 px × 16 px.
- **Text:** 16 px (text-base), text-primary color.
- **Focus:** Border color shifts to accent; glow ring appears (`0 0 0 3px accent@30%`).
- **Placeholder:** Text-faint color (#8a9199).

### IconButton

Circular icon-only buttons for tight spaces (card header, sheet header, menu triggers).

- **Shape:** Fully round, 36 px (md) or 32 px (sm).
- **Background:** Surface chip (7% white alpha); active state fills to accent at 15%.
- **Border:** 1 px solid, accent at 25%.
- **Icon:** Lucide React, 18 px, muted color at rest; accent color when active.
- **Focus:** Follows Input's glow-ring pattern.

### Toggle

Switch control for boolean settings.

- **Track:** 40 × 24 px, fully round. On: switch-on fill. Off: navy (rgba(30,32,38,0.8)).
- **Thumb:** 20 px white circle, offset 2 px from edge. Raised with subtle shadow.
- **Transition:** Transform 150 ms ease-out (thumb slides 16 px), background-color 150 ms ease-out.
- **Focus:** Glow ring matching Input pattern.

### Badge

Small inline labels for position codes, roster status, and meta tags.

- **Position:** Full-round pill, accent fill, on-accent text, bold, tight padding. Identifies the player's position code.
- **Status:** Colored text only (no background), using semantic colors — rookie blue, injured red, or backup silver. Weight 500. On iOS the player page shows the depth role and adds an injury tag beside it; a player who is out or on injured reserve shows only the injury tag. The uniform look draws both as filled pills.
- **Tag:** Full-round pill, translucent fill, secondary text. For meta-flags (CUSTOM, HOME/AWAY, UPCOMING).

### PlayerDot (Signature)

The system's signature component — a 30 px circle representing one player on the football field. Every visual decision in this component reflects the design system's priorities: team identity first, chrome second, performance always.

- **Resting:** Team primary fill, 2 px team secondary ring, jersey number in 11 px bold white or near-black (via `readableTextOn` for contrast). Shadow: `0 2px 8px rgba(0,0,0,0.5)` for physical lift off the field.
- **Selected:** White ring, team uiAccent fill, jersey number in onAccent. Halo: `0 0 0 3px uiAccent@40%`. Scale animates to 1.18× via spring (stiffness 400, damping 28).
- **Hit area:** 30 px visual dot + 7 px padding = ~44 pt effective touch target, matching the HIG minimum.
- **Labels:** Position code in faint text, player last name in primary text (or uiAccent when selected). Breakpoint-gated per unit (offense ≥720 px, defense ≥520 px, special always). Viewport-height-clamped font sizes so labels shrink ahead of colliding.

### BottomSheet

Modal sheet for player cards and secondary views.

- **Animation:** Spring transition (stiffness 360, damping 38) via Framer Motion.
- **Background:** Panel gradient (`linear-gradient(180deg, #1c1e24 0%, #15161a 100%)`) — same gradient the desktop aside uses, creating visual continuity between mobile and desktop.
- **Backdrop:** Scrim (rgba(0,0,0,0.6)).
- **z-index:** Overlay panel (50).

## Uniform look (iOS, behind `uniformLook`)

A page wears a team's colors only when it is about that team. Every other page uses `TeamLook.neutral`: navy (#013369) with white, plus red (#D50A0A) under the selected tab and on a switch that is on. Its page ground is the navy darkened to #01264F.

A look cut from each team's uniform. It changes the design system, not the layouts, and with the flag off the app is unchanged. `TeamLook` (`Depth/Domain/TeamLook.swift`) resolves it from a team's jersey colors.

- **Surface:** the team's own dark color: the header, the end zone and the tab bars. It is the jersey body, darkened only as far as white text needs (luminance at most 0.10). A body too bright to be a ground (orange, gold, white) uses the kit's own dark color instead. The Seahawks, Bills, Colts and Raiders use fixed values from the design boards, whichever kit is picked.
- **Page:** the surface toned down (luminance at most 0.02) so faint text keeps 4.5:1. It is the ground of the whole team page and the backing behind its tab bar. Never the app's near-black.
- **Team art:** every team has its own art for what fans tie to it: a drawing, a phrase or both (`TeamArt`, drawings in `TeamArt.json`). It covers the header from under the nav bar down behind the picker and the unit tabs, over the surface lit from the leading corner. The page below it is plain team color. Phrases are set in the app's own heavy type. `TeamArtRenderer` holds every pixel to a luminance of 0.16, so white text and `artMutedText` read at 4.5:1 or better anywhere on it. To swap a team's art, change its layers in `TeamArt`; a team without art gets plain color.
- **Painted field:** alternating greens every five yards, white lines, a thick goal line and an end zone. Each team gets its real home end zone from `EndZoneSpec`: its ground (or bare grass), lettering and marks, with a different design at each end where the stadium has one. The offense faces the near end and the defense defends the far one. A team without a spec gets the surface color with its name stretched toward the sidelines. The offense is on the 10 going up into its end zone. The defense has the opponent on its own 10, so the end zone runs along the bottom and the corner controls sit above it. Special teams is on the 30 with no end zone. The true-scale field shows the same yard lines, numbers and end zone as the chart it opened from. It runs edge to edge with square corners and on behind the tab bar, with the data credit set on the grass above it. `FieldGrain` lays fixed-seed blades over the turf and wears thin spots in the chalk; the line of scrimmage stays clean. Names sit against their dots in bold condensed white with a shadow (`FieldNamePlacement`). Along a tight line they alternate above and below, so there are no pointer lines.
- **Schedule:** the season is a plain heading with the record opposite. Cards are square-cornered. Each game card gives the opponent's code and its helmet separate columns, and names the result once, in the badge beside the score. `TeamHelmetView` paints a highlight, a dark underside and a shadow over the flat helmet render, and on schedule cards rings it in the card's text color so a shell never disappears into a matching ground. A bye is a patch of the team's own field running into its home end zone. The next-game card has a helmet at each edge with the countdown between; a game with no kickoff time counts days.
- **Bright color:** the first of the kit's own colors that is saturated and reads on the surface (Seahawks green). A team without one uses its light color: white for the Colts, silver for the Raiders. Text on it is `onBright`.
- **Stripe:** `trim`, two lines in the team's own colors, set as a rule under a scorebug half or a header. `UniformStripeView` draws it as a horizontal strip.
- **Buttons are flat:** `.depth(.team(fill:label:))` is a flat fill in the bright color. No gradient, no lighting. Gradients stay on the two-team next-game card only, and lighting stays on uniform artwork.
- **Visor tabs:** `DepthVisorBar` is a smoked-glass pill in the surface color with the selected tab filled in the bright color, or in white where the bright color is under 3:1 on the surface (the Bills). It is the bottom tab bar and the conference picker. Both are full pills. No yard lines. The bottom bar is drawn over the system tab bar's footprint, as the edit bar is.
- **Tabs and header:** the root tabs are Field, Compare and Uniforms, the places that are not one team's page. The team page has one header row: the brand mark, the team picker (abbreviation and chevron, opening the 32-team list by conference, with no search of its own), search and the account button, then the unit tabs. Search stays next to the account button on every root tab, so it holds its place where there is no picker. On a team's Schedule and Stats the mark becomes a "Field" back button. There is no page switcher.
- **Search:** one sheet over teams, uniforms and players, always in that order on every tab. The field is large text on a single rule with the round close X beside it, not the system search bar or a boxed field. Before anything is typed it shows recent picks, never a team grid. Teams carry their circled logo, players their latest headshot and uniforms their jersey, as rows. A team's name brings its current uniforms (past ones behind "See all") and up to ten players, the depth chart's starters with skill positions first. A year narrows uniforms to those worn that season, and with a team name offers that season's depth chart. A team or player opens on the field; a uniform opens on its page in Uniforms. The uniform archive has filters only.
- **Wristband:** `TeamWristband` is a quarterback's play-call wristband: white laminated cards in a clear stitched window, with black ribbed elastic above and below, in its own colors whatever the team. A low tab at the trailing edge names the current formation or page and sits clear of the players. The band slides in from that edge and closes by its X or a tap outside. It is a fixed card: it can't be dragged or pulled to refresh, and only the formation list and the jersey carousel scroll. It has no title. It holds Schedule (next game) and Stats (record), the unit's formations with their share of snaps in plain words, the field's actions with an icon each, and a small "Report a lineup issue" link on the lower elastic. Yellow marks the current selection and nothing else. A past season prints no current-season notes. Picking a formation closes the band before the players move. The jerseys are a carousel: the middle one is worn and named in full, and changing it leaves the band open. Special teams has no formations, so its jerseys are always out. On Schedule and Stats it holds only the three pages. The true-scale field keeps its own formation menu. Accessibility text sizes keep the page switcher and the ••• menu.
- **Compare:** a scorebug, the two teams side by side, each half on that team's own surface and card art with a line in two of its uniform colors (`trim`: green over silver, or white edged in red) and its helmet at the outer edge. Below it, each stat is a label between two cells. The leader's cell is plain team color, outlined, with no art; the other is a quiet dark cell with muted text. Efficiency shows points scored in place of the play count. The page itself is the plain neutral navy (`UniformCompare.ground`), tab bar backing included, so it favors neither team and never follows the current one.
- **Stats:** one screen, in order: the coach with the record level at the right, the `trim` line, a one-line headline, scoring per game against last season, and the four unit blocks. Everything else sits below under More. The headline names a stat the team leads the league in (`StatsHeadline`), else the season's story. `UniformCallSheet` circles the headline's stat in yellow and the lowest bottom-five rank in red by hand, with a handwritten note. Both marks are decoration: VoiceOver reads the rank, and they are left off when the blocks stack at accessibility sizes. Labels are all one size.
- **Unit stats:** titled for the team ("Seahawks offense") on the header art at a fifth of its strength, with Best, Worst and Rank named once over the columns. Tapping a stat opens a bar for each of the 32 teams in place (`LeagueStatChart`), one at a time. The values come from `leagueSeasonStats`, read only with the look on; without them the rows still show and don't open.
- **Player card:** a printed card on cream stock (`CardStock`), the same cream for every team. The team's image fills the front behind the photo, and the team's name runs across it behind the player's head, in `cardAccent`, over a slanted stripe: the Seahawks' feathers, or the accent with a white line under it. The back is a season table (`PlayerCardTable`) with a career row and two marks; more than nine seasons roll the oldest into one row. The card is laid out in 330 by 462 units and scaled to the screen, so its type does not follow the text size setting; the page repeats every fact at the reader's size. The front's bottom trailing corner is bent up and tugs once when the card appears; the back rests flat. Tapping the card, or dragging that corner across it, lifts the card, turns it over and sets it down; the corner is its own named button for VoiceOver. With Reduce Motion there is no tug or drag and the faces swap at once.
- **Career deck:** on the player page itself, with older stays fanned behind the card's trailing edge. Swiping deals through them and a row of teams and years jumps to one. An older card shows only the photo and number that team's own roster gives, and initials when it has none, never the player's current jersey. It links to that team's page.
- **Player page:** under the card, in order: position and status, facts as large figures, this season against the last (`PlayerSeasonSheet`), depth chart with the number first and the player's own row filled, known for, news, bio, then every season.
- **Team strip:** every card except the current team's carries a strip with the crest, the team and the years ("Vikings 2024 ›"). It pushes that team's page (`PastTeamPageView`) on the profile's own stack, opened on the player's last season there, so back returns to the profile. Each card's headshot is from that stay when the team's roster for those seasons has one. The same rows list past teams lower on the page. The strip and rows are separate VoiceOver elements with 44pt targets.
- **Every other screen:** sheets, settings, sign-in, onboarding, prompts and state messages read `\.depthChrome` (`Depth/Support/DepthChrome.swift`), which gives the page as the ground, an opaque step up from it as the card, the bright color as the fill, and a mark for links and checkmarks lightened to 4.5:1. The player, deck, stats reference, coaches and season pages sit on the current team's page too, whichever team the player is on; the player's own color is lightened until it reads there. A page in the Depth Charts stack calls `publishesGround()` so the tab bar backing matches it. With the flag off it returns the app's own tokens. New screens use it instead of `DesignTokens.Colors.bg` and `accent`.
- **Uniform archive:** the root sits on the current team's plain color. Each team card carries that team's own art, which may differ from its header, with a soft shadow behind the jersey; words may run behind the jersey. A pushed team or uniform page takes that team's look, tab bar backing included. The figure stands on a flat panel; lighting stays on the artwork.
- **Switches:** the on color is the bright color toned down until the white knob shows (Colts, Raiders); neutral pages use red.

## Do's and Don'ts

### Do:

- **Do** use the Five-Step Type Scale for all chrome labels (micro 9 / caption 10 / label 11 / body 12 / title 13 px). Same-purpose text, same step.
- **Do** route team-color-dependent text and interactive elements through curated uiAccent/onAccent, never raw brand hexes (Two-Voice Rule).
- **Do** compose every UI surface from `web/components/ui/` primitives. Before hand-rolling a styled element, check what exists — extend with a prop before forking a new component.
- **Do** use fill-based state changes for active/selected states — accent fill + on-accent text. No outlines, no glows, no scale bounces for state.
- **Do** use white-alpha borders at 1 px to differentiate surfaces. Emphasis via opacity (6% → 14%), never width (Hairline Rule).
- **Do** use the shared `Intent` vocabulary (`primary` / `secondary` / `ghost` / `danger`) across all component variant props. Never invent per-component visual names.
- **Do** use the z-index scale (dot 10 → dotSelected 20 → popover 30 → backdrop 40 → panel 50). Never hardcode a z-index value.
- **Do** use skeletons sized to eventual content while data loads; never let a component render its post-load shape from data that hasn't arrived.

### Don't:

- **Don't** use generic 3-column white-card grids, centered-everything layouts, decorative blobs, or icon-in-colored-circle rows. (Prior design review guardrails, still in force.)
- **Don't** style text, dots, or interactive elements with `primary` (the raw team brand color) when `uiAccent` is the curated legible alternative for dark backgrounds.
- **Don't** hand-edit team colors in the database or seed files — they are machine-owned by the weekly ESPN ingest. Corrections happen in the transform.
- **Don't** invent z-index values at the call site. Add a new tier to the scale instead.
- **Don't** use arbitrary font sizes outside the five-step type scale for chrome text. Per-container one-offs (display numerals, field labels) are acceptable and deliberately outside the scale.
- **Don't** add drop shadows to chrome surfaces. Shadows appear only on physically floating elements (Shadow Means Floating).
- **Don't** hand-roll a styled `<button>` or `<div>` group when a `web/components/ui/` primitive covers the use case. "One-off" is how the same control gets rebuilt five different ways.
- **Don't** commit without running `npm run format`. Prettier is the only style authority.
- **Don't** delete curated archive rows. Retirement is a flag, never a delete — archives are append-only.
- **Don't** enable RLS on a new table without shipping a read policy in the same migration.
