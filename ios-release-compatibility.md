# iOS Release Compatibility Manifest

The single source of truth for the contract between App Store builds and the Supabase
backend. `backend/scripts/check-ios-compatibility.mts` (CI job `ios-compat`) diffs this file on
every PR: a destructive migration must update it in the same PR or CI fails. It enforces
one rule mechanically: published data stays decodable by every supported app build.

> **Update this file on every release.** Read the build number from App Store Connect
> (`CFBundleVersion` — the integer auto-stamped from the git commit count at archive,
> NOT the marketing version string). A backend PR that changes schema, selected
> columns, JSON shape, enum values, nullability, or payload semantics updates
> "Current contract" below in the same PR.

## Current contract

- **Current App Store build (`CFBundleVersion`):** **1047** — **LIVE** as of 2026-12-08 (iOS 1.2, tag `ios-v1.2`). Build 950 (iOS 1.1) was LIVE from 2026-10-15. Build 764 was the first LIVE build (2026-09-24, archived from `3760372c`); build 587 was rejected and never LIVE.
- **Minimum supported build (`app_config.minimum_supported_build`):** **950** — armed by `20261016060442_arm_update_gate_build_950.sql`, so builds below 950 receive the update screen.
- **Gateable floor:** build 321 (`c6a66bc`). Any build ≥ 321 contains the forced-update gate; build 764 **is gateable**. The flow for a breaking change is: ship the new build → confirm the listing is public → **only then** arm the gate by raising `app_config.minimum_supported_build` to that build → after it's live and blocking, destructive backend changes may ship.
- **Public URLs:** builds up to iOS 1.2 load uniform art, policy pages and (in 1.2) the artifact manifest from the `sticks` subdomain (`UniformArt.origin` in those tags), so that host must keep resolving `/uniforms/*`, `/privacy` and `/terms` while any of them is supported. Later builds use the `stats` subdomain for art and the `thesticks` product site for pages.
- **Backend contract facts** (as of the current schema, `backend/supabase/migrations/`):
  - `team_formations` has nullable `ngs_formation` and `defense_personnel_variants` fields. They carry historical NGS shape names and source position counts. Supported builds can keep reading the existing alignment, personnel, rank and share columns. Historical shapes use a compatible alignment there, and defensive variants share one legacy front and usage row.
  - `teams` no longer carries `pending_home_colors` (dropped by
    `20260824102000_drop_pending_home_colors.sql` — the migration implicated in the
    2026-08-24 TestFlight failure).
  - Team colors: `brand_colors` (ESPN-owned, ingest-overwritten) + `uniforms`
    (curated, append-only archive). Jersey palettes come only from `uniforms`.
  - `games.game_type` carries `PRE` rows (ESPN-ingested preseason, ids
    `<season>_PRE_<espnEventId>`, week 0 = Hall of Fame game) alongside nflverse's
    `REG`/`WC`/`DIV`/`CON`/`SB`. Additive, no schema change: build 764's
    `ScheduleMapper` keeps only `REG` rows and is its only `games` reader, so it never
    sees them; newer builds render them under PRESEASON. Any future client reader of
    `games` must filter by an explicit `game_type` allowlist, never "not REG".
  - `player_stats` (the legacy table — still the one build 764 reads via
    `SupabaseDepthRepository.swift`, `.from("player_stats")`) gained 24 nullable columns in
    `20260911120000_add_player_stats_position_columns.sql`: defensive box-score counters
    (`def_tackle_assists`, `def_tackles_for_loss`, `def_qb_hits`, `def_pass_defended`,
    `def_fumbles_forced`, `def_tds`, `def_safeties`, `fumble_recovery_opp`,
    `fumble_recovery_tds`), return/special-teams (`punt_returns`, `punt_return_yards`,
    `kickoff_returns`, `kickoff_return_yards`, `special_teams_tds`), penalties
    (`penalties`, `penalty_yards`), kicking (`pat_made`, `pat_att`, `fg_long`), and snap
    totals/shares (`offense_snaps`, `offense_pct`, `defense_snaps`, `defense_pct`,
    `special_teams_snaps`, `special_teams_pct`). Additive only — build 764's
    explicit column SELECT simply ignores them; no IOS-COMPATIBILITY annotation needed.
  - `roster_history.position` may carry generic `OT`/`G` for offensive linemen with no
    sided depth-chart row (mostly pre-2001 seasons). Build 764 decodes both
    (`Depth/Domain/Position.swift`); older builds are blocked by the gate at 764.
  - `roster_history.position` may carry generic `DB` for defensive backs the source does
    not split into corner or safety (mostly pre-2001 seasons). Build 764 does not decode
    `DB`; `HistoricalRosterMapper` drops and logs those rows, so those players are omitted
    from that build's historical view, never mislabeled. Builds that decode `DB` seat them
    in empty corner and safety slots.
  - `players` gained a nullable `off_roster_at` timestamp (`20261203120000_add_player_off_roster_at.sql`), set by the ESPN ingest while a player is on no roster; `team_id` is then the last known team. The ingest also moves `team_id` for a rostered player the depth chart doesn't seat. Additive only; builds that don't select the column are unaffected, and builds that do require the migration first.
  - `team_stats` gained a nullable `playoff_status` (`20261228090000_add_team_stats_playoff_status.sql`), set by the ESPN standings ingest once a team has clinched or been eliminated. Additive only; builds that don't select the column are unaffected, and builds that do require the migration first.
  - `app_events.event_name` accepts `notification_opened` in addition to the six names
    build 764 sends (`app_launch`, `depth_chart_reached`, `auth_started`,
    `auth_completed`, `override_saved`, `error`), widened by
    `20261011120000_allow_notification_opened_event.sql`. The table is insert-only for
    clients and no build reads it, so the wider list changes nothing build 764 decodes
    or writes. The check constraint is dropped and re-added in one migration, which is
    why that migration carries an annotation.
  - `app_events` gained a nullable `install_id` (uuid, insert-granted to clients) and accepts nine more event names (`feed_opened`, `compare_opened`, `uniforms_opened`, `schedule_opened`, `bracket_opened`, `search_opened`, `player_profile_opened`, `stats_opened`, `share_completed`), added by `20261231000000_add_app_event_install_id.sql`, which also deletes rows older than 13 months daily. Older builds omit the column and keep inserting. Builds that send it require the migration first. The check constraint is dropped and re-added in one migration, which is why that migration carries an annotation.
  - `team_events` accepts five additional Everything event types (`depth_change`, `signing`, `cut`, `injury_change`, `good_week`) and the `espn_injuries` source. All existing values, columns and public read grants remain supported; the new detector state and commit function are service-role-only. Clients that read team events decode type and source as strings and ignore unknown payload keys.
  - `team_events` accepts the `starter_availability` event type, widened by `20261223210000_add_starter_availability_event.sql`. All existing values, columns and grants are unchanged, and supported builds decode the type as a string. The check constraint is dropped and re-added in one migration, which is why that migration carries an annotation.
  - `register_push_device_teams(p_token, p_teams, p_bundle_id, p_environment)` stores a notification level per team in `push_device_teams` (`20261226040000_add_push_device_teams.sql`). `register_push_device` keeps its signature and writes the same rows as a set of one team, so it must stay while any supported build or TestFlight build calls it. No App Store build through 1047 does: their notifications flag is off. Later builds call only `register_push_device_teams`, so its signature is fixed from the first App Store build that includes it. Additive only; clients can call both functions and read neither table.
  - The canonical `player_season_stats` table has **not** landed; build 764
    still reads the legacy `player_stats` table exclusively. Builds from 2.0 read no
    `player_stats` (roster leaders come from `v1/players/season-totals/{season}.json`), so the table
    can be dropped once 2.0 is LIVE and the gate is armed at or above it.
  - Depth ranks in `depth_chart_entries` and `roster_history` are positive integers. Build 950 accepts ranks above three, and the live minimum was verified at 950 on 2026-12-02. The migration verifies that floor again before changing constraints. Pause writers and export deeper rows before reverting to a bounded contract. Rebuild live seats and retain historical `player_order` while clamping historical ranks. The retired `roster_overlays` table has been replaced by ordered arrays in `depth_overrides`, which never had a three-player cap. Restore the bounded checks before lowering the gate.
  - The seven per-source nflverse tables (`nflverse_player_season`, `nflverse_player_week`, `pfr_player_week`, `ngs_player_week`, `ftn_play`, `espn_qbr_week`, `espn_qbr_season`) are dropped by `20261202234710_drop_nflverse_source_tables.sql`. No app build selects them, so no gate change is needed. Rollback recreates them from the earlier migrations and reloads from nflverse.
  - `depth_overrides` gains `edited_at` (not null, defaults to now, stamped by a trigger on updates that omit it) and two authenticated-only functions, `sync_depth_override` and `list_depth_overrides`. Additive: supported builds keep reading, upserting and deleting rows as before. Builds that sync by edit time store a reset as a row with an empty `player_ids` array; supported builds read that as the default order.
  - `team_season_stats.def_fumbles` and `team_season_stats.fumble_recovery_opp` must both stay. Builds through 1047 select `def_fumbles` for takeaways; later builds select `fumble_recovery_opp`, the opponent fumbles a team recovered. Both columns date from the table's creation, so no migration is needed.
  - `app_config` is frozen by contract — the gate reads exactly two columns
    (`minimum_supported_build`, `maintenance_message`) and may never depend on more.
  - From 2.0 the gate decides from the last `app_config` it saved and reads the live row behind it, so a newly blocked build can mount and read for a moment before the update screen appears. Such a read may fail after a contract step but must not lose or corrupt data.
