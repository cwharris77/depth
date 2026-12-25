<!-- BEGIN:nextjs-agent-rules -->
# This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` before writing any code. Heed deprecation notices.
<!-- END:nextjs-agent-rules -->

# depth — agent operating manual

Read this before writing any code under `web/`.

> **iOS-first.** The product is the native SwiftUI app at the repo root. The web app has been
> retired: `web/` now hosts the uniform art, the privacy, support and terms pages, and redirects
> to the product website, next to the shared backend (Supabase, ingest, fixtures). No page reads
> the database. For anything iOS-specific, [`../CLAUDE.md`](../CLAUDE.md) is the operating manual.

## 1. What this app is

**The product is the native iOS app** (repo root) — an interactive NFL depth chart viewer:
pick any of the 32 teams, see the depth chart on a field, tap a player for bio/stats.
Stack: SwiftUI · Swift 6 strict concurrency · SwiftData (offline cache) · Supabase
Postgres · XcodeGen. Read [`../CLAUDE.md`](../CLAUDE.md) for its operating manual.

`app/` and `components/` hold only the legal pages and their primitives. `public/uniforms/` is
loaded by installed iOS builds, so its paths must keep resolving. `lib/` holds ingest, domain
logic mirrored in Swift, and uniform art source. Stack: Next.js 16 · TypeScript strict ·
Tailwind 4 · Vitest.

Data flow (one direction, no shortcuts):

```
ESPN and nflverse
  → scripts/ingest-*.mts       (scheduled GitHub Actions; STRICT=1 in CI)
  → Supabase Postgres          (schema = supabase/migrations/, types = lib/database.types.ts)
  → iOS DepthRepository        (../Depth/Data/DepthRepository.swift)
  → DepthChartFieldView        (SwiftUI, receives ONE resolved roster per screen)
```

## 2. Architecture invariants

These are settled. Do not "improve" them; changing one is a design decision, not a
refactor (see §6). These govern the shared backend; iOS has its own in
[`../CLAUDE.md`](../CLAUDE.md) §2. Cross-language domain fixtures keep the shared pure logic
identical between TypeScript and Swift.

1. **Web pages never read the database.** They are static.
2. **`lib/teams/` is a build-time seed and test fixture, not live data.** `league.ts`
   supplies the identity seed (id/city/name/abbrev) the ingest loops over. Conference,
   division, rosters, and ESPN brand colors are ingested; jersey palettes come only from
   the curated uniforms archive.
3. **`brand_colors` is machine-owned.** The weekly ingest overwrites ESPN's identity
   colors there. Never use those rows for a jersey or app chrome while a current uniform
   exists; never hand-patch them.
4. **A kit stores three colors; the app decides where each one goes.** `primary/secondary/
   accent` are the exact palette of a real jersey, and nothing else is stored. Every
   surface — fill, ring, mark, text-on-a-fill, the player-card numeral — resolves from
   those three at render time through `lib/utils/team-surfaces.ts`, mirrored in
   `../Depth/Domain/TeamSurfaces.swift` with 105-kit fixture parity. Call sites ask for a
   surface and never compose contrast logic themselves. `uiAccent/onAccent` still exist as
   Postgres columns for iOS builds already on devices; their frozen values live in
   `lib/uniforms/legacy-accents.ts`, only the seed generator reads them, and no resolver
   may (`JerseyColors` makes it a compile error).
5. **`public/uniforms/` paths are a published contract** with installed app builds.
6. **Untrusted input degrades, never throws.** ESPN fetches retry with backoff.
7. **Ingestion is decoupled from deploys.** `ingest:espn` is never part of
   `next build` or CI-for-PRs; a failed ingest leaves the DB one run stale, never
   blocks a deploy. Keep it that way.
8. **`lib/database.types.ts` is generated** (`npm run db:types`, reads *local*
   Postgres). Never hand-edit it; regenerate after every migration and commit it in
   the same PR.
9. **Uniforms are fully curated and append-only.** The archive never deletes a kit;
   retire one with `year_end` + `is_current=false`. ESPN never writes this table.
