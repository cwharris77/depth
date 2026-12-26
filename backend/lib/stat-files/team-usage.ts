// Regular-season player-game rows reduced to the fields team factors read: passing lines for
// starts and starter comparisons, and rushing, receiving and sack totals for team leaders.
// Keys are written in sorted order so an unchanged season publishes an identical body.

import type { PlayerWeekRow } from './player-seasons';

export const USAGE_FIELDS = [
  'attempts',
  'completions',
  'def_sacks',
  'passing_interceptions',
  'passing_tds',
  'passing_yards',
  'receiving_yards',
  'rushing_yards',
] as const;

export type UsageField = (typeof USAGE_FIELDS)[number];

export interface UsageRow {
  name: string;
  player_id: string;
  stats: Partial<Record<UsageField, number>>;
  team: string;
  week: number;
}

export interface UsageSeasonCheckpoint {
  schema_version: number;
  season: number;
  rows: UsageRow[];
}

function toNumber(value: string | undefined): number | null {
  const trimmed = value?.trim();
  if (!trimmed) return null;
  const parsed = Number(trimmed);
  return Number.isFinite(parsed) ? parsed : null;
}

export function toUsageRows(rows: readonly PlayerWeekRow[]): UsageRow[] {
  const out: UsageRow[] = [];
  for (const row of rows) {
    if (row.seasonType !== 'REG' || !row.team) continue;
    const stats: Partial<Record<UsageField, number>> = {};
    for (const field of USAGE_FIELDS) {
      const value = toNumber(row.stats[field]);
      if (value !== null) stats[field] = value;
    }
    if (!Object.keys(stats).length) continue;
    const name = row.stats.player_display_name?.trim() || row.stats.player_name?.trim() || '';
    out.push({ name, player_id: row.playerId, stats, team: row.team, week: row.week });
  }
  return out.sort(
    (left, right) =>
      left.team.localeCompare(right.team) ||
      left.week - right.week ||
      left.player_id.localeCompare(right.player_id)
  );
}
