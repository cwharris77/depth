import { describe, expect, it } from 'vitest';
import { buildSeasonRosters, type BuildSeasonInput } from './build';
import { encodeRoster } from './encode';
import type { TeamSeasonRoster } from './model';
import committedOverlays from './overlays.json';

const TEAMS: Record<string, string> = { SEA: 'seahawks', DEN: 'broncos' };

function rosterRow(overrides: Record<string, string> = {}) {
  return {
    team: 'SEA',
    position: 'QB',
    depth_chart_position: overrides.position ?? 'QB',
    jersey_number: '3',
    full_name: 'Russell Wilson',
    height: '71',
    weight: '206',
    college: 'Wisconsin',
    gsis_id: 'g1',
    espn_id: '100',
    headshot_url: '',
    ...overrides,
  };
}

function build(overrides: Partial<BuildSeasonInput> = {}) {
  return buildSeasonRosters({
    season: 2013,
    rosterRows: [rosterRow()],
    statsRows: [],
    resolveTeamCode: (code) => TEAMS[code] ?? null,
    overlays: {},
    ...overrides,
  });
}

const src = <T>(value: T) => ({ value, provenance: 'source' as const });
const ovr = <T>(value: T) => ({ value, provenance: 'overlay' as const });
const ABSENT = { state: 'verified_absent' as const, provenance: 'overlay' as const };

const overlay = (entry: unknown, season = '2013') => ({
  [season]: { seahawks: { '100': entry } },
});

