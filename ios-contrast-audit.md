# Redesigned iOS UI contrast audit

Audit completed 2026-12-28. Tested commit: `a74fa8fa2066b573d70c2743a6292dce4a059764` (`origin/main` at audit time). The branch was later fast-forwarded to `03a2a01d`; the two later commits touch uniform art and skill docs only. Configuration: iPhone 17 simulator (UDID `00905F20-06BF-4A64-80C4-A87789F0F3B8`, iOS 26), Debug hermetic fixture build, `uniformLook` on.

Scope: text and enabled controls on team-colored, textured, or translucent backgrounds, grouped by shared component, background treatment, and state. Thresholds: **4.5:1** normal text; **3:1** large text (18 pt regular or 14 pt bold and up); **3:1** required control icons and boundaries.

## Method

- Source inventory of uniform-look screens and shared components: Team header, Stats, Compare, Uniforms, Schedule, Player profile, Feed, Search, Settings, Onboarding.
- Contrast ratios computed over the 32 home team looks in `TeamLookTests.homeColors` with the same `TeamLook`, `TeamSurfaces`, and `readableTextOn` rules used by the app. Alpha composites use sRGB blending.
- Rendered every team's `TeamArtView.card` art (170x104 at 1x) and measured the maximum pixel luminance in the left 55% text column for the Uniforms card subtitle. The temporary test helper was reverted.
- Captured Bills, Dolphins, and Seahawks screens on the fixture build with a temporary UI test helper, since reverted. Screenshots are scratch artifacts and are not committed.
- These are measured token, composite, and rendered-art values. Not every screen was captured in the simulator for every team.

## Coverage matrix

| Surface | Coverage | Result |
| --- | --- | --- |
| Team header, art, team chip, switcher | 32 token pairs plus computed bounds; no art pixel sample under all header text | Pass for white text (white on art cap 5:1). Raw muted text moved to finding 2. |
| Visor bars and glass pills | Excluded by `AccessibilityUITests`; code bound only | **Not verified on rendered glass** |
| Stats overview and unit blocks | 32 teams by code; Bills simulator capture | **Findings 1, 2** |
| Compare scorebug, tables, stat cells | 32 teams by code; Bills vs Dolphins capture | Core pairs pass. Border issues are design judgment (findings 6, 7). |
| Uniforms archive, team page, kit page | 32 rendered team-card samples; Bills capture | **Finding 3**. Other chrome pairs pass. |
| Schedule: next game, game grid, bye | 32 opponent primaries by code; Bills schedule capture | **Findings 4, 5** |
| Player profile, trading card, deck | Token checks and earlier captures | Pass measured pairs. Wordmark is decorative. |
| Feed, search, settings, onboarding | Token checks and code review; not all screens re-captured | No new failure in measured pairs. Pixel audit is a gap. |

## Findings

| # | Screen, component, state | Affected teams | Ratio vs threshold | Reproduction | Worst-case evidence | Proposed shared fix |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Uniform Stats, unit block header "See all" and chevron (normal text, 12 pt) | All 32 (fixed palette) | Ball security **3.71:1**, Special teams **4.33:1** vs **4.5:1** | Stats, then Ball security or Special teams block, then "See all" | Bills capture shows both headers | Darken header colors to `#AA650C` (4.59) and `#1E8658` (4.56), or move the caption onto a dark scrim |
| 2 | Uniform Stats header: coach detail line and headline detail line using raw `textMuted` `#A5ACAF` over the team band or art | 30 of 32 fail on highlight; 12 also fail on flat surface | Min **2.22:1** (Jets lightest ground), **2.77:1** (Bills highlight) vs **4.5:1** | Stats header detail lines on a bright-highlight team | Bills capture shows the gray coach detail over blue art | Use `chrome.mutedText` on the band and `TeamLook.artMutedText` over art in all uniform Stats header lines |
| 3 | Uniforms archive team-card subtitle `teamShortName` (`textSecondary` `#DFE5F0`) over `TeamArtView.card` | 23 of 32 measured in the left text region (e.g. Cowboys, Eagles, Commanders 3.95; Seahawks 4.10; Bills 4.27) | Min **3.95:1** vs **4.5:1** | Uniforms, By team grid, team card subtitle | Bills grid capture | Use `cardLook.artMutedText` for the subtitle, as `kitCountLabel` already does. Add an art-text token test against luminance 0.16. |
| 4 | Schedule `UniformGameCard`: week/date captions at `label.opacity(0.85)`, and footer date labels over `black.opacity(0.32)` | 10 teams: Panthers, Bengals, Broncos, Lions, Chiefs, Chargers, Dolphins, Saints, Steelers, Buccaneers | Min **2.23:1** (Panthers footer), **3.52:1** (Chargers week caption), **3.81:1** (Panthers week caption) vs **4.5:1** | Schedule game cards versus those opponents; Bills fixture shows Lions (3.99) and Chargers (3.52) | Bills schedule capture | Choose pure white or black by maximum contrast on primary (min 4.72 across 32), remove 0.85 opacity, and flip footer scrim polarity for dark labels |
| 5 | `NextGameCard` white text over `black.opacity(0.22)` on raw opponent primary | Saints **3.00:1**, Steelers **2.88:1** (2 of 32) | **3.00:1 / 2.88:1** vs **4.5:1** | Next game card with Saints or Steelers as opponent | Not captured: Bills fixture next game is Dolphins | Raise the scrim to at least 0.40 (4.78 / 4.62), or use the opponent's `TeamLook.surface` |
| 6 | Compare leader cell outline at `underline.opacity(0.8)` over `surface` | Ravens 2.78, Bears 2.56, Cowboys 2.66, Lions 2.80, Jaguars 2.48 | **2.48–2.80:1** vs **3:1** border | Compare, By team, leader cell | Compare scorebug capture | **Design judgment:** cell is not a control and the white value still marks the leader. Full-opacity underline restores at least 3:1. |
| 7 | Compare empty scorebug "Pick a team" dashed border `white.opacity(0.3)` on `quietFill` | All teams | **2.69:1** vs **3:1** boundary | Compare with one slot empty | Compare scorebug capture | **Design judgment:** label text has 16.18:1, so the border may be optional. Otherwise raise border opacity. |

Classic look note: with `uniformLook` off, the Compare slot abbreviation uses `TeamSurfaces.mark` as 12 pt text on a tinted neutral ground. 14 of 32 teams fall below 4.5:1 (Falcons, Bills, Texans, and Giants 2.03–2.54). This route is outside the redesigned UI scope.

## Root causes

1. Raw neutral tokens (`textMuted`, `textSecondary`) are used on team-colored or art backgrounds where curated `chrome.mutedText` or `artMutedText` is needed.
2. Alpha is applied to labels already near the threshold, or a dark scrim is too weak over raw team primaries.
3. Fixed unit colors were not checked for small text, only for large text.
4. Low-alpha outlines carry state or control boundaries.

## Verification gaps

- All 32 team UIs were not rendered end to end. Token pairs and card pixels were calculated programmatically; only Bills views were captured in the simulator.
- The visor bar and root tab bar glass still lack a rendered-pixel contrast check. The existing accessibility audit excludes them.
- Worst-case next-game captures (Saints or Steelers) and glass over scrolling content were not captured.
- Classic look, Increase Contrast, and accessibility text sizes were not re-audited.
- The audit changed no app code. `TeamLookTests` covers static token pairs, but it does not test raw `textMuted` on team bands, `artMutedText` against the art luminance cap, unit header colors, schedule raw primaries, or Compare outlines.
