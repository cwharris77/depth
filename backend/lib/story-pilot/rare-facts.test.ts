import { describe, expect, it } from 'vitest';

import { findRareFacts } from './rare-facts';

type Stats = Partial<Record<'int' | 'fum' | 'sacks' | 'pass' | 'rush' | 'sackYards', string>>;
interface Played {
  id: string;
  date: string;
  home: string;
  away: string;
  /** Home score, then away score. */
  score: [number, number];
  stats?: Record<string, Stats>;
  qb?: string;
  type?: string;
}

// Ordinary values, so only what a test sets can stand out.
const row = (game_id: string, team: string, stats: Stats = {}) => ({
  game_id,
  team,
  passing_interceptions: stats.int ?? '0',
  fumbles_lost_total: stats.fum ?? '0',
  sacks_suffered: stats.sacks ?? '0',
  passing_yards: stats.pass ?? '200',
  rushing_yards: stats.rush ?? '100',
  sack_yards_lost: stats.sackYards ?? '0',
});

const CURRENT: Record<string, string> = { OAK: 'LV', SD: 'LAC', STL: 'LA' };

function find(gameId: string, played: Played[], teamBests = false) {
  const games = played.map(({ id, date, home, away, score, qb, type }) => ({
    game_id: id,
    season: date.slice(0, 4),
    game_type: type ?? 'REG',
    gameday: date,
    home_team: home,
    away_team: away,
    home_score: String(score[0]),
    away_score: String(score[1]),
    home_qb_id: qb ?? `${home}-qb`,
    home_qb_name: qb ?? `${home} QB`,
    away_qb_id: `${away}-qb`,
    away_qb_name: `${away} QB`,
  }));
  const weeks = played.flatMap(({ id, home, away, stats }) =>
    [home, away].map((team) => row(id, CURRENT[team] ?? team, stats?.[team]))
  );
  return findRareFacts(gameId, games, weeks, teamBests);
}

const day = (n: number) => new Date(Date.UTC(2020, 0, 1 + n * 7)).toISOString().slice(0, 10);
const many = (count: number, make: (n: number) => Partial<Played>): Played[] =>
  Array.from({ length: count }, (_, n) => ({
    id: `g${n}`,
    date: day(n),
    home: 'KC',
    away: 'DEN',
    score: [20, 10],
    ...make(n),
  }));
const kinds = (facts: ReturnType<typeof findRareFacts>) => facts.map((fact) => fact.kind);

/** Alternates results so that no run builds up. */
const ordinary = (count: number, stats: Stats = {}) =>
  many(count, (n) => ({
    score: n % 2 ? [20, 10] : [10, 20],
    stats: { KC: stats, DEN: stats },
  }));
const target = (extra: Partial<Played> = {}): Played => ({
  id: 'target',
  date: '2026-10-01',
  home: 'CHI',
  away: 'TB',
  score: [21, 20],
  ...extra,
});

describe('findRareFacts stat extremes', () => {
  const five = { stats: { CHI: { int: '3', fum: '2' }, TB: { int: '3', fum: '2' } } };

  it('lists the earlier winners at least as extreme, newest first', () => {
    const facts = find('target', [...ordinary(4, { int: '5' }), ...ordinary(0), target(five)]);
    const fact = facts.find(({ kind }) => kind === 'winner-turnovers');
    expect(fact).toMatchObject({ team: 'CHI', value: 5, since: 2015 });
    expect(fact?.comparison.map(({ gameId }) => gameId)).toEqual(['g3', 'g2', 'g1', 'g0']);
  });

  it('drops a fact once ten earlier games match it', () => {
    expect(kinds(find('target', [...ordinary(9, { int: '5' }), target(five)]))).toContain(
      'winner-turnovers'
    );
    expect(kinds(find('target', [...ordinary(10, { int: '5' }), target(five)]))).not.toContain(
      'winner-turnovers'
    );
  });

  it('ignores later games', () => {
    const later = target({ ...five, id: 'later', date: '2026-10-08' });
    const fact = find('target', [target(five), later]).find((f) => f.kind === 'winner-turnovers');
    expect(fact?.comparison).toEqual([]);
  });

  it('ignores seasons before 2015', () => {
    const old = target({ ...five, id: 'old', date: '2014-10-01' });
    const fact = find('target', [old, target(five)]).find((f) => f.kind === 'winner-turnovers');
    expect(fact?.comparison).toEqual([]);
  });

  it('subtracts sack yards from net yards', () => {
    const stats = { CHI: { pass: '90', rush: '90', sackYards: '-30' } };
    const fact = find('target', [target({ stats })]).find((f) => f.kind === 'winner-fewest-yards');
    expect(fact?.value).toBe(150);
  });

  it('joins relocated teams to their current code', () => {
    const oakland = target({
      id: 'old',
      date: '2016-10-02',
      home: 'OAK',
      stats: { OAK: { int: '5' } },
    });
    const fact = find('target', [oakland, target(five)]).find((f) => f.kind === 'winner-turnovers');
    expect(fact?.comparison).toEqual([{ gameId: 'old', team: 'LV', value: 5 }]);
  });

  it('counts another game on the same day', () => {
    const sameDay = target({ ...five, id: 'same', home: 'KC', away: 'DEN' });
    sameDay.stats = { KC: { int: '5' } };
    const matches = (teamBests: boolean) =>
      find('target', [sameDay, target(five)], teamBests).find((f) => f.kind === 'winner-turnovers')
        ?.comparison;
    expect(matches(true)).toEqual([{ gameId: 'same', team: 'KC', value: 5 }]);
    // Packets built without team bests keep their facts.
    expect(matches(false)).toEqual([]);
  });

  it('refuses to compare when an earlier game has no usable count', () => {
    const blank = target({ id: 'blank', date: '2026-09-01', stats: { CHI: { int: '' } } });
    expect(() => find('target', [blank, target(five)])).toThrow('blank');
  });

  it('reports no extreme for a tie', () => {
    expect(find('target', [target({ ...five, score: [20, 20] })])).toEqual([]);
  });
});

