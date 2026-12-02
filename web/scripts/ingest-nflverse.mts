// Fetches nflverse's player id crosswalk, all-history draft picks, and the latest
// two seasons of player season stats, transforms them through the pure lib/nflverse pipeline, and upserts into
// Postgres (Supabase). Run by hand or on a schedule. Never
// part of `next build`.
//
// Usage:
//   npm run ingest:nflverse                     # daily job: player_stats current +
//                                                # previous season, games/schedules
//                                                # current + previous season
//   npm run ingest:nflverse -- --seasons 1999-2025
//     backfills games/schedules/team_season_stats/player_stats for every season in the
//     range, plus team_coach_seasons for its completed seasons (insert-only).
//     player_stats widens its gate for this flag -- a row
//     writes on a crosswalk match alone, not requiring current-roster membership (see
//     why).
// Requires SUPABASE_URL + SUPABASE_SECRET_KEY in the environment (secret key
// bypasses RLS-equivalent restrictions for writes; never expose it client-side).
//
// Seed mode: `npm run gen:nflverse-seed` sets SEED_OUT=supabase/seed-nflverse.sql,
// which fetches + transforms exactly the same way but writes a committed seed script
// instead of touching the DB (no Supabase creds needed) -- mirrors ingest-espn.mts's
// SEED_OUT mode. Always current + previous season / latest formations season only, same
// as the daily job; the --seasons backfill flag isn't meaningful for a local dev seed.
// player_stats FKs to `players`, which this mode can't query live -- it instead reads
// the already-committed ESPN seed (supabase/seed.sql) for known player ids, so run
// `npm run gen:espn-seed` first. `supabase db reset` then restores nflverse data
// offline, so contributors don't have to run the live ingest after every reset.

import dotenv from 'dotenv';
import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { getSupabaseUrl, getSupabaseSecretKey } from '@/lib/utils/env';

dotenv.config({ path: '.env.local' });
import { parseCsv, parseCsvHeader, parseCsvStream } from '@/lib/nflverse/csv';
import { assetUrl, latestAvailableSeason } from '@/lib/nflverse/assets';
import { assertHeader, sourceContract, type SourceId } from '@/lib/nflverse/source-contract';
import { classifyMissingAsset } from '@/lib/nflverse/source-coverage';
import { fetchRawGroup } from '@/lib/nflverse/raw-group-guard';
import { buildCrosswalk, buildPfrCrosswalk } from '@/lib/nflverse/crosswalk';
import {
  toPlayerStatsRows,
  type DraftPickInsert,
  type PlayerStatsInsert,
} from '@/lib/nflverse/transform';
import { DraftPicksIngestError, ingestDraftPicks } from '@/lib/nflverse/draft-picks-ingest';
import {
  addCounts,
  assertConserved,
  countByReason,
  countValues,
  type Drop,
} from '@/lib/utils/ingest/drops';
import { toSeasonSnapTotals, type SeasonSnapTotalsInsert } from '@/lib/nflverse/season-snaps';
import { upsertChunkSize } from '@/lib/nflverse/upsert-chunks';
import {
  toPlayerRawRows,
  toPlayRawRows,
  playerRawConflictTarget,
  playRawConflictTarget,
  type RawSourceRow,
  type PlayerRawSpec,
  type PlayRawSpec,
  type RawCrosswalks,
} from '@/lib/nflverse/raw-stats';
import { playerRawTables, playRawTables } from '@/lib/nflverse/raw-tables.generated';
import { toScheduleAndGameRows, type GameInsert, type ScheduleInsert } from '@/lib/nflverse/games';
import { toCoachSeasonRows } from '@/lib/nflverse/coach-history';
import { toTeamStatsRows, type TeamStatsInsert } from '@/lib/nflverse/team-stats';
import { toTeamRecords, type TeamAlignment, type TeamRecordInsert } from '@/lib/nflverse/records';
import { FormationAccumulator, type ParticipationRow } from '@/lib/nflverse/participation';
import { DefenseFormationAccumulator } from '@/lib/nflverse/defense-participation';
import { LineMetricsAccumulator, type TeamLineStatsInsert } from '@/lib/nflverse/line-metrics';
import { resolveTeamCode } from '@/lib/nflverse/team-codes';
import { parseSeasonsArg } from '@/lib/utils/ingest/seasons-arg';
import { nflSeasonState } from '@/lib/utils/team/season-state';
import { SEASONS_MIN } from '@/lib/nflverse/roster-history';
import { ingestRecentSnapSeason, ingestRecentSnapSeasons } from '@/lib/nflverse/snap-counts-ingest';
import type { RecentSnapSummaryInsert, SnapCountsDiagnostics } from '@/lib/nflverse/snap-counts';
import { writeNflverseSeedFile } from '@/lib/nflverse/seed-output';
import { notifyRevalidate } from '@/lib/utils/ingest/notify-revalidate';
import {
  extractPlayerIds,
  buildPlayerStatsSeedSql,
  buildPlayerSeasonSnapsSeedSql,
  buildSchedulesAndGamesSeedSql,
  buildTeamFormationsSeedSql,
  buildTeamRecordsSeedSql,
  buildTeamStatsSeedSql,
  buildRecentSnapSummariesSeedSql,
  type UnitFormationTally,
} from '@/lib/nflverse/seed-sql';
import { insertStatement } from '@/lib/utils/seed-sql';
import type { Database } from '@/lib/database.types';

const PLAYERS_TAG = 'players';
const PLAYERS_FILE = 'players.csv';
// nflverse renamed this release tag from `player_stats` to `stats_player` after the 2024
// season (asset filenames are unchanged). The old tag stopped getting new season assets, so
// `latestAvailableSeason` silently capped out at 2024 with no error -- no STRICT failure, just
// a season that never got ingested.
const STATS_TAG = 'stats_player';
const STATS_PREFIX = 'stats_player_reg_';
// The schedule/results file lives in nfldata (one CSV, every season 1999+), not the
// season-suffixed nflverse-data release assets -- so it has its own raw URL, not assetUrl.
const GAMES_URL = 'https://github.com/nflverse/nfldata/raw/master/data/games.csv';
// Small pause between chunks so a full backfill is a steady stream instead of one long
// burst that starves the database's disk I/O. Override with NFLVERSE_UPSERT_DELAY_MS
// (0 disables). The daily two-season job has few chunks, so the cost is negligible.
// Chunk sizing (rows x columns per statement) lives in lib/nflverse/upsert-chunks.ts.
const UPSERT_DELAY_MS = Math.max(0, Number(process.env.NFLVERSE_UPSERT_DELAY_MS ?? 40));
const UPSERT_MAX_ATTEMPTS = 4;
// Real per-team formations. The daily run refreshes the latest release. An explicit
// season backfill also includes released historical participation files.
const PARTICIPATION_TAG = 'pbp_participation';
const PARTICIPATION_PREFIX = 'pbp_participation_';
// Team offensive-line metrics (lib/nflverse/line-metrics.ts). The full play-by-play
// release; only the latest available season is pulled, same FTN-era constraint as
// formations (the pressure columns are charted from 2022 onward).
const PBP_TAG = 'pbp';
const PBP_PREFIX = 'play_by_play_';
// Team season stats — one row per (team, season), full 131-column stat line.
// Asset naming mirrors the player-stats convention: stats_team_reg_<season>.csv.
const TEAM_STATS_TAG = 'stats_team';
const TEAM_STATS_PREFIX = 'stats_team_reg_';
const SNAP_COUNTS_TAG = 'snap_counts';
const SNAP_COUNTS_PREFIX = 'snap_counts_';
// snap_counts is published from 2012 onward (Pro Football Reference). A --seasons
// backfill whose range reaches further back must not request the earlier seasons at all —
// those player-seasons simply have no snap line. A floor, not a failure.
const SNAP_COUNTS_MIN_SEASON = 2012;
// nextgen_stats assets embed the season in the filename (ngs_<season>_<type>.csv.gz).
const NGS_TAG = 'nextgen_stats';
// FTN charting is published from 2022 onward; an older backfill skips it (404 -> skip).
const FTN_MIN_SEASON = 2022;
// Header-contract checks report a source's new upstream columns once per
// process, however many seasons/files it is fetched across.
const loggedNewColumnSources = new Set<string>();
// SEED_OUT mode has no live `players` table to query -- it reads known player ids from
// this already-committed file instead (see the header comment above).
const ESPN_SEED_PATH = 'supabase/seed.sql';

