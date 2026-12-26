import { describe, expect, it } from 'vitest';
import type { TeamGameRow, TeamLine } from './team-seasons';
import { computeSeasonSignals, type ScoredGame, type SignalKind } from './team-signals';

interface Game {
  pf: number | null;
  pa: number | null;
  offense?: TeamLine;
  allowed?: TeamLine;
}

interface Season {
  rows: TeamGameRow[];
  games: ScoredGame[];
}

/** Each team plays its own run of games against an opponent that is not part of the league. */
function season(teams: Record<string, Game[]>, year = 2025): Season {
  const rows: TeamGameRow[] = [];
  const games: ScoredGame[] = [];
  for (const [team, list] of Object.entries(teams)) {
    list.forEach((game, index) => {
      const week = index + 1;
      const gameId = `${year}_${week}_${team}`;
      rows.push({
        team,
        season: year,
        season_type: 'REG',
        week,
        game_id: gameId,
        opponent: 'ghost',
        offense: game.offense ?? {},
        allowed: game.allowed ?? {},
      });
      games.push({
        game_id: gameId,
        season: year,
        game_type: 'REG',
        week,
        home_team_id: team,
        away_team_id: 'ghost',
        home_score: game.pf,
        away_score: game.pa,
      });
    });
  }
  return { rows, games };
}

type Result = 'W' | 'L' | 'T';

/**
 * Games whose scoring averages are exactly `scored` and `allowed` (for a season without
 * ties), with every decided game far outside one score.
 */
function profile(results: string, scored: number, allowed: number): Game[] {
  const list = results.split('') as Result[];
  const share = list.filter((r) => r === 'W').length / list.length;
  const swing = 200;
  return list.map((result) => {
    const edge = result === 'W' ? swing * (1 - share) : -swing * share;
    return { pf: scored + edge, pa: allowed - edge };
  });
}

const WIN_PATTERNS = [
  'WLLWLLWLLLLL',
  'WLWLLWLLWLLL',
  'WLWLWLWLWLLL',
  'WLWLWLWLWLWL',
  'WLWLWLWLWLWW',
  'WWLWWLWLWLWW',
  'WWLWWLWWLWWW',
];

/** `count` teams with spread records, whose scoring and points-allowed ranks agree. */
function league(count: number): Record<string, Game[]> {
  return Object.fromEntries(
    Array.from({ length: count }, (_, i) => [
      `f${String(i).padStart(2, '0')}`,
      profile(WIN_PATTERNS[i % WIN_PATTERNS.length], 120 + i * 0.25, 130 - i * 0.25),
    ])
  );
}

/** `count` teams whose every game is the same score line, alternating winner. */
function steady(count: number): Record<string, Game[]> {
  return Object.fromEntries(
    Array.from({ length: count }, (_, i) => [
      `s${String(i).padStart(2, '0')}`,
      Array.from({ length: 8 }, (_, week) =>
        week % 2 === 0 ? { pf: 30 + i, pa: 10 + i } : { pf: 10 + i, pa: 30 + i }
      ),
    ])
  );
}

const run = (current: Season, prior?: Season) =>
  computeSeasonSignals({ ...current, ...(prior ? { prior } : {}) });

const signalsOf = (current: Season, team: string, kind: SignalKind, prior?: Season) =>
  run(current, prior)
    .get(team)
    ?.signals.filter((signal) => signal.kind === kind) ?? [];

const signalOf = (current: Season, team: string, kind: SignalKind, prior?: Season) =>
  signalsOf(current, team, kind, prior)[0];

