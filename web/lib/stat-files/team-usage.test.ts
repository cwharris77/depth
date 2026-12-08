import { describe, expect, it } from 'vitest';
import { toUsageRows } from './team-usage';
import type { PlayerWeekRow } from './player-seasons';

const row = (over: Partial<PlayerWeekRow> & { stats: PlayerWeekRow['stats'] }): PlayerWeekRow => ({
  playerId: '3912547',
  season: 2026,
  seasonType: 'REG',
  week: 1,
  team: 'seahawks',
  ...over,
});

describe('toUsageRows', () => {
  it('keeps regular-season rows with a team, a name and only the usage fields', () => {
    const rows = toUsageRows([
      row({
        stats: {
          player_display_name: 'Sam Darnold',
          attempts: '31',
          completions: '20',
          passing_yards: '240',
          passing_tds: '2',
          passing_interceptions: '1',
          headshot_url: 'x',
        },
      }),
      row({ seasonType: 'POST', stats: { player_display_name: 'Sam Darnold', attempts: '30' } }),
      row({ team: null, stats: { player_display_name: 'Nobody', attempts: '3' } }),
    ]);
    expect(rows).toEqual([
      {
        name: 'Sam Darnold',
        player_id: '3912547',
        stats: {
          attempts: 31,
          completions: 20,
          passing_interceptions: 1,
          passing_tds: 2,
          passing_yards: 240,
        },
        team: 'seahawks',
        week: 1,
      },
    ]);
  });

  it('omits a blank cell rather than writing zero', () => {
    const [only] = toUsageRows([
      row({ stats: { player_display_name: 'A', rushing_yards: '', receiving_yards: '12' } }),
    ]);
    expect(only.stats).toEqual({ receiving_yards: 12 });
  });

  it('drops a row with no usage field and sorts by team, week, player', () => {
    const rows = toUsageRows([
      row({
        team: 'seahawks',
        week: 2,
        playerId: 'b',
        stats: { player_display_name: 'B', rushing_yards: '5' },
      }),
      row({
        team: 'bills',
        week: 3,
        playerId: 'a',
        stats: { player_display_name: 'A', rushing_yards: '5' },
      }),
      row({
        team: 'seahawks',
        week: 1,
        playerId: 'c',
        stats: { player_display_name: 'C', fg_long: '50' },
      }),
    ]);
    expect(rows.map((r) => `${r.team}-${r.week}-${r.player_id}`)).toEqual([
      'bills-3-a',
      'seahawks-2-b',
    ]);
  });
});
