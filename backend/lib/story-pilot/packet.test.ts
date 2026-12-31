import { describe, expect, it } from 'vitest';

import { buildPacket, latestPacket, type Packet, type PacketInput } from './packet';
import type { RareFact } from './rare-facts';

const game = (id: string, gameday: string, home: string, away: string, extra = {}) => ({
  game_id: id,
  season: '2026',
  game_type: 'REG',
  week: '1',
  gameday,
  home_team: home,
  away_team: away,
  home_score: '20',
  away_score: '17',
  home_qb_name: `${home} QB`,
  away_qb_name: `${away} QB`,
  ...extra,
});

const week = (gameId: string, team: string, interceptions: string, fumblesLost: string) => ({
  game_id: gameId,
  team,
  passing_interceptions: interceptions,
  fumbles_lost_total: fumblesLost,
  passing_epa: '',
});

function input(overrides: Partial<PacketInput> = {}): PacketInput {
  return {
    gameId: 'g2',
    games: [
      game('g1', '2026-09-13', 'SEA', 'ARI', { home_qb_name: 'Starter' }),
      game('g2', '2026-09-20', 'SEA', 'SF', { home_qb_name: 'Backup' }),
      game('g3', '2026-09-27', 'SEA', 'LA'),
    ],
    teamWeeks: [
      week('g1', 'SEA', '1', '0'),
      week('g2', 'SEA', '2', '2'),
      week('g2', 'SF', '1', '2'),
      week('g3', 'SEA', '5', '5'),
    ],
    boxScoreTurnovers: { SEA: 4, SF: 3 },
    sources: [{ url: 'games.csv', sha256: 'a', fetchedAt: '2026-12-19T00:00:00Z' }],
    ...overrides,
  };
}

const claim = (packet: ReturnType<typeof buildPacket>, id: string) =>
  packet.claims.find((c) => c.id === id);