describe('per-game scoring ranks', () => {
  it('ranks points per game, not totals, so uneven game counts compare fairly', () => {
    const out = run(
      season({
        many: Array.from({ length: 4 }, () => ({ pf: 20, pa: 10 })),
        few: Array.from({ length: 2 }, () => ({ pf: 30, pa: 20 })),
      })
    );
    expect(out.get('few')?.scoring).toEqual({
      games: 2,
      points_allowed_per_game: 20,
      points_allowed_rank: 2,
      points_per_game: 30,
      points_rank: 1,
      ranked_teams: 2,
      results: [
        { points_against: 20, points_for: 30, week: 1 },
        { points_against: 20, points_for: 30, week: 2 },
      ],
    });
    expect(out.get('many')?.scoring).toMatchObject({ points_rank: 2, points_allowed_rank: 1 });
  });

  it('leaves a one-game team unranked', () => {
    const out = run(season({ a: profile('WL', 20, 20), thin: [{ pf: 50, pa: 0 }] }));
    expect(out.get('thin')?.scoring).toEqual({
      games: 1,
      points_allowed_per_game: 0,
      points_per_game: 50,
      results: [{ points_against: 0, points_for: 50, week: 1 }],
    });
    expect(out.get('thin')?.signals).toEqual([]);
    expect(out.get('a')?.scoring?.ranked_teams).toBe(1);
  });
});

describe('scoring rank fields', () => {
  const lines = (interceptions: number): TeamLine => ({
    passing_interceptions: interceptions,
    receiving_fumbles_lost: 0,
    rushing_fumbles_lost: 0,
    sack_fumbles_lost: 0,
  });
  const games = (pf: number, given: number): Game[] =>
    [1, 2].map(() => ({ pf, pa: 17, offense: lines(given), allowed: lines(1) }));

  it('adds turnover margin and its rank beside per-game results', () => {
    const out = run(season({ a: games(20, 0), b: games(10, 2) }));
    expect(out.get('a')?.scoring).toMatchObject({
      turnover_margin_per_game: 1,
      turnover_margin_rank: 1,
    });
    expect(out.get('b')?.scoring).toMatchObject({
      turnover_margin_per_game: -1,
      turnover_margin_rank: 2,
    });
    expect(out.get('a')?.scoring?.results?.map((game) => game.week)).toEqual([1, 2]);
    expect(Object.keys(out.get('a')?.scoring ?? {})).toEqual(
      Object.keys(out.get('a')?.scoring ?? {}).sort()
    );
  });

  it('flags a shared rank and omits the flag otherwise', () => {
    const out = run(season({ a: games(20, 0), b: games(20, 1), c: games(10, 2) }));
    expect(out.get('a')?.scoring?.points_rank_tied).toBe(1);
    expect(out.get('c')?.scoring?.points_rank_tied).toBeUndefined();
    expect(out.get('a')?.scoring?.turnover_margin_rank_tied).toBeUndefined();
  });
});

