import { describe, expect, it } from 'vitest';
import { computeSeasonFactors, passerRating } from './team-factors';
import type { UsageRow } from './team-usage';
import type { ScoredGame } from './team-signals';

const u = (
  team: string,
  week: number,
  id: string,
  stats: UsageRow['stats'],
  name = id
): UsageRow => ({ name, player_id: id, stats, team, week });
const g = (
  week: number,
  home: string,
  away: string,
  hs: number,
  as: number,
  season = 2026
): ScoredGame => ({
  game_id: `${season}_${week}_${away}_${home}`,
  season,
  game_type: 'REG',
  week,
  home_team_id: home,
  away_team_id: away,
  home_score: hs,
  away_score: as,
});

describe('computeSeasonFactors', () => {
  it('counts starts by most attempts, with record and opponents’ record', () => {
    const usage = [
      u('seahawks', 1, 'darnold', { attempts: 30 }),
      u('seahawks', 1, 'lock', { attempts: 2 }),
      u('seahawks', 2, 'lock', { attempts: 28 }),
      u('seahawks', 3, 'lock', { attempts: 25 }),
    ];
    const games = [
      g(1, 'seahawks', 'rams', 20, 10),
      g(2, 'jets', 'seahawks', 14, 10),
      g(3, 'seahawks', 'jets', 21, 3),
      g(4, 'jets', 'bills', 0, 7),
    ];
    const factors = computeSeasonFactors({ season: 2026, usage, games }).get('seahawks') ?? [];
    const starts = factors.filter((f) => f.kind === 'qb-starts');
    expect(starts.map((f) => [f.player.espn_id, f.weeks])).toEqual([
      ['lock', [2, 3]],
      ['darnold', [1]],
    ]);
    // Lock faced the Jets twice; the Jets are 1-2 over the season, counted once per start.
    expect(starts[0].values).toMatchObject({
      starts: 2,
      wins: 1,
      losses: 1,
      opponent_wins: 2,
      opponent_losses: 4,
    });
  });

  it('credits an early exit to the play-by-play starter, not the reliever', () => {
    const usage = [
      u('seahawks', 1, 'darnold', { attempts: 2 }, 'Sam Darnold'),
      u('seahawks', 1, 'lock', { attempts: 22 }, 'Drew Lock'),
      u('seahawks', 2, 'lock', { attempts: 28 }, 'Drew Lock'),
    ];
    const factors =
      computeSeasonFactors({
        season: 2026,
        usage,
        starters: [{ name: 'S.Darnold', player_id: 'darnold', team: 'seahawks', week: 1 }],
        games: [g(1, 'seahawks', 'rams', 17, 10), g(2, 'seahawks', 'jets', 7, 10)],
      }).get('seahawks') ?? [];
    const starts = factors.filter((f) => f.kind === 'qb-starts');
    // Week 2 has no play-by-play starter, so it falls back to most attempts.
    expect(starts.map((f) => [f.player.name, f.weeks])).toEqual([
      ['Sam Darnold', [1]],
      ['Drew Lock', [2]],
    ]);
  });

  it('credits a start to a passer kept under a source id', () => {
    const usage = [
      u('seahawks', 1, 'gsis:00-0039999', { attempts: 31 }, 'Rookie Passer'),
      u('seahawks', 1, 'darnold', { attempts: 4 }),
    ];
    const factors =
      computeSeasonFactors({
        season: 2026,
        usage,
        games: [g(1, 'seahawks', 'rams', 17, 10)],
      }).get('seahawks') ?? [];
    const starts = factors.filter((f) => f.kind === 'qb-starts');
    expect(starts.map((f) => [f.player.espn_id, f.player.name, f.weeks])).toEqual([
      ['gsis:00-0039999', 'Rookie Passer', [1]],
    ]);
  });

  it('gives no starter to a game where two players tie for most attempts', () => {
    const usage = [
      u('seahawks', 1, 'a', { attempts: 10 }),
      u('seahawks', 1, 'b', { attempts: 10 }),
    ];
    const factors = computeSeasonFactors({
      season: 2026,
      usage,
      games: [g(1, 'seahawks', 'rams', 1, 0)],
    });
    expect(factors.get('seahawks')).toBeUndefined();
  });

  it('notes a prior starter with no starts, using this team’s prior season only', () => {
    const prior = [
      u('seahawks', 1, 'geno', { attempts: 35 }),
      u('raiders', 1, 'darnold', { attempts: 30 }),
    ];
    const usage = [
      u('seahawks', 1, 'darnold', { attempts: 30 }),
      u('raiders', 1, 'geno', { attempts: 33 }),
    ];
    const factors = computeSeasonFactors({ season: 2026, usage, prior, games: [] });
    expect(factors.get('seahawks')?.find((f) => f.kind === 'prior-starter')?.player.espn_id).toBe(
      'geno'
    );
  });

  it('compares this season’s starter with his own prior season on any team', () => {
    const line = (att: number, int: number) => ({
      attempts: att,
      completions: att * 0.65,
      passing_yards: att * 7,
      passing_tds: 2,
      passing_interceptions: int,
    });
    const prior = [u('vikings', 1, 'darnold', line(120, 2))];
    const usage = [u('seahawks', 1, 'darnold', line(110, 4))];
    const change = computeSeasonFactors({ season: 2026, usage, prior, games: [] })
      .get('seahawks')
      ?.find((f) => f.kind === 'starter-change');
    expect(change?.values).toMatchObject({
      attempts: 110,
      interceptions: 4,
      prior_attempts: 120,
      prior_interceptions: 2,
    });
  });

  it('skips the comparison under 100 attempts in either season', () => {
    const prior = [u('seahawks', 1, 'x', { attempts: 99, completions: 60, passing_yards: 700 })];
    const usage = [u('seahawks', 1, 'x', { attempts: 200, completions: 130, passing_yards: 1500 })];
    const factors =
      computeSeasonFactors({ season: 2026, usage, prior, games: [] }).get('seahawks') ?? [];
    expect(factors.some((f) => f.kind === 'starter-change')).toBe(false);
  });

  it('names a prior leader absent from this team, even if he plays elsewhere', () => {
    const prior = [
      u('seahawks', 1, 'walker', { rushing_yards: 1027 }, 'Kenneth Walker III'),
      u('seahawks', 1, 'charbonnet', { rushing_yards: 400 }),
      u('seahawks', 1, 'jsn', { receiving_yards: 1400 }),
    ];
    const usage = [
      u('chiefs', 1, 'walker', { rushing_yards: 80 }),
      u('seahawks', 1, 'jsn', { receiving_yards: 90 }),
    ];
    const absent = (
      computeSeasonFactors({ season: 2026, usage, prior, games: [] }).get('seahawks') ?? []
    ).filter((f) => f.kind === 'absent-leader');
    expect(absent).toEqual([
      {
        kind: 'absent-leader',
        player: { espn_id: 'walker', name: 'Kenneth Walker III' },
        stat: 'rushing_yards',
        values: { prior_value: 1027 },
      },
    ]);
  });

  it('emits no leader when two players tie for the lead', () => {
    const prior = [
      u('seahawks', 1, 'a', { def_sacks: 6 }),
      u('seahawks', 1, 'b', { def_sacks: 6 }),
    ];
    const factors = computeSeasonFactors({ season: 2026, usage: [], prior, games: [] });
    expect(factors.get('seahawks')).toBeUndefined();
  });
});

describe('passerRating', () => {
  it('matches the NFL formula', () => {
    expect(
      passerRating({ attempts: 30, completions: 20, yards: 250, touchdowns: 2, interceptions: 1 })
    ).toBeCloseTo(100.7, 1);
    expect(
      passerRating({ attempts: 10, completions: 10, yards: 300, touchdowns: 5, interceptions: 0 })
    ).toBeCloseTo(158.3, 1);
  });
});
