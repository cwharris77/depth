// Builds the per-player career stat files (`v1/players/{espn_id}/seasons.json`) straight
// from nflverse weekly release assets. Not part of a build; run by hand or by the
// publish workflow.
//
// Usage (from backend/):
//   npm run stat-files:build -- --seasons 1999-2026 --out .stat-files [--no-games]
//   npm run stat-files:build -- --target r2 --bucket <name> [--seasons 1999-2026] [--teams]
//
// `--target r2` publishes to the bucket named by `--bucket` (credentials come from the
// R2_* environment, never arguments). Without `--seasons` the build rebuilds the current
// window and reads every other season's checkpoint from the target; a missing checkpoint
// fails the run and names the backfill command. Nothing is uploaded until every season has
// been built and has passed the shrink guard (`--allow-shrink <season>` overrides one
// season). Every fetched source file is archived gzipped under `_raw/`; `--from-raw`
// rebuilds from that archive instead of nflverse.
//
// Team files (`v1/teams/{team_id}/seasons.json`) are opt-in with `--teams`: per-game team
// lines, defense-allowed rates and league ranks from `stats_team_week`, plus per-game scoring
// ranks and season signals from the schedule's final scores, and season factors from the
// weekly box score, published in the same all-or-nothing upload. A season with no stored team
// or usage checkpoint is built from source. The same build also writes one slim file per
// team-season (`v1/teams/{team_id}/stats/{season}.json`): that season's derived block plus
// precomputed league ranks from `team_stats`, `team_season_stats` (REG) and `team_line_stats`.
// The rank tables need database credentials; a local build without them writes derived-only
// files, and a failed or empty rank read fails the build before anything uploads.
//
// Record files (`v1/records/{stat}.json`) and per-player highlights
// (`v1/players/{espn_id}/highlights.json`) are opt-in with `--records`: regular-season career
// highs and league records computed from the weekly box score, published in the same
// all-or-nothing upload. A season with no stored record checkpoint is built from source.
//
// Game logs (`v1/players/{espn_id}/games/{season}.json`) are written from the same weekly
// parse as the season ledgers, one season at a time so a season's weekly rows are released
// before the next is fetched. `--no-games` rebuilds only the season ledgers.
//
// I/O glue only: fetching, header-contract checks, and the publisher live here; the
// consolidation is pure (`lib/stat-files/player-seasons.ts`). Identity resolves through the
// `players.csv` crosswalk (gsis/pfr → ESPN), never name matching.
//
// Every fetch goes through the header contract and `fetchRawGroup`: a missing
// required column, or an in-range 404, fails the build; only an out-of-range 404 (a source
// that doesn't publish that season) is a skip. Per season the consolidated rows are written
// as a checkpoint (`v1/_build/season-rows/{season}.json`), then every player's career file
// is assembled from all checkpoints on disk — so a daily run that rebuilds one season still
// rewrites complete careers.

import { resolve } from 'node:path';
import { createClient } from '@supabase/supabase-js';
import { assetUrl } from '@/lib/nflverse/assets';
import { parseCsv, parseCsvHeader } from '@/lib/nflverse/csv';
import { streamCsv } from '@/lib/nflverse/stream-csv';
import { toScheduleAndGameRows, type GameInsert } from '@/lib/nflverse/games';
import { buildCrosswalk, buildPfrCrosswalk, quarterbackIds } from '@/lib/nflverse/crosswalk';
import { assertHeader, sourceContract, type SourceId } from '@/lib/nflverse/source-contract';
import { isPublishedSeason } from '@/lib/nflverse/source-coverage';
import { fetchRawGroup, streamUnlessUnpublished } from '@/lib/nflverse/raw-group-guard';
import { resolveTeamCode } from '@/lib/nflverse/team-codes';
import { parseSeasonsArg } from '@/lib/utils/ingest/seasons-arg';
import { currentSeasonOf, nflSeasonState } from '@/lib/utils/team/season-state';
import type { Database } from '@/lib/database.types';

