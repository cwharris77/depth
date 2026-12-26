import { describe, expect, it } from 'vitest';

import { addPassRush, teamLines } from './story-label-context';

type Stats = Partial<Record<string, number>>;
const row = (week: number, team: string, opponent: string, stats: Stats = {}) => {
  const all = {
    attempts: 30,
    completions: 20,
    passing_yards: 240,
    passing_air_yards: 210,
    passing_yards_after_catch: 100,
    passing_epa: 2,
    passing_interceptions: 1,
    sacks_suffered: 2,
    rushing_yards: 100,
    fumbles_lost_total: 0,
    ...stats,
  };
  return {
    week: String(week),
    season_type: 'REG',
    team,
    opponent_team: opponent,
    game_id: `g${week}${team < opponent ? team + opponent : opponent + team}`,
    ...Object.fromEntries(Object.entries(all).map(([key, value]) => [key, String(value)])),
  };
};
const rows = [
  row(1, 'A', 'C', { attempts: 20, passing_yards: 100, passing_air_yards: 60, sacks_suffered: 1 }),
  row(1, 'C', 'A'),
  row(1, 'B', 'D'),
  row(1, 'D', 'B', { passing_yards: 150, sacks_suffered: 4 }),
  row(2, 'A', 'D', { attempts: 40, passing_yards: 320, passing_air_yards: 240, sacks_suffered: 3 }),
  row(2, 'D', 'A'),
  row(3, 'A', 'B', { attempts: 38, completions: 25, passing_yards: 304, passing_air_yards: 380 }),
  row(3, 'B', 'A'),
  row(4, 'A', 'C', { passing_yards: 999 }),
];
const line = (label: string) => teamLines(rows, 'g3AB', 'A').find((entry) => entry.label === label);

describe('teamLines', () => {
  it('shows completions over attempts for the game', () => {
    expect(line('Completions / attempts')?.game).toBe('25/38');
  });

  it('averages only the weeks before the game', () => {
    expect(line('Passing yards')).toMatchObject({ game: '304', usual: '210.0' });
    expect(line('Sacks taken')).toMatchObject({ game: '2', usual: '2.0' });
  });

  it('takes ratios from season totals, not from an average of averages', () => {
    expect(line('Yards per attempt')).toMatchObject({ game: '8.0', usual: '7.0' });
    expect(line('Average depth of target')).toMatchObject({ game: '10.0', usual: '5.0' });
  });

  it('ranks what the opposing defense allowed before the game', () => {
    // B allowed 150 yards a game, fewer than A (240), C (100 is fewest) and D (280).
    expect(line('Passing yards')?.allowed).toBe('150.0 (2nd of 4)');
    // B had the most sacks a game, which ranks first.
    expect(line('Sacks taken')?.allowed).toBe('4.0 (1st of 4)');
  });

  it('gives no rank where more is neither good nor bad', () => {
    expect(line('Average depth of target')?.allowed).toBe('7.0');
  });

  it('marks a missing stat instead of guessing', () => {
    const blank = rows.map((entry) =>
      entry.game_id === 'g3AB' && entry.team === 'A' ? { ...entry, passing_air_yards: '' } : entry
    );
    const depth = teamLines(blank, 'g3AB', 'A').find((l) => l.label === 'Average depth of target');
    expect(depth?.game).toBe('n/a');
  });

  it('has no usual value in a first game', () => {
    const [first] = teamLines(rows, 'g1AC', 'A').filter((l) => l.label === 'Passing yards');
    expect(first).toMatchObject({ game: '100', usual: 'n/a', allowed: 'n/a' });
  });

  it('refuses an unknown game', () => {
    expect(() => teamLines(rows, 'nope', 'A')).toThrow('no stats for A in nope');
  });
});

describe('addPassRush', () => {
  const pressure = (week: number, team: string, times_pressured: string) => ({
    game_type: 'REG',
    week: String(week),
    team,
    times_pressured,
  });
  const throwing = (week: number, team_abbr: string, seconds: string, attempts: string) => ({
    season: '2026',
    season_type: 'REG',
    week: String(week),
    team_abbr,
    avg_time_to_throw: seconds,
    attempts,
  });
  const season = rows.map((entry) => ({ ...entry, season: '2026' }));
  const pressures = [
    ...rows.map((entry) => pressure(Number(entry.week), entry.team, '8')),
    // A second passer in the same game counts toward the team.
    pressure(3, 'A', '2'),
  ];
  const throws = [
    throwing(0, 'A', '9.9', '500'),
    throwing(1, 'A', '2', '10'),
    throwing(2, 'A', '3', '30'),
    throwing(3, 'A', '3.1', '20'),
    { ...throwing(3, 'A', '9', '20'), season: '2025' },
  ];
  const find = (label: string, gameId = 'g3AB', team = 'A') =>
    teamLines(addPassRush(season, pressures, throws), gameId, team).find(
      (entry) => entry.label === label
    );

  it('adds up pressures by team as a share of attempts and sacks', () => {
    // 10 of 40 in the game; before it, 16 of 64.
    expect(find('Pressured')).toMatchObject({ game: '10 (25%)', usual: '25.0%' });
  });

  it('weights time to throw by attempts and leaves out season totals and other seasons', () => {
    expect(find('Time to throw, seconds')).toMatchObject({ game: '3.10', usual: '2.75' });
  });

  it('says n/a when a game has no time to throw', () => {
    expect(find('Time to throw, seconds', 'g3AB', 'B')?.game).toBe('n/a');
  });

  it('refuses a game with no pressure count', () => {
    expect(() => addPassRush(season, pressures.slice(1), throws)).toThrow('no pressures for A');
  });
});
