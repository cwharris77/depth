import { describe, expect, it } from 'vitest';
import {
  buildLeagueRanks,
  buildTeamSeasonStatsFiles,
  type TeamLineStatsRankRow,
  type TeamSeasonStatsRankRow,
  type TeamStatsRankRow,
} from './team-ranks';
import type { TeamSeasonsFile } from './team-seasons';

const record = (overrides: Partial<TeamStatsRankRow> = {}): TeamStatsRankRow => ({
  team_id: 'bills',
  season: 2025,
  win_percent: null,
  points_for: null,
  points_against: null,
  point_differential: null,
  ...overrides,
});

const metric = (overrides: Partial<TeamSeasonStatsRankRow> = {}): TeamSeasonStatsRankRow => ({
  team_id: 'bills',
  season: 2025,
  passing_yards: null,
  rushing_yards: null,
  games: null,
  attempts: null,
  carries: null,
  sacks_suffered: null,
  passing_epa: null,
  rushing_epa: null,
  passing_interceptions: null,
  fumbles_lost_total: null,
  def_sacks: null,
  def_qb_hits: null,
  def_interceptions: null,
  fumble_recovery_opp: null,
  fg_made: null,
  fg_att: null,
  pt_att: null,
  pt_net_yards: null,
  punt_returns: null,
  punt_return_yards: null,
  kickoff_returns: null,
  kickoff_return_yards: null,
  ...overrides,
});

const line = (overrides: Partial<TeamLineStatsRankRow> = {}): TeamLineStatsRankRow => ({
  team_id: 'bills',
  season: 2025,
  adjusted_line_yards: null,
  stuffed_rate: null,
  power_success_rate: null,
  second_level_yards_per_rush: null,
  open_field_yards_per_rush: null,
  sack_rate: null,
  pressure_rate: null,
  avg_time_to_throw: null,
  avg_pass_rushers: null,
  ...overrides,
});

describe('buildLeagueRanks record metrics', () => {
  it('ranks descending metrics higher-first and ascending metrics lower-first', () => {
    const ranks = buildLeagueRanks(
      [
        record({
          team_id: 'bills',
          win_percent: 0.75,
          points_for: 400,
          points_against: 300,
          point_differential: 100,
        }),
        record({
          team_id: 'jets',
          win_percent: 0.5,
          points_for: 350,
          points_against: 250,
          point_differential: 100,
        }),
        record({
          team_id: 'patriots',
          win_percent: 0.25,
          points_for: 300,
          points_against: 350,
          point_differential: -50,
        }),
      ],
      []
    );
    expect(ranks.get('bills')?.get(2025)).toEqual({
      points_against: 2,
      point_differential: 1,
      points_for: 1,
      tied: ['point_differential'],
      win_percent: 1,
    });
    expect(ranks.get('jets')?.get(2025)).toEqual({
      points_against: 1,
      point_differential: 1,
      points_for: 2,
      tied: ['point_differential'],
      win_percent: 2,
    });
    expect(ranks.get('patriots')?.get(2025)).toEqual({
      points_against: 3,
      point_differential: 3,
      points_for: 3,
      win_percent: 3,
    });
  });

  it('shares a rank on ties and lists the tied metric only when a rank exists', () => {
    const ranks = buildLeagueRanks(
      [
        record({ team_id: 'a', win_percent: 0.5 }),
        record({ team_id: 'b', win_percent: 0.5 }),
        record({ team_id: 'c', win_percent: null }),
      ],
      []
    );
    expect(ranks.get('a')?.get(2025)).toEqual({ tied: ['win_percent'], win_percent: 1 });
    expect(ranks.get('b')?.get(2025)).toEqual({ tied: ['win_percent'], win_percent: 1 });
    expect(ranks.get('c')?.get(2025)).toBeUndefined();
  });

  it('omits a metric when the team has no value and excludes it from the ranking', () => {
    const ranks = buildLeagueRanks(
      [
        record({ team_id: 'a', points_for: 400 }),
        record({ team_id: 'b', points_for: 350 }),
        record({ team_id: 'c', points_for: null }),
      ],
      []
    );
    expect(ranks.get('a')?.get(2025)).toEqual({ points_for: 1 });
    expect(ranks.get('b')?.get(2025)).toEqual({ points_for: 2 });
    expect(ranks.get('c')?.get(2025)).toBeUndefined();
  });

  it('produces no ranks for a season that has metric rows but no team_stats row', () => {
    const ranks = buildLeagueRanks(
      [record({ team_id: 'bills', season: 2025, win_percent: 0.75 })],
      [metric({ team_id: 'bills', season: 2024, passing_yards: 4000 })],
      [line({ team_id: 'bills', season: 2024, adjusted_line_yards: 5 })]
    );
    expect(ranks.get('bills')?.has(2024)).toBe(false);
    expect(ranks.get('bills')?.get(2025)).toEqual({ win_percent: 1 });
  });
});

