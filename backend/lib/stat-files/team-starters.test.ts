import { describe, expect, it } from 'vitest';
import { StarterAccumulator, STARTER_PBP_COLUMNS } from './team-starters';

const crosswalk = new Map([['00-qb1', '1']]);
const quarterbacks = new Set(['00-qb1', '00-qb2', '00-rookie']);
const play = (overrides: Record<string, string> = {}): Record<string, string> => ({
  game_id: '2026_01_NE_SEA',
  season_type: 'REG',
  week: '1',
  posteam: 'SEA',
  order_sequence: '10',
  qb_dropback: '1',
  qb_scramble: '0',
  passer_player_id: '00-qb1',
  passer_player_name: 'S.Darnold',
  rusher_player_id: '',
  rusher_player_name: '',
  ...overrides,
});

function starters(records: Record<string, string>[]) {
  const acc = new StarterAccumulator({
    crosswalk,
    quarterbacks,
    resolveTeam: (code) => code.toLowerCase(),
  });
  records.forEach((record) => acc.addRow(record));
  return acc.finish();
}

describe('StarterAccumulator', () => {
  it('takes the passer on the first dropback in game order', () => {
    const rows = starters([
      play({ order_sequence: '5', qb_dropback: '0', passer_player_id: '' }),
      play({ order_sequence: '40', passer_player_id: '00-qb2', passer_player_name: 'D.Lock' }),
      play({ order_sequence: '20' }),
    ]);
    expect(rows).toEqual([{ name: 'S.Darnold', player_id: '1', team: 'sea', week: 1 }]);
  });

  it('counts a scramble as the first dropback, using the rusher', () => {
    const rows = starters([
      play({
        qb_scramble: '1',
        passer_player_id: 'NA',
        passer_player_name: 'NA',
        rusher_player_id: '00-qb1',
        rusher_player_name: 'S.Darnold',
      }),
      play({ order_sequence: '30', passer_player_id: '00-qb2' }),
    ]);
    expect(rows.map((row) => row.player_id)).toEqual(['1']);
  });

  it('skips a trick-play pass by a non-quarterback', () => {
    const rows = starters([
      play({ order_sequence: '1', passer_player_id: '00-rb', passer_player_name: 'D.Henry' }),
      play({ order_sequence: '20' }),
    ]);
    expect(rows.map((row) => row.player_id)).toEqual(['1']);
  });

  it('keeps an unmatched starter under its source id', () => {
    const rows = starters([play({ passer_player_id: '00-rookie' })]);
    expect(rows[0].player_id).toBe('gsis:00-rookie');
  });

  it('skips postseason games and dropbacks with no passer', () => {
    const rows = starters([
      play({ order_sequence: '1', passer_player_id: 'NA' }),
      play({ order_sequence: '2' }),
      play({ game_id: '2026_19_NE_SEA', season_type: 'POST', week: '19' }),
    ]);
    expect(rows.map((row) => [row.week, row.player_id])).toEqual([[1, '1']]);
  });

  it('names the columns it reads', () => {
    expect(STARTER_PBP_COLUMNS).toContain('passer_player_id');
  });
});