10. **RLS is on for every table.** The base tables carry a permissive
    `"public read"` policy so clients read them with the anon key; per-user
    tables are owner-only. Writes rely on the service-role ingest bypassing RLS. Never
    enable RLS on a *new* table without a read policy for whoever reads it (anon for
    public data, `auth.uid()` for private), or that reader breaks.
11. **Published data stays decodable by every supported app build.** Before an ingest,
    schema, or API change writes a value an installed client cannot decode, ship the
    compatible binary, confirm its App Store release, and use the existing forced-update
    flow to block older builds. Only then run the backfill or enable the new payload.
    A merged PR, TestFlight upload, or a configured-but-unenforced minimum build is not
    sufficient. The *mechanized* version of this rule: `npm run check:ios-compat` (CI
    job `ios-compat` in `.github/workflows/ci.yml`) flags destructive migrations on PRs —
    they must carry a `-- IOS-COMPATIBILITY:` annotation and update
    `../ios-release-compatibility.md` (the release contract) in the same PR.

## 3. Conventions

### Code

- **Formatting is Prettier's job, enforced by CI.** `.prettierrc` (single quotes,
  100 width, es5 trailing commas, bracket-same-line) is the only authority — never
  hand-align or argue style. `npm run format` before committing;
  `npm run format:check` is a CI gate. `.prettierignore` exempts generated files
  (`lib/database.types.ts`), `lib/espn/fixtures/`, markdown, and `supabase/` — keep it
  that way. Note it does **not** cover `fixtures/domain/`, so regenerating the
  cross-language fixtures always leaves a format diff until `npm run format` runs.
- **Public-source comments explain implementation, not internal process.** Add a concise
  role comment only when it helps; inline comments may explain concrete behavior,
  constraints, API or library choices, workarounds, stable contracts, and cross-file
  technical couplings. Never include ticket IDs, private documentation paths, people's
  names, model or agent names, legal or sourcing stance, product-decision history,
  research/review provenance, or temporary planning history. Internal context belongs in
  private project notes, not in this repo. `npm run check:public-comments` enforces this.
- **Pure logic lives in `lib/` with colocated tests** (`lib/__tests__/` or next to the
  file in `lib/espn/`). Components stay thin; anything worth testing gets extracted
  into a pure function first. `lib/` itself is area-scoped: React hooks live under
  `lib/hooks/<area>/` (e.g. `lib/hooks/depth-chart/`), non-hook helpers under
  `lib/utils/<area>/` — flat directly in `lib/hooks/`/`lib/utils/` only when genuinely
  cross-cutting (`lib/utils/colors.ts`). `lib/types.ts`,
  `lib/database.types.ts` and `lib/class-names.ts`
  (the `cn()` helper) stay at `lib/` root; ingest/domain subtrees (`lib/espn/`,
  `lib/nflverse/`, `lib/teams/`, `lib/uniforms/`, `lib/sportslogos/`, `lib/supabase/`)
  are untouched by this split. Add a new area folder before defaulting a new hook or
  util to the flat catch-all.
- **Data-integrity tests loop over the data**: one generated `it` per row/team (see
  `uniforms.test.ts`), so a failure names the offending row.
- **Imports use the `@/*` alias.** Package manager is **npm** (package-lock.json).
- **No new dependencies without asking.** A short dependency
  list is a feature.

### Process

- **One concern per PR.** Big multi-layer features split into stacked PRs by layer
  (PR1 data, PR2 UI) using GitHub's native `gh stack` workflow, not
  manual base-then-retarget. A stack is a **linear chain** where each PR targets the
  branch below it, bottom → `main`; GitHub auto-re-targets each upper PR to `main`
  when the one below lands, so **never write "retarget to main once #N merges"** — that's
  the old manual way. Build it with `gh stack init <branch>` → commit →
  `gh stack add <next>` per layer → `gh stack submit` to open all linked PRs at once;
  merge with the stack UI or `gh stack merge`. Stacks only make sense for **linear
  dependency chains** (data → UI); parallel independent work stays separate PRs, and
  all layers must live in this repo (no cross-fork stacks).