- **Safe to remove legacy columns / change decoded shapes:** only after the
  compatible build is LIVE in the App Store **and** the gate minimum is raised to it.
- **Rollback:** revert the migration's contract change (restore dropped columns / old
  select shape) before lowering the gate; the gate relies on `app_config`, which is
  never broken by the schema it protects.

## Schema change history

| Build | Date | Change | Gate armed? |
| --- | --- | --- | --- |
| 587 → 588+ | 2026-09-11 to 2026-09-14 | Six migrations landed since build 587 was recorded: `player_stats` gained 24 nullable columns (position-vocabulary stat lines); four migrations added/normalized nflverse source tables (`pfr`, NGS, FTN, QBR, box score) feeding the future `player_season_stats` consolidation (not yet read by any client); `uniforms` reseeded. All additive/non-destructive per `check:ios-compat` — no `IOS-COMPATIBILITY` annotations required. | No (never armed) |
| 764 | 2026-09-24 | First LIVE App Store build. `check:ios-compat --base 3760372c` over the nine migrations changed since the archive: all additive/non-destructive (uniform seeds and path backfills, `20260921000000_add_team_line_stats.sql`). | No |
| 764 | 2026-09-24 | Gate armed at 764. The rosters ingest stops omitting and deleting generic `OT`/`G` rows, so historical seasons publish those values again. | Yes (764) |
| 764 | 2026-09-27 | 1999–2025 `roster_history` re-ingested with the canonical position mapping: nflverse `FB`/`NT`/`FS`/`SS` preserved, `SAF` → `S`, generic defensive backs stored as `DB`. No schema change. Build 764 drops and logs the `DB` rows, so those players are missing from its historical view until a build that decodes `DB` is live and gated. | Yes (764) |
| 764 | 2026-10-10 | 2001–2025 `roster_history` re-ingested with the per-unit nflverse depth-chart mapping: club spellings of a sided slot resolve to it (`LOT` → `LT`, `LE` → `LDE`, `WILL` → `WLB`, `NCB` → `NB`), a defensive tackle charted as `LT`/`RT` is stored as `DT` rather than an offensive tackle, and a special-teams listing no longer overwrites a field position. No schema change, no rows added or removed, and every written value is one build 764 already decodes. | Yes (764) |
| 764 | 2026-10-10 | `app_events.event_name` check widened to also allow `notification_opened` (`20261011120000_allow_notification_opened_event.sql`). Expand-only: all six names build 764 inserts stay allowed, and no client reads the table. Grants, RLS and columns unchanged. | Yes (764) |
| 764 | 2026-10-10 | 2012–2025 `roster_history` re-ingested with nickel-back depth-chart codes (`NB`, `NCB`, `NICK`, `NICKE`, `NKL`) read as a role rather than a position: a player charted at nickel keeps his other charted position or his roster position (`CB`, `FS`, `SS`, `DB`) instead of being stored as `NB`. About 230 player-seasons change. No schema change; `DB` rows were already hidden on build 764, and this can add at most two more. | Yes (764) |
| 764 | 2026-10-10 | `roster_history.roles` added (nullable `jsonb`, role → depth rank for `nb`/`kr`/`pr`), filled by the rosters ingest from nflverse depth charts for 2001 onward. Additive: build 764 selects its `roster_history` columns by name and never reads it. A build that selects `roles` must ship after this migration is applied. | Yes (764) |
| 764 | 2026-10-10 | `team_events` checks widened for Everything event types and injury source; service-only snapshot state and atomic commit function added. Existing accepted values and reader contracts preserved. | Yes (764) |
| 950 | 2026-10-17 | ESPN ingest stores a nickel back's own position in `players.position` (his other charted slot, else his roster `CB`/`S`) instead of `NB`; his `NB` rows in `depth_chart_entries` are unchanged. About 80 current players move from `NB` to `CB`/`S`. No schema change, and every written value is one builds 764 and 950 already decode. | Yes (950) |
| 950 | 2026-12-02 | Seven per-source nflverse tables dropped (`20261202234710_drop_nflverse_source_tables.sql`). No app build or web read path selects them. | Yes (950) |
| 1047 | 2026-12-08 | Build 1047 is LIVE and additionally selects `players.injury_designation` and `roster_history.headshot_url`. Those columns must stay readable while 1047 is supported. | Yes (950) |
| 1047 | 2026-12-23 | `team_events.event_type` check widened to also allow `starter_availability` (`20261223210000_add_starter_availability_event.sql`). Expand-only: existing values and reader contracts preserved. | Yes (950) |
| 1047 | 2026-12-30 | `app_events` gained nullable `install_id` and nine feature event names, plus a 13-month retention job (`20261231000000_add_app_event_install_id.sql`). Expand-only: no insert a supported build makes is rejected, and no client reads the table. | Yes (950) |
<!-- add a row per release that changes the client/backend contract -->

