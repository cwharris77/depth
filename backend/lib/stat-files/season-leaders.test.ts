import { describe, expect, it } from 'vitest';
import type { PlayerSeasonRow } from './player-seasons';
import { buildSeasonLeadersFile } from './season-leaders';

const row = (over: Partial<PlayerSeasonRow>): PlayerSeasonRow => ({
  player_id: '1',
  season: 2025,
  season_type: 'REG',
  team: 'bills',
  box: { rushing_yards: 10, carries: 2 },
  ...over,
});

describe('buildSeasonLeadersFile', () => {
  it('sums a traded player across teams and zero-fills what was not recorded', () => {
    const file = buildSeasonLeadersFile(2025, [row({}), row({ team: 'rams' })], 1);
    expect(file.fields.slice(4, 6)).toEqual(['carries', 'rushing_yards']);
    expect(file.players['1']).toEqual([0, 0, 0, 0, 4, 20, 0, 0, 0, 0]);
  });

  it('skips playoff rows, unmatched ids and players with no positive yardage', () => {
    const file = buildSeasonLeadersFile(
      2025,
      [
        row({ season_type: 'POST' }),
        row({ player_id: 'gsis:00-1' }),
        row({ player_id: '2', box: { rushing_yards: -3, carries: 1 } }),
        row({ player_id: '3', box: undefined }),
      ],
      1
    );
    expect(file.players).toEqual({});
  });
});
