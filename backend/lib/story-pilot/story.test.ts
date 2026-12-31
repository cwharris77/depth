import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import type { RareFact, RareKind, TeamStat } from './rare-facts';
import { card, factText, headline } from './story';

const packet = {
  gameId: '2026_09_TB_CHI',
  season: 2026,
  week: 9,
  home: 'CHI',
  away: 'TB',
  score: { TB: 20, CHI: 21 },
  claims: [
    {
      id: 'starting_qb:CHI',
      team: 'CHI',
      value: 'Case Keenum',
      status: 'ok',
      comparator: {
        gameIds: ['2026_07_CHI_GB', '2026_08_MIN_CHI'],
        values: ['Caleb Williams', 'Caleb Williams'],
      },
    },
  ],
} as unknown as Packet;

const fact = (kind: RareKind, value: number, extra: Partial<RareFact> = {}): RareFact => ({
  kind,
  team: 'CHI',
  value,
  since: 2015,
  comparison: [],
  ...extra,
});
const matches = (...values: number[]) =>
  values.map((value, n) => ({ gameId: `20${25 - n}_03_SEA_GB`, team: 'GB', value }));
const run = (margin: number) =>
  Array.from({ length: 7 }, (_, n) => ({
    gameId: `2025_${String(18 - n).padStart(2, '0')}_CHI_MIN`,
    team: 'CHI',
    value: margin,
  }));

const thisSeason = Array.from({ length: 7 }, (_, n) => ({
  gameId: `2026_0${8 - n}_CHI_MIN`,
  team: 'CHI',
  value: 3,
}));

describe('headline', () => {
  it.each<[RareFact, string[]]>([
    [
      fact('winner-turnovers', 5),
      [
        'Bears turn it over 5 times and still beat the Buccaneers',
        'Bears beat the Buccaneers despite 5 turnovers',
      ],
    ],
    [
      fact('winner-turnover-margin', 4),
      [
        'Bears win with 4 more turnovers than the Buccaneers',
        'Bears beat the Buccaneers despite turning it over 4 more times',
      ],
    ],
    [
      fact('winner-sacks-taken', 8),
      [
        'Bears take 8 sacks and still beat the Buccaneers',
        'Bears beat the Buccaneers despite taking 8 sacks',
      ],
    ],
    [
      fact('winner-fewest-yards', 168),
      [
        'Bears beat the Buccaneers with only 168 yards',
        'Bears gain just 168 yards and still beat the Buccaneers',
      ],
    ],
    [
      fact('loser-most-yards', 549),
      [
        'Bears lose to the Buccaneers despite 549 yards of total offense',
        'Bears gain 549 yards and still lose to the Buccaneers',
      ],
    ],
    [
      fact('loser-most-rushing-yards', 246),
      [
        'Bears run for 246 yards and still lose to the Buccaneers',
        'Bears lose to the Buccaneers despite 246 rushing yards',
      ],
    ],
    [
      fact('losing-run-ended', 7, { comparison: thisSeason }),
      [
        'Bears win at home to end their 7-game losing streak',
        'Bears beat the Buccaneers for their first win in 8 games',
      ],
    ],
    [
      fact('winning-run-ended', 7, { comparison: thisSeason }),
      [
        "Buccaneers end the Bears' 7-game winning streak",
        "Bears' 7-game winning streak ends with a loss to the Buccaneers",
        'Buccaneers hand the Bears their first loss in 8 games',
      ],
    ],
    [
      fact('opponent-run-ended', 6, { comparison: run(-3).slice(1) }),
      [
        'Bears beat the Buccaneers for the first time in 7 regular-season meetings',
        'Bears end a run of 6 straight regular-season losses to the Buccaneers',
      ],
    ],
    [
      fact('first-start-win', 1, { player: 'Case Keenum' }),
      ['Case Keenum wins first NFL start', 'Case Keenum beats the Buccaneers in first NFL start'],
    ],
  ])('varies the wording of %o', (rare, expected) => {
    expect(expected.map((_, variant) => headline(rare, packet, variant))).toEqual(expected);
    expect(headline(rare, packet, expected.length)).toBe(expected[0]);
  });

  it('says regular-season when a streak could have a playoff game inside it', () => {
    const rare = fact('losing-run-ended', 7, { comparison: run(-3) });
    expect(headline(rare, packet, 0)).toBe(
      'Bears win at home to end their 7-game regular-season losing streak'
    );
    expect(headline(rare, packet, 1)).toBe(
      'Bears beat the Buccaneers for their first win in 8 regular-season games'
    );
  });

  it('makes no claim about the wait when a tie came before the streak', () => {
    const rare = fact('losing-run-ended', 7, { comparison: thisSeason, longer: true });
    expect(headline(rare, packet, 1)).toBe(headline(rare, packet, 0));
    expect(factText(rare, packet)).not.toContain('first win');
    const meetings = fact('opponent-run-ended', 6, { comparison: thisSeason, longer: true });
    expect(headline(meetings, packet, 0)).toContain('end a run of 6 straight');
    expect(factText(meetings, packet)).not.toContain('first win');
  });

  it('says regular-season when a playoff game came just before the streak', () => {
    const rare = fact('losing-run-ended', 7, { comparison: thisSeason, playoffs: true });
    expect(headline(rare, packet, 1)).toContain('first win in 8 regular-season games');
  });

  it('does not call a neutral site home or road', () => {
    const rare = fact('losing-run-ended', 7, { comparison: thisSeason });
    expect(headline(rare, { ...packet, neutral: true }, 0)).toBe(
      'Bears win to end their 7-game losing streak'
    );
    expect(headline({ ...rare, team: 'TB' }, packet, 0)).toContain('win on the road');
  });
});