- **Conventional Commits** for commits and PR titles. Scopes in use: `ios`, `uniforms`,
  `nav`, `search`, `player`, `field`, `depth`, `card`, `switcher`, `teams`, `colors`,
  `espn`, `ingest`, `supabase`, `scripts`, `pwa`, `seo`, `theme`, `layout`, `ci`,
  `specs`, `readme`, `auth`. Types include `a11y:` and `design:` where apt. Most work now
  scopes `ios` (see [`../CLAUDE.md`](../CLAUDE.md)). **`design:` is for a change to how something looks
  that fixes nothing broken** — "I wanted a different look" is not a bug, and titling it
  `fix:` files it under Bug Fixes in the release notes. It covers restyles that add no
  capability too, so reach for it over `feat:` when the diff only changes appearance.
  `style:` stays what it has always been here: code formatting, never visual design.
- **Squash-merge only** (`gh pr merge --squash`). Never merge-commit, never rebase-
  merge, never delete or force-push `main`.
- **PR bodies follow the house shape**: `## What` / `## Why` / `## Tests` (or
  `## Verification`), ending with the "Generated with Claude Code" footer. The
  verification section carries *evidence*, not claims — test counts, and a "Verified
  live: …" line describing what was actually seen in the browser. **Start every PR
  from the template** (`../.github/pull_request_template.md`) and keep its sections —
  agents: `gh pr create` without `--body`, or pass `--body-file` on the template, so
  those sections stay in. The App Store capture flow
  (`../scripts/capture-appstore-screenshots.sh`) is separate tooling.
- **Vercel preview browser QA starts with the bypass URL.** Protected preview
  deployments use Vercel's Protection Bypass for Automation. Keep the token only in
  `.env.local` as `X_VERCEL_PROTECTION_BYPASS`; never commit it. Before opening a
  `*.vercel.app` preview in an agent/browser session, run
  `npm run preview:bypass-url -- <preview-url>` and navigate to the printed URL first.
  It appends `x-vercel-protection-bypass` and `x-vercel-set-bypass-cookie=1` so Vercel
  sets the bypass cookie; later same-domain navigation can use the normal preview URL.

## 4. Mistakes you will make here unless you follow these rules

Each is named for what it looks like in a diff. iOS-specific failure modes are in
[`../CLAUDE.md`](../CLAUDE.md) §2-4 and [`../.claude/rules/swift.md`](../.claude/rules/swift.md).

1. **Training-data Next.js.** You write `middleware.ts`, old metadata APIs, or
   pages-router idioms. *Rule: read the matching guide under
   `node_modules/next/dist/docs/` before touching any Next API (top of this file).*
2. **The wrong surface resolver.** You paint a mark that floats on the page with
   `teamRing` (which may borrow its contrast from the fill it encloses, so it can return a
   hex that vanishes on `#15161a`), or you label a team-colored fill using a resolver
   measured against a *different* ground — the bug that rendered Seahawks `#69BE28` on
   `#69BE28`, contrast 1.00, for 21 of 32 teams. *Rule: `teamFill` for a body, `teamRing`
   for a band around a known fill, `kitMark` for anything on the page ground, and a label
   is ALWAYS derived from the exact color behind it. Never invent a hex — uniform hexes
   come from a named source and get a comment citing it.*
3. **Hand-editing `lib/database.types.ts`.** It typechecks, then the next
   regeneration silently reverts your change. *Rule: only `npm run db:types` writes
   that file; migration and regenerated types land in the same PR.*
4. **"Fixing" `league.ts`.** You update a team's colors or division in the fixture and
   expect the app to change. *Rule: current jersey colors come from `uniforms`; ESPN
   identity colors live in `brand_colors`; conference/division come from ESPN ingest.*
5. **Coupling ingest to build.** You add `ingest:espn` to CI/`next build` "so data is
   fresh". *Rule: ESPN is an unofficial API; ingestion failures must never block a
   deploy (invariant 7).*