interface RecentSnapsIngestResult {
  rows: RecentSnapSummaryInsert[];
  rowsWritten: number;
  seasons: number[];
  diagnosticsBySeason: Record<number, SnapCountsDiagnostics>;
  failures: { season: number | string; message: string }[];
}

// nflverse's CSV assets are stable, but a GitHub release download can blip like any
// other network call -- retry a few times with backoff rather than failing the whole
// run on one flaky fetch (same shape as ingest-espn.mts's getJson).
async function getText(url: string, attempts = 3): Promise<string> {
  let lastError: unknown;
  for (let i = 0; i < attempts; i++) {
    try {
      const res = await fetch(url);
      if (!res.ok) throw new Error(`${res.status} ${url}`);
      return await res.text();
    } catch (e) {
      lastError = e;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 500 * (i + 1)));
    }
  }
  throw lastError;
}

// Raw source tables are addressed dynamically (one generic step drives every source), so
// the generated typed client can't resolve the table name. Narrow the builder to the small
// upsert surface this uses rather than casting at each call.
interface RawUpsertBuilder {
  upsert(
    rows: unknown[],
    options: { onConflict: string }
  ): Promise<{ error: { message: string } | null }>;
}
// Every write in this script goes through the helpers below: width-bounded chunks, an
// idempotent retry that splits a statement-timeout chunk in half (down to one row) and
// backs off on transient errors, and a small pause between chunks so a full backfill
// doesn't hammer the instance's disk I/O.

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

/** Postgres/network rejections worth retrying the same chunk (a size timeout is split). */
function isTransientUpsertError(message: string): boolean {
  return /timeout|connection|ECONNRESET|ETIMEDOUT|socket hang up|fetch failed|\b5\d\d\b/i.test(
    message
  );
}

async function upsertWithRetry<T>(
  label: string,
  chunk: T[],
  upsertChunk: (chunk: T[]) => Promise<{ error: { message: string } | null }>,
  attempt = 0
): Promise<void> {
  try {
    const { error } = await upsertChunk(chunk);
    if (error) throw new Error(`${label} upsert: ${error.message}`);
  } catch (e) {
    const message = (e as Error).message;
    // A statement timeout on a multi-row chunk is a size problem, not a broken statement:
    // the upsert is idempotent, so split and retry each half, down to a single row.
    if (/statement timeout/i.test(message) && chunk.length > 1) {
      const mid = Math.ceil(chunk.length / 2);
      await upsertWithRetry(label, chunk.slice(0, mid), upsertChunk);
      await upsertWithRetry(label, chunk.slice(mid), upsertChunk);
      return;
    }
    if (isTransientUpsertError(message) && attempt < UPSERT_MAX_ATTEMPTS - 1) {
      await sleep(500 * 2 ** attempt);
      return upsertWithRetry(label, chunk, upsertChunk, attempt + 1);
    }
    throw e;
  }
}

/** Idempotent chunked upsert with width-aware sizing, timeout-split retry, and pacing. */
async function upsertChunked<T>(
  label: string,
  rows: T[],
  upsertChunk: (chunk: T[]) => Promise<{ error: { message: string } | null }>,
  opts: { chunkSize?: number } = {}
): Promise<void> {
  if (rows.length === 0) return;
  const size = opts.chunkSize ?? upsertChunkSize(rows[0]);
  for (let i = 0; i < rows.length; i += size) {
    await upsertWithRetry(label, rows.slice(i, i + size), upsertChunk);
    if (UPSERT_DELAY_MS > 0 && i + size < rows.length) await sleep(UPSERT_DELAY_MS);
  }
}

async function upsertRawRows(
  supabase: SupabaseClient<Database>,
  table: string,
  rows: unknown[],
  onConflict: string
): Promise<void> {
  const builder = supabase.from(table as never) as unknown as RawUpsertBuilder;
  await upsertChunked(table, rows, (chunk) => builder.upsert(chunk, { onConflict }));
}

// The generated spec list is the schema's source of truth; a missing entry is a build
// error we want to hear about, not a silent skip.
function playerSpec(table: string): PlayerRawSpec {
  const spec = playerRawTables.find((t) => t.table === table);
  if (!spec) throw new Error(`missing generated player raw-table spec: ${table}`);
  return spec;
}
function playSpec(table: string): PlayRawSpec {
  const spec = playRawTables.find((t) => t.table === table);
  if (!spec) throw new Error(`missing generated play raw-table spec: ${table}`);
  return spec;
}

// nextgen_stats ships .csv.gz, the rest ship plain .csv -- gunzip when the URL says so.
async function getTextMaybeGzip(url: string, attempts = 3): Promise<string> {
  let lastError: unknown;
  for (let i = 0; i < attempts; i++) {
    try {
      const res = await fetch(url);
      if (!res.ok) throw new Error(`${res.status} ${url}`);
      const buffer = Buffer.from(await res.arrayBuffer());
      return url.endsWith('.gz') ? gunzipSync(buffer).toString('utf8') : buffer.toString('utf8');
    } catch (e) {
      lastError = e;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 500 * (i + 1)));
    }
  }
  throw lastError;
}