import {
  buildGameIndex,
  consolidateGames,
  type GameIndex,
  type PlayerGameRow,
} from '@/lib/stat-files/player-games';
import {
  MissingCheckpointError,
  runStatFileBuild,
  ShrinkGuardError,
  type ManifestSources,
} from '@/lib/stat-files/build-run';
import type { StatFileTarget } from '@/lib/stat-files/publish';
import { getText, releaseUpdatedAt } from '@/lib/stat-files/live-source';
import { createRawArchive, createSourceFetcher } from '@/lib/stat-files/raw-archive';
import { FileSystemStatFileTarget, r2StatFileTargetFromEnv } from '@/lib/stat-files/targets';
import { writeStatEvents } from '@/lib/events/write-stat-events';
import { toRecordRows, type RecordGameRow, type RecordOutputs } from '@/lib/stat-files/records';
import { toTeamGameRows, type TeamGameRow } from '@/lib/stat-files/team-seasons';
import type {
  TeamLineStatsRankRow,
  TeamRankRows,
  TeamSeasonStatsRankRow,
  TeamStatsRankRow,
} from '@/lib/stat-files/team-ranks';
import {
  StarterAccumulator,
  STARTER_PBP_COLUMNS,
  type StarterRow,
} from '@/lib/stat-files/team-starters';
import { toUsageRows, type UsageRow } from '@/lib/stat-files/team-usage';
import {
  consolidateSeason,
  isNgsWeekRow,
  toPlayerWeekRows,
  type PlayerSeasonRow,
  type PlayerWeekRow,
  type WeekRowResult,
} from '@/lib/stat-files/player-seasons';

const PLAYERS_TAG = 'players';
const PLAYERS_FILE = 'players.csv';
const STATS_TAG = 'stats_player';
const TEAM_STATS_TAG = 'stats_team';
const PBP_TAG = 'pbp';
const SNAP_COUNTS_TAG = 'snap_counts';
const NGS_TAG = 'nextgen_stats';
const PFR_TAG = 'pfr_advstats';
const GAMES_URL = 'https://github.com/nflverse/nfldata/raw/master/data/games.csv';

// Only the columns a league rank is built from cross the wire, mirroring the app's rank
// selects.
const TEAM_STATS_RANK_SELECT =
  'team_id, season, win_percent, points_for, points_against, point_differential';
const TEAM_SEASON_STATS_RANK_SELECT =
  'team_id, season, passing_yards, rushing_yards, games, attempts, carries, sacks_suffered, passing_epa, rushing_epa, passing_interceptions, fumbles_lost_total, def_sacks, def_qb_hits, def_interceptions, fumble_recovery_opp, fg_made, fg_att, pt_att, pt_net_yards, punt_returns, punt_return_yards, kickoff_returns, kickoff_return_yards';
const TEAM_LINE_STATS_RANK_SELECT =
  'team_id, season, adjusted_line_yards, stuffed_rate, power_success_rate, second_level_yards_per_rush, open_field_yards_per_rush, sack_rate, pressure_rate, avg_time_to_throw, avg_pass_rushers';
// PostgREST truncates silently at 1,000 rows; paging at 500 with a stable order keeps
// every page boundary deterministic.
const RANK_PAGE_SIZE = 500;

interface SourceCounts {
  min: number | null;
  max: number | null;
  unresolved: number;
}

const coverage = new Map<SourceId, SourceCounts>();

function recordSource(source: SourceId, season: number, unresolved: number): void {
  const counts = coverage.get(source) ?? { min: null, max: null, unresolved: 0 };
  counts.min = counts.min === null ? season : Math.min(counts.min, season);
  counts.max = counts.max === null ? season : Math.max(counts.max, season);
  counts.unresolved += unresolved;
  coverage.set(source, counts);
}

interface Args {
  seasons: number[] | null;
  out: string;
  games: boolean;
  target: 'fs' | 'r2';
  bucket: string | null;
  fromRaw: boolean;
  allowShrink: number[];
  teams: boolean;
  records: boolean;
}

function flagValue(argv: string[], flag: string): string | null {
  const index = argv.indexOf(flag);
  return index === -1 ? null : (argv[index + 1] ?? null);
}