6. **Deleting curated history.** You remove a retired kit "because it's unused".
   *Rule: archives are append-only; retirement is a flag (`isCurrent`/`yearEnd`),
   never a delete.*
7. **Enabling RLS on a new table without a read policy.** You add a table, turn RLS on
    to satisfy the advisor, and its reader silently gets zero rows. *Rule: ship the read
    policy in the same migration as `enable row level security` — anon for public data,
    `auth.uid()` for per-user (invariant 10).*
8. **Internal process leaking into public source.** Ticket IDs, private documentation
    paths, people's or model names, legal or sourcing stance, private decisions,
    research/review provenance, and temporary planning history do not belong in source or
    in the repo's Markdown. *Rule: keep comments only when they explain
    implementation behavior or a stable public fact (§3).*
9. **Kitchen-sink PRs.** You fix the task plus three things you noticed. *Rule: one
    concern per PR; out-of-scope findings go in the PR body or a spec, not the diff.*
10. **Claiming done without evidence.** "Should work now." *Rule: the quality bar in
    §5 is a checklist; a claim of done cites `tsc`/`vitest` output and a live check.*
11. **Format drift.** You hand-format, or commit without running Prettier, and CI
    goes red (or the next PR carries your format noise). *Rule: `npm run format`
    before every commit — the repo is already fully formatted, so any format diff
    you create is yours.*

## 5. Quality bar per deliverable

Adjectives don't count; these boxes do.

**iOS-first:** most PRs are iOS-only — their full checklist lives in
[`../CLAUDE.md`](../CLAUDE.md) §5 (targeted `xcodebuild -only-testing:`, `xcodegen generate`,
fixture regen, `DesignTokens.swift` sync). The web-toolchain checks below apply only
when the diff touches `web/`.

**Any code PR**
- [ ] Web-touching diff only: `npm run format:check` clean; `npx tsc --noEmit` exits 0; `npm test` green, new pure logic has new tests (malformed/empty input included)
- [ ] UI-visible change verified in the running app — web: browser; iOS: simulator — PR body says what was seen
- [ ] Diff contains only the stated concern; no unrelated reformatting
- [ ] New/changed comments explain implementation behavior or a stable public fact and
      contain no ticket IDs, private documentation paths, people's or model names, legal
      or sourcing stance, product-decision history, or review provenance
      (`npm run check:public-comments -- --changed-since main`)
- [ ] Conventional-commit title with a scope from the list in §3
- [ ] PR body starts from `../.github/pull_request_template.md` (What/Why/Tests/Screenshots
      + footer)
- [ ] No new dependency (or explicit sign-off recorded in the PR body)

**Schema change (additionally)**
- [ ] New file under `supabase/migrations/`, never an edit to an applied migration
- [ ] `npm run db:types` rerun; regenerated types committed in the same PR
- [ ] Ingest/seed writes are idempotent upserts; provenance scoping respected
- [ ] RLS untouched (or the PR is the auth phase and ships read policies)
- [ ] `npm run check:ios-compat` passes — destructive migrations carry a
      `-- IOS-COMPATIBILITY:` annotation and update `../ios-release-compatibility.md`

**iOS app (additionally)** — see [`../CLAUDE.md`](../CLAUDE.md) for the full iOS
operating manual (architecture, conventions, parity mechanisms). Quality-bar summary:
- [ ] Targeted test runs only, never the full suite: `xcodebuild -project Depth.xcodeproj
      -scheme Depth -destination 'platform=iOS Simulator,id=…' test
      -only-testing:<Suite>/<Test>` scoped to the suites the diff touches
      (DepthTests for data/domain, DepthUITests/AccessibilityUITests/ShareUITests for
      the flows changed). This is a pre-release app — the full run is minutes long and
      not worth it on every change.
- [ ] `xcodegen generate` run and `Depth.xcodeproj` committed if `project.yml` changed
- [ ] `fixtures/domain/*.json` regenerated (`npx tsx fixtures/generate.mts`) if
      `formations.ts`/`roster.ts` changed
