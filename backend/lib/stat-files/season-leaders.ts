// `v1/players/season-totals/{season}.json`: every player's regular-season passing, rushing
// and receiving totals for one season, keyed by ESPN id. The app filters it to a team's
// current roster to pick that team's leaders, so the file carries no team and a roster move
// never makes it stale. The app downloads it on every Stats open, so each player is a bare
// array in `fields` order and the file is written without whitespace.

import type { PlayerSeasonRow } from './player-seasons';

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
  fields: readonly string[];
  /** ESPN id to one total per entry of `fields`; 0 where the player recorded none. */
  players: Record<string, number[]>;
}

export function buildSeasonLeadersFile(
  season: number,
  rows: readonly PlayerSeasonRow[],
  schemaVersion: number
): SeasonLeadersFile {
  const totals = new Map<string, number[]>();
  for (const row of rows) {
    // A player kept under a source id has no roster entry to match. A traded player has one
    // row per team, summed here.
    if (row.season_type !== 'REG' || !/^\d+$/.test(row.player_id) || !row.box) continue;
    const line = totals.get(row.player_id) ?? LEADER_FIELDS.map(() => 0);
    LEADER_FIELDS.forEach((field, i) => {
      const value = row.box?.[field];
      if (typeof value === 'number') line[i] += value;
    });
    totals.set(row.player_id, line);
  }
  // Only a positive yardage total can lead a category.
  const yardColumns = YARD_FIELDS.map((field) => LEADER_FIELDS.indexOf(field));
  const players = [...totals]
    .filter(([, line]) => yardColumns.some((i) => line[i] > 0))
    .sort(([a], [b]) => a.localeCompare(b));
  return {
    schema_version: schemaVersion,
    season,
    fields: LEADER_FIELDS,
    players: Object.fromEntries(players),
  };
}