function parseArgs(argv: string[]): Args {
  const target = flagValue(argv, '--target') ?? 'fs';
  if (target !== 'fs' && target !== 'r2') throw new Error(`--target must be fs or r2: ${target}`);
  const allowShrink = argv.flatMap((arg, i) =>
    arg === '--allow-shrink' ? [Number(argv[i + 1])] : []
  );
  if (allowShrink.some((season) => !Number.isInteger(season))) {
    throw new Error('--allow-shrink takes a season, e.g. --allow-shrink 2019');
  }
  return {
    seasons: parseSeasonsArg(argv),
    out: flagValue(argv, '--out') ?? '.stat-files',
    games: !argv.includes('--no-games'),
    target,
    bucket: flagValue(argv, '--bucket'),
    fromRaw: argv.includes('--from-raw'),
    allowShrink,
    teams: argv.includes('--teams'),
    records: argv.includes('--records'),
  };
}

/** Every fetch in a run goes through this: live + archived, or the archive alone. */
let fetchSource: (url: string) => Promise<string> = getText;

interface BoxSource {
  rows: PlayerWeekRow[];
  result: WeekRowResult;
}

async function fetchWeekRows(opts: {
  url: string;
  source: SourceId;
  season: number;
  latestCompletedSeason: number;
  idColumn: string;
  crosswalk?: ReadonlyMap<string, string>;
  teamColumn: string;
  seasonTypeColumn: string;
  weekColumn: string;
  keepUnmatchedAs?: string;
  loggedNewColumnSources: Set<string>;
}): Promise<BoxSource> {
  const guarded = await fetchRawGroup(
    { source: opts.source, table: opts.source, season: opts.season, tasks: [{ url: opts.url }] },
    {
      fetchCsv: (url) => fetchSource(url),
      latestCompletedSeason: opts.latestCompletedSeason,
      loggedNewColumns: opts.loggedNewColumnSources,
    }
  );
  if (guarded.status === 'skip')
    return { rows: [], result: { rows: [], skipped: 0, unresolved: 0 } };
  if (guarded.status === 'failure') throw new Error(guarded.message);
  const { csv } = guarded.fetched[0];
  const result = toPlayerWeekRows(parseCsv(csv), {
    idColumn: opts.idColumn,
    crosswalk: opts.crosswalk,
    teamColumn: opts.teamColumn,
    seasonTypeColumn: opts.seasonTypeColumn,
    weekColumn: opts.weekColumn,
    resolveTeam: resolveTeamCode,
    keepUnmatchedAs: opts.keepUnmatchedAs,
  });
  recordSource(opts.source, opts.season, result.unresolved);
  return { rows: result.rows, result };
}

/**
 * A partitioned source (PFR pass/def/rush/rec, NGS passing/rushing/receiving) is one
 * contract unioned across its files, so fetch every family, check the union header once,
 * then merge the rows. A 404 in range fails; a 404 outside the range is a skip for the
 * whole family set.
 */
async function fetchPartitioned(
  files: { url: string; source: SourceId; idColumn: string }[],
  opts: {
    season: number;
    latestCompletedSeason: number;
    crosswalk: ReadonlyMap<string, string>;
    teamColumn: string;
    seasonTypeColumn: string;
    weekColumn: string;
    loggedNewColumnSources: Set<string>;
    keepRow?: (csv: Record<string, string>) => boolean;
  }
): Promise<BoxSource> {
  const source = files[0].source;
  const guarded = await fetchRawGroup(
    { source, table: source, season: opts.season, tasks: files },
    {
      fetchCsv: (url) => fetchSource(url),
      latestCompletedSeason: opts.latestCompletedSeason,
      loggedNewColumns: opts.loggedNewColumnSources,
    }
  );
  if (guarded.status === 'skip')
    return { rows: [], result: { rows: [], skipped: 0, unresolved: 0 } };
  if (guarded.status === 'failure') throw new Error(guarded.message);
  const { fetched } = guarded;

  const rows: PlayerWeekRow[] = [];
  let skipped = 0;
  let unresolved = 0;
  for (const { csv } of fetched) {
    const parsed = parseCsv(csv);
    const result = toPlayerWeekRows(opts.keepRow ? parsed.filter(opts.keepRow) : parsed, {
      idColumn: files[0].idColumn,
      crosswalk: opts.crosswalk,
      teamColumn: opts.teamColumn,
      seasonTypeColumn: opts.seasonTypeColumn,
      weekColumn: opts.weekColumn,
      resolveTeam: resolveTeamCode,
    });
    rows.push(...result.rows);
    skipped += result.skipped;
    unresolved += result.unresolved;
  }
  // A whole-history file covers the seasons present in it, not the one it was keyed to.
  const present = new Set(rows.map((row) => row.season));
  for (const season of present.size ? present : [opts.season]) recordSource(source, season, 0);
  const counts = coverage.get(source);
  if (counts) counts.unresolved += unresolved;
  return { rows, result: { rows, skipped, unresolved } };
}

