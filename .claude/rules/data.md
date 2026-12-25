---
paths:
  - "Depth/Data/**"
  - "Depth/Features/**/*ViewModel.swift"
  - "DepthTests/DataBudgetTests.swift"
  - "web/lib/roster-source.db.ts"
  - "web/scripts/ingest-*"
  - "web/supabase/**"
---

# Data access

Read this before adding or changing a read, a write or a table.

## The one question

How many requests does this make for a team with 27 seasons, 80 players, and a user who comes back five times? If the answer grows with seasons, players or rows, redesign it.

## Never

- **A request per season, player, team or row.** No query inside a loop, `map` or task group. Ask once with `in`, an embed or a range.
- **Data for a tab, season or sheet nobody has opened.** Read the selected one when it is selected.
- **Calling a repository's own uncached read as a helper.** `teams()` downloads 32 teams and their kits; use `opponentTeams()`.
- **Downloading rows to throw them away.** Filter and limit in the query, including embedded tables (`.gte("team_formations.season", …)`). A Swift or TypeScript `filter` over a whole fetch is a query that is missing a predicate. A season floor taken from the calendar must allow for sources that publish a season months after it ends.
- **A league-wide read on a per-team screen without sharing it.** Cache it across teams, or compute it in SQL or at ingest.
- **Sequential awaits for independent reads.** Use `async let` or `Promise.all`.
- **A request per keystroke.** Debounce and let cancellation drop the stale query.
- **Revalidating what cannot change.** A finished season is not re-read in the background.
- **An unbounded read.** PostgREST caps a response at 1000 rows and truncates silently; bound it or page it with a stable order.
- **`select *`.** Name the columns the screen renders.

## Tables and ingest

- A new filter or join column needs an index that leads with it; every arm of an `OR` needs its own. Don't add one no query uses, or one a primary key already covers.
- Check the plan with `explain (analyze)` on a realistic row count. The local seed is small enough that a sequential scan looks fine.
- A writer must not rewrite unchanged rows. Add `zz_skip_unchanged` to a new ingest table, unless its `updated_at` is read as a freshness time. The trigger ignores only `updated_at`, so any other column stamped per run defeats it.
- Replacing a set of rows happens in one transaction (see `replace_depth_chart`), never delete-then-insert from the client.
- RLS policies use `(select auth.uid())`.
- Large, static or per-entity history belongs in the stat files, not Postgres.

## A new read is done when

- It goes through `DepthRepository`.
- A budget test in `DepthTests/DataBudgetTests.swift` covers its screen, including that the count is the same for 3 seasons and 27.
- The PR states requests and kilobytes for the screen, measured with `DepthTests/DataUsageMeasurementTests.swift` (add a scenario if none fits).