describe('findRareFacts runs and first starts', () => {
  const base = ordinary(24, { int: '5', sacks: '9', pass: '900', rush: '900' });
  const low = ordinary(24, { pass: '0', rush: '0' }).map((game) => ({
    ...game,
    id: `low-${game.id}`,
  }));
  // Every stat kind already has ten earlier matches, so only runs and starts can qualify.
  const quiet = [...base, ...low];
  const losses = (count: number, opponent = 'GB'): Played[] =>
    many(count, (n) => ({
      id: `loss${n}`,
      date: `2025-12-0${n + 1}`,
      home: 'CHI',
      away: n % 2 ? opponent : 'MIN',
      score: [10, 20],
    }));

  it('finds a six-game losing run that started last season', () => {
    const facts = find('target', [...quiet, ...losses(6), target()]);
    expect(facts).toHaveLength(1);
    expect(facts[0]).toMatchObject({
      kind: 'losing-run-ended',
      team: 'CHI',
      value: 6,
      since: 1999,
    });
    expect(facts[0].comparison[0].gameId).toBe('loss5');
  });

  it('ignores a five-game run', () => {
    expect(find('target', [...quiet, ...losses(5), target()])).toEqual([]);
  });

  it('ends a run at a tie', () => {
    const games = losses(6);
    games[2].score = [17, 17];
    expect(find('target', [...quiet, ...games, target()])).toEqual([]);
  });

  describe('what came just before a run', () => {
    const before = (extra: Partial<Played>, lost: Partial<Played> = {}) =>
      find(
        'target',
        [
          ...quiet,
          target({ id: 'before', date: '2025-11-20', ...extra }),
          ...losses(6).map((game, n) => ({ ...game, date: `2025-12-0${n + 1}`, ...lost })),
          target({ date: '2025-12-20' }),
        ],
        true
      ).find(({ kind }) => kind === 'losing-run-ended');

    it('is a win, so the run is the whole wait', () => {
      const fact = before({});
      expect(fact).toBeDefined();
      expect(fact).not.toHaveProperty('longer');
      expect(fact).not.toHaveProperty('playoffs');
    });

    it('is a tie, so the wait was longer', () => {
      expect(before({ score: [17, 17] })).toMatchObject({ value: 6, longer: true });
    });

    it('is a playoff loss after a regular-season win', () => {
      const games = [
        ...quiet,
        target({ id: 'won', date: '2025-11-19' }),
        target({ id: 'playoff', date: '2025-11-20', score: [10, 20], type: 'WC' }),
        ...losses(6),
        target({ date: '2025-12-20' }),
      ];
      const fact = find('target', games, true).find(({ kind }) => kind === 'losing-run-ended');
      expect(fact).toMatchObject({ value: 6, playoffs: true });
      expect(fact).not.toHaveProperty('longer');
    });
  });

  it('finds a winning run ended by a loss', () => {
    const wins = losses(6).map((game) => ({ ...game, score: [20, 10] as [number, number] }));
    const tampa = target({ id: 'tb', date: '2025-11-01', home: 'TB', away: 'GB' });
    expect(kinds(find('target', [...quiet, tampa, ...wins, target({ score: [10, 20] })]))).toEqual([
      'winning-run-ended',
    ]);
  });

  it('finds a first win after six losses to one opponent', () => {
    const games = many(11, (n) => ({
      id: `m${n}`,
      date: `2025-1${n < 9 ? 0 : 1}-0${(n % 9) + 1}`,
      home: 'CHI',
      away: n % 2 ? 'GB' : 'TB',
      score: n % 2 ? [20, 10] : [10, 20],
    }));
    const tampa = target({ id: 'tb', date: '2026-01-01', home: 'TB', away: 'GB', score: [10, 20] });
    const facts = find('target', [...quiet, ...games, tampa, target()]);
    expect(facts).toHaveLength(1);
    expect(facts[0]).toMatchObject({ kind: 'opponent-run-ended', value: 6 });
  });

  it('finds a quarterback who wins a first start', () => {
    const before = target({ id: 'before', date: '2026-09-24', score: [10, 20] });
    const facts = find('target', [...quiet, before, target({ qb: 'New Guy' })]);
    expect(facts).toEqual([
      expect.objectContaining({ kind: 'first-start-win', team: 'CHI', player: 'New Guy' }),
    ]);
  });

  it('counts an earlier playoff start as a start', () => {
    const before = target({ id: 'before', date: '2026-09-24', score: [10, 20] });
    const playoff = target({ id: 'post', date: '2026-01-10', qb: 'New Guy', type: 'WC' });
    expect(find('target', [...quiet, playoff, before, target({ qb: 'New Guy' })])).toEqual([]);
  });
});

