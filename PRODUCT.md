# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

Football enthusiasts with a favorite team who want to understand the whole NFL: who is on the field, what is changing, and why their team wins or loses. They open depth often during the season, around game time and between games. Features are built for daily use by an engaged fan and must still make sense to a first-time user.

## Product Purpose

Mission: help people become more knowledgeable football fans, from knowing who's on the field to understanding why their team wins or loses.

*Know what's changing. Understand why it matters.*

Three pillars:

- **Stay informed:** what changed on a roster, depth chart, schedule or result.
- **Understand football:** why it matters: how the field, the stats and the context explain wins and losses.
- **Explore your curiosity:** go beyond your own team: other teams, history, uniforms, comparisons.

Shipped today: the 32-team depth chart rendered on a football field with offense/defense/special teams, player cards with bio and stats, team feed and season storylines, league highlights, schedule, playoff bracket, team comparison, a multi-era uniform archive, historical formations, search, notifications and shareable chart links.

The mission describes where depth is going; describe only shipped functionality as existing.

The canonical statement of the mission lives in the maintainer's private project knowledge base (the Depth project README). This file is the operational copy for agents; whenever the mission changes, both are updated in the same change.

## Positioning

The field experience is still the core differentiator. Depth-chart data exists elsewhere; depth renders the roster as a living formation on an actual field — one dot per player, tap for the card. Depth builds understanding on that base: the field shows who's playing, and the context around it explains what changed and why it matters. Fidelity of the underlying data serves both.

## Operating Context

- Data rhythm: scheduled GitHub Actions ingest the unofficial ESPN APIs twice daily (15:17 and 20:17 UTC, `.github/workflows/ingest-espn.yml`) and nflverse stats, schedules, and market lines twice daily an hour after each (16:17 and 21:17 UTC, `ingest-nflverse.yml`). Post-game score refreshes run separately (`ingest-scores.yml`). Both write Supabase Postgres. A failed ingest can leave source data stale but never blocks a deploy.
- A feature request with no named target defaults to iOS only.
- Uniform art is published from the repo to the `stats` file host; the policy and support pages live on the product website, in its own repository.

## Capabilities and Constraints

Confirmed functionality:
- Native SwiftUI app at the repo root (same Supabase backend, its own design system) — the product. The web app has been retired.

Durable constraints:
- Team colors are machine-owned: every ESPN ingest run (twice daily) overwrites `brand_colors` wholesale; corrections happen in the transform (`backend/lib/espn/transform.ts`), never by hand-patching.
- Two-tier team-color system with different jobs: brand-true colors on large controlled surfaces, curated legible accents for text and interactive elements; every curated pair passes WCAG-AA contrast tests enforced in CI.
- Curated archives are append-only: retirement is a flag, never a delete.
- Untrusted input degrades, never throws — share params, query params, and ESPN payloads return null/skip on malformed data.
- A team page ships exactly one team's data to the client.
- Launch gates are compiled-in feature flags (`Depth/Support/FeatureFlags.swift`), so launching a feature takes an app release.

## Brand Commitments

- Name: **depth** — lowercase wordmark (Rows3 icon + text), header top-right opposite the switcher.
- The dark visual world (`#15161a` ground, near-black blue-gradient cards) is the identity: extend it, don't relitigate it. No generic 3-column white-card grids, no centered-everything, no decorative blobs, no icon-in-colored-circle rows.
- iOS is its own native design, not a port of web's UI.

## Evidence on Hand

- Live pipelines produce real rosters for all 32 teams; a static seed fixture (`backend/lib/teams/`) supports tests.
- No testimonials, press, benchmarks, or marketing claims exist; never fabricate them.

## Product Principles

1. **Daily-use bar, public polish floor.** Features used every day must still satisfy a first-time user; neither bar is lowered for the other.
2. **The field is the anchor.** A casual fan should be able to name every starter from the field. The surfaces around it help that fan understand what changed and why it matters; every surface either moves a fan toward that understanding or gets out of its way.
3. **Narrative before ledger.** Lead with the one verified story a fan should understand, support it with a small amount of context, and reserve exhaustive statistics for an explicit deeper destination.
4. **League data is curated carefully.** Machine-owned values stay machine-owned, curated history is append-only, correctness beats convenience. Comparative claims require a verified source and a meaningful comparator; never invent context to make a number sound important.
5. **Degrade gracefully.** Bad input, missing data, or a failed ingest costs a fallback or a stale run — never an error screen.
6. **Native where it lands.** The build surface is iOS. The shared backend is the only cross-surface seam.
7. **Stats answer football questions.** Organize stats around a question a fan actually has, make existing stats more useful before adding new standalone tables, and prefer computed insights from verified data over depending on editorial or generated content.

## Accessibility & Inclusion

- WCAG AA contrast is a tested product requirement for every curated color pair (≥ 4.5:1, enforced via data-looped tests like `backend/lib/__tests__/uniforms.test.ts`).
- Mobile-first is the primary usage scene: glanceable during games, one-handed reach respected.
- The iOS app runs Apple's accessibility audit on its main screens before each release.