describe('factText', () => {
  it('counts games, not teams, when others match the extreme', () => {
    expect(factText(fact('winner-turnovers', 5, { comparison: matches(6, 5, 5) }), packet)).toBe(
      'The Bears won with 5 turnovers. Teams have won a regular-season game with 5 or more turnovers only 4 times since 2015, counting this one.'
    );
  });

  it('says so when nothing earlier matches', () => {
    expect(factText(fact('winner-fewest-yards', 90), packet)).toBe(
      'The Bears won with 90 net yards. No other team has won a regular-season game with 90 or fewer net yards since 2015.'
    );
  });

  it('says when a streak began', () => {
    const text = factText(fact('losing-run-ended', 7, { comparison: run(-3) }), packet);
    expect(text).toBe(
      "The Bears' win ended a regular-season losing streak of 7 games that began in week 12 of 2025. It was their first win in 8 regular-season games."
    );
  });

  it('counts meetings when a run against one opponent ends', () => {
    const text = factText(fact('opponent-run-ended', 6, { comparison: run(-3).slice(1) }), packet);
    expect(text).toContain(
      'It was their first win over the Buccaneers in 7 regular-season meetings.'
    );
  });

  it('describes a first start', () => {
    expect(factText(fact('first-start-win', 1, { player: 'Case Keenum' }), packet)).toBe(
      'This was the first NFL start for Case Keenum, and the Bears won.'
    );
  });
});

describe('card', () => {
  it('ranks this game among the closest matches', () => {
    const rare = fact('winner-turnovers', 5, { comparison: matches(5, 6, 5, 7, 5, 5) });
    const { kind, title, rows } = card(rare, packet);
    expect(kind).toBe('ranked');
    expect(title).toBe('Most turnovers in a regular-season win since 2015');
    expect(rows.map(({ value }) => value)).toEqual(['7', '6', '5', '5', '5']);
    expect(rows.filter(({ highlight }) => highlight)).toEqual([
      { label: 'CHI, week 9, 2026', value: '5', highlight: true },
    ]);
  });

  it('keeps this game on the card when it ranks below the cut', () => {
    const rare = fact('winner-turnovers', 5, { comparison: matches(6, 6, 6, 6, 6, 6) });
    expect(card(rare, packet).rows[4]).toMatchObject({ value: '5', highlight: true });
  });

  it('ranks fewest yards from the lowest', () => {
    const rare = fact('winner-fewest-yards', 168, { comparison: matches(160, 150) });
    expect(card(rare, packet).rows.map(({ value }) => value)).toEqual(['150', '160', '168']);
  });

  it('shows the end of a streak as a game log', () => {
    const { kind, rows } = card(fact('losing-run-ended', 7, { comparison: run(-3) }), packet);
    expect(kind).toBe('game-log');
    expect(rows).toHaveLength(6);
    expect(rows[4]).toEqual({ label: 'Week 18, 2025 vs MIN', value: 'Lost by 3' });
    expect(rows[5]).toEqual({ label: 'Week 9, 2026 vs TB', value: 'Won by 1', highlight: true });
  });

  it('lists the season starters for a first start', () => {
    const { rows } = card(fact('first-start-win', 1, { player: 'Case Keenum' }), packet);
    expect(rows).toEqual([
      { label: 'Week 7, 2026 vs GB', value: 'Caleb Williams' },
      { label: 'Week 8, 2026 vs MIN', value: 'Caleb Williams' },
      { label: 'Week 9, 2026 vs TB', value: 'Case Keenum', highlight: true },
    ]);
  });
});

