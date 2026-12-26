---
name: db-migration
description: Use when a task in the depth repo touches the Postgres schema or DB-adjacent code — adding/altering a table or column, writing a supabase/migrations file, seeding data, changing lib/database.types.ts, the iOS DTOs and select strings, or ingest upserts. Also use when a type error mentions Database["public"]["Tables"].
---

# Schema changes (Supabase migration dance)

## Overview

A schema change here is never just SQL: it's a migration + regenerated types + read
layer + write layer moving together in one PR. `lib/database.types.ts` is generated
from **local** Postgres, so the order of operations matters — types come from the
migration, code comes from the types. Skipping a step produces the repo's worst bug
class: row-shape mismatches that pass typecheck and fail at runtime.

**REQUIRED BACKGROUND:** the vault's `Reference/espn.md` ("Generated types", "Deferred: RLS") and
`backend/CLAUDE.md` §2 invariants 8–10.

> **Paths.** This skill covers the shared backend, which lives under `backend/`. Every
> `lib/…`, `supabase/…`, and `scripts/…` path below is relative to `backend/`, and the
> `npm run …` / `supabase …` commands run from `backend/`.

## The dance, in order

### 1. Write the migration

```bash
supabase migration new <snake_case_name>   # new file under supabase/migrations/
```

- **Never edit an already-applied migration** — history is append-only; fix-ups are
  new migrations.
- Comment the SQL the house way: what the object is *for* and the constraint it
  enforces, not a restatement of the DDL. See
  `20260705043556_add_uniforms_table.sql` for tone.
- New tables need grants — follow the precedent in
  `20260701171029_grant_default_table_privileges.sql` (default privileges may already
  cover you; check before duplicating).
- **Supabase grants `ALL` to `anon`/`authenticated` on every public table by
  default, in local AND hosted projects.** A grant that *restricts* is a no-op
  against that baseline (shipped bug: `app_events`' "insert-only" grant never
  removed anon's SELECT/UPDATE/DELETE, and its server-owned `created_at` was
  forgeable — DEP-322). If a table must be insert-only (or any narrower contract),
  `revoke all on table ... from anon, authenticated;` *then* grant exactly the
  columns/ops allowed, and verify with `\dp` that the ALL is actually gone — a
  restrictive grant without the revoke is a silent no-op.
- **New public tables ship with RLS on.** The auth phase (Phase C) has shipped —
  `AGENTS.md` invariant 10 now requires `enable row level security` plus a
  `"public read"` policy in the *same* migration as the table (precedent:
  `20260710140000_base_table_rls.sql`, `20260717081108_add_player_stats.sql`). The
  only remaining red flag is enabling RLS **without** a matching read policy — that's
  what breaks every anonymous read in the app, not RLS itself.
- **Destructive migrations trip the iOS compatibility guard.** CI runs
  `npm run check:ios-compat` on every PR (`ios-compat` job). A migration that drops or
  renames a column/table, alters a column type, drops a constraint/type, removes an
  enum value, or adds a NOT NULL json/jsonb column without a default on an existing
  table **must** carry a `-- IOS-COMPATIBILITY:` header (naming the App Store build
  the change is safe after, gate minimum, and rollback) **and** update
  `ios-release-compatibility.md` at the repo root in the same PR — or CI fails with no
  escape hatch. This is backend/CLAUDE.md invariant 11 mechanized (the 2026-08-24 TestFlight
  failure was a dropped column an old binary still SELECTed).

### 2. Apply locally, regenerate types

```bash
supabase start          # if the local stack isn't running
supabase db reset       # rebuilds local Postgres from supabase/migrations/
npm run db:types        # regenerates lib/database.types.ts from LOCAL Postgres
```

- `lib/database.types.ts` is **generated** — never hand-edit it, even to "quickly
  unblock" a type error. A hand-edit silently reverts on the next regeneration.
- `git diff lib/database.types.ts` and confirm the diff matches your migration and
  nothing else. An unexpected diff means local Postgres had drift — reset and rerun.

### 3. Update the read layer together with the types

The read layer is the iOS app, under `Depth/Data/` at the repo root: a `*DTO.swift` row
type, its mapper, and the select string in `SupabaseDepthRepository.swift`. Follow
`.claude/rules/data.md` and `swift.md`. The DTO and the select string must change in the same
edit:

- New column the app shows → add it to the DTO **and** the select string (nothing checks
  that they match until decode time). Don't select what isn't shown.
- New DTO fields decode leniently, and nullable columns get an explicit fallback in the
  mapper.
- Dangling references are skipped, never thrown.
- Installed builds read production: never drop, rename, retype or tighten what a supported
  build decodes (`ios-release-compatibility.md`).

### 4. Update the write layer

