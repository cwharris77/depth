// `v1/players/leaders/{season}.json`: every player's regular-season passing, rushing and
// receiving totals for one season, keyed by ESPN id. The app filters it to a team's
// current roster to pick that team's leaders, so the file carries no team and a roster move
// never makes it stale.

import type { PlayerSeasonRow, StatLine } from './player-seasons';

export const LEADER_FIELDS = [
  'completions',
  'attempts',
  'passing_yards',
  'passing_tds',
  'carries',
  'rushing_yards',
  'rushing_tds',
  'receptions',
  'receiving_yards',
  'receiving_tds',
] as const;

const YARD_FIELDS = ['passing_yards', 'rushing_yards', 'receiving_yards'] as const;

export interface SeasonLeadersFile {
  schema_version: number;
  season: number;
  players: Record<string, StatLine>;
}

export function buildSeasonLeadersFile(
  season: number,
  rows: readonly PlayerSeasonRow[],
  schemaVersion: number
): SeasonLeadersFile {
  const totals = new Map<string, Record<string, number>>();
  for (const row of rows) {
    // A player kept under a source id has no roster entry to match. A traded player has one
    // row per team, summed here.
    if (row.season_type !== 'REG' || !/^\d+$/.test(row.player_id) || !row.box) continue;
    const line = totals.get(row.player_id) ?? {};
    for (const field of LEADER_FIELDS) {
      const value = row.box[field];
      if (typeof value === 'number') line[field] = (line[field] ?? 0) + value;
    }
    totals.set(row.player_id, line);
  }
  // Only a positive yardage total can lead a category.
  const players = [...totals]
    .filter(([, line]) => YARD_FIELDS.some((field) => (line[field] ?? 0) > 0))
    .sort(([a], [b]) => a.localeCompare(b));
  return { schema_version: schemaVersion, season, players: Object.fromEntries(players) };
}