describe('team bests', () => {
  const last = { gameId: '2018_03_CHI_MIN', team: 'CHI', value: 55 };
  const best = (stat: TeamStat, value: number, extra: Partial<RareFact> = {}) =>
    fact('team-best', value, { stat, since: 2018, match: last, comparison: [last], ...extra });
  const wordings = (rare: RareFact, from = packet) => [0, 1].map((n) => headline(rare, from, n));

  it.each<[TeamStat, number, string[]]>([
    [
      'points',
      52,
      [
        'Bears beat the Buccaneers with 52 points, their most since 2018',
        'Bears put up 52 points on the Buccaneers, their most since 2018',
      ],
    ],
    [
      'sacks',
      9,
      [
        'Bears beat the Buccaneers with 9 sacks, their most since 2018',
        'Bears sack the Buccaneers 9 times, their most since 2018',
      ],
    ],
    [
      'yards_allowed',
      168,
      [
        'Bears hold the Buccaneers to 168 yards, the fewest they have allowed since 2018',
        'Bears beat the Buccaneers and allow just 168 yards, their fewest since 2018',
      ],
    ],
    [
      'margin',
      35,
      [
        'Bears beat the Buccaneers by 35, their biggest win since 2018',
        'Bears win by 35 over the Buccaneers, their biggest win since 2018',
      ],
    ],
    ['points_allowed', 0, ["Bears shut out the Buccaneers, the Bears' first shutout since 2018"]],
  ])('words %s', (stat, value, expected) => {
    expect(expected.map((_, n) => headline(best(stat, value), packet, n))).toEqual(expected);
  });

  it('does not say a losing team won', () => {
    const lost = { ...packet, score: { TB: 60, CHI: 52 } };
    const text = 'Bears lose to the Buccaneers despite 52 points, their most since 2018';
    expect(wordings(best('points', 52), lost)).toEqual([text, text]);
  });

  it('counts a repeat shutout in one season without a year', () => {
    const recent = { gameId: '2026_04_CHI_MIN', team: 'CHI', value: 0 };
    const rare = best('points_allowed', 0, { since: 2026, match: recent, comparison: [recent] });
    expect(headline(rare, packet)).toBe('Bears shut out the Buccaneers');
  });

  it('states the fact with the game it last happened in', () => {
    expect(factText(best('points', 52), packet)).toBe(
      "The Bears' 52 points were their most in a game since week 3 of 2018, when they had 55. That counts playoff games."
    );
    expect(factText(best('points_allowed', 0), packet)).toBe(
      'The Bears shut out the Buccaneers. It was their first shutout since week 3 of 2018. That counts playoff games.'
    );
  });

  it('claims only what the data covers when nothing matches', () => {
    const rare = best('rushing_yards', 324, { since: 2015, match: undefined });
    expect(factText(rare, packet)).toBe(
      "The Bears' 324 rushing yards were their most in a game in more than 10 years. That counts playoff games."
    );
    expect(headline(rare, packet)).toBe(
      'Bears beat the Buccaneers with 324 rushing yards, their most in more than 10 years'
    );
  });

  it('says how long the league went without a shutout', () => {
    const rare = (gameId: string, count: number) =>
      best('points_allowed', 0, { league: { last: gameId, count } });
    const old = rare('2026_02_GB_MIN', 2);
    expect(headline(old, packet, 1)).toBe(
      "Bears shut out the Buccaneers in the league's first shutout since week 2"
    );
    expect(factText(old, packet)).toContain(
      "It was the league's first shutout since week 2 of 2026, and number 2 in the league this season."
    );
    expect(headline(rare('2025_15_GB_MIN', 1), packet, 1)).toContain('since last season');
    // A week or two without one is not worth a headline.
    expect(headline(rare('2026_07_GB_MIN', 5), packet, 1)).toBe(headline(old, packet, 0));
  });

  it('ranks the card, with fewest first for a defense', () => {
    const others = [170, 200].map((value, n) => ({
      gameId: `202${n}_03_CHI_MIN`,
      team: 'CHI',
      value,
    }));
    const { title, rows } = card(best('yards_allowed', 168, { comparison: others }), packet);
    expect(title).toMatch(/^Bears, fewest yards allowed since week \d+ of 2018$/);
    expect(rows.map(({ value }) => value)).toEqual(['168', '170', '200']);
    expect(rows[0]).toEqual({ label: 'Week 9, 2026 vs TB', value: '168', highlight: true });
  });
});