describe('buildPacket', () => {
  it('counts turnovers as interceptions plus all lost fumbles', () => {
    expect(claim(buildPacket(input()), 'turnovers:SF')).toMatchObject({ value: 3, status: 'ok' });
  });

  it('holds a turnover claim that disagrees with the box score', () => {
    const packet = buildPacket(input({ boxScoreTurnovers: { SEA: 4, SF: 2 } }));
    expect(claim(packet, 'turnovers:SF')).toMatchObject({ status: 'held' });
  });

  it('holds a turnover claim when a count is missing', () => {
    const teamWeeks = [week('g2', 'SEA', '2', ''), week('g2', 'SF', '1', '2')];
    const packet = buildPacket(input({ teamWeeks }));
    expect(claim(packet, 'turnovers:SEA')).toMatchObject({ value: null, status: 'held' });
    expect(packet.missing).toContain('SEA fumbles_lost_total g2');
  });

  it('compares only against games played before this one', () => {
    expect(claim(buildPacket(input()), 'turnovers:SEA')?.comparator).toEqual({
      gameIds: ['g1'],
      values: [1],
    });
  });

  it('compares a playoff game with the whole season', () => {
    const { games, ...rest } = input();
    const playoffs = games.map((row) => (row.game_id === 'g2' ? { ...row, game_type: 'WC' } : row));
    const packet = buildPacket({ ...rest, games: playoffs });
    expect(claim(packet, 'turnovers:SEA')?.comparator?.gameIds).toEqual(['g1']);
  });

  it('records the starting quarterback and earlier starters', () => {
    expect(claim(buildPacket(input()), 'starting_qb:SEA')).toMatchObject({
      value: 'Backup',
      comparator: { gameIds: ['g1'], values: ['Starter'] },
    });
  });

  it('keeps blank source values as null', () => {
    expect(buildPacket(input()).teamRows.SEA.passing_epa).toBeNull();
  });

  it('keeps the digest when only unrelated source bytes change', () => {
    const source = { url: 'games.csv', sha256: 'b', fetchedAt: '2027-01-01T00:00:00Z' };
    expect(buildPacket(input({ sources: [source] })).digest).toBe(buildPacket(input()).digest);
  });

  it('changes the digest when a source corrects a fact', () => {
    const corrected = buildPacket(input({ boxScoreTurnovers: { SEA: 4, SF: 2 } }));
    expect(corrected.digest).not.toBe(buildPacket(input()).digest);
  });

  it('refuses a game with no final score', () => {
    const games = [game('g2', '2026-09-20', 'SEA', 'SF', { home_score: '' })];
    expect(() => buildPacket(input({ games }))).toThrow('g2');
  });

  describe('season extras', () => {
    const season = (margins: number[], rushing: (string | undefined)[]) => {
      const games = margins.map((_, n) =>
        game(`s${n}`, `2026-10-0${n + 1}`, 'SEA', 'SF', { home_score: String(20 + n) })
      );
      const teamWeeks = rushing.map((yards, n) => ({
        ...week(`s${n}`, 'SEA', '1', '0'),
        rushing_yards: yards ?? '',
      }));
      return input({ gameId: 's5', games, teamWeeks, seasonExtras: true });
    };
    const six = [0, 0, 0, 0, 0, 0];

    it('finds a season high and a season low', () => {
      const { highs } = buildPacket(season(six, ['90', '80', '70', '60', '50', '40']));
      expect(highs).toContainEqual({
        team: 'SEA',
        stat: 'points',
        value: 25,
        extreme: 'most',
        games: 6,
      });
      expect(highs).toContainEqual({
        team: 'SEA',
        stat: 'rushing_yards',
        value: 40,
        extreme: 'fewest',
        games: 6,
      });
    });

    it('ignores ties, gaps and short seasons', () => {
      const rushing = (rows: (string | undefined)[]) =>
        buildPacket(season(six, rows)).highs?.filter(({ stat }) => stat === 'rushing_yards');
      expect(rushing(['90', '80', '70', '60', '40', '40'])).toEqual([]);
      expect(rushing(['90', undefined, '70', '60', '50', '40'])).toEqual([]);
      expect(buildPacket(input({ seasonExtras: true })).highs).toEqual([]);
    });

    it('notes a quarterback who already started for another team', () => {
      const games = [
        game('g1', '2026-09-13', 'LV', 'ARI', { home_qb_id: 'x' }),
        game('g2', '2026-09-20', 'SEA', 'SF', { home_qb_id: 'x', away_qb_id: 'y' }),
      ];
      const packet = buildPacket(input({ games, seasonExtras: true }));
      expect(claim(packet, 'starting_qb:SEA')).toMatchObject({ startedElsewhere: true });
      expect(claim(packet, 'starting_qb:SF')).not.toHaveProperty('startedElsewhere');
      const older = buildPacket(input({ games }));
      expect(claim(older, 'starting_qb:SEA')).not.toHaveProperty('startedElsewhere');
    });

    it('marks a neutral site, and leaves older packets as they were', () => {
      const games = [game('g2', '2026-09-20', 'SEA', 'SF', { location: 'Neutral' })];
      expect(buildPacket(input({ games, seasonExtras: true })).neutral).toBe(true);
      expect(buildPacket(input({ games }))).not.toHaveProperty('neutral');
      expect(buildPacket(input())).not.toHaveProperty('highs');
    });
  });

  describe('rare facts', () => {
    const rare = (kind: RareFact['kind'], team: string): RareFact => ({
      kind,
      team,
      value: 4,
      since: 2015,
      comparison: [],
    });

    it('keeps them in the packet and its digest', () => {
      const facts = [rare('winner-turnovers', 'SEA')];
      const packet = buildPacket(input({ rareFacts: facts }));
      expect(packet.rareFacts).toEqual(facts);
      expect(packet.digest).not.toBe(buildPacket(input()).digest);
    });

    it('drops a turnover fact the box score contradicts', () => {
      const facts = [rare('winner-turnovers', 'SEA'), rare('winner-sacks-taken', 'SEA')];
      const boxScoreTurnovers = { SEA: 3, SF: 3 };
      const packet = buildPacket(input({ rareFacts: facts, boxScoreTurnovers }));
      expect(packet.rareFacts?.map(({ kind }) => kind)).toEqual(['winner-sacks-taken']);
    });

    it('drops a turnover margin when the other team is contradicted', () => {
      const facts = [rare('winner-turnovers', 'SEA'), rare('winner-turnover-margin', 'SEA')];
      const boxScoreTurnovers = { SEA: 4, SF: 2 };
      const packet = buildPacket(input({ rareFacts: facts, boxScoreTurnovers }));
      expect(packet.rareFacts?.map(({ kind }) => kind)).toEqual(['winner-turnovers']);
    });
  });
});

describe('latestPacket', () => {
  const version = (digest: string, fetchedAt: string, extended = true) =>
    ({
      gameId: 'g1',
      digest,
      sources: [{ fetchedAt }],
      ...(extended ? { highs: [] } : {}),
    }) as unknown as Packet;

  it('prefers the newest sources, then the extended packet', () => {
    const [old, plain, full] = [version('a', '1'), version('b', '2', false), version('c', '2')];
    expect(latestPacket([full, old, plain])).toBe(full);
    expect(latestPacket([])).toBeUndefined();
  });

  it('refuses to guess between two extended packets', () => {
    expect(() => latestPacket([version('a', '1'), version('b', '1')])).toThrow('two packets');
  });
});