async function buildSeason(
  season: number,
  ctx: {
    latestCompletedSeason: number;
    gsis: ReadonlyMap<string, string>;
    pfr: ReadonlyMap<string, string>;
    loggedNewColumnSources: Set<string>;
    qbrRows: () => Promise<PlayerWeekRow[]>;
    ngsRows: () => Promise<PlayerWeekRow[]>;
    gameIndex: GameIndex | null;
  }
): Promise<{ rows: PlayerSeasonRow[]; games: PlayerGameRow[] }> {
  const box = await fetchWeekRows({
    url: assetUrl(STATS_TAG, `stats_player_week_${season}.csv`),
    source: 'stats_player_week',
    season,
    latestCompletedSeason: ctx.latestCompletedSeason,
    idColumn: 'player_id',
    crosswalk: ctx.gsis,
    teamColumn: 'team',
    seasonTypeColumn: 'season_type',
    weekColumn: 'week',
    loggedNewColumnSources: ctx.loggedNewColumnSources,
  });

  let snaps: PlayerWeekRow[] = [];
  if (isPublishedSeason('snap_counts', season)) {
    snaps = (
      await fetchWeekRows({
        url: assetUrl(SNAP_COUNTS_TAG, `snap_counts_${season}.csv`),
        source: 'snap_counts',
        season,
        latestCompletedSeason: ctx.latestCompletedSeason,
        idColumn: 'pfr_player_id',
        crosswalk: ctx.pfr,
        teamColumn: 'team',
        seasonTypeColumn: 'game_type',
        weekColumn: 'week',
        loggedNewColumnSources: ctx.loggedNewColumnSources,
      })
    ).rows;
  }

  let pfr: PlayerWeekRow[] = [];
  if (isPublishedSeason('pfr_advstats', season)) {
    pfr = (
      await fetchPartitioned(
        ['pass', 'def', 'rush', 'rec'].map((family) => ({
          url: assetUrl(PFR_TAG, `advstats_week_${family}_${season}.csv`),
          source: 'pfr_advstats' as SourceId,
          idColumn: 'pfr_player_id',
        })),
        {
          season,
          latestCompletedSeason: ctx.latestCompletedSeason,
          crosswalk: ctx.pfr,
          teamColumn: 'team',
          seasonTypeColumn: 'game_type',
          weekColumn: 'week',
          loggedNewColumnSources: ctx.loggedNewColumnSources,
        }
      )
    ).rows;
  }

  // QBR and NGS are whole-history files, so each is fetched once and filtered per season.
  const ngs = (await ctx.ngsRows()).filter((row) => row.season === season);
  const qbr = (await ctx.qbrRows()).filter((row) => row.season === season);

  const sections = { box: box.rows, snaps, pfr, ngs, qbr };
  return {
    rows: consolidateSeason(season, sections),
    games: ctx.gameIndex ? consolidateGames(season, sections, ctx.gameIndex) : [],
  };
}

/** One season of the weekly box score as record rows; an unpublished season has none. */
async function buildRecordSeason(
  season: number,
  ctx: {
    latestCompletedSeason: number;
    gsis: ReadonlyMap<string, string>;
    gameIndex: GameIndex | null;
    loggedNewColumnSources: Set<string>;
  }
): Promise<RecordGameRow[]> {
  const box = await fetchWeekRows({
    url: assetUrl(STATS_TAG, `stats_player_week_${season}.csv`),
    source: 'stats_player_week',
    season,
    latestCompletedSeason: ctx.latestCompletedSeason,
    idColumn: 'player_id',
    crosswalk: ctx.gsis,
    teamColumn: 'team',
    seasonTypeColumn: 'season_type',
    weekColumn: 'week',
    loggedNewColumnSources: ctx.loggedNewColumnSources,
  });
  const rows = toRecordRows(season, box.rows, ctx.gameIndex);
  console.log(`${season}: ${rows.length} record rows`);
  return rows;
}