describe('buildSeasonRosters', () => {
  it('keys a team roster by ESPN id and omits unknown fields', () => {
    const { rosters } = build();
    expect(rosters).toEqual([
      {
        season: 2013,
        team_id: 'seahawks',
        players: {
          '100': {
            identity: {
              gsis_id: src('g1'),
              name: src('Russell Wilson'),
              number: src(3),
              college: src('Wisconsin'),
              height: src('71'),
              weight: src(206),
            },
            seats: [{ position: src('QB'), depth_rank: src(1), player_order: src(1) }],
          },
        },
      },
    ]);
  });

  it('merges each field overlay first, then prior, then new source', () => {
    const prior: TeamSeasonRoster = {
      season: 2013,
      team_id: 'seahawks',
      players: {
        '100': {
          identity: { name: src('Prior Name'), number: src(9), college: ABSENT },
          seats: [{ position: src('QB'), depth_rank: src(2) }],
        },
      },
    };
    const { rosters } = build({
      prior: [prior],
      overlays: overlay({
        identity: { name: ovr('Overlay Name'), weight: ABSENT },
        seats: { QB: { player_order: ovr(7) } },
      }),
    });
    const player = rosters[0].players['100'];
    expect(player.identity).toEqual({
      gsis_id: src('g1'),
      name: ovr('Overlay Name'),
      number: src(9),
      college: ABSENT,
      height: src('71'),
      weight: ABSENT,
    });
    expect(player.seats).toEqual([
      { position: src('QB'), depth_rank: src(2), player_order: ovr(7) },
    ]);
  });

  it('lets an overlay replace a prior verified absence', () => {
    const first = build({ overlays: overlay({ identity: { college: ABSENT } }) });
    const second = build({
      prior: first.rosters,
      overlays: overlay({ identity: { college: ovr('NC State') } }),
    });
    expect(second.rosters[0].players['100'].identity.college).toEqual(ovr('NC State'));
  });

  it('fills an unknown field from a later source but never a verified absence', () => {
    const first = build({
      rosterRows: [rosterRow({ college: '', weight: '' })],
      overlays: overlay({ identity: { weight: ABSENT } }),
    });
    expect(first.rosters[0].players['100'].identity).not.toHaveProperty('college');
    const second = build({ prior: first.rosters });
    expect(second.rosters[0].players['100'].identity.college).toEqual(src('Wisconsin'));
    expect(second.rosters[0].players['100'].identity.weight).toEqual(ABSENT);
  });

  it('keeps previously published players and teams that the source no longer lists', () => {
    const first = build();
    const second = build({ prior: first.rosters, rosterRows: [] });
    expect(second.rosters).toEqual(first.rosters);
  });

  it.each([1999, 2000])('marks the %i tackle and guard side verified absent', (season) => {
    const input = {
      season,
      rosterRows: [
        rosterRow({ position: 'T' }),
        rosterRow({ position: 'G', gsis_id: 'g2', espn_id: '200' }),
      ],
      depthChartPositions: new Map([
        ['seahawks|g1', 'LT' as const],
        ['seahawks|g2', 'RG' as const],
      ]),
    };
    const first = build(input);
    const second = build({ ...input, prior: first.rosters });
    for (const { rosters } of [first, second]) {
      expect(rosters[0].players['100'].seats).toEqual([
        { position: src('OT'), depth_rank: src(1), player_order: src(1), sided_position: ABSENT },
      ]);
      expect(rosters[0].players['200'].seats[0]).toMatchObject({
        position: src('G'),
        sided_position: ABSENT,
      });
    }
  });

  it('does not add a sided seat over a published verified-absent side', () => {
    const first = build({
      rosterRows: [rosterRow({ position: 'T' })],
      overlays: overlay({ seats: { OT: { sided_position: ABSENT } } }),
    });
    const second = build({
      rosterRows: [rosterRow({ position: 'T' })],
      depthChartPositions: new Map([['seahawks|g1', 'LT']]),
      prior: first.rosters,
    });
    expect(second.rosters[0].players['100'].seats.map((s) => s.position.value)).toEqual(['OT']);
  });

  it('preserves distinct seats for one athlete, sorted by position', () => {
    const { rosters, written, dropped } = build({
      rosterRows: [
        rosterRow({ position: 'WR' }),
        rosterRow({ position: 'CB' }),
        rosterRow({ position: 'CB' }),
      ],
    });
    expect(rosters[0].players['100'].seats.map((s) => s.position.value)).toEqual(['CB', 'WR']);
    expect(written).toBe(2);
    expect(dropped.map((d) => d.reason)).toEqual(['superseded_duplicate']);
  });

  it('prefers the roster CSV ESPN id, then the crosswalk, and drops the unresolved', () => {
    const { rosters, written, dropped, droppedByReason, input } = build({
      rosterRows: [
        rosterRow(),
        rosterRow({ gsis_id: 'g2', espn_id: '' }),
        rosterRow({ gsis_id: 'g3', espn_id: '' }),
        rosterRow({ gsis_id: '' }),
        rosterRow({ gsis_id: 'g4', team: 'ZZZ', espn_id: '' }),
        rosterRow(),
      ],
      crosswalk: new Map([
        ['g1', '999'],
        ['g2', '200'],
      ]),
    });
    expect(Object.keys(rosters[0].players)).toEqual(['100', '200']);
    expect(dropped).toContainEqual({ reason: 'unresolved_espn_id', key: 'g3' });
    expect(droppedByReason).toEqual({
      missing_gsis_id: 1,
      superseded_duplicate: 1,
      unknown_team: 1,
      unresolved_espn_id: 1,
    });
    expect(input).toBe(6);
    expect(written + dropped.length).toBe(input);
  });

  it('applies a roster CSV ESPN id to every row of the same athlete', () => {
    const { rosters } = build({
      rosterRows: [rosterRow({ position: 'WR' }), rosterRow({ position: 'CB', espn_id: '' })],
      crosswalk: new Map([['g1', '999']]),
    });
    expect(Object.keys(rosters[0].players)).toEqual(['100']);
    expect(rosters[0].players['100'].seats).toHaveLength(2);
  });

  it('rejects two GSIS ids sharing an ESPN id on one team', () => {
    expect(() => build({ rosterRows: [rosterRow(), rosterRow({ gsis_id: 'g2' })] })).toThrow(
      /ESPN id 100.*g1.*g2/
    );
  });

  it('rejects a GSIS id that disagrees with the published one', () => {
    const first = build();
    expect(() =>
      build({ prior: first.rosters, rosterRows: [rosterRow({ gsis_id: 'g2' })] })
    ).toThrow(/ESPN id 100/);
  });

  it('allows one ESPN id on two different teams', () => {
    const { rosters } = build({ rosterRows: [rosterRow(), rosterRow({ team: 'DEN' })] });
    expect(rosters.map((r) => r.team_id)).toEqual(['broncos', 'seahawks']);
  });

  it.each(['jersey_number', 'weight'])('rejects a fractional or nonfinite source %s', (column) => {
    for (const value of ['12.5', 'Infinity']) {
      expect(() => build({ rosterRows: [rosterRow({ [column]: value })] })).toThrow(column);
    }
  });

  it.each([
    ['a non-object file', []],
    ['a bad season key', { '13': {} }],
    ['a bad ESPN id key', { '2013': { seahawks: { abc: {} } } }],
    ['a bad team key', { '2013': { 'Sea Hawks': {} } }],
    ['an unknown section', overlay({ stats: {} })],
    ['an unknown identity field', overlay({ identity: { nickname: ovr('x') } })],
    ['an unknown seat field', overlay({ seats: { QB: { position: ovr('QB') } } })],
    ['an unknown seat position', overlay({ seats: { QBX: {} } })],
    ['a source provenance', overlay({ identity: { name: src('x') } })],
    ['an unknown state', overlay({ identity: { name: { state: 'gone', provenance: 'overlay' } } })],
    ['a null value', overlay({ identity: { name: { value: null, provenance: 'overlay' } } })],
    ['a value with a state', overlay({ identity: { name: { ...ovr('x'), ...ABSENT } } })],
    ['a wrong type', overlay({ identity: { name: ovr(4) } })],
    ['a fractional number', overlay({ identity: { number: ovr(1.5) } })],
    ['a fractional weight', overlay({ identity: { weight: ovr(200.5) } })],
    ['a nonfinite rank', overlay({ seats: { QB: { depth_rank: ovr(Infinity) } } })],
    ['a fractional order', overlay({ seats: { QB: { player_order: ovr(1.5) } } })],
    ['a mismatched side', overlay({ seats: { OT: { sided_position: ovr('LG') } } })],
    ['an unreferenced player', { '2013': { seahawks: { '555': {} } } }],
    ['an unreferenced team', { '2013': { broncos: { '100': {} } } }],
  ])('rejects an overlay with %s', (_label, overlays) => {
    expect(() => build({ overlays })).toThrow(/overlay/);
  });

  it('accepts an overlay for a player known only from a prior file', () => {
    const first = build();
    const { rosters } = build({
      prior: first.rosters,
      rosterRows: [],
      overlays: overlay({ identity: { name: ovr('Fixed') } }),
    });
    expect(rosters[0].players['100'].identity.name).toEqual(ovr('Fixed'));
  });

  it('ignores the player references of other seasons', () => {
    expect(() =>
      build({ overlays: { '2012': { seahawks: { '555': { identity: { name: ovr('x') } } } } } })
    ).not.toThrow();
  });

  it('accepts the committed overlay file', () => {
    expect(() => build({ season: 1999, overlays: committedOverlays })).not.toThrow();
  });

  it.each([
    ['another season', { season: 2012, team_id: 'seahawks', players: {} }],
    ['a null field', { season: 2013, team_id: 'seahawks', players: { '1': null } }],
    [
      'a fractional rank',
      {
        season: 2013,
        team_id: 'seahawks',
        players: { '1': { identity: {}, seats: [{ position: src('QB'), depth_rank: src(1.5) }] } },
      },
    ],
  ])('rejects a prior file with %s', (_label, prior) => {
    expect(() => build({ prior: [prior] })).toThrow(/prior/);
  });
});