describe('profile-mismatch', () => {
  const topOffenses = (dallas: string) =>
    season({
      ...league(27),
      t1: profile('WWWWWLWWWWWL', 160, 120),
      t2: profile('WWWWWLWWWWWL', 159, 120),
      t3: profile('WWWWWLWWWWWL', 158, 120),
      t4: profile('WWWWWLWWWWWL', 157, 120),
      dal: profile(dallas, 156, 150),
    });

  it('fires for a top-five unit winning far less than the rest of its tier', () => {
    const [signal] = signalsOf(topOffenses('WLLLWLLLWLLL'), 'dal', 'profile-mismatch');
    expect(signal).toMatchObject({
      family: 'league',
      games: 12,
      values: {
        losses: 9,
        rank: 5,
        tier_losses: 8,
        tier_ties: 0,
        tier_wins: 40,
        ties: 0,
        value: 156,
        win_pct: 0.25,
        wins: 3,
      },
      comparison: { tier: 'top', tier_size: 5, unit: 'points_scored' },
    });
    expect(signal.score).toBeGreaterThanOrEqual(1.5);
  });

  it("carries the team's worst other unit as the weak link", () => {
    const signal = signalOf(topOffenses('WLLLWLLLWLLL'), 'dal', 'profile-mismatch');
    expect(signal.comparison.weak_link_unit).toBe('points_allowed');
    expect(signal.values).toMatchObject({ weak_link_rank: 32, weak_link_value: 150 });
    expect(signal.evidence).toEqual(['points-for', 'record', 'points-against']);
    expect(signalsOf(topOffenses('WLLLWLLLWLLL'), 'dal', 'weak-link' as SignalKind)).toEqual([]);
  });

  it('names a scoring or turnover unit as the weak link even when an EPA rank is worse', () => {
    const current = topOffenses('WLLLWLLLWLLL');
    for (const row of current.rows) {
      row.offense = { passing_epa: 0, rushing_epa: 0 };
      row.allowed = { passing_epa: row.team === 'dal' ? 20 : 0, rushing_epa: 0 };
    }
    // One team allows more points than Dallas, so its scoring defense ranks next to last.
    for (const game of current.games) {
      if (game.home_team_id === 'f00') game.away_score = 400;
    }
    const signal = signalOf(current, 'dal', 'profile-mismatch');
    expect(signal.comparison.weak_link_unit).toBe('points_allowed');
    expect(signal.values.weak_link_rank).toBe(31);
  });

  /** Dallas shares the top offensive EPA tier with four unbeaten teams. */
  const withEpaTier = (dallasPoints: number) => {
    const unbeaten = profile('WWWWWWWWWWWW', 121, 119);
    const current = season({
      ...league(23),
      t1: profile('WWWWWLWWWWWL', 160, 120),
      t2: profile('WWWWWLWWWWWL', 159, 120),
      t3: profile('WWWWWLWWWWWL', 158, 120),
      t4: profile('WWWWWLWWWWWL', 157, 120),
      e1: unbeaten,
      e2: unbeaten,
      e3: unbeaten,
      e4: unbeaten,
      dal: profile('WLLLWLLLWLLL', dallasPoints, 150),
    });
    for (const row of current.rows) {
      const high = row.team === 'dal' || row.team.startsWith('e');
      row.offense = { passing_epa: high ? 10 : 0, rushing_epa: 0 };
    }
    return signalsOf(current, 'dal', 'profile-mismatch');
  };

  it('emits one per team, preferring a scoring unit over a higher-scoring EPA unit', () => {
    expect(withEpaTier(156).map((signal) => signal.comparison.unit)).toEqual(['points_scored']);
  });

  it('falls back to an EPA unit when no scoring or turnover unit is mismatched', () => {
    expect(withEpaTier(121).map((signal) => signal.comparison.unit)).toEqual(['offensive_epa']);
  });

  it('stays quiet when the record is close to the tier', () => {
    expect(
      signalsOf(topOffenses('WWWLWWLWWWWL'), 'dal', 'profile-mismatch').filter(
        (signal) => signal.comparison.unit === 'points_scored'
      )
    ).toEqual([]);
  });

  it('does not call a top unit that out-wins its tier a mismatch', () => {
    expect(
      signalsOf(topOffenses('WWWWWWWWWWWW'), 'dal', 'profile-mismatch').filter(
        (signal) => signal.comparison.unit === 'points_scored'
      )
    ).toEqual([]);
  });

  it('fires for a bottom-five unit winning far more than the rest of its tier', () => {
    const current = season({
      ...league(27),
      b1: profile('LLLLLWLLLLLL', 140, 160),
      b2: profile('LLLLLWLLLLLL', 140, 159),
      b3: profile('LLLLLWLLLLLL', 140, 158),
      b4: profile('LLLLLWLLLLLL', 140, 157),
      odd: profile('WWWWWLWWWWLW', 140, 156),
    });
    expect(signalOf(current, 'odd', 'profile-mismatch').comparison).toMatchObject({
      tier: 'bottom',
      unit: 'points_allowed',
    });
  });
});

