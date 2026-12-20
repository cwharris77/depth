import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import type { RareFact, RareKind } from './rare-facts';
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

describe('headline', () => {
  it.each<[RareFact, string]>([
    [fact('winner-turnovers', 5), 'The Bears turned it over 5 times and still won'],
    [fact('winner-turnover-margin', 4), 'The Bears won with 4 more turnovers than the Buccaneers'],
    [fact('winner-sacks-taken', 8), 'The Bears won while taking 8 sacks'],
    [fact('winner-fewest-yards', 168), 'The Bears won with only 168 yards'],
    [fact('loser-most-yards', 549), 'The Bears gained 549 yards and still lost'],
    [fact('loser-most-rushing-yards', 246), 'The Bears ran for 246 yards and still lost'],
    [fact('losing-run-ended', 7), "The Bears' 7-game regular-season losing streak is over"],
    [fact('winning-run-ended', 7), "The Bears' 7-game regular-season winning streak is over"],
    [
      fact('opponent-run-ended', 6),
      'The Bears beat the Buccaneers after 6 straight regular-season losses to them',
    ],
    [fact('first-start-win', 1, { player: 'Case Keenum' }), 'Case Keenum wins first NFL start'],
  ])('carries the number for %o', (rare, expected) => {
    expect(headline(rare, packet)).toBe(expected);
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
      "The Bears' win ended a regular-season losing streak of 7 games that began in week 12 of 2025."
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