describe('team bests', () => {
  /** One Bears game a year, with the given points, before the target game in 2026. */
  const years = (points: Record<number, number>): Played[] =>
    Object.entries(points).map(([year, score]) => ({
      id: `${year}_05_GB_CHI`,
      date: `${year}-10-08`,
      home: 'CHI',
      away: 'GB',
      score: [score, 24],
    }));
  const best = (played: Played[], extra: Partial<Played> = {}) =>
    find('target', [...played, target({ score: [40, 30], ...extra })], true).filter(
      ({ kind, stat }) => kind === 'team-best' && stat === 'points'
    );
  const quietYears = { 2020: 20, 2021: 21, 2022: 22, 2023: 20, 2024: 21, 2025: 20 };

  it('finds the most since a game at least five seasons back', () => {
    expect(best(years({ ...quietYears, 2019: 45 }))).toEqual([
      {
        kind: 'team-best',
        stat: 'points',
        team: 'CHI',
        value: 40,
        since: 2019,
        match: { gameId: '2019_05_GB_CHI', team: 'CHI', value: 45 },
        comparison: expect.arrayContaining([
          { gameId: '2019_05_GB_CHI', team: 'CHI', value: 45 },
          { gameId: '2022_05_GB_CHI', team: 'CHI', value: 22 },
        ]),
      },
    ]);
    expect(best(years({ ...quietYears, 2022: 40 }))).toEqual([]);
  });

  it('counts playoff games against it', () => {
    const playoff: Played = { ...years({ 2024: 41 })[0], id: '2024_19_GB_CHI', type: 'WC' };
    expect(best([...years({ ...quietYears, 2019: 45 }), playoff])).toEqual([]);
  });

  it('needs five seasons of history when nothing matches', () => {
    expect(best(years(quietYears))).toEqual([expect.objectContaining({ since: 2020 })]);
    expect(best(years({ 2024: 20, 2025: 20 }))).toEqual([]);
  });

  it('finds every shutout win, however recent the last one', () => {
    const past = years(quietYears);
    const facts = find('target', [...past, target({ score: [20, 0] })], true);
    expect(facts).toContainEqual(
      expect.objectContaining({ kind: 'team-best', stat: 'points_allowed', team: 'CHI', value: 0 })
    );
    const recent: Played = { ...years({ 2025: 20 })[0], id: '2025_09_GB_CHI', score: [20, 0] };
    const again = find('target', [...past, recent, target({ score: [20, 0] })], true);
    expect(again).toContainEqual(
      expect.objectContaining({ stat: 'points_allowed', match: expect.anything(), since: 2025 })
    );
  });

  it('finds the last shutout by any team', () => {
    const other = (date: string): Played => ({
      ...years({ 2025: 20 })[0],
      id: `2026_02_KC_DEN`,
      date,
      home: 'DEN',
      away: 'KC',
      score: [0, 20],
    });
    const league = (date: string) =>
      find('target', [...years(quietYears), other(date), target({ score: [20, 0] })], true).find(
        ({ stat }) => stat === 'points_allowed'
      )?.league;
    expect(league('2026-09-20')).toEqual({ last: '2026_02_KC_DEN', count: 2 });
    // The order of two shutouts on one day is unknown.
    expect(league('2026-10-01')).toBeUndefined();
  });

  it('is off unless asked for, so older packets still replay', () => {
    const played = [...years({ ...quietYears, 2019: 45 }), target({ score: [40, 30] })];
    expect(kinds(find('target', played))).not.toContain('team-best');
  });

  it('puts a team best ahead of a short streak and behind a long one', () => {
    const run = (count: number) =>
      many(count, (n) => ({
        id: `2026_${String(n).padStart(2, '0')}_GB_CHI`,
        date: `2026-0${1 + Math.floor(n / 9)}-1${n % 9}`,
        home: 'CHI',
        away: 'GB',
        score: [10, 20],
      }));
    // Wins, so that only `run` counts toward the streak.
    const wins = years(quietYears).map((game) => ({
      ...game,
      score: [20, 10] as [number, number],
    }));
    const first = (count: number) =>
      find('target', [...wins, ...run(count), target({ score: [40, 30] })], true)
        .map(({ kind }) => kind)
        .filter((kind) => kind === 'team-best' || kind === 'losing-run-ended')[0];
    expect(first(7)).toBe('team-best');
    expect(first(8)).toBe('losing-run-ended');
  });
});

