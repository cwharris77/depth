import { describe, expect, it } from 'vitest';
import { toRosterHistoryRows } from './roster-history';

const RESOLVE = (code: string) => (code === 'SEA' ? 'seahawks' : null);

function rosterRow(overrides: Partial<Record<string, string>> = {}) {
  const position = overrides.position ?? 'QB';
  return {
    season: '2013',
    team: 'SEA',
    position,
    depth_chart_position: position,
    jersey_number: '3',
    status: 'ACT',
    full_name: 'Russell Wilson',
    birth_date: '1988-11-29',
    height: '71',
    weight: '206',
    college: 'Wisconsin',
    gsis_id: '00-0029263',
    espn_id: '14881',
    headshot_url: 'https://example.com/wilson.png',
    years_exp: '2',
    ...overrides,
  };
}

describe('toRosterHistoryRows', () => {
  it('joins a roster row to its usage stats and ranks QB1', () => {
    const { rows, dropped } = toRosterHistoryRows(
      2013,
      [rosterRow()],
      [{ player_id: '00-0029263', attempts: '407' }],
      RESOLVE
    );
    expect(dropped).toEqual([]);
    expect(rows).toEqual([
      {
        season: 2013,
        team_id: 'seahawks',
        gsis_id: '00-0029263',
        espn_id: '14881',
        name: 'Russell Wilson',
        number: 3,
        position: 'QB',
        college: 'Wisconsin',
        height: '71',
        weight: 206,
        headshot_url: 'https://example.com/wilson.png',
        depth_rank: 1,
        player_order: 1,
        roles: null,
      },
    ]);
  });

  it('ranks a position group by usage beyond third string', () => {
    const rosterRows = [
      rosterRow({ gsis_id: 'wr1', full_name: 'Starter', jersey_number: '10', position: 'WR' }),
      rosterRow({ gsis_id: 'wr2', full_name: 'Backup', jersey_number: '11', position: 'WR' }),
      rosterRow({ gsis_id: 'wr3', full_name: 'Third', jersey_number: '12', position: 'WR' }),
      rosterRow({ gsis_id: 'wr4', full_name: 'Fourth', jersey_number: '13', position: 'WR' }),
    ];
    const statsRows = [
      { player_id: 'wr1', targets: '150' },
      { player_id: 'wr2', targets: '90' },
      { player_id: 'wr3', targets: '40' },
      { player_id: 'wr4', targets: '5' },
    ];
    const { rows } = toRosterHistoryRows(2013, rosterRows, statsRows, RESOLVE);
    const byId = new Map(rows.map((r) => [r.gsis_id, r]));
    expect(byId.get('wr1')).toMatchObject({ depth_rank: 1, player_order: 1 });
    expect(byId.get('wr2')).toMatchObject({ depth_rank: 2, player_order: 2 });
    expect(byId.get('wr3')).toMatchObject({ depth_rank: 3, player_order: 3 });
    expect(byId.get('wr4')).toMatchObject({ depth_rank: 4, player_order: 4 });
  });

  it('drops a row with no gsis_id, name, team match or mapped position, with a reason', () => {
    const rosterRows = [
      rosterRow({ gsis_id: '' }),
      rosterRow({ gsis_id: 'x', team: 'ZZZ' }),
      rosterRow({ gsis_id: 'y', position: 'QBX', depth_chart_position: '' }),
      rosterRow({ gsis_id: 'z', full_name: '' }),
    ];
    const { rows, dropped } = toRosterHistoryRows(2013, rosterRows, [], RESOLVE);
    expect(rows).toEqual([]);
    expect(dropped).toEqual([
      { reason: 'missing_gsis_id', key: 'row:0' },
      { reason: 'unknown_team', key: 'x', value: 'ZZZ' },
      { reason: 'unmapped_position', key: 'y', value: 'QBX' },
      { reason: 'missing_name', key: 'z' },
    ]);
  });

  it('collapses a mid-season trade to one row for the PK team, keeping the last occurrence', () => {
    const rosterRows = [
      rosterRow({ gsis_id: 'p1', full_name: 'Traded Player', number: '99' }),
      rosterRow({ gsis_id: 'p1', full_name: 'Traded Player', jersey_number: '12' }),
    ];
    const { rows, dropped } = toRosterHistoryRows(2013, rosterRows, [], RESOLVE);
    expect(rows).toHaveLength(1);
    expect(rows[0].number).toBe(12);
    expect(dropped).toEqual([{ reason: 'superseded_duplicate', key: 'p1' }]);
  });

  it('uses a depth-chart side over a generic roster position', () => {
    const { rows } = toRosterHistoryRows(
      2025,
      [
        rosterRow({
          gsis_id: '00-0037821',
          full_name: 'Charles Cross',
          position: 'T',
          jersey_number: '67',
        }),
      ],
      [],
      RESOLVE,
      new Map(),
      new Map([['seahawks|00-0037821', 'LT']])
    );
    expect(rows[0].position).toBe('LT');
  });

  it('keeps a generic tackle and guard when no depth-chart row exists', () => {
    const { rows, dropped } = toRosterHistoryRows(
      2000,
      [
        rosterRow({ gsis_id: 't1', full_name: 'Unknown Tackle', position: 'T' }),
        rosterRow({ gsis_id: 'g1', full_name: 'Unknown Guard', position: 'G' }),
      ],
      [],
      RESOLVE
    );
    expect(rows.map((r) => r.position).sort()).toEqual(['G', 'OT']);
    expect(dropped).toEqual([]);
  });

  it('degrades a missing usage row to zero score without throwing', () => {
    const { rows } = toRosterHistoryRows(2013, [rosterRow({ gsis_id: 'no-stats' })], [], RESOLVE);
    expect(rows).toHaveLength(1);
    expect(rows[0].depth_rank).toBe(1);
  });

  it('fills a null roster espn_id from the crosswalk', () => {
    const { rows } = toRosterHistoryRows(
      2013,
      [rosterRow({ espn_id: '' })],
      [],
      RESOLVE,
      new Map([['00-0029263', '14881']])
    );
    expect(rows[0].espn_id).toBe('14881');
  });

  it('keeps the roster CSV espn_id over a crosswalk value', () => {
    const { rows } = toRosterHistoryRows(
      2013,
      [rosterRow({ espn_id: '14881' })],
      [],
      RESOLVE,
      new Map([['00-0029263', '99999']])
    );
    expect(rows[0].espn_id).toBe('14881');
  });

  it('leaves espn_id null when neither the roster CSV nor the crosswalk has one', () => {
    const { rows } = toRosterHistoryRows(
      2013,
      [rosterRow({ espn_id: '' })],
      [],
      RESOLVE,
      new Map()
    );
    expect(rows[0].espn_id).toBeNull();
  });

  it('writes the roles a player held and null for a player with none', () => {
    const { rows } = toRosterHistoryRows(
      2022,
      [
        rosterRow({ gsis_id: 'slot', full_name: 'Slot Corner', position: 'CB' }),
        rosterRow({ gsis_id: 'qb', full_name: 'Quarterback', position: 'QB' }),
      ],
      [],
      RESOLVE,
      new Map(),
      new Map(),
      new Map([['seahawks|slot', { nb: 1, pr: 2 }]])
    );

    const byId = Object.fromEntries(rows.map((r) => [r.gsis_id, r]));
    expect(byId.slot.position).toBe('CB');
    expect(byId.slot.roles).toEqual({ nb: 1, pr: 2 });
    expect(byId.qb.roles).toBeNull();
  });
});