// Fetch + transform the nflverse schedule/results file (pure), then upsert schedules
// (the per-team-season anchor) then games -- schedules first so the games' composite FKs
// resolve. `supabase === null` (SEED_OUT mode) skips the writes and only returns the
// computed rows. Idempotent upserts (conflict on the PKs), so a rerun is always safe.
// `minSeason` is undefined for the daily job (current + previous, the default inside
// toScheduleAndGameRows) or an explicit floor for a --seasons backfill run.
async function ingestGames(
  supabase: SupabaseClient<Database> | null,
  minSeason: number | undefined,
  marketUpdatedAt: string
): Promise<{
  schedules: ScheduleInsert[];
  games: GameInsert[];
  dropped: Drop[];
  failure: string | null;
}> {
  try {
    const csv = await getText(GAMES_URL);
    assertHeader(sourceContract('games'), parseCsvHeader(csv), loggedNewColumnSources);
    const csvRows = parseCsv(csv);
    const { games, schedules, dropped } = toScheduleAndGameRows(
      csvRows,
      resolveTeamCode,
      minSeason,
      marketUpdatedAt
    );
    // Checked before any write: schedules are derived from the kept games, so the games
    // themselves carry the check.
    assertConserved('games', csvRows.length, games.length, dropped);

    if (supabase) {
      const db = supabase;
      await upsertChunked('schedules', schedules, async (chunk) => {
        const { error } = await db
          .from('schedules')
          .upsert(chunk, { onConflict: 'team_id,season' });
        return { error };
      });
      await upsertChunked('games', games, async (chunk) => {
        const { error } = await db.from('games').upsert(chunk, { onConflict: 'game_id' });
        return { error };
      });
      // A --seasons backfill also fills completed seasons' head coaches. Insert-only:
      // an existing row (curated, or the ESPN ingest's current season) always wins.
      if (minSeason !== undefined) {
        const coaches = toCoachSeasonRows(csvRows, resolveTeamCode, {
          fromSeason: minSeason,
          throughSeason: Number.MAX_SAFE_INTEGER,
        });
        await upsertChunked('team_coach_seasons', coaches, async (chunk) => {
          const { error } = await db
            .from('team_coach_seasons')
            .upsert(chunk, { onConflict: 'team_id,season', ignoreDuplicates: true });
          return { error };
        });
        console.log(`team_coach_seasons: offered ${coaches.length} completed-season rows`);
      }
    }

    console.log(
      `games: ${supabase ? 'wrote' : 'computed'} ${games.length} games, ${schedules.length} schedules, ` +
        `dropped ${JSON.stringify(countByReason(dropped))}`
    );
    return { schedules, games, dropped, failure: null };
  } catch (e) {
    return { schedules: [], games: [], dropped: [], failure: (e as Error).message };
  }
}

// Season W-L records into `team_stats` --
// nflverse owns stats/history, so the record leaves ESPN's standings aggregate). Consumes
// the games this run just computed, so it must follow ingestGames.
//
// Column-scoped upsert: this writes only the record columns, never `playoff_seed`, which
// stays ESPN-owned (scripts/ingest-espn.mts). PostgREST's on-conflict update touches only
// the columns present in the payload, so the two ingests share the row without either
// clobbering the other -- the reason this needed no schema change.
//
// Conference/division come from `teams` (ESPN-owned identity data) for the div/conf
// splits. SEED_OUT mode has no DB to read them from and lib/teams/league.ts is
// identity-only by design, so a seed run zeroes those two splits -- every other column is
// still exact. Local-dev fixture only; the live path always has the real alignments.
async function ingestTeamRecords(
  supabase: SupabaseClient<Database> | null,
  games: GameInsert[]
): Promise<{ rows: TeamRecordInsert[]; failure: string | null }> {
  try {
    const alignments = new Map<string, TeamAlignment>();
    if (supabase) {
      const { data, error } = await supabase.from('teams').select('id, conference, division');
      if (error) throw new Error(`teams query failed: ${error.message}`);
      for (const t of data ?? []) {
        if (t.conference && t.division) {
          alignments.set(t.id, { conference: t.conference, division: t.division });
        }
      }
    } else {
      console.log('records: SEED_OUT mode, division/conference splits zeroed (no teams table)');
    }

    const rows = toTeamRecords(games, alignments);

    if (supabase && rows.length) {
      const db = supabase;
      await upsertChunked('team_stats', rows, async (chunk) => {
        const { error } = await db
          .from('team_stats')
          .upsert(chunk, { onConflict: 'team_id,season' });
        return { error };
      });
    }

    console.log(`records: ${supabase ? 'wrote' : 'computed'} ${rows.length} team-season records`);
    return { rows, failure: null };
  } catch (e) {
    return { rows: [], failure: (e as Error).message };
  }
}

// Adapts a fetch Response body (a web ReadableStream<Uint8Array>) into the async text
// chunks parseCsvStream wants. `stream: true` lets TextDecoder hold back a partial
// multi-byte UTF-8 sequence split across chunk boundaries, decoding it once the rest
// arrives instead of corrupting it.
async function* textChunks(body: ReadableStream<Uint8Array>): AsyncGenerator<string> {
  const reader = body.getReader();
  const decoder = new TextDecoder();
  for (;;) {
    const { done, value } = await reader.read();
    if (done) {
      const tail = decoder.decode();
      if (tail) yield tail;
      return;
    }
    yield decoder.decode(value, { stream: true });
  }
}

// A team's real (played) game count -- the coverage check's denominator
// (lib/nflverse/participation.ts). A game with no score yet isn't "coverage", it's just
// unplayed. Shared by both the live path (queries the full `games` table, already
// season-filtered) and SEED_OUT mode (this run's freshly computed games, filtered here).
// Preseason rows (`PRE`, ESPN-ingested by lib/espn/preseason.ts) are excluded at the query:
// participation data never charts them, so counting them would shrink every team's
// coverage and drop its formations for the first weeks of the season.
function countGamesPlayed(
  rows: { home_team_id: string; away_team_id: string; home_score: number | null }[]
): Map<string, number> {
  const counts = new Map<string, number>();
  for (const row of rows) {
    if (row.home_score === null) continue;
    counts.set(row.home_team_id, (counts.get(row.home_team_id) ?? 0) + 1);
    counts.set(row.away_team_id, (counts.get(row.away_team_id) ?? 0) + 1);
  }
  return counts;
}

async function getGamesPlayedByTeamDb(
  supabase: SupabaseClient<Database>,
  season: number
): Promise<Map<string, number>> {
  const { data, error } = await supabase
    .from('games')
    .select('home_team_id, away_team_id, home_score')
    .eq('season', season)
    .neq('game_type', 'PRE');
  if (error) throw new Error(`games query failed: ${error.message}`);
  return countGamesPlayed(data ?? []);
}

function gamesPlayedByTeamFromGames(games: GameInsert[], season: number): Map<string, number> {
  return countGamesPlayed(games.filter((g) => g.season === season));
}