- [ ] `../Depth/Support/DesignTokens.swift` updated in the same PR if a shared web
      token changed

**Curated data (kits, seeds)**
- [ ] Every hex is a named palette entry, never an inline literal in a layer
- [ ] Resolver tests pass for every new row: each surface returns one of the kit's own
      three colors, white, or the app ground — never an invented hex
      (`lib/__tests__/team-surfaces.test.ts` loops the archive, one `it` per kit)
- [ ] Append-only respected; ids follow `${teamId}-${slug}-${yearStart}`

**Ingest / script change**
- [ ] Pure transform logic stays in `lib/espn/` with tests; the script stays I/O glue
- [ ] Fetch paths retry; a partial run is recorded (`ingestion_runs`) and STRICT
      semantics preserved
- [ ] Still runs standalone via `npm run …` with `.env.local` auto-load

## 6. When uncertain — escalation rules

**Proceed without asking** when the work is covered by an approved spec, or is a bugfix/small feature that follows the
invariants above. Locked decisions in a spec are settled — implement them; do not
relitigate.

**Ask first (blocking)** before any of:
- adding a dependency,
- a schema change not written in an approved spec,
- enabling RLS, touching auth, or anything that writes to the hosted DB outside a
  migration or the existing ingest script,
- changing CI, the ingest cadence, or repo secrets,
- removing user-visible behavior (even "obviously dead" — it may have shipped by
  decision),
- reverting or disabling a previously-adopted architectural setting (a `next.config.ts`
  feature flag like `cacheComponents`, a caching strategy, a build-time toggle) to
  route around a conflict with your current task — even when the conflict is real and
  the revert would fix your task's symptom (shipped near-miss: a ticket asking for
  `dynamicParams = false` hit a real Next.js constraint — `cacheComponents: true` is
  all-or-nothing and incompatible with route-segment `export const revalidate` — and
  silently reverted Cache Components app-wide to route around it, undocumented in the
  PR, without verifying the revert actually fixed the target page; it didn't). *Surface
  the conflict and the trade-off instead of resolving it unilaterally — check `git log`
  for why the setting was adopted before touching it.*

**Flag in the PR body but proceed** when a spec has drifted from the code it
describes: the code is the truth for what exists; the spec is the truth for what to
build next. Adapt mechanically (renamed file, changed signature) and note the drift.
If the drift is *conceptual* (the spec's approach no longer fits), stop and ask.

**Stop and report — do not work around** when: tests fail for reasons unrelated to
your change; ESPN data looks wrong (never hand-patch the DB); or an instruction here
conflicts with a direct request from the user (the request wins — say which rule you're
overriding).

**A verification test you cannot pass is a signal, not a waiver.** When your own
test/check fails, route around the failure only after you've investigated the root
cause and named it — the test may be asserting an assumption the code (or the
migration's premise) never actually enforced (a "restrictive" Postgres grant can be a
silent no-op against Supabase's default `ALL` on every public table).
A red check recorded in the PR body as "blocked" is a red flag you're shipping a
contract that isn't true; fix the code or the test, don't document the exception.

**Never**: force-push or delete `main`; commit a service-role key
(`SUPABASE_SECRET_KEY` lives only in `.env.local` and GitHub Actions secrets —
the anon key is public-safe by design); merge-commit; hand-edit generated files;
delete archive rows.

## Skill routing

When the user's request matches an available skill, invoke it via the Skill tool. When in doubt, invoke the skill.

Key routing rules:
- Product ideas/brainstorming → invoke /office-hours
- Strategy/scope → invoke /plan-ceo-review
- Architecture → invoke /plan-eng-review
- Design system/plan review → invoke /design-consultation or /plan-design-review
- Full review pipeline → invoke /autoplan
- Bugs/errors → invoke /investigate
- QA/testing site behavior → invoke /qa or /qa-only
- Code review/diff check → invoke /review
- Visual polish → invoke /design-review
- Ship/deploy/PR → invoke /ship or /land-and-deploy
- Save progress → invoke /context-save
- Resume context → invoke /context-restore
- Author a spec/issue → invoke /spec