/** One season of the weekly box score as usage rows; an unpublished season has none. */
async function buildUsageSeason(
  season: number,
  ctx: {
    latestCompletedSeason: number;
    gsis: ReadonlyMap<string, string>;
    loggedNewColumnSources: Set<string>;
  }
): Promise<UsageRow[]> {
  if (!isPublishedSeason('stats_player_week', season)) return [];
  const box = await fetchWeekRows({
    url: assetUrl(STATS_TAG, `stats_player_week_${season}.csv`),
    source: 'stats_player_week',
    season,
    latestCompletedSeason: ctx.latestCompletedSeason,
    idColumn: 'player_id',
    crosswalk: ctx.gsis,
    teamColumn: 'team',
    seasonTypeColumn: 'season_type',
    weekColumn: 'week',
    // A dropped passer would hand that game's start to whoever threw second-most.
    keepUnmatchedAs: 'gsis',
    loggedNewColumnSources: ctx.loggedNewColumnSources,
  });
  const rows = toUsageRows(box.rows);
  console.log(`${season}: ${rows.length} usage rows`);
  return rows;
}

/** One season of play-by-play as team-game starters, streamed rather than buffered. */
async function buildStarterSeason(
  season: number,
  ctx: {
    latestCompletedSeason: number;
    gsis: ReadonlyMap<string, string>;
    quarterbacks: ReadonlySet<string>;
    loggedNewColumnSources: Set<string>;
  }
): Promise<StarterRow[]> {
  if (!isPublishedSeason('pbp', season)) return [];
  const acc = new StarterAccumulator({
    crosswalk: ctx.gsis,
    quarterbacks: ctx.quarterbacks,
    resolveTeam: resolveTeamCode,
  });
  const published = await streamUnlessUnpublished('pbp', season, ctx.latestCompletedSeason, () =>
    streamCsv(
      assetUrl(PBP_TAG, `play_by_play_${season}.csv`),
      (record) => acc.addRow(record),
      (header) =>
        assertHeader(
          { id: 'pbp', columns: [...STARTER_PBP_COLUMNS] },
          header,
          ctx.loggedNewColumnSources
        )
    )
  );
  if (!published) {
    console.log(`${season}: play-by-play not published, no starters`);
    return [];
  }
  const rows = acc.finish();
  console.log(`${season}: ${rows.length} starters`);
  return rows;
}

/** One season of stats_team_week as team-games; an unpublished season has none. */
async function buildTeamSeason(
  season: number,
  ctx: { latestCompletedSeason: number; loggedNewColumnSources: Set<string> }
): Promise<TeamGameRow[]> {
  const guarded = await fetchRawGroup(
    {
      source: 'stats_team_week',
      table: 'stats_team_week',
      season,
      tasks: [{ url: assetUrl(TEAM_STATS_TAG, `stats_team_week_${season}.csv`) }],
    },
    {
      fetchCsv: (url) => fetchSource(url),
      latestCompletedSeason: ctx.latestCompletedSeason,
      loggedNewColumns: ctx.loggedNewColumnSources,
    }
  );
  if (guarded.status === 'skip') return [];
  if (guarded.status === 'failure') throw new Error(guarded.message);
  const result = toTeamGameRows(parseCsv(guarded.fetched[0].csv), resolveTeamCode);
  recordSource('stats_team_week', season, result.unresolved);
  console.log(`${season}: ${result.rows.length} team-game rows`);
  return result.rows;
}

async function fetchRankRows<Row>(
  table: string,
  page: (
    from: number,
    to: number
  ) => PromiseLike<{
    data: unknown[] | null;
    error: { message: string } | null;
  }>
): Promise<Row[]> {
  const rows: Row[] = [];
  for (let from = 0; ; from += RANK_PAGE_SIZE) {
    const { data, error } = await page(from, from + RANK_PAGE_SIZE - 1);
    if (error) throw new Error(`${table} rank read failed: ${error.message}`);
    const batch = (data ?? []) as Row[];
    rows.push(...batch);
    if (batch.length < RANK_PAGE_SIZE) break;
  }
  return rows;
}

