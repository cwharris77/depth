// Guarded fetches of the nflverse CSVs a roster season is built from. A header change or an
// unexpected 404 throws, so a build never continues on a partial source.

import { assetUrl } from '../nflverse/assets';
import { buildCrosswalk } from '../nflverse/crosswalk';
import { parseCsv, parseCsvHeader } from '../nflverse/csv';
import { mapHistoricalDepthChartPositions } from '../nflverse/depth-charts';
import { fetchRawGroup } from '../nflverse/raw-group-guard';
import { assertHeader, sourceContract, type SourceContract } from '../nflverse/source-contract';
import { resolveTeamCode } from '../nflverse/team-codes';
import type { Position } from '../types';

// nflverse publishes no depth charts before this season.
const DEPTH_CHARTS_MIN_SEASON = 2001;
// Depth charts switched from weekly club rows to dated snapshots after this season.
const LAST_WEEKLY_DEPTH_CHART_SEASON = 2024;

const ROSTER_CONTRACT: SourceContract = {
  id: 'rosters',
  columns: [
    'team',
    'position',
    'depth_chart_position',
    'jersey_number',
    'full_name',
    'height',
    'weight',
    'college',
    'gsis_id',
    'espn_id',
    'headshot_url',
  ],
};

const WEEKLY_DEPTH_CHART_CONTRACT: SourceContract = {
  id: 'depth_charts',
  columns: [
    'club_code',
    'week',
    'game_type',
    'depth_team',
    'formation',
    'gsis_id',
    'depth_position',
  ],
};

const SNAPSHOT_DEPTH_CHART_CONTRACT: SourceContract = {
  id: 'depth_charts',
  columns: ['dt', 'team', 'gsis_id', 'pos_grp', 'pos_abb', 'pos_rank'],
};

export type FetchText = (url: string) => Promise<string>;

export interface SourceStatus {
  status: 'fetched' | 'verified_absent' | 'not_yet_published';
  rows: number;
}

export interface SeasonSources {
  rosterRows: Record<string, string>[];
  statsRows: Record<string, string>[];
  depthChartPositions: Map<string, Position>;
  coverage: {
    rosters: SourceStatus;
    stats_player_reg: SourceStatus;
    depth_charts: SourceStatus;
  };
}

function fetched(rows: unknown[]): SourceStatus {
  return { status: 'fetched', rows: rows.length };
}

async function fetchCsvRows(
  url: string,
  contract: SourceContract,
  fetchText: FetchText
): Promise<Record<string, string>[]> {
  const text = await fetchText(url);
  assertHeader(contract, parseCsvHeader(text));
  const rows = parseCsv(text);
  if (rows.length === 0) throw new Error(`${contract.id}: no rows in ${url}`);
  return rows;
}

export async function fetchPlayers(
  fetchText: FetchText
): Promise<{ crosswalk: Map<string, string>; coverage: SourceStatus }> {
  const url = assetUrl('players', 'players.csv');
  const rows = await fetchCsvRows(url, sourceContract('players'), fetchText);
  const crosswalk = buildCrosswalk(rows);
  if (crosswalk.size === 0) throw new Error(`players: no GSIS to ESPN ids in ${url}`);
  return { crosswalk, coverage: fetched(rows) };
}

async function fetchStats(season: number, completedSeason: number, fetchText: FetchText) {
  const url = assetUrl('stats_player', `stats_player_reg_${season}.csv`);
  const result = await fetchRawGroup(
    { source: 'stats_player_reg', table: 'stats_player_reg', season, tasks: [{ url }] },
    { fetchCsv: fetchText, latestCompletedSeason: completedSeason }
  );
  if (result.status === 'failure') throw new Error(result.message);
  if (result.status === 'skip') {
    return { rows: [], coverage: { status: 'not_yet_published', rows: 0 } as SourceStatus };
  }
  const rows = parseCsv(result.fetched[0].csv);
  if (rows.length === 0 && season <= completedSeason) {
    throw new Error(`stats_player_reg: no rows in ${url}`);
  }
  return { rows, coverage: fetched(rows) };
}

async function fetchDepthCharts(season: number, fetchText: FetchText) {
  if (season < DEPTH_CHARTS_MIN_SEASON) {
    return {
      positions: new Map<string, Position>(),
      coverage: { status: 'verified_absent', rows: 0 } as SourceStatus,
    };
  }
  const rows = await fetchCsvRows(
    assetUrl('depth_charts', `depth_charts_${season}.csv`),
    season <= LAST_WEEKLY_DEPTH_CHART_SEASON
      ? WEEKLY_DEPTH_CHART_CONTRACT
      : SNAPSHOT_DEPTH_CHART_CONTRACT,
    fetchText
  );
  const { positions } = mapHistoricalDepthChartPositions(season, rows, resolveTeamCode);
  if (positions.size === 0) throw new Error(`depth_charts: ${season} yields no positions`);
  return { positions, coverage: fetched(rows) };
}

export async function fetchSeasonSources(
  season: number,
  completedSeason: number,
  fetchText: FetchText
): Promise<SeasonSources> {
  const [rosterRows, stats, depthCharts] = await Promise.all([
    fetchCsvRows(assetUrl('rosters', `roster_${season}.csv`), ROSTER_CONTRACT, fetchText),
    fetchStats(season, completedSeason, fetchText),
    fetchDepthCharts(season, fetchText),
  ]);
  return {
    rosterRows,
    statsRows: stats.rows,
    depthChartPositions: depthCharts.positions,
    coverage: {
      rosters: fetched(rosterRows),
      stats_player_reg: stats.coverage,
      depth_charts: depthCharts.coverage,
    },
  };
}