// Fetches the latest available pbp_participation season and stream-parses it straight
// into both a FormationAccumulator and a DefenseFormationAccumulator in the same pass
// Never materialize the ~46k-row season file in memory, and never
// fetch/parse the ~50MB file twice for two units), then upserts every (alignment,
// personnel) combo the team ran per unit. A team below the
// coverage bar simply gets no rows for that unit -- the field view falls back to the
// generic formation for it, never a sparse-sample layout. `getGamesPlayedByTeam` is
// injected so the live path can query the DB and SEED_OUT mode can reuse this run's
// freshly computed games instead.
async function ingestFormations(
  supabase: SupabaseClient<Database> | null,
  getGamesPlayedByTeam: (season: number) => Promise<Map<string, number>>,
  requestedSeason?: number
): Promise<{
  season: number | null;
  tallies: UnitFormationTally[];
  skippedTeams: number;
  droppedByReason: { offense: Record<string, number>; defense: Record<string, number> };
  failure: string | null;
}> {
  const noDrops = { offense: {}, defense: {} };
  const season =
    requestedSeason ?? (await latestAvailableSeason(PARTICIPATION_TAG, PARTICIPATION_PREFIX));
  if (season === null) {
    return {
      season: null,
      tallies: [],
      skippedTeams: 0,
      droppedByReason: noDrops,
      failure: 'no available pbp_participation season found',
    };
  }

  try {
    const gamesPlayedByTeam = await getGamesPlayedByTeam(season);

    const url = assetUrl(PARTICIPATION_TAG, `${PARTICIPATION_PREFIX}${season}.csv`);
    const res = await fetch(url);
    if (!res.ok || !res.body) throw new Error(`${res.status} ${url}`);

    const offenseAcc = new FormationAccumulator(resolveTeamCode);
    const defenseAcc = new DefenseFormationAccumulator(resolveTeamCode);
    await parseCsvStream(
      textChunks(res.body),
      (record) => {
        const row: ParticipationRow = {
          nflverse_game_id: record.nflverse_game_id ?? '',
          possession_team: record.possession_team ?? '',
          offense_formation: record.offense_formation ?? '',
          offense_personnel: record.offense_personnel ?? '',
          defense_personnel: record.defense_personnel ?? '',
        };
        offenseAcc.addRow(row);
        defenseAcc.addRow(row);
      },
      // The check runs on the streamed header before any row is folded in, so a shape
      // change throws before a single tally is written.
      (header) => assertHeader(sourceContract('pbp_participation'), header, loggedNewColumnSources)
    );

    const offenseResult = offenseAcc.finish(season, gamesPlayedByTeam);
    const defenseResult = defenseAcc.finish(season, gamesPlayedByTeam);
    // Both units fold the same streamed rows; each must account for every one of them
    // (consumed into a written team, or dropped with a reason) before anything is written.
    assertConserved(
      `formations offense ${season}`,
      offenseAcc.rowsSeen,
      offenseResult.consumed,
      offenseResult.dropped
    );
    assertConserved(
      `formations defense ${season}`,
      defenseAcc.rowsSeen,
      defenseResult.consumed,
      defenseResult.dropped
    );
    const droppedByReason = {
      offense: countByReason(offenseResult.dropped),
      defense: countByReason(defenseResult.dropped),
    };
    const tallies: UnitFormationTally[] = [
      ...offenseResult.tallies.map((t) => ({
        ...t,
        ngs_formation: t.ngs_formation ?? null,
        defense_personnel_variants: null,
        unit: 'offense' as const,
      })),
      ...defenseResult.tallies.map((t) => ({
        ...t,
        ngs_formation: null,
        unit: 'defense' as const,
      })),
    ];
    const skippedTeams = offenseResult.skippedTeams.length + defenseResult.skippedTeams.length;

    if (supabase && tallies.length) {
      const db = supabase;
      await upsertChunked('team_formations', tallies, async (chunk) => {
        const { error } = await db
          .from('team_formations')
          .upsert(chunk, { onConflict: 'team_id,season,unit,rank' });
        return { error };
      });
    }

    console.log(
      `formations: season ${season}, ${supabase ? 'wrote' : 'computed'} ${tallies.length} rows ` +
        `(${skippedTeams} team(s) below coverage, dropped ${JSON.stringify(droppedByReason)})`
    );
    return { season, tallies, skippedTeams, droppedByReason, failure: null };
  } catch (e) {
    return {
      season,
      tallies: [],
      skippedTeams: 0,
      droppedByReason: noDrops,
      failure: (e as Error).message,
    };
  }
}

// Fetches the latest available play-by-play season and stream-parses it straight into a
// LineMetricsAccumulator, then upserts the derived team-level offensive-line metrics
// (lib/nflverse/line-metrics.ts). Same stream-never-materialize discipline as the
// formations fold, and the same coverage bar: a team charted in fewer than half its
// games gets no row at all rather than a partial metric. `getGamesPlayedByTeam` is
// injected so the live path can query the DB and SEED_OUT mode can reuse this run's
// freshly computed games (formations runs first, but either order works for coverage).
async function ingestLineMetrics(
  supabase: SupabaseClient<Database> | null,
  getGamesPlayedByTeam: (season: number) => Promise<Map<string, number>>
): Promise<{
  season: number | null;
  rows: TeamLineStatsInsert[];
  skippedTeams: number;
  droppedByReason: Record<string, number>;
  failure: string | null;
}> {
  const season = await latestAvailableSeason(PBP_TAG, PBP_PREFIX);
  if (season === null) {
    return {
      season: null,
      rows: [],
      skippedTeams: 0,
      droppedByReason: {},
      failure: 'no available pbp season found',
    };
  }

  try {
    const gamesPlayedByTeam = await getGamesPlayedByTeam(season);

    const url = assetUrl(PBP_TAG, `${PBP_PREFIX}${season}.csv`);
    const res = await fetch(url);
    if (!res.ok || !res.body) throw new Error(`${res.status} ${url}`);

    const acc = new LineMetricsAccumulator(resolveTeamCode);
    await parseCsvStream(
      textChunks(res.body),
      (record) => acc.addRow(record),
      // The check runs on the streamed header before any row is folded in, so a shape
      // change throws before a single metric is written.
      (header) => assertHeader(sourceContract('pbp'), header, loggedNewColumnSources)
    );

    const { rows, skippedTeams, consumed, dropped } = acc.finish(season, gamesPlayedByTeam);
    assertConserved(`line-metrics ${season}`, acc.rowsSeen, consumed, dropped);
    const droppedByReason = countByReason(dropped);

    if (supabase && rows.length) {
      const db = supabase;
      await upsertChunked('team_line_stats', rows, async (chunk) => {
        const { error } = await db
          .from('team_line_stats')
          .upsert(chunk, { onConflict: 'team_id,season' });
        return { error };
      });
    }

    console.log(
      `line-metrics: season ${season}, ${supabase ? 'wrote' : 'computed'} ${rows.length} rows ` +
        `(${skippedTeams.length} team(s) below coverage, dropped ${JSON.stringify(droppedByReason)})`
    );
    return { season, rows, skippedTeams: skippedTeams.length, droppedByReason, failure: null };
  } catch (e) {
    return {
      season,
      rows: [],
      skippedTeams: 0,
      droppedByReason: {},
      failure: (e as Error).message,
    };
  }
}

// Fetches nflverse stats_team_reg_<season>.csv rows, transforms them through the
// pure toTeamStatsRows pipeline, and upserts into team_season_stats. Fetch (getText)
// and parse (parseCsv + toTeamStatsRows) are separate calls so that a fetch failure
// and a parse failure can never abort or corrupt one another (two-phase pipeline).
// `seasons` is the complete list of season years to backfill (1999-2025 for a full
// backfill, [latest, latest-1] for the daily job). Idempotent upsert on (team_id,
// season). SKIP_TEAM_STATS env var skips this step entirely for faster dev iteration.
async function ingestTeamStats(
  supabase: SupabaseClient<Database> | null,
  seasons: number[],
  updatedAt: string
): Promise<{
  rows: TeamStatsInsert[];
  dropped: Drop[];
  failures: { season: number; message: string }[];
}> {
  if (process.env.SKIP_TEAM_STATS) {
    console.log('team-stats: skipped (SKIP_TEAM_STATS set)');
    return { rows: [], dropped: [], failures: [] };
  }

  const dropped: Drop[] = [];
  const failures: { season: number; message: string }[] = [];
  const allRows: TeamStatsInsert[] = [];

  for (const season of seasons) {
    try {
      const csvText = await getText(assetUrl(TEAM_STATS_TAG, `${TEAM_STATS_PREFIX}${season}.csv`));
      assertHeader(sourceContract('stats_team'), parseCsvHeader(csvText), loggedNewColumnSources);
      const parsed = parseCsv(csvText);
      const { rows, dropped: seasonDropped } = toTeamStatsRows(parsed, undefined, { updatedAt });
      assertConserved(`team-stats ${season}`, parsed.length, rows.length, seasonDropped);
      dropped.push(...seasonDropped);

      if (supabase && rows.length) {
        const db = supabase;
        await upsertChunked('team_season_stats', rows, async (chunk) => {
          const { error } = await db
            .from('team_season_stats')
            .upsert(chunk, { onConflict: 'team_id,season' });
          return { error };
        });
      }
      allRows.push(...rows);
      console.log(
        `team-stats ${season}: ${rows.length} rows, dropped ${JSON.stringify(countByReason(seasonDropped))}`
      );
    } catch (e) {
      failures.push({ season, message: (e as Error).message });
    }
  }

  return { rows: allRows, dropped, failures };
}