/**
 * The rank inputs for the precomputed team-season ranks, read once before anything is built
 * or uploaded. A failed or empty read throws so the build never publishes empty ranks over
 * good files.
 */
async function loadRankRows(url: string, key: string): Promise<TeamRankRows> {
  const supabase = createClient<Database>(url, key, { auth: { persistSession: false } });
  const record = await fetchRankRows<TeamStatsRankRow>('team_stats', (from, to) =>
    supabase
      .from('team_stats')
      .select(TEAM_STATS_RANK_SELECT)
      .order('team_id')
      .order('season')
      .range(from, to)
  );
  const metrics = await fetchRankRows<TeamSeasonStatsRankRow>('team_season_stats', (from, to) =>
    supabase
      .from('team_season_stats')
      .select(TEAM_SEASON_STATS_RANK_SELECT)
      .eq('season_type', 'REG')
      .order('team_id')
      .order('season')
      .range(from, to)
  );
  const line = await fetchRankRows<TeamLineStatsRankRow>('team_line_stats', (from, to) =>
    supabase
      .from('team_line_stats')
      .select(TEAM_LINE_STATS_RANK_SELECT)
      .order('team_id')
      .order('season')
      .range(from, to)
  );
  for (const [table, rows] of [
    ['team_stats', record],
    ['team_season_stats', metrics],
    ['team_line_stats', line],
  ] as const) {
    if (rows.length === 0) {
      throw new Error(`${table} returned no rows; refusing to publish empty league ranks`);
    }
  }
  return { record, metrics, line };
}

/** nfldata games.csv: the schedule with final scores. */
async function loadSchedule(loggedNewColumns: Set<string>): Promise<GameInsert[]> {
  const csv = await fetchSource(GAMES_URL);
  assertHeader(sourceContract('games'), parseCsvHeader(csv), loggedNewColumns);
  const { games } = toScheduleAndGameRows(parseCsv(csv), resolveTeamCode, 1999);
  return games;
}

function buildTarget(args: Args): StatFileTarget {
  if (args.target === 'fs') return new FileSystemStatFileTarget(resolve(args.out));
  if (args.bucket) process.env.R2_BUCKET = args.bucket;
  return r2StatFileTargetFromEnv();
}

/** The run's `ingestion_runs` row, when this process has database credentials. */
async function recordRun(run: {
  startedAt: string;
  status: 'success' | 'partial' | 'failure';
  uploaded: number;
  errors: Record<string, unknown>;
}): Promise<void> {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) return;
  const supabase = createClient<Database>(url, key, { auth: { persistSession: false } });
  const { error } = await supabase.from('ingestion_runs').insert({
    source: 'stat-files',
    started_at: run.startedAt,
    finished_at: new Date().toISOString(),
    status: run.status,
    teams_written: run.uploaded,
    errors: run.errors as Database['public']['Tables']['ingestion_runs']['Insert']['errors'],
  });
  if (error) console.error(`failed to record ingestion_runs: ${error.message}`);
}

function coverageSources(): ManifestSources {
  const sources: ManifestSources = {};
  for (const [source, counts] of [...coverage.entries()].sort(([a], [b]) => a.localeCompare(b))) {
    sources[source] = {
      min_season: counts.min,
      max_season: counts.max,
      crosswalk_misses: counts.unresolved,
    };
  }
  return sources;
}

