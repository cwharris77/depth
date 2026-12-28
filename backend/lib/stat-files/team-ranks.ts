// Supabase rank rows -> one precomputed `league_ranks` block per team-season. Pure: no
// fetch, no DB, no filesystem.
//
// The Stats screen needs one team's league position per metric. These ranks used to be
// computed on the phone from three league-wide reads; here they are computed once per
// publish from the same three tables and stored beside the team's derived season block in
// `v1/teams/{team_id}/stats/{season}.json`. Orderings and tie rules match the app's rank
// builder: 1 is best, ties share a rank, and a metric is omitted when the team's own value
// is missing (never zero, never last place).
//
// Seasons are keyed off the `team_stats` rows: a season with metric rows but no `team_stats`
// row produces no ranks. Object keys are written in sorted order so an unchanged publish
// keeps the same body and skips the upload.

import { deriveTeamMetrics, type RawTeamMetricColumns } from '@/lib/utils/team-metrics/derive';
import type { TeamSeasonDerived, TeamSeasonsFile } from './team-seasons';

/** The `team_stats` columns a rank is built from. */
export interface TeamStatsRankRow {
  team_id: string;
  season: number;
  win_percent: number | null;
  points_for: number | null;
  points_against: number | null;
  point_differential: number | null;
}

/** The `team_season_stats` regular-season columns a rank is built from. */
export interface TeamSeasonStatsRankRow extends RawTeamMetricColumns {
  team_id: string;
  season: number;
  passing_yards: number | null;
  rushing_yards: number | null;
  def_sacks: number | null;
}

/** The `team_line_stats` columns a rank is built from. */
export interface TeamLineStatsRankRow {
  team_id: string;
  season: number;
  adjusted_line_yards: number | null;
  stuffed_rate: number | null;
  power_success_rate: number | null;
  second_level_yards_per_rush: number | null;
  open_field_yards_per_rush: number | null;
  sack_rate: number | null;
  pressure_rate: number | null;
  avg_time_to_throw: number | null;
  avg_pass_rushers: number | null;
}

/** The three rank-input tables, read once before a build starts. */
export interface TeamRankRows {
  record: TeamStatsRankRow[];
  metrics: TeamSeasonStatsRankRow[];
  line: TeamLineStatsRankRow[];
}

/** The nine offensive-line metrics, whose ranked team count can be below 32. */
export const LINE_RANK_METRICS = [
  'adjusted_line_yards',
  'stuffed_rate',
  'power_success_rate',
  'second_level_yards_per_rush',
  'open_field_yards_per_rush',
  'line_sack_rate',
  'pressure_rate',
  'avg_time_to_throw',
  'avg_pass_rushers',
] as const;

export type LineRankMetric = (typeof LINE_RANK_METRICS)[number];

export type TeamRankMetric =
  | 'win_percent'
  | 'points_for'
  | 'points_against'
  | 'point_differential'
  | 'passing_yards'
  | 'rushing_yards'
  | 'turnover_margin'
  | 'offensive_epa_per_play'
  | 'sack_rate'
  | 'passing_epa'
  | 'rushing_epa'
  | 'passing_interceptions'
  | 'fumbles_lost'
  | 'defensive_sacks'
  | 'quarterback_hits_per_game'
  | 'defensive_takeaways'
  | 'defensive_interceptions'
  | 'field_goal_percentage'
  | 'net_punt_yards_per_attempt'
  | 'punt_return_yards_per_attempt'
  | 'kickoff_return_yards_per_attempt'
  | LineRankMetric;

/** One team-season's ranks: one metric key per ranked metric, plus tie and coverage data. */
export type LeagueRanks = Partial<Record<TeamRankMetric, number>> & {
  /** Metric keys whose value another team shares exactly; absent when empty. */
  tied?: string[];
  /** Ranked team count per offensive-line metric; absent when the team has no line rank. */
  line_rank_population?: Record<string, number>;
};

type RankOrder = 'ascending' | 'descending';

interface RankedMetric {
  ranks: Map<string, number>;
  tied: Set<string>;
  population: number;
}

function rankValues(
  values: ReadonlyMap<string, number | undefined>,
  order: RankOrder
): RankedMetric {
  const present = [...values].flatMap(([teamId, value]) =>
    value === undefined ? [] : [{ teamId, value }]
  );
  const ranks = new Map<string, number>();
  const tied = new Set<string>();
  for (const { teamId, value } of present) {
    const better = present.filter((other) =>
      order === 'descending' ? other.value > value : other.value < value
    ).length;
    ranks.set(teamId, better + 1);
    if (present.filter((other) => other.value === value).length > 1) tied.add(teamId);
  }
  return { ranks, tied, population: present.length };
}

function groupBySeason<T extends { season: number }>(rows: readonly T[]): Map<number, T[]> {
  const out = new Map<number, T[]>();
  for (const row of rows) {
    const list = out.get(row.season) ?? [];
    list.push(row);
    out.set(row.season, list);
  }
  return out;
}