// Snap-count freshness is intentionally independent from the broad --seasons backfill:
// the consumer needs only the latest two available seasons, and each season is an atomic
// fetch/transform/upsert attempt. A failed attempt never clears the last good rows.
async function ingestRecentSnaps(
  supabase: SupabaseClient<Database> | null,
  pfrCrosswalk: ReadonlyMap<string, string>,
  startedAt: string
): Promise<RecentSnapsIngestResult> {
  // Data-availability probe only (which release asset exists) — NOT the canonical
  // "current season" definition, which is the calendar alone (2026-08-28 reconciliation,
  // lib/utils/team/season-state.ts). A source may probe its own availability; it never
  // relabels a season. nflverse's "latest" stops at whatever the project has published.
  const latestSeason = await latestAvailableSeason(SNAP_COUNTS_TAG, SNAP_COUNTS_PREFIX);
  if (latestSeason === null) {
    return {
      rows: [],
      rowsWritten: 0,
      seasons: [],
      diagnosticsBySeason: {},
      failures: [{ season: 'latest', message: 'no available snap_counts season found' }],
    };
  }

  const seasons = [latestSeason, latestSeason - 1];
  const result = await ingestRecentSnapSeasons(seasons, (season) =>
    ingestRecentSnapSeason({
      season,
      fetchCsv: async () => {
        const csv = await getText(assetUrl(SNAP_COUNTS_TAG, `${SNAP_COUNTS_PREFIX}${season}.csv`));
        assertHeader(sourceContract('snap_counts'), parseCsvHeader(csv), loggedNewColumnSources);
        return csv;
      },
      pfrToEspn: pfrCrosswalk,
      resolveTeam: resolveTeamCode,
      updatedAt: startedAt,
      upsert: supabase
        ? async (seasonRows) => {
            const db = supabase;
            await upsertChunked('player_recent_snaps', seasonRows, async (chunk) => {
              const { error } = await db
                .from('player_recent_snaps')
                .upsert(chunk, { onConflict: 'team_id,season,player_id' });
              return { error };
            });
          }
        : undefined,
    })
  );

  const failedSeasons = new Set(result.failures.map((failure) => failure.season));
  for (const season of seasons) {
    const diagnostics = result.diagnosticsBySeason[season];
    if (!diagnostics || failedSeasons.has(season)) continue;
    console.log(
      `snap-counts ${season}: ${supabase ? 'wrote' : 'computed'} ${diagnostics.summaries} rows, ` +
        `${diagnostics.malformedRows} malformed, ${diagnostics.unresolvedRows} unresolved`
    );
  }

  return {
    ...result,
    seasons,
  };
}

// PostgREST caps an unranged select at 1000 rows (Supabase's default db-max-rows) --
// `players` already exceeds that (2184+ rows across 32 rosters), so a plain
// `.select('id')` silently returned only the first page and starved knownPlayerIds
// for every player past it, dropping their player_stats rows with no error (shipped
// bug: Jaxon Smith-Njigba and ~1000+ other rostered players had zero player_stats
// rows despite being fully rostered, every run, because they never appeared in this
// set). Page through with `.range()` until a short page signals the end.
const PLAYERS_PAGE_SIZE = 1000;

async function fetchAllPlayerIds(supabase: SupabaseClient<Database>): Promise<Set<string>> {
  const ids = new Set<string>();
  for (let from = 0; ; from += PLAYERS_PAGE_SIZE) {
    const { data, error } = await supabase
      .from('players')
      .select('id')
      .range(from, from + PLAYERS_PAGE_SIZE - 1);
    if (error) throw new Error(`players query failed: ${error.message}`);
    for (const row of data ?? []) ids.add(row.id);
    if (!data || data.length < PLAYERS_PAGE_SIZE) break;
  }
  return ids;
}