describe('record-vs-scoring', () => {
  /** 16 games with 345 points scored and allowed: eight expected wins. */
  const even = (wins: number, ties = 0): Game[] => {
    const losses = 16 - wins - ties;
    const margin = (wins * 5) / losses;
    return [
      ...Array.from({ length: wins }, () => ({ pf: 25, pa: 20 })),
      ...Array.from({ length: ties }, () => ({ pf: 20, pa: 20 })),
      ...Array.from({ length: losses }, () => ({ pf: 20, pa: 20 + margin })),
    ];
  };

  it('scores the binomial z of actual against Pythagorean wins and fires at 1.5', () => {
    const signal = signalOf(season({ a: even(11) }), 'a', 'record-vs-scoring');
    expect(signal).toMatchObject({
      score: 1.5,
      games: 16,
      values: { expected_wins: 8, losses: 5, ties: 0, wins: 11 },
      evidence: ['record', 'points-for', 'points-against'],
    });
  });

  it('stays quiet below 1.5', () => {
    expect(signalsOf(season({ a: even(10) }), 'a', 'record-vs-scoring')).toEqual([]);
  });

  it('counts a tie as half a win', () => {
    expect(signalOf(season({ a: even(10, 2) }), 'a', 'record-vs-scoring')).toMatchObject({
      score: 1.5,
      values: { ties: 2, wins: 10 },
    });
  });

  it('flags a 13-4 season outscored 424 to 427, as the 2022 Vikings were', () => {
    const wins = Array.from({ length: 13 }, () => ({ pf: 27, pa: 22 }));
    const losses = [
      { pf: 18, pa: 35 },
      { pf: 18, pa: 35 },
      { pf: 18, pa: 35 },
      { pf: 19, pa: 36 },
    ];
    const signal = signalOf(season({ min: [...wins, ...losses] }), 'min', 'record-vs-scoring');
    expect(signal.values).toMatchObject({ points_against: 427, points_for: 424, wins: 13 });
    expect(signal.values.expected_wins).toBeCloseTo(8.43, 1);
  });
});

describe('lopsided', () => {
  /** The best offense, with the `allowedRank`-th best points allowed. */
  const split = (allowedRank: number) =>
    season({
      ...league(31),
      x: profile('WLWLWLWLWLWL', 200, 122.5 + (allowedRank - 1) * 0.25 - 0.1),
    });

  it('fires when best and worst unit ranks are 20 places apart', () => {
    expect(signalOf(split(21), 'x', 'lopsided')).toMatchObject({
      family: 'league',
      values: { best_rank: 1, best_value: 200, worst_rank: 21 },
      comparison: { best_unit: 'points_scored', worst_unit: 'points_allowed' },
      evidence: ['points-for', 'points-against'],
    });
  });

  it('stays quiet at 19', () => {
    expect(signalsOf(split(20), 'x', 'lopsided')).toEqual([]);
  });

  it('does not rank EPA units', () => {
    const current = split(20);
    for (const row of current.rows) {
      row.offense = { passing_epa: 0, rushing_epa: 0 };
      row.allowed = { passing_epa: row.team === 'x' ? 20 : 0, rushing_epa: 0 };
    }
    expect(signalsOf(current, 'x', 'lopsided')).toEqual([]);
  });
});

describe('one-score', () => {
  const close = (results: string, margin = 8): Game[] =>
    (results.split('') as Result[]).map((r) => ({
      pf: r === 'W' ? 20 + margin : r === 'L' ? 20 - margin : 20,
      pa: 20,
    }));
  const blowouts = close('WLWLWLWL', 30);
  const withFillers = (team: Game[]) =>
    season({
      a: [...close('WWLL'), ...blowouts],
      b: [...close('WLWL'), ...blowouts],
      c: [...close('LWLW'), ...blowouts],
      d: [...close('LLWW'), ...blowouts],
      e: [...close('WLLW'), ...blowouts],
      f: [...close('LWWL'), ...blowouts],
      x: [...team, ...blowouts],
    });

  it('fires on a lopsided record in four games decided by eight or fewer', () => {
    expect(signalOf(withFillers(close('LLLL')), 'x', 'one-score')).toMatchObject({
      games: 4,
      values: {
        losses: 4,
        ties: 0,
        win_pct: 0,
        wins: 0,
        overall_wins: 4,
        overall_losses: 8,
        overall_ties: 0,
      },
      evidence: ['one-score', 'record'],
    });
  });

  it('needs four such games', () => {
    expect(signalsOf(withFillers(close('LLL')), 'x', 'one-score')).toEqual([]);
  });

  it('does not count a nine-point game', () => {
    expect(signalsOf(withFillers([...close('LLL'), ...close('L', 9)]), 'x', 'one-score')).toEqual(
      []
    );
  });
});