describe('encodeRoster', () => {
  const rows = [
    rosterRow({ gsis_id: 'b', espn_id: '20', position: 'WR' }),
    rosterRow({ gsis_id: 'a', espn_id: '3', position: 'WR' }),
    rosterRow({ gsis_id: 'a', espn_id: '3', position: 'CB' }),
    rosterRow({ gsis_id: 'c', espn_id: '100', team: 'DEN' }),
  ];
  const encodeAll = (rosterRows: Record<string, string>[]) =>
    build({ rosterRows }).rosters.map(encodeRoster).join('');

  it('is byte-identical across input orders and repeated runs', () => {
    const expected = encodeAll(rows);
    expect(encodeAll(rows)).toBe(expected);
    expect(encodeAll([...rows].reverse())).toBe(expected);
    expect(encodeAll([rows[2], rows[0], rows[3], rows[1]])).toBe(expected);
  });

  it('is stable through a publish and re-read cycle', () => {
    const first = build({ rosterRows: rows });
    const prior = first.rosters.map((r) => JSON.parse(encodeRoster(r)));
    const second = build({ rosterRows: rows, prior });
    expect(second.rosters.map(encodeRoster)).toEqual(first.rosters.map(encodeRoster));
  });

  it('sorts keys and seats recursively, omits unknowns and ends with one newline', () => {
    const roster: TeamSeasonRoster = {
      team_id: 'seahawks',
      season: 2013,
      players: {
        '1': {
          seats: [
            { position: src('WR'), depth_rank: src(2) },
            { player_order: src(1), position: src('CB'), depth_rank: undefined },
          ],
          identity: { number: src(1), name: src('A') },
        },
      },
    };
    expect(encodeRoster(roster)).toBe(
      '{"players":{"1":{"identity":{"name":{"provenance":"source","value":"A"},' +
        '"number":{"provenance":"source","value":1}},"seats":[' +
        '{"player_order":{"provenance":"source","value":1},' +
        '"position":{"provenance":"source","value":"CB"}},' +
        '{"depth_rank":{"provenance":"source","value":2},' +
        '"position":{"provenance":"source","value":"WR"}}]}},' +
        '"season":2013,"team_id":"seahawks"}\n'
    );
  });

  it('refuses to emit null', () => {
    const roster = build().rosters[0];
    roster.players['100'].identity.name = { value: null as never, provenance: 'source' };
    expect(() => encodeRoster(roster)).toThrow(/null/);
  });
});