describe('findRareFacts in the playoffs', () => {
  const played = (id: string, date: string, type: string, score: [number, number] = [21, 20]) =>
    target({ id, date, type, score });
  const facts = (list: Played[], id = 'target') => find(id, [...ordinary(4), ...list], true);
  const milestones = (list: Played[]) => facts(list).map(({ milestone }) => milestone);

  it('leads with a first playoff win in years', () => {
    const list = [
      played('old', '2016-01-10', 'WC'),
      played('lost', '2022-01-10', 'WC', [10, 20]),
      played('target', '2026-01-10', 'WC'),
    ];
    const [first] = facts(list);
    expect(first).toMatchObject({
      kind: 'playoff-first',
      team: 'CHI',
      milestone: { kind: 'win', last: 2016 },
    });
    expect(first.comparison).toEqual([
      { gameId: 'lost', team: 'CHI', value: -10 },
      { gameId: 'old', team: 'CHI', value: 1 },
    ]);
  });

  it('says nothing when the last playoff win was recent or is older than the data', () => {
    const now = played('target', '2026-01-10', 'WC');
    expect(milestones([played('old', '2023-01-10', 'WC'), now])).not.toContainEqual(
      expect.objectContaining({ kind: 'win' })
    );
    expect(milestones([now])).not.toContainEqual(expect.objectContaining({ kind: 'win' }));
  });

  it('counts a lost conference title game as a trip to one', () => {
    const list = [
      played('lost', '2024-01-20', 'CON', [10, 20]),
      played('target', '2026-01-20', 'DIV'),
    ];
    expect(milestones(list)).not.toContainEqual(
      expect.objectContaining({ kind: 'conference-game' })
    );
  });

  it('uses the history from before the data for the Super Bowl', () => {
    const conference = played('target', '2026-01-25', 'CON');
    expect(milestones([conference])).toContainEqual({ kind: 'super-bowl', last: 1985 });
    expect(milestones([{ ...conference, home: 'DET' }])).toContainEqual({
      kind: 'super-bowl',
      last: null,
    });
  });

  it('always tells a Super Bowl title', () => {
    const list = [played('last', '2025-02-08', 'SB'), played('target', '2026-02-08', 'SB')];
    expect(milestones(list)).toContainEqual({ kind: 'title', last: 2025 });
  });

  it('counts playoff games in a streak that a playoff loss ends', () => {
    const wins = Array.from({ length: 6 }, (_, n) =>
      played(`w${n}`, `2025-11-1${n}`, n === 5 ? 'WC' : 'REG')
    );
    const fact = facts([...wins, played('target', '2025-12-10', 'DIV', [10, 20])]).find(
      ({ kind }) => kind === 'winning-run-ended'
    );
    expect(fact?.value).toBe(6);
    expect(fact).not.toHaveProperty('playoffs');
  });
});