describe('buildLeagueRanks metric and line metrics', () => {
  const baseMetric = (teamId: string): TeamSeasonStatsRankRow =>
    metric({
      team_id: teamId,
      games: 17,
      attempts: 600,
      carries: 450,
      sacks_suffered: 30,
      passing_epa: 140,
      rushing_epa: 25,
      passing_interceptions: 10,
      fumbles_lost_total: 5,
      def_sacks: 45,
      def_qb_hits: 100,
      def_interceptions: 12,
      fumble_recovery_opp: 8,
      fg_made: 30,
      fg_att: 35,
      pt_att: 70,
      pt_net_yards: 2800,
      punt_returns: 30,
      punt_return_yards: 300,
      kickoff_returns: 25,
      kickoff_return_yards: 600,
      passing_yards: 4200,
      rushing_yards: 1800,
    });
  const baseLine = (teamId: string): TeamLineStatsRankRow =>
    line({
      team_id: teamId,
      adjusted_line_yards: 5,
      stuffed_rate: 0.15,
      power_success_rate: 0.65,
      second_level_yards_per_rush: 3,
      open_field_yards_per_rush: 4,
      sack_rate: 0.06,
      pressure_rate: 0.3,
      avg_time_to_throw: 2.5,
      avg_pass_rushers: 4.2,
    });

  it('computes every metric for a full two-team season, descending and ascending', () => {
    const ranks = buildLeagueRanks(
      [
        record({
          team_id: 'bills',
          win_percent: 0.75,
          points_for: 450,
          points_against: 300,
          point_differential: 150,
        }),
        record({
          team_id: 'jets',
          win_percent: 0.5,
          points_for: 350,
          points_against: 320,
          point_differential: 30,
        }),
      ],
      [
        baseMetric('bills'),
        metric({
          ...baseMetric('jets'),
          attempts: 800,
          carries: 500,
          sacks_suffered: 50,
          passing_epa: 160,
          rushing_epa: 10,
          passing_interceptions: 12,
          fumbles_lost_total: 7,
          def_sacks: 40,
          def_qb_hits: 80,
          def_interceptions: 9,
          fumble_recovery_opp: 6,
          fg_made: 25,
          fg_att: 30,
          pt_net_yards: 2500,
          punt_returns: 25,
          punt_return_yards: 200,
          kickoff_returns: 20,
          kickoff_return_yards: 500,
          passing_yards: 3600,
          rushing_yards: 2100,
        }),
      ],
      [
        baseLine('bills'),
        line({
          team_id: 'jets',
          adjusted_line_yards: 4.5,
          stuffed_rate: 0.18,
          power_success_rate: 0.6,
          second_level_yards_per_rush: 2.5,
          open_field_yards_per_rush: 4.5,
          sack_rate: 0.05,
          pressure_rate: 0.35,
          avg_time_to_throw: 2.8,
          avg_pass_rushers: 4,
        }),
      ]
    );

    const population = {
      adjusted_line_yards: 2,
      avg_pass_rushers: 2,
      avg_time_to_throw: 2,
      line_sack_rate: 2,
      open_field_yards_per_rush: 2,
      power_success_rate: 2,
      pressure_rate: 2,
      second_level_yards_per_rush: 2,
      stuffed_rate: 2,
    };
    expect(ranks.get('bills')?.get(2025)).toEqual({
      adjusted_line_yards: 1,
      avg_pass_rushers: 1,
      avg_time_to_throw: 1,
      defensive_interceptions: 1,
      defensive_sacks: 1,
      defensive_takeaways: 1,
      field_goal_percentage: 1,
      fumbles_lost: 1,
      kickoff_return_yards_per_attempt: 2,
      line_rank_population: population,
      line_sack_rate: 2,
      net_punt_yards_per_attempt: 1,
      offensive_epa_per_play: 1,
      open_field_yards_per_rush: 2,
      passing_epa: 2,
      passing_interceptions: 1,
      passing_yards: 1,
      point_differential: 1,
      points_against: 1,
      points_for: 1,
      power_success_rate: 1,
      pressure_rate: 1,
      punt_return_yards_per_attempt: 1,
      quarterback_hits_per_game: 1,
      rushing_epa: 1,
      rushing_yards: 2,
      sack_rate: 1,
      second_level_yards_per_rush: 1,
      stuffed_rate: 1,
      turnover_margin: 1,
      win_percent: 1,
    });
    expect(ranks.get('jets')?.get(2025)).toEqual({
      adjusted_line_yards: 2,
      avg_pass_rushers: 2,
      avg_time_to_throw: 2,
      defensive_interceptions: 2,
      defensive_sacks: 2,
      defensive_takeaways: 2,
      field_goal_percentage: 2,
      fumbles_lost: 2,
      kickoff_return_yards_per_attempt: 1,
      line_rank_population: population,
      line_sack_rate: 1,
      net_punt_yards_per_attempt: 2,
      offensive_epa_per_play: 2,
      open_field_yards_per_rush: 1,
      passing_epa: 1,
      passing_interceptions: 2,
      passing_yards: 2,
      point_differential: 2,
      points_against: 2,
      points_for: 2,
      power_success_rate: 2,
      pressure_rate: 2,
      punt_return_yards_per_attempt: 2,
      quarterback_hits_per_game: 2,
      rushing_epa: 2,
      rushing_yards: 1,
      sack_rate: 2,
      second_level_yards_per_rush: 2,
      stuffed_rate: 2,
      turnover_margin: 2,
      win_percent: 2,
    });
  });

  it('reports a line rank population below 32 and leaves missing values out', () => {
    const ranks = buildLeagueRanks(
      [record({ team_id: 'a' }), record({ team_id: 'b' }), record({ team_id: 'c' })],
      [],
      [
        line({ team_id: 'a', adjusted_line_yards: 5, sack_rate: 0.04 }),
        line({ team_id: 'b', adjusted_line_yards: 4, sack_rate: null }),
        line({ team_id: 'c', adjusted_line_yards: null, sack_rate: 0.06 }),
      ]
    );
    expect(ranks.get('a')?.get(2025)).toEqual({
      adjusted_line_yards: 1,
      line_rank_population: { adjusted_line_yards: 2, line_sack_rate: 2 },
      line_sack_rate: 1,
    });
    expect(ranks.get('b')?.get(2025)).toEqual({
      adjusted_line_yards: 2,
      line_rank_population: { adjusted_line_yards: 2 },
    });
    expect(ranks.get('c')?.get(2025)).toEqual({
      line_rank_population: { line_sack_rate: 2 },
      line_sack_rate: 2,
    });
  });

  it('omits derived metrics whose inputs are missing without excluding the team from others', () => {
    const ranks = buildLeagueRanks(
      [record({ team_id: 'bills' }), record({ team_id: 'jets' })],
      [
        metric({ team_id: 'bills', passing_yards: 4200, games: null, def_qb_hits: 100 }),
        metric({ team_id: 'jets', passing_yards: 3600, games: 17, def_qb_hits: 80 }),
      ],
      []
    );
    const bills = ranks.get('bills')?.get(2025);
    expect(bills).toEqual({ passing_yards: 1 });
    expect(bills).not.toHaveProperty('quarterback_hits_per_game');
    expect(ranks.get('jets')?.get(2025)).toEqual({
      passing_yards: 2,
      quarterback_hits_per_game: 1,
    });
  });

  it('writes keys in sorted order for a stable published body', () => {
    const ranks = buildLeagueRanks(
      [
        record({
          team_id: 'bills',
          win_percent: 0.75,
          points_for: 450,
          points_against: 300,
          point_differential: 150,
        }),
      ],
      [baseMetric('bills')],
      [baseLine('bills')]
    );
    const body = ranks.get('bills')?.get(2025) ?? {};
    expect(Object.keys(body)).toEqual(Object.keys(body).sort());
    expect(Object.keys(body.line_rank_population ?? {})).toEqual(
      Object.keys(body.line_rank_population ?? {}).sort()
    );
  });
});