function firstByTeam<T extends { team_id: string }>(rows: readonly T[]): Map<string, T> {
  const out = new Map<string, T>();
  for (const row of rows) if (!out.has(row.team_id)) out.set(row.team_id, row);
  return out;
}

function valuesByTeam<T extends { team_id: string }>(
  rows: readonly T[],
  pick: (row: T) => number | null | undefined
): Map<string, number | undefined> {
  const out = new Map<string, number | undefined>();
  for (const row of rows) {
    if (out.has(row.team_id)) continue;
    out.set(row.team_id, pick(row) ?? undefined);
  }
  return out;
}

function sortedEntries(value: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(value).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));
}

/**
 * Every team's league ranks per season, keyed team id -> season. A team only appears for a
 * metric when it has a value for it, so a missing input leaves the metric out of the file
 * and out of that metric's population.
 */
export function buildLeagueRanks(
  recordRows: readonly TeamStatsRankRow[],
  metricRows: readonly TeamSeasonStatsRankRow[],
  lineRows: readonly TeamLineStatsRankRow[] = []
): Map<string, Map<number, LeagueRanks>> {
  const recordBySeason = groupBySeason(recordRows);
  const metricsBySeason = groupBySeason(metricRows);
  const linesBySeason = groupBySeason(lineRows);
  const result = new Map<string, Map<number, LeagueRanks>>();

  for (const [season, seasonRecord] of recordBySeason) {
    const seasonMetrics = metricsBySeason.get(season) ?? [];
    const seasonLines = linesBySeason.get(season) ?? [];
    const metricByTeam = firstByTeam(seasonMetrics);
    const derivedByTeam = new Map(
      [...metricByTeam].map(([teamId, row]) => [teamId, deriveTeamMetrics(row)] as const)
    );
    const derivedValues = (
      pick: (metrics: ReturnType<typeof deriveTeamMetrics>) => number | undefined
    ): Map<string, number | undefined> =>
      new Map([...derivedByTeam].map(([teamId, metrics]) => [teamId, pick(metrics)]));

    const rankedMetrics = new Map<string, Map<string, number>>();
    const tiedByTeam = new Map<string, Set<string>>();
    const linePopulation = new Map<string, Map<string, number>>();

    const rank = (
      metric: TeamRankMetric,
      order: RankOrder,
      values: ReadonlyMap<string, number | undefined>,
      trackPopulation = false
    ): void => {
      const ranked = rankValues(values, order);
      for (const [teamId, teamRank] of ranked.ranks) {
        let teamMetrics = rankedMetrics.get(teamId);
        if (!teamMetrics) {
          teamMetrics = new Map();
          rankedMetrics.set(teamId, teamMetrics);
        }
        teamMetrics.set(metric, teamRank);
        if (ranked.tied.has(teamId)) {
          const tied = tiedByTeam.get(teamId) ?? new Set<string>();
          tied.add(metric);
          tiedByTeam.set(teamId, tied);
        }
        if (trackPopulation) {
          const population = linePopulation.get(teamId) ?? new Map<string, number>();
          population.set(metric, ranked.population);
          linePopulation.set(teamId, population);
        }
      }
    };

    rank(
      'win_percent',
      'descending',
      valuesByTeam(seasonRecord, (row) => row.win_percent)
    );
    rank(
      'points_for',
      'descending',
      valuesByTeam(seasonRecord, (row) => row.points_for)
    );
    rank(
      'points_against',
      'ascending',
      valuesByTeam(seasonRecord, (row) => row.points_against)
    );
    rank(
      'point_differential',
      'descending',
      valuesByTeam(seasonRecord, (row) => row.point_differential)
    );

    rank(
      'passing_yards',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.passing_yards)
    );
    rank(
      'rushing_yards',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.rushing_yards)
    );
    rank(
      'turnover_margin',
      'descending',
      derivedValues((metrics) => metrics.turnoverMargin)
    );
    rank(
      'offensive_epa_per_play',
      'descending',
      derivedValues((metrics) => metrics.offensiveEpaPerPlay)
    );
    rank(
      'sack_rate',
      'ascending',
      derivedValues((metrics) => metrics.sackRate)
    );
    rank(
      'passing_epa',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.passing_epa)
    );
    rank(
      'rushing_epa',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.rushing_epa)
    );
    rank(
      'passing_interceptions',
      'ascending',
      valuesByTeam(seasonMetrics, (row) => row.passing_interceptions)
    );
    rank(
      'fumbles_lost',
      'ascending',
      valuesByTeam(seasonMetrics, (row) => row.fumbles_lost_total)
    );
    rank(
      'defensive_sacks',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.def_sacks)
    );
    rank(
      'quarterback_hits_per_game',
      'descending',
      derivedValues((metrics) => metrics.quarterbackHitsPerGame)
    );
    rank(
      'defensive_takeaways',
      'descending',
      derivedValues((metrics) => metrics.defensiveTakeaways)
    );
    rank(
      'defensive_interceptions',
      'descending',
      valuesByTeam(seasonMetrics, (row) => row.def_interceptions)
    );
    rank(
      'field_goal_percentage',
      'descending',
      derivedValues((metrics) => metrics.fieldGoalPercentage)
    );
    rank(
      'net_punt_yards_per_attempt',
      'descending',
      derivedValues((metrics) => metrics.netPuntYardsPerAttempt)
    );
    rank(
      'punt_return_yards_per_attempt',
      'descending',
      derivedValues((metrics) => metrics.puntReturnYardsPerAttempt)
    );
    rank(
      'kickoff_return_yards_per_attempt',
      'descending',
      derivedValues((metrics) => metrics.kickoffReturnYardsPerAttempt)
    );

    rank(
      'adjusted_line_yards',
      'descending',
      valuesByTeam(seasonLines, (row) => row.adjusted_line_yards),
      true
    );
    rank(
      'stuffed_rate',
      'ascending',
      valuesByTeam(seasonLines, (row) => row.stuffed_rate),
      true
    );
    rank(
      'power_success_rate',
      'descending',
      valuesByTeam(seasonLines, (row) => row.power_success_rate),
      true
    );
    rank(
      'second_level_yards_per_rush',
      'descending',
      valuesByTeam(seasonLines, (row) => row.second_level_yards_per_rush),
      true
    );
    rank(
      'open_field_yards_per_rush',
      'descending',
      valuesByTeam(seasonLines, (row) => row.open_field_yards_per_rush),
      true
    );
    rank(
      'line_sack_rate',
      'ascending',
      valuesByTeam(seasonLines, (row) => row.sack_rate),
      true
    );
    rank(
      'pressure_rate',
      'ascending',
      valuesByTeam(seasonLines, (row) => row.pressure_rate),
      true
    );
    rank(
      'avg_time_to_throw',
      'ascending',
      valuesByTeam(seasonLines, (row) => row.avg_time_to_throw),
      true
    );
    rank(
      'avg_pass_rushers',
      'descending',
      valuesByTeam(seasonLines, (row) => row.avg_pass_rushers),
      true
    );

    for (const [teamId, metrics] of rankedMetrics) {
      const body: Record<string, unknown> = {};
      for (const [metric, value] of metrics) body[metric] = value;
      const tied = tiedByTeam.get(teamId);
      if (tied && tied.size) body.tied = [...tied].sort();
      const population = linePopulation.get(teamId);
      if (population && population.size) {
        body.line_rank_population = sortedEntries(Object.fromEntries(population));
      }
      const leagueRanks = sortedEntries(body) as unknown as LeagueRanks;
      const bySeason = result.get(teamId) ?? new Map<number, LeagueRanks>();
      bySeason.set(season, leagueRanks);
      result.set(teamId, bySeason);
    }
  }
  return result;
}