describe('turnover-extreme', () => {
  const turnovers = (taken: number, given: number): Game[] =>
    Array.from({ length: 4 }, () => ({
      pf: 20,
      pa: 20,
      offense: {
        passing_interceptions: given,
        sack_fumbles_lost: 0,
        rushing_fumbles_lost: 0,
        receiving_fumbles_lost: 0,
      },
      allowed: {
        passing_interceptions: 0,
        sack_fumbles_lost: taken,
        rushing_fumbles_lost: 0,
        receiving_fumbles_lost: 0,
      },
    }));
  const flat = Object.fromEntries(Array.from({ length: 28 }, (_, i) => [`f${i}`, turnovers(1, 1)]));

  it('fires for a top-three turnover margin', () => {
    const current = season({ ...flat, a: turnovers(4, 0), b: turnovers(4, 0), x: turnovers(3, 0) });
    expect(signalOf(current, 'x', 'turnover-extreme')).toMatchObject({
      games: 4,
      values: { margin: 12, per_game: 3, rank: 3 },
      comparison: { tier: 'top', unit: 'turnover_margin' },
      evidence: ['to-margin'],
    });
  });

  it('stays quiet in fourth', () => {
    const current = season({
      ...flat,
      a: turnovers(4, 0),
      b: turnovers(4, 0),
      c: turnovers(4, 0),
      x: turnovers(3, 0),
    });
    expect(signalsOf(current, 'x', 'turnover-extreme')).toEqual([]);
  });

  it('is omitted for a team whose lines lack a giveaway column', () => {
    const missing = turnovers(3, 0).map((game) => ({ ...game, offense: {} }));
    expect(signalsOf(season({ ...flat, x: missing }), 'x', 'turnover-extreme')).toEqual([]);
  });
});

describe('big-move', () => {
  /** A team with the `rank`-th best offense among 32, otherwise unremarkable. */
  const offense = (rank: number, year: number) =>
    season(
      {
        ...league(31),
        x: profile('WLWLWLWLWLWL', 127.5 - (rank - 1) * 0.25 + 0.1, 126),
      },
      year
    );

  it('fires on a ten-place move from last season', () => {
    const signal = signalOf(offense(5, 2025), 'x', 'big-move', offense(15, 2024));
    expect(signal).toMatchObject({
      family: 'prior-season',
      values: { prior_rank: 15, rank: 5, tied: 0, prior_tied: 0 },
      comparison: { metric: 'points_scored', prior_season: 2024 },
      evidence: ['points-for'],
    });
    expect(signal.values).not.toHaveProperty('wins');
  });

  it('carries both records, and whether each rank is shared, on a record move', () => {
    const year = (results: string, value: number) =>
      season({ ...league(31), x: profile(results, 125, 125) }, value);
    const signal = signalOf(
      year('WWWWWWWWWWWL', 2025),
      'x',
      'big-move',
      year('WLLWLLWLLLLL', 2024)
    );
    expect(signal).toMatchObject({
      comparison: { metric: 'win_pct', prior_season: 2024 },
      values: {
        rank: 1,
        tied: 0,
        prior_tied: 1,
        wins: 11,
        losses: 1,
        ties: 0,
        prior_wins: 3,
        prior_losses: 9,
        prior_ties: 0,
      },
    });
  });

  it('stays quiet on nine places', () => {
    expect(signalsOf(offense(5, 2025), 'x', 'big-move', offense(14, 2024))).toEqual([]);
  });

  it('is absent without a prior season', () => {
    expect(signalsOf(offense(5, 2025), 'x', 'big-move')).toEqual([]);
  });
});

describe('trajectory', () => {
  const win = { pf: 30, pa: 10 };
  const loss = { pf: 10, pa: 30 };

  it('fires when the last three games swing from what came before', () => {
    const current = season({ ...steady(20), x: [win, win, win, win, win, loss, loss, loss] });
    expect(signalOf(current, 'x', 'trajectory')).toMatchObject({
      family: 'early-season',
      games: 8,
      values: {
        early_losses: 0,
        early_point_diff_per_game: 20,
        early_ties: 0,
        early_wins: 5,
        recent_losses: 3,
        recent_point_diff_per_game: -20,
        recent_ties: 0,
        recent_wins: 0,
      },
      evidence: ['record', 'diff'],
    });
  });

  it('needs two games before the recent window', () => {
    const current = season({ ...steady(20), x: [win, loss, loss, loss] });
    expect(signalsOf(current, 'x', 'trajectory')).toEqual([]);
  });

  it('stays quiet for an unchanged team', () => {
    expect(signalsOf(season(steady(20)), 's00', 'trajectory')).toEqual([]);
  });
});