- Ingest writes (`scripts/ingest-espn.mts`) and any seed are **idempotent upserts**
  (`ON CONFLICT (id) DO UPDATE` / supabase-js `upsert`) — a rerun is always safe.
- Respect provenance scoping: a machine writer only touches its own rows (e.g.
  `source='espn'`), a curated seed only its own (`source='curated'`). Never write a
  blanket `DELETE`/`UPDATE` across provenances.
- Curated seed data is authored in typed TS (`lib/uniforms/data.ts` pattern) and
  guarded by the contrast/integrity test suite; the archive is append-only.

### 5. Verify

```bash
npx tsc --noEmit
npm run check:ios-compat   # destructive migrations need the IOS-COMPATIBILITY
                           # annotation + ios-release-compatibility.md update
npm test               # ingest and table-ownership tests
# plus the targeted DepthTests suite for any DTO or mapper you changed (repo root)
```

**When the migration asserts a grant/RLS contract, verify it against the running
local stack — the contract tests SKIP on CI** (no Docker on GitHub runners,
`LocalSupabase.isReachable` is false there). This is a required step, not optional;
a migration PR that changes grants/RLS does not leave the working tree until:

- the migration's own SQL test runs clean under
  `supabase migration up --local` + the `supabase/tests/*.sql` harness, AND
- the existing Swift contract tests pass: the RLS actor-matrix suite
  (`DepthTests/SupabaseRLSIntegrationTests.swift`, e.g.
  `anonymousCannotReadAppEvents` / `anonymousCannotForgeAnEventTimestamp`) — a red
  one means the "contract" a migration claims is not actually enforced, and
- if the contract is insert-only/owner-scoped, `\dp <table>` shows anon/authenticated
  hold only the intended column grants (Supabase's default `ALL` bootstraps every
  public table otherwise — see §1).

A verification step that fails is the finding, not a waiver: investigate the root
cause (test wrong, or assumption wrong?) before opening the PR.

If the change affects what a screen reads, run that screen in the simulator against local
data (`Depth` scheme) and confirm it renders.

### 6. Ship

One PR containing: migration + regenerated `database.types.ts` + read-layer +
write-layer + tests. Hosted Supabase gets the migration through the pipeline on
merge — **never** apply schema by hand in the dashboard or via ad-hoc SQL against
prod; the hosted DB must stay reproducible from `supabase/migrations/`.

## Quick reference

| Need | Command / file |
|---|---|
| New migration | `supabase migration new <name>` |
| iOS compatibility guard | `npm run check:ios-compat` — annotation + `ios-release-compatibility.md` update for destructive changes |
| Rebuild local DB | `supabase db reset` |
| Regenerate types | `npm run db:types` (local Postgres, not hosted) |
| Read layer | `Depth/Data/` — DTO + select string, in lockstep |
| Write layer | `scripts/ingest-espn.mts` — idempotent, provenance-scoped |
| DB-layer tests | `DepthTests/SupabaseRLSIntegrationTests.swift` and the repository contract tests (local stack only, skipped on CI) |

## Red flags — stop

- Editing `lib/database.types.ts` by hand, for any reason.
- Editing a migration file that already has siblings after it.
- A destructive migration (drop/rename column/table, alter type, drop constraint/type,
  enum removal, NOT NULL jsonb without default) with no `-- IOS-COMPATIBILITY:`
  annotation or no `ios-release-compatibility.md` update — CI's `ios-compat` job
  fails, and the escape hatch is the annotation + manifest, not force-merging.
- `ALTER ... ENABLE ROW LEVEL SECURITY` with no accompanying `"public read"` (or
  `auth.uid()`-scoped) policy in the same migration.
- SQL run against the hosted project outside a migration.
- A DTO changed without its select string (or vice versa).
- "CI is green so the DB layer works" — the DB contract tests skip without a local stack.
- A restrictive grant (`grant insert (...)` to anon) with no preceding `revoke all` —
  Supabase's default `ALL` makes it a no-op.
- A grant/RLS contract migration merged with the Swift RLS contract tests red (they
  run locally only — CI never sees them).

## Common mistakes

| Mistake | Fix |
|---|---|
| Types regenerated from the hosted project | Always local: local migrations are the schema's source of truth |
| Migration in one PR, types in the next | Same PR, always — the window between them is untyped runtime |
| Seed rewrites rows it doesn't own | Scope every seed/reconciler write by its `source` value |
| New non-null column without backfill | Backfill in the same migration, or the reset/pipeline fails |
| Restrictive grant without a revoke | Supabase pre-grants `ALL` to anon/authenticated on every public table — `revoke all` first, then grant only what's allowed, then `\dp` to confirm |
| Grant/RLS contract PR with the RLS tests red | Investigate before opening — the tests are right, the migration's assumption is wrong (DEP-322) |