describe('buildTeamSeasonStatsFiles', () => {
  const derived = {
    allowed_per_game: { passing_yards: 200 },
    games: 17,
  };
  const teamFiles = (): Map<string, TeamSeasonsFile> =>
    new Map([
      [
        'bills',
        {
          recent_window: 3,
          schema_version: 1,
          team_id: 'bills',
          seasons: [
            { derived, games: [], season: 2025 },
            { games: [], season: 2024 },
          ],
        },
      ],
    ]);

  it('joins derived and ranks, and emits each block only when it exists', () => {
    const files = buildTeamSeasonStatsFiles(
      teamFiles(),
      new Map([
        ['bills', new Map([[2025, { win_percent: 3 }]])],
        ['jets', new Map([[2025, { win_percent: 1 }]])],
      ]),
      1
    );
    expect(files.map(({ teamId, season }) => [teamId, season])).toEqual([
      ['bills', 2025],
      ['jets', 2025],
    ]);
    const bills = files[0].file;
    expect(bills).toEqual({
      derived,
      league_ranks: { win_percent: 3 },
      schema_version: 1,
      season: 2025,
      team_id: 'bills',
    });
    expect(Object.keys(bills)).toEqual(Object.keys(bills).sort());
    expect(files[0].file).not.toHaveProperty('league_ranks', undefined);
    expect(files[1].file).toEqual({
      league_ranks: { win_percent: 1 },
      schema_version: 1,
      season: 2025,
      team_id: 'jets',
    });
    expect(files[1].file).not.toHaveProperty('derived');
  });

  it('skips a team-season with neither block and never emits null', () => {
    const files = buildTeamSeasonStatsFiles(teamFiles(), new Map(), 1);
    expect(files.map(({ season }) => season)).toEqual([2025]);
    expect(JSON.stringify(files)).not.toContain('null');
  });
});