## Release sequencing checklist

For any PR that changes the backend contract:

- [ ] Does this change affect an existing App Store build?
- [ ] Old columns/values remain readable by the current App Store build
- [ ] New values are understood by the current App Store build
- [ ] TestFlight candidate was tested as an **upgrade from** the current App Store build
- [ ] Compatible build is **LIVE in the App Store** (not approved, not TestFlight)
- [ ] Exact App Store build number (`CFBundleVersion`) recorded above
- [ ] Minimum-supported-build gate tested against an older build
- [ ] Only **now** may destructive schema/data changes be applied

TestFlight release candidates archive the Release config and read production — the binary
tested there is the one submitted, so it never points at staging. Test unreleased backend
changes with the `Depth Stage` build (separate bundle ID, staging project) instead.

A TestFlight upload is **not** a compatibility milestone — an old TestFlight binary
still selects columns the production migration has already dropped. The gate only
protects builds that contain it, so a pre-gate App Store cohort cannot be protected
retroactively: ship the gate as the first post-launch update, confirm it is live, then
raise the minimum.

## Migration annotation contract

Any destructive migration (anything `backend/scripts/check-ios-compatibility.mts` flags —
drop/rename column, alter column type, drop constraint/table, enum value removal,
NOT NULL json/jsonb without default on an existing table) **must** carry this header:

```sql
-- IOS-COMPATIBILITY:
-- Safe after App Store build <CFBundleVersion of the live build> is LIVE.
-- Gate minimum: <minimum_supported_build it pairs with>.
-- Old behavior preserved until then: yes|no.
-- Rollback: <specific steps — which column/constraint/value to restore>.
```

Example (the 2026-08-24 failure shape, for reference):

```sql
-- IOS-COMPATIBILITY:
-- Safe after App Store build <N> is LIVE.
-- Gate minimum: <N>.
-- Old behavior preserved until then: no — this drops a column an old build SELECTs.
-- Rollback: restore the dropped column and update the SELECT contract in
--           Depth/Data/SupabaseDepthRepository.swift before lowering the gate.
alter table teams drop column if exists pending_home_colors;
```

The guard is deliberately conservative (a denylist, not a SQL parser): a safe
migration that trips it needs only the annotation; a destructive one that slipped
through would need a broken release. Passing the guard is not approval to ship — the
build must be LIVE in the App Store and the gate armed first.