describe('streak', () => {
  const games = (results: string): Game[] =>
    (results.split('') as Result[]).map((r) => ({
      pf: r === 'W' ? 30 : r === 'L' ? 10 : 20,
      pa: 20,
    }));

  it('fires on four straight', () => {
    const current = season({ ...steady(20), x: games('WWWWLLLL') });
    expect(signalOf(current, 'x', 'streak')).toMatchObject({
      games: 8,
      values: { length: 4 },
      comparison: { result: 'loss' },
      evidence: ['streak'],
    });
  });

  it('stays quiet on three', () => {
    const current = season({ ...steady(20), x: games('WWWWWLLL') });
    expect(signalsOf(current, 'x', 'streak')).toEqual([]);
  });

  it('ends a streak at a tie', () => {
    const current = season({ ...steady(20), x: games('LLLLTLLL') });
    expect(signalsOf(current, 'x', 'streak')).toEqual([]);
  });
});

describe('partial data', () => {
  const recordKinds = [
    'profile-mismatch',
    'record-vs-scoring',
    'one-score',
    'trajectory',
    'streak',
  ];

  it('omits every record-based signal when a played game has no final score', () => {
    const current = season({ ...steady(20), x: profile('WWWWLLLL', 20, 20) });
    current.games[0].home_score = null;
    const kinds = [...run(current).values()].flatMap((team) => team.signals.map((s) => s.kind));
    expect(kinds.filter((kind) => recordKinds.includes(kind))).toEqual([]);
  });

  it('reads through the last week in which every final score has its stat line', () => {
    const teams: Record<string, Game[]> = {
      ...league(27),
      t1: profile('WWWWWLWWWWWL', 160, 120),
      t2: profile('WWWWWLWWWWWL', 159, 120),
      t3: profile('WWWWWLWWWWWL', 158, 120),
      t4: profile('WWWWWLWWWWWL', 157, 120),
      dal: profile('WLLLWLLLWLLL', 156, 150),
    };
    teams.t1 = [...teams.t1, { pf: 0, pa: 90 }];
    teams.dal = [...teams.dal, { pf: 90, pa: 0 }];
    const current = season(teams);
    current.rows = current.rows.filter((row) => row.game_id !== '2025_13_dal');

    const signal = signalOf(current, 'dal', 'profile-mismatch');
    expect(signal.games).toBe(12);
    expect(signal.values).toMatchObject({ losses: 9, tier_losses: 8, tier_wins: 40, wins: 3 });
    expect(run(current).get('t1')?.scoring?.games).toBe(12);
  });

  it('ignores unplayed future games', () => {
    const current = season({ ...steady(20), x: profile('WWWWLLLL', 20, 20) });
    current.games.push({
      ...current.games[current.games.length - 1],
      game_id: 'next',
      week: 9,
      home_score: null,
      away_score: null,
    });
    expect(signalOf(current, 'x', 'streak')).toBeDefined();
  });
});

describe('serialization', () => {
  it('orders signals by score with sorted keys, independent of input order', () => {
    const current = season({ ...league(31), x: profile('LLLLLLLLWWWW', 200, 100) });
    const reversed = { rows: [...current.rows].reverse(), games: [...current.games].reverse() };
    const signals = run(current).get('x')?.signals ?? [];
    expect(signals.length).toBeGreaterThan(1);
    expect(JSON.stringify(run(reversed).get('x'))).toBe(JSON.stringify(run(current).get('x')));
    expect(signals.map((s) => s.score)).toEqual(signals.map((s) => s.score).sort((a, b) => b - a));
    for (const signal of signals) {
      for (const object of [signal, signal.values, signal.comparison]) {
        expect(Object.keys(object)).toEqual(Object.keys(object).sort());
      }
    }
  });
});