describe('team best cards', () => {
  it('names the matched week, since higher games may have come earlier that season', () => {
    const match = { gameId: '2021_13_CHI_GB', team: 'CHI', value: 41 };
    const rare = fact('team-best', 41, { stat: 'points', since: 2021, match, comparison: [match] });
    expect(card(rare, packet).title).toBe('Bears, most points since week 13 of 2021');
  });

  it('names the opponent of a relocated team', () => {
    const match = { gameId: '2010_08_SEA_OAK', team: 'LV', value: 33 };
    const raiders = { ...packet, home: 'LV', score: { TB: 20, LV: 41 } } as Packet;
    const rare = fact('team-best', 41, {
      team: 'LV',
      stat: 'points',
      since: 2010,
      match,
      comparison: [match],
    });
    expect(card(rare, raiders).rows.map(({ label }) => label)).toContain('Week 8, 2010 vs SEA');
  });
});

describe('playoff games', () => {
  const playoff = { ...packet, gameId: '2026_22_TB_CHI', week: 22, seasonType: 'SB' } as Packet;
  const first = (milestone: RareFact['milestone']) => fact('playoff-first', 1, { milestone });

  it.each<[RareFact['milestone'], string]>([
    [{ kind: 'title', last: 1985 }, 'their first Super Bowl title since the 1985 season'],
    [{ kind: 'title', last: 2025 }, 'their second Super Bowl title in two seasons'],
    [{ kind: 'title', last: null }, 'the first Super Bowl title in team history'],
  ])('words a title %o', (milestone, words) => {
    expect(factText(first(milestone), playoff)).toBe(
      `The Bears beat the Buccaneers in Super Bowl LXI for ${words}.`
    );
  });

  it('names the conference a team is in', () => {
    expect(factText(first({ kind: 'conference-game', last: 2010 }), playoff)).toBe(
      'The Bears beat the Buccaneers for their first trip to the NFC championship game since the 2010 season.'
    );
  });

  it('does not call a streak or a stat regular-season', () => {
    const streak = factText(fact('losing-run-ended', 7, { comparison: run(-3) }), playoff);
    expect(streak).toBe(
      "The Bears' win ended a losing streak of 7 games that began in week 12 of 2025. It was their first win in 8 games."
    );
    const wins = [{ gameId: '2026_19_CHI_MIN', team: 'CHI', value: 3 }, ...thisSeason];
    expect(factText(fact('winning-run-ended', 8, { comparison: wins }), playoff)).toBe(
      "The Bears' loss ended a winning streak of 8 games that began in week 2. It was their first loss in 9 games. That counts playoff games."
    );
    const rare = fact('winner-turnovers', 5, { comparison: matches(5) });
    expect(factText(rare, playoff)).toContain('won a game with 5 or more turnovers only 2 times');
    expect(factText(rare, playoff)).toContain('counting playoff games');
    expect(card(rare, playoff).title).toBe('Most turnovers in a win since the 2015 season');
  });

  it('labels playoff games by round', () => {
    const comparison = [{ gameId: '2020_18_CHI_NO', team: 'CHI', value: -12 }];
    const rare = fact('playoff-first', 1, { comparison, milestone: { kind: 'title', last: 1985 } });
    expect(card(rare, playoff)).toEqual({
      title: 'Bears, last 2 playoff games',
      kind: 'game-log',
      rows: [
        { label: 'Wild card, 2020 vs NO', value: 'Lost by 12' },
        { label: 'Super Bowl, 2026 vs TB', value: 'Won by 1', highlight: true },
      ],
    });
  });
});