describe('toRosterHistoryRows with a seat per position', () => {
  const rosterRows = [
    rosterRow({ position: 'WR', espn_id: '' }),
    rosterRow({ position: 'CB', espn_id: '14881', jersey_number: '12' }),
    rosterRow({ position: 'CB', espn_id: '', jersey_number: '12' }),
  ];

  it('keeps one row per position, sharing the last identity and the CSV espn_id', () => {
    const { rows, dropped } = toRosterHistoryRows(
      2013,
      rosterRows,
      [],
      RESOLVE,
      new Map([['00-0029263', '99999']]),
      new Map(),
      new Map(),
      { seatPerPosition: true }
    );
    expect(rows.map((r) => [r.position, r.number, r.espn_id])).toEqual([
      ['CB', 12, '14881'],
      ['WR', 12, '14881'],
    ]);
    expect(dropped).toEqual([{ reason: 'superseded_duplicate', key: '00-0029263' }]);
  });

  it('breaks usage and number ties by gsis_id regardless of input order', () => {
    const tied = [rosterRow({ gsis_id: 'b' }), rosterRow({ gsis_id: 'a' })];
    for (const input of [tied, [...tied].reverse()]) {
      const { rows } = toRosterHistoryRows(
        2013,
        input,
        [],
        RESOLVE,
        new Map(),
        new Map(),
        new Map(),
        { seatPerPosition: true }
      );
      expect(rows.map((r) => [r.gsis_id, r.depth_rank])).toEqual([
        ['a', 1],
        ['b', 2],
      ]);
    }
  });
});