async function main(): Promise<void> {
  const args = parseArgs(process.argv);
  const rankUrl = process.env.SUPABASE_URL;
  const rankKey = process.env.SUPABASE_SECRET_KEY;
  if (args.teams && args.target === 'r2' && (!rankUrl || !rankKey)) {
    throw new Error(
      'Publishing team stat files to R2 requires SUPABASE_URL and SUPABASE_SECRET_KEY'
    );
  }
  const state = nflSeasonState();
  const { completedSeason } = state;
  // The daily window: the live (or upcoming) season plus the one just completed, whose
  // corrections nflverse keeps publishing.
  const seasons =
    args.seasons ??
    [...new Set([completedSeason, currentSeasonOf(state)])].filter((s) => s >= 1999).sort();
  const expectedSeasons = Array.from({ length: completedSeason - 1999 + 1 }, (_, i) => 1999 + i);
  const startedAt = new Date().toISOString();
  console.log(
    `building stat files for ${seasons.join(', ')} into ${args.target === 'r2' ? `r2 bucket ${args.bucket ?? process.env.R2_BUCKET}` : resolve(args.out)}` +
      (args.fromRaw ? ' (from the raw archive)' : '')
  );

  const target = buildTarget(args);
  fetchSource = createSourceFetcher({
    archive: createRawArchive(target),
    fromRaw: args.fromRaw,
    fetchLive: getText,
    headerColumns: parseCsvHeader,
    releaseUpdatedAt,
  });

  try {
    let rankRows: TeamRankRows | undefined;
    if (args.teams) {
      if (!rankUrl || !rankKey) {
        console.log(
          'team ranks: SUPABASE_URL / SUPABASE_SECRET_KEY not set; writing derived-only team-season files'
        );
      } else {
        rankRows = await loadRankRows(rankUrl, rankKey);
        console.log(
          `team ranks: ${rankRows.record.length} team_stats, ${rankRows.metrics.length} team_season_stats, ${rankRows.line.length} team_line_stats rows`
        );
      }
    }

    const playersCsv = await fetchSource(assetUrl(PLAYERS_TAG, PLAYERS_FILE));
    const playerRows = parseCsv(playersCsv);
    const gsis = buildCrosswalk(playerRows);
    const quarterbacks = quarterbackIds(playerRows);
    const pfr = buildPfrCrosswalk(playerRows);
    console.log(`crosswalk: ${gsis.size} gsis, ${pfr.size} pfr ids`);

    const loggedNewColumnSources = new Set<string>();
    const schedule =
      args.games || args.records || args.teams ? await loadSchedule(loggedNewColumnSources) : [];
    const gameIndex = args.games || args.records ? buildGameIndex(schedule) : null;

    const qbrText = await fetchSource(assetUrl('espn_data', 'qbr_week_level.csv'));
    assertHeader(sourceContract('espn_qbr_week'), parseCsvHeader(qbrText), loggedNewColumnSources);
    let qbrCache: PlayerWeekRow[] | null = null;
    const qbrRows = async (): Promise<PlayerWeekRow[]> => {
      if (!qbrCache) {
        const result = toPlayerWeekRows(parseCsv(qbrText), {
          idColumn: 'player_id',
          teamColumn: 'team_abb',
          seasonTypeColumn: 'season_type',
          weekColumn: 'game_week',
          resolveTeam: resolveTeamCode,
        });
        // QBR is one whole-history file, so its coverage is the seasons actually present in
        // it (2006+), not the nominal season the fetch was keyed to. Count the crosswalk
        // misses once.
        const qbrSeasons = [...new Set(result.rows.map((row) => row.season))].sort((a, b) => a - b);
        for (const season of qbrSeasons) recordSource('espn_qbr_week', season, 0);
        if (qbrSeasons.length === 0) recordSource('espn_qbr_week', seasons[0], 0);
        const qbrEntry = coverage.get('espn_qbr_week');
        if (qbrEntry) qbrEntry.unresolved += result.unresolved;
        qbrCache = result.rows;
      }
      return qbrCache;
    };

    let ngsCache: PlayerWeekRow[] | null = null;
    const ngsRows = async (): Promise<PlayerWeekRow[]> => {
      ngsCache ??= (
        await fetchPartitioned(
          ['passing', 'rushing', 'receiving'].map((family) => ({
            url: assetUrl(NGS_TAG, `ngs_${family}.csv.gz`),
            source: 'nextgen_stats' as SourceId,
            idColumn: 'player_gsis_id',
          })),
          {
            season: completedSeason,
            latestCompletedSeason: completedSeason,
            crosswalk: gsis,
            teamColumn: 'team_abbr',
            seasonTypeColumn: 'season_type',
            weekColumn: 'week',
            loggedNewColumnSources,
            keepRow: isNgsWeekRow,
          }
        )
      ).rows;
      return ngsCache;
    };

    const recordBuild: {
      value: {
        built: RecordOutputs;
        rowsBySeason: ReadonlyMap<number, readonly RecordGameRow[]>;
      } | null;
    } = { value: null };

    const result = await runStatFileBuild({
      target,
      seasons,
      expectedSeasons,
      completedSeason,
      allowShrink: args.allowShrink,
      sources: coverageSources,
      teams: args.teams
        ? {
            games: schedule,
            // The in-progress season is rebuilt but not yet expected from a checkpoint.
            expectedSeasons: [...new Set([...expectedSeasons, ...seasons])]
              .filter((season) => isPublishedSeason('stats_team_week', season))
              .sort((a, b) => a - b),
            buildSeason: (season) =>
              buildTeamSeason(season, {
                latestCompletedSeason: completedSeason,
                loggedNewColumnSources,
              }),
            buildStarterSeason: (season) =>
              buildStarterSeason(season, {
                latestCompletedSeason: completedSeason,
                gsis,
                quarterbacks,
                loggedNewColumnSources,
              }),
            buildUsageSeason: (season) =>
              buildUsageSeason(season, {
                latestCompletedSeason: completedSeason,
                gsis,
                loggedNewColumnSources,
              }),
            ...(rankRows ? { rankRows } : {}),
          }
        : undefined,
      records: args.records
        ? {
            expectedSeasons: [...new Set([...expectedSeasons, ...seasons])]
              .filter((season) => isPublishedSeason('stats_player_week', season))
              .sort((a, b) => a - b),
            buildSeason: (season) =>
              buildRecordSeason(season, {
                latestCompletedSeason: completedSeason,
                gsis,
                gameIndex,
                loggedNewColumnSources,
              }),
            onBuilt: (built, rowsBySeason) => {
              recordBuild.value = { built, rowsBySeason };
            },
          }
        : undefined,
      buildSeason: async (season) => {
        const built = await buildSeason(season, {
          latestCompletedSeason: completedSeason,
          gsis,
          pfr,
          loggedNewColumnSources,
          qbrRows,
          ngsRows,
          gameIndex: args.games ? gameIndex : null,
        });
        console.log(
          `${season}: ${built.rows.length} consolidated player rows` +
            (args.games ? `, ${built.games.length} game rows` : '')
        );
        return built;
      },
    });

    for (const violation of result.overridden) console.log(`allowed shrink: ${violation.message}`);
    console.log(
      `published ${result.uploaded} objects, skipped ${result.skipped} unchanged, ` +
        `${result.playerFiles} player files, ${result.gameFiles} game files, ${result.teamFiles} team files, ` +
        `${result.teamSeasonStatsFiles} team-season stat files, ${result.recordFiles} record files, ` +
        `${result.highlightFiles} highlight files`
    );
    // The files are published either way. A failed event write is reported and fails the
    // job, but must not turn a good publish into a recorded failure.
    if (recordBuild.value) {
      const url = process.env.SUPABASE_URL;
      const key = process.env.SUPABASE_SECRET_KEY;
      try {
        // Without database credentials there is nowhere to write; the files are still
        // published.
        const written =
          url && key
            ? await writeStatEvents(
                createClient<Database>(url, key, { auth: { persistSession: false } }),
                {
                  built: recordBuild.value.built,
                  rowsBySeason: recordBuild.value.rowsBySeason,
                  currentSeason: currentSeasonOf(state),
                  now: startedAt,
                }
              )
            : 0;
        console.log(`team events: ${written} detected`);
      } catch (error) {
        console.error(`team events: ${(error as Error).message}`);
        process.exitCode = 1;
      }
    }

    await recordRun({
      startedAt,
      status: result.overridden.length ? 'partial' : 'success',
      uploaded: result.uploaded,
      errors: {
        seasons,
        uploaded: result.uploaded,
        skipped: result.skipped,
        crosswalk_misses: Object.fromEntries(
          Object.entries(coverageSources()).map(([source, c]) => [source, c.crosswalk_misses])
        ),
        allowed_shrink: result.overridden.map((violation) => violation.message),
      },
    });
  } catch (error) {
    await recordRun({
      startedAt,
      status: 'failure',
      uploaded: 0,
      errors: { seasons, failure: (error as Error).message },
    });
    throw error;
  }
}

main().catch((error) => {
  console.error(
    error instanceof MissingCheckpointError || error instanceof ShrinkGuardError
      ? error.message
      : error
  );
  process.exit(1);
});