/** One team-season's slim stat file: only the blocks that exist, never null. */
export interface TeamSeasonStatsFile {
  derived?: TeamSeasonDerived;
  league_ranks?: LeagueRanks;
  schema_version: number;
  season: number;
  team_id: string;
}

export interface BuiltTeamSeasonStatsFile {
  teamId: string;
  season: number;
  file: TeamSeasonStatsFile;
}

/**
 * Joins each team-season's derived block with its league ranks. A team-season with neither
 * block gets no file; one with only a derived block or only ranks keeps that block alone.
 */
export function buildTeamSeasonStatsFiles(
  teamFiles: ReadonlyMap<string, TeamSeasonsFile>,
  ranks: ReadonlyMap<string, ReadonlyMap<number, LeagueRanks>>,
  schemaVersion: number
): BuiltTeamSeasonStatsFile[] {
  const blocks = new Map<
    string,
    {
      teamId: string;
      season: number;
      derived?: TeamSeasonDerived;
      ranks?: LeagueRanks;
    }
  >();
  const key = (teamId: string, season: number): string => `${teamId}\u0000${season}`;
  for (const [teamId, file] of teamFiles) {
    for (const entry of file.seasons) {
      if (!entry.derived) continue;
      blocks.set(key(teamId, entry.season), {
        teamId,
        season: entry.season,
        derived: entry.derived,
      });
    }
  }
  for (const [teamId, bySeason] of ranks) {
    for (const [season, leagueRanks] of bySeason) {
      if (Object.keys(leagueRanks).length === 0) continue;
      const id = key(teamId, season);
      const existing = blocks.get(id) ?? { teamId, season };
      existing.ranks = leagueRanks;
      blocks.set(id, existing);
    }
  }
  return [...blocks.values()]
    .sort((a, b) => a.teamId.localeCompare(b.teamId) || a.season - b.season)
    .map(({ teamId, season, derived, ranks: leagueRanks }) => {
      const body: Record<string, unknown> = {
        schema_version: schemaVersion,
        season,
        team_id: teamId,
      };
      if (derived) body.derived = derived;
      if (leagueRanks) body.league_ranks = leagueRanks;
      return {
        teamId,
        season,
        file: sortedEntries(body) as unknown as TeamSeasonStatsFile,
      };
    });
}