async function main() {
  // Seed mode writes a SQL file and never touches the DB, so it needs no Supabase creds.
  const seedOut = process.env.SEED_OUT;
  const supabase: SupabaseClient<Database> | null = seedOut
    ? null
    : createClient(getSupabaseUrl(), getSupabaseSecretKey());

  const startedAt = new Date().toISOString();
  const failures: { season: number | string; message: string }[] = [];
  // The calendar's most recent completed season (never a source's own label). A 404 for a
  // later season is the in-progress one before its first release, so it is a skip rather
  // than a shape-change failure (source-coverage.ts).
  const latestCompletedSeason = nflSeasonState().completedSeason;

  // --seasons scopes games/schedules, team_season_stats, and player_stats alike (see
  // the usage comment above and the player_stats season-selection comment below). Not
  // meaningful in SEED_OUT mode: seed data stays current + previous.
  const gamesSeasons = seedOut ? null : parseSeasonsArg(process.argv.slice(2));
  const gamesMinSeason = gamesSeasons === null ? undefined : Math.min(...gamesSeasons);
  if (gamesSeasons !== null && gamesMinSeason !== undefined && gamesMinSeason < SEASONS_MIN) {
    throw new Error(`--seasons includes years before ${SEASONS_MIN}: ${gamesSeasons.join(', ')}`);
  }

  const playersCsv = await getText(assetUrl(PLAYERS_TAG, PLAYERS_FILE));
  assertHeader(sourceContract('players'), parseCsvHeader(playersCsv), loggedNewColumnSources);
  const playerRows = parseCsv(playersCsv);
  const crosswalk = buildCrosswalk(playerRows);
  const pfrCrosswalk = buildPfrCrosswalk(playerRows);
  console.log(
    `crosswalk: ${crosswalk.size} gsis_id and ${pfrCrosswalk.size} pfr_id -> espn_id mappings`
  );

  let knownPlayerIds: Set<string>;
  if (supabase) {
    knownPlayerIds = await fetchAllPlayerIds(supabase);
  } else {
    let espnSeedSql: string;
    try {
      espnSeedSql = readFileSync(ESPN_SEED_PATH, 'utf8');
    } catch {
      throw new Error(
        `SEED_OUT mode needs ${ESPN_SEED_PATH} to already exist -- run \`npm run gen:espn-seed\` first`
      );
    }
    knownPlayerIds = extractPlayerIds(espnSeedSql);
    if (knownPlayerIds.size === 0) {
      throw new Error(
        `no player ids found in ${ESPN_SEED_PATH} -- is it stale? run \`npm run gen:espn-seed\` first`
      );
    }
  }

  let draftRows: DraftPickInsert[] = [];
  let draftDropped: Drop[] = [];
  try {
    const csv = await getText(assetUrl('draft_picks', 'draft_picks.csv'));
    const db = supabase;
    const result = await ingestDraftPicks({
      csv,
      crosswalk,
      knownPlayerIds,
      upsert: db
        ? async (rows) => {
            await upsertChunked('draft_picks', rows, async (chunk) => {
              const { error } = await db
                .from('draft_picks')
                .upsert(chunk, { onConflict: 'player_id' });
              return { error };
            });
          }
        : undefined,
    });
    draftDropped = result.dropped;
    draftRows = result.rows;
    console.log(
      `draft_picks: ${supabase ? 'wrote' : 'computed'} ${draftRows.length} rows, ` +
        `dropped ${JSON.stringify(countByReason(draftDropped))}`
    );
  } catch (e) {
    if (seedOut) throw e;
    if (e instanceof DraftPicksIngestError) draftDropped = e.dropped;
    failures.push({ season: 'draft_picks', message: (e as Error).message });
  }

  // Season selection: try current calendar year, walk back until an asset exists
  // (2025 wasn't published at spec-verification time -- never hard-code a year), then
  // also pull the season before that: current + previous season,
  // not a fixed lookback -- unless --seasons is set, in which case player_stats
  // follows the same range as games/schedules/team_season_stats (gamesSeasons, set
  // above) and widens its knownPlayerIds gate accordingly (requireCurrentRoster below;
  // rather than a fixed lookback.
  const latestSeason = await latestAvailableSeason(STATS_TAG, STATS_PREFIX);
  const seasons = gamesSeasons ?? (latestSeason === null ? [] : [latestSeason, latestSeason - 1]);
  const requireCurrentRoster = gamesSeasons === null;
  if (latestSeason === null && gamesSeasons === null) {
    failures.push({ season: 'latest', message: 'no available stats_player_reg season found' });
  }

  let rowsWritten = 0;
  const playerStatsDropped: Drop[] = [];
  const allStatsRows: PlayerStatsInsert[] = [];

  for (const season of seasons) {
    try {
      const statsCsv = await getText(assetUrl(STATS_TAG, `${STATS_PREFIX}${season}.csv`));
      // Checked before transforming: a renamed canonical column fails the season and
      // writes nothing, instead of landing as a null in every row.
      assertHeader(
        sourceContract('stats_player_reg'),
        parseCsvHeader(statsCsv),
        loggedNewColumnSources
      );
      const statsRows = parseCsv(statsCsv);
      const { rows, dropped: seasonDropped } = toPlayerStatsRows(
        statsRows,
        crosswalk,
        knownPlayerIds,
        resolveTeamCode,
        { requireCurrentRoster }
      );
      // Checked before any write, so a season that loses rows without a reason writes
      // nothing and records a failure.
      assertConserved(`player_stats ${season}`, statsRows.length, rows.length, seasonDropped);
      playerStatsDropped.push(...seasonDropped);
      if (supabase && rows.length) {
        const db = supabase;
        await upsertChunked('player_stats', rows, async (chunk) => {
          const { error } = await db
            .from('player_stats')
            .upsert(chunk, { onConflict: 'player_id,season,season_type' });
          return { error };
        });
      }
      allStatsRows.push(...rows);
      rowsWritten += rows.length;
      console.log(
        `${season}: wrote ${rows.length} rows, dropped ${JSON.stringify(countByReason(seasonDropped))}`
      );
    } catch (e) {
      failures.push({ season, message: (e as Error).message });
    }
  }

  // Layer-1 source tables: each nflverse player-level
  // stat source landed verbatim in its own typed table. Sources are separate in -- a source
  // never writes another's table or the canonical layer -- and a crosswalk miss lands with
  // a null player_id rather than being dropped. The app never reads these; the canonical
  // layer consolidates them. Schema generated by `npm run gen:nflverse-raw-tables`.
  // Per-source running coverage. The upsert streams each task's rows to the DB in chunks,
  // so raw rows must NOT be retained: a full 1999-2026 backfill holds several hundred
  // thousand ~146-column objects across every season, which blew the runner's ~4 GB heap
  // before the run could finish. Only counts + the seasons actually landed are
  // kept, for the run record.
  const rawSourceStats = new Map<string, { count: number; seasons: Set<number> }>();
  // Per-reason drop counts per raw table, merged per task so no Drop outlives its task.
  const rawSourceDropped: Record<string, Record<string, number>> = {};
  const recordRawSource = (table: string, rowSeasons: Iterable<number>, count: number): void => {
    const stats = rawSourceStats.get(table) ?? { count: 0, seasons: new Set<number>() };
    stats.count += count;
    for (const season of rowSeasons) stats.seasons.add(season);
    rawSourceStats.set(table, stats);
  };
  const crosswalks: RawCrosswalks = { gsis: crosswalk, pfr: pfrCrosswalk };

  // Weekly-grain raw sources are bounded to a recent window even under a full --seasons
  // backfill: nothing serves weekly history (the canonical layer is season-grain), and
  // nflverse_player_week alone is ~314 MB at full depth -- most of a 500 MB free-tier cap.
  // The season-grain source keeps full history. Override with
  // NFLVERSE_WEEKLY_RETENTION_SEASONS. (Player-grain only; ftn_play is 2022+ and tiny.)
  const weeklyRetentionSeasons = Math.max(
    1,
    Number(process.env.NFLVERSE_WEEKLY_RETENTION_SEASONS ?? 4)
  );
  const weeklyMinSeason =
    latestSeason === null ? -Infinity : latestSeason - (weeklyRetentionSeasons - 1);
  if (latestSeason !== null) {
    console.log(
      `raw weekly sources: keeping seasons ${weeklyMinSeason}-${latestSeason} only ` +
        `(${weeklyRetentionSeasons}-season window)`
    );
  }

  interface RawTask {
    table: string;
    source: SourceId;
    season: number;
    url: string;
    partition?: string;
  }
  const rawTasks: RawTask[] = [];
  for (const season of seasons) {
    rawTasks.push({
      table: 'nflverse_player_season',
      source: 'stats_player_regpost',
      season,
      url: assetUrl('stats_player', `stats_player_regpost_${season}.csv`),
    });
    if (season >= weeklyMinSeason) {
      rawTasks.push({
        table: 'nflverse_player_week',
        source: 'stats_player_week',
        season,
        url: assetUrl('stats_player', `stats_player_week_${season}.csv`),
      });
      for (const family of ['pass', 'def', 'rush', 'rec']) {
        rawTasks.push({
          table: 'pfr_player_week',
          source: 'pfr_advstats',
          season,
          partition: family,
          url: assetUrl('pfr_advstats', `advstats_week_${family}_${season}.csv`),
        });
      }
      for (const family of ['passing', 'rushing', 'receiving']) {
        rawTasks.push({
          table: 'ngs_player_week',
          source: 'nextgen_stats',
          season,
          partition: family,
          url: assetUrl(NGS_TAG, `ngs_${season}_${family}.csv.gz`),
        });
      }
    }
    if (season >= FTN_MIN_SEASON) {
      rawTasks.push({
        table: 'ftn_play',
        source: 'ftn_charting',
        season,
        url: assetUrl('ftn_charting', `ftn_charting_${season}.csv`),
      });
    }
  }
  // QBR is a single whole-history file per grain, not per season.
  rawTasks.push({
    table: 'espn_qbr_week',
    source: 'espn_qbr_week',
    season: seasons[0] ?? 0,
    url: assetUrl('espn_data', 'qbr_week_level.csv'),
  });
  rawTasks.push({
    table: 'espn_qbr_season',
    source: 'espn_qbr_season',
    season: seasons[0] ?? 0,
    url: assetUrl('espn_data', 'qbr_season_level.csv'),
  });

  // One group per (table, season). A partitioned source splits a single contract across
  // several files (pfr_advstats' pass/def/rush/rec, nextgen_stats' passing/rushing/
  // receiving) and the generated contract is the union of their headers, so the whole
  // group fetches first and its header union is checked before any row is written.
  const rawTaskGroups: {
    source: SourceId;
    table: string;
    season: number;
    tasks: RawTask[];
  }[] = [];
  const rawGroupIndex = new Map<string, number>();
  for (const task of rawTasks) {
    const key = `${task.table}|${task.season}`;
    let index = rawGroupIndex.get(key);
    if (index === undefined) {
      index = rawTaskGroups.length;
      rawGroupIndex.set(key, index);
      rawTaskGroups.push({
        source: task.source,
        table: task.table,
        season: task.season,
        tasks: [],
      });
    }
    rawTaskGroups[index].tasks.push(task);
  }

  for (const group of rawTaskGroups) {
    // Fetch + header-check first: a shape change or renamed asset never reaches the
    // transform (raw-group-guard.ts).
    const guarded = await fetchRawGroup(group, {
      fetchCsv: getTextMaybeGzip,
      latestCompletedSeason,
      loggedNewColumns: loggedNewColumnSources,
    });
    if (guarded.status === 'skip') continue;
    if (guarded.status === 'failure') {
      failures.push({ season: group.season, message: guarded.message });
      continue;
    }
    try {
      for (const { task, csv } of guarded.fetched) {
        let rows: Record<string, unknown>[];
        let unresolved = 0;
        let dropped: Drop[];
        let conflict: string;
        if (group.table === 'ftn_play') {
          const spec = playSpec(group.table);
          const csvRows = parseCsv(csv);
          const result = toPlayRawRows(spec, csvRows);
          rows = result.rows;
          dropped = result.dropped;
          assertConserved(`${group.table} ${task.season}`, csvRows.length, rows.length, dropped);
          conflict = playRawConflictTarget(spec);
        } else {
          const spec = playerSpec(group.table);
          const csvRows = parseCsv(csv);
          const result = toPlayerRawRows(spec, csvRows, crosswalks, task.partition);
          rows = result.rows;
          dropped = result.dropped;
          assertConserved(`${group.table} ${task.season}`, csvRows.length, rows.length, dropped);
          unresolved = result.unresolved;
          conflict = playerRawConflictTarget(spec);
        }
        rawSourceDropped[group.table] = addCounts(rawSourceDropped[group.table] ?? {}, dropped);
        if (supabase && rows.length) {
          await upsertRawRows(supabase, group.table, rows, conflict);
        }
        if (group.table === 'ftn_play') {
          // A play file is per-season and its rows carry no usable season column, so
          // attribute the task's season.
          recordRawSource(group.table, [task.season], rows.length);
        } else {
          recordRawSource(
            group.table,
            (rows as RawSourceRow[]).map((row) => row.season),
            rows.length
          );
        }
        console.log(
          `${group.table} ${task.season}: ${rows.length} rows, ${unresolved} unresolved, ` +
            `dropped ${JSON.stringify(countByReason(dropped))}`
        );
      }
    } catch (e) {
      failures.push({ season: group.season, message: `${group.table}: ${(e as Error).message}` });
    }
  }

  // Season snap totals for the positions that record no box-score stats -- offensive
  // line, long snapper, punter. Same nflverse snap_counts source
  // player_recent_snaps already consumes, but aggregated per season and merged onto the
  // player_stats row so the profile ledger can show participation. Column-scoped upsert:
  // it can only touch the six snap columns, never the box score. Restricted to
  // player-seasons a stats row was just written for, so it can't create a sparse
  // snap-only row.
  const seasonSnapTotals: SeasonSnapTotalsInsert[] = [];
  const knownPlayerSeasons = new Set(allStatsRows.map((row) => `${row.player_id}|${row.season}`));
  for (const season of seasons) {
    // The snap-counts dataset starts in 2012; a broad --seasons backfill that reaches
    // earlier must not fetch (and 404 on) the seasons before it.
    if (season < SNAP_COUNTS_MIN_SEASON) continue;
    try {
      const csv = await getText(assetUrl(SNAP_COUNTS_TAG, `${SNAP_COUNTS_PREFIX}${season}.csv`));
      assertHeader(sourceContract('snap_counts'), parseCsvHeader(csv), loggedNewColumnSources);
      const { rows, malformedRows, unresolvedRows } = toSeasonSnapTotals(
        parseCsv(csv),
        pfrCrosswalk
      );
      const matched = rows.filter((row) =>
        knownPlayerSeasons.has(`${row.player_id}|${row.season}`)
      );
      if (supabase && matched.length) {
        const db = supabase;
        await upsertChunked(
          'player_stats snaps',
          matched.map((row) => ({ ...row, season_type: 'REG' })),
          async (chunk) => {
            const { error } = await db
              .from('player_stats')
              .upsert(chunk, { onConflict: 'player_id,season,season_type' });
            return { error };
          }
        );
      }
      seasonSnapTotals.push(...matched);
      console.log(
        `snap-counts season ${season}: matched ${matched.length} player-seasons, ` +
          `${malformedRows} malformed, ${unresolvedRows} unresolved`
      );
    } catch (e) {
      const message = (e as Error).message;
      // A missing snap asset is a skip only outside the source's published range (2012+)
      // or for the in-progress season; inside the range it is a renamed release asset --
      // an error naming the URL. The box score still writes either way.
      if (/^404\b/.test(message)) {
        if (classifyMissingAsset('snap_counts', season, latestCompletedSeason) === 'skip') {
          console.log(`snap-counts season ${season}: no source asset, skipped`);
          continue;
        }
        failures.push({ season, message: `season snaps: ${message}` });
        continue;
      }
      failures.push({ season, message: `season snaps: ${message}` });
    }
  }

  // Schedules + games (nflverse nfldata/games.csv), a second dataset in the same run.
  const gamesResult = await ingestGames(supabase, gamesMinSeason, startedAt);
  if (gamesResult.failure) failures.push({ season: 'games', message: gamesResult.failure });

  // Season records, derived from the games just ingested.
  const recordsResult = await ingestTeamRecords(supabase, gamesResult.games);
  if (recordsResult.failure) failures.push({ season: 'records', message: recordsResult.failure });

  // Formations depend on this run's games (coverage denominator), so it runs after
  // ingestGames. Live mode queries the DB (may carry more history than this run wrote);
  // SEED_OUT mode reuses the games this same run just computed in-memory.
  const getFormationGamesPlayed = (season: number) =>
    supabase
      ? getGamesPlayedByTeamDb(supabase, season)
      : Promise.resolve(gamesPlayedByTeamFromGames(gamesResult.games, season));
  const formationsResult = await ingestFormations(supabase, getFormationGamesPlayed);
  if (formationsResult.failure) {
    failures.push({
      season: formationsResult.season ?? 'formations',
      message: formationsResult.failure,
    });
  }

  for (const season of gamesSeasons ?? []) {
    if (season < 2016 || season > latestCompletedSeason || season === formationsResult.season)
      continue;
    const historical = await ingestFormations(supabase, getFormationGamesPlayed, season);
    if (historical.failure) failures.push({ season, message: historical.failure });
  }

  // Team offensive-line metrics (lib/nflverse/line-metrics.ts), also dependent on this
  // run's games for the coverage denominator, so it shares the formations ordering.
  const lineMetricsResult = await ingestLineMetrics(supabase, (season) =>
    supabase
      ? getGamesPlayedByTeamDb(supabase, season)
      : Promise.resolve(gamesPlayedByTeamFromGames(gamesResult.games, season))
  );
  if (lineMetricsResult.failure) {
    failures.push({
      season: lineMetricsResult.season ?? 'line-metrics',
      message: lineMetricsResult.failure,
    });
  }

  // Team season stats: backfill full --seasons range (FKs to teams, not players, so
  // no identity problem) or latest + previous with no flag. The --seasons scoping
  // is shared with games/schedules: gamesSeasons is set above from --seasons (or null
  // for the daily job's default), and teamStatsSeasons follows the same rule.
  const teamStatsSeasons =
    gamesSeasons ?? (latestSeason === null ? [] : [latestSeason, latestSeason - 1]);
  const teamStatsResult = await ingestTeamStats(supabase, teamStatsSeasons, startedAt);
  for (const f of teamStatsResult.failures) failures.push({ season: f.season, message: f.message });

  // Recent snap summaries discover their own latest source season and always ingest
  // exactly that season plus the previous one, regardless of --seasons.
  const recentSnapsResult = await ingestRecentSnaps(supabase, pfrCrosswalk, startedAt);
  failures.push(...recentSnapsResult.failures);

  // Seed mode: dump everything computed above to SQL and stop -- no DB writes (already
  // skipped throughout), no ingestion_runs row.
  if (seedOut) {
    const parts = [
      '-- Generated by `npm run gen:nflverse-seed` (scripts/ingest-nflverse.mts SEED_OUT mode).',
      '-- nflverse player-stats/schedules/games/formations snapshot for local `supabase db',
      '-- reset`. Requires supabase/seed.sql to already be loaded (players FK). Do not',
      '-- hand-edit; regenerate.',
      '',
      insertStatement(
        'draft_picks',
        ['player_id', 'season', 'round', 'pick', 'team_abbrev', 'college'],
        draftRows,
        'player_id'
      ),
      buildPlayerStatsSeedSql(allStatsRows),
      buildPlayerSeasonSnapsSeedSql(seasonSnapTotals),
      buildSchedulesAndGamesSeedSql(gamesResult.schedules, gamesResult.games),
      buildTeamFormationsSeedSql(formationsResult.tallies),
      buildTeamStatsSeedSql(teamStatsResult.rows),
      buildTeamRecordsSeedSql(recordsResult.rows),
      buildRecentSnapSummariesSeedSql(recentSnapsResult.rows),
    ];
    writeNflverseSeedFile(
      seedOut,
      parts.filter(Boolean).join('\n') + '\n',
      recentSnapsResult.failures
    );
    console.log(
      `\nWrote seed: ${allStatsRows.length} player-stat rows, ${seasonSnapTotals.length} season-snap rows, ` +
        `${gamesResult.games.length} games, ` +
        `${gamesResult.schedules.length} schedules, ${formationsResult.tallies.length} formation rows, ` +
        `${teamStatsResult.rows.length} team-stats rows, ${recentSnapsResult.rows.length} recent-snap rows ` +
        `across seasons ${recentSnapsResult.seasons.join(', ')} -> ${seedOut}`
    );
    if (failures.length) {
      console.log('Errors/skips:');
      for (const f of failures) console.log(`  ${f.season}: ${f.message}`);
    }
    return;
  }
  if (!supabase) return; // unreachable (seedOut handled above); narrows the type below

  const finishedAt = new Date().toISOString();
  const totalWritten =
    rowsWritten +
    draftRows.length +
    gamesResult.games.length +
    gamesResult.schedules.length +
    formationsResult.tallies.length +
    lineMetricsResult.rows.length +
    teamStatsResult.rows.length +
    recordsResult.rows.length +
    seasonSnapTotals.length +
    recentSnapsResult.rowsWritten;
  const status = failures.length === 0 ? 'success' : totalWritten > 0 ? 'partial' : 'failure';

  const { error: runError } = await supabase.from('ingestion_runs').insert({
    source: 'nflverse',
    started_at: startedAt,
    finished_at: finishedAt,
    status,
    teams_written: totalWritten,
    errors: {
      seasons,
      draft_picks_rows: draftRows.length,
      player_stats_rows: rowsWritten,
      player_season_snaps_rows: seasonSnapTotals.length,
      raw_source_rows: Object.fromEntries([...rawSourceStats].map(([t, s]) => [t, s.count])),
      // The seasons actually landed per source. A backfill that silently covers only the
      // daily window is then visible
      // on the run record instead of only in the table counts.
      raw_source_seasons: Object.fromEntries(
        [...rawSourceStats].map(([t, s]) => [t, [...s.seasons].sort((a, b) => a - b)])
      ),
      games_min_season: gamesMinSeason ?? null,
      games_written: gamesResult.games.length,
      schedules_written: gamesResult.schedules.length,
      formations_season: formationsResult.season,
      formations_written: formationsResult.tallies.length,
      formations_teams_below_coverage: formationsResult.skippedTeams,
      line_metrics_season: lineMetricsResult.season,
      line_metrics_rows: lineMetricsResult.rows.length,
      line_metrics_teams_below_coverage: lineMetricsResult.skippedTeams,
      team_stats_seasons: teamStatsSeasons,
      team_stats_rows: teamStatsResult.rows.length,
      snap_counts: {
        seasons: recentSnapsResult.seasons,
        rows_written: recentSnapsResult.rowsWritten,
        by_season: Object.fromEntries(
          Object.entries(recentSnapsResult.diagnosticsBySeason).map(([season, diagnostics]) => [
            season,
            { ...diagnostics },
          ])
        ),
      },
      failures,
    },
    // Diagnostics never decide status: a run can succeed while reporting drops.
    diagnostics: {
      draft_picks_dropped_by_reason: countByReason(draftDropped),
      player_stats_dropped_by_reason: countByReason(playerStatsDropped),
      raw_source_dropped_by_reason: rawSourceDropped,
      games_dropped_by_reason: countByReason(gamesResult.dropped),
      games_unknown_teams: countValues(gamesResult.dropped, 'unknown_team'),
      formations_dropped_by_reason: formationsResult.droppedByReason,
      line_metrics_dropped_by_reason: lineMetricsResult.droppedByReason,
      team_stats_dropped_by_reason: countByReason(teamStatsResult.dropped),
      team_stats_unknown_teams: countValues(teamStatsResult.dropped, 'unknown_team'),
    },
  });
  if (runError) throw new Error(`failed to record ingestion_runs: ${runError.message}`);

  if (status === 'success') {
    await notifyRevalidate(['ingest:nflverse']);
  }

  console.log(
    `\nWrote ${draftRows.length} draft-pick rows, ${rowsWritten} player-stat rows across ${seasons.length} season(s), ` +
      `${gamesResult.games.length} games, ${gamesResult.schedules.length} schedules, ` +
      `${formationsResult.tallies.length} formation rows, ` +
      `${lineMetricsResult.rows.length} line-metric rows, ` +
      `${teamStatsResult.rows.length} team-stats rows across ${teamStatsSeasons.length} season(s), ` +
      `${recentSnapsResult.rowsWritten} recent-snap rows across seasons ` +
      `${recentSnapsResult.seasons.join(', ')}. ` +
      `Status: ${status}`
  );
  if (failures.length) {
    console.log('Errors/skips:');
    for (const f of failures) console.log(`  ${f.season}: ${f.message}`);
  }
  if (status === 'failure') process.exit(1);
  // In scheduled runs (STRICT set) a partial run is a half-stale DB, so fail loud
  // enough to turn the workflow red. Hand-runs stay lenient and exit 0 on partial.
  if (status === 'partial' && process.env.STRICT) {
    console.error('STRICT: partial run treated as failure (some seasons did not write)');
    process.exit(1);
  }
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
