// Each regular-season team-game's starting quarterback, folded from nflverse play-by-play:
// the passer on the team's first dropback by a quarterback, or the rusher when that dropback
// is a scramble.
// Pure: the caller streams the records in.

import type { WeeklyCsvRow } from './player-seasons';

export const STARTER_PBP_COLUMNS = [
  'game_id',
  'season_type',
  'week',
  'posteam',
  'order_sequence',
  'qb_dropback',
  'qb_scramble',
  'passer_player_id',
  'passer_player_name',
  'rusher_player_id',
  'rusher_player_name',
] as const;

export interface StarterRow {
  name: string;
  player_id: string;
  team: string;
  week: number;
}

export interface StarterSeasonCheckpoint {
  schema_version: number;
  season: number;
  rows: StarterRow[];
}

export interface StarterOptions {
  /** gsis → ESPN. An unmatched passer is kept as `gsis:<id>`, as in the usage rows. */
  crosswalk: ReadonlyMap<string, string>;
  /** gsis ids of quarterbacks, so a trick-play pass is never taken as a start. */
  quarterbacks: ReadonlySet<string>;
  resolveTeam: (code: string) => string | null;
}

/** nflverse writes a missing value as an empty cell or `NA`. */
function cell(value: string | undefined): string {
  const trimmed = value?.trim() ?? '';
  return trimmed === 'NA' ? '' : trimmed;
}

export class StarterAccumulator {
  private readonly first = new Map<string, { order: number; row: StarterRow }>();

  constructor(private readonly opts: StarterOptions) {}

  addRow(record: WeeklyCsvRow): void {
    if (cell(record.season_type) !== 'REG' || cell(record.qb_dropback) !== '1') return;
    const scramble = cell(record.qb_scramble) === '1';
    const sourceId = cell(scramble ? record.rusher_player_id : record.passer_player_id);
    const team = this.opts.resolveTeam(cell(record.posteam));
    const week = Number(cell(record.week));
    if (!this.opts.quarterbacks.has(sourceId) || !team || !Number.isInteger(week) || week < 1)
      return;

    const key = `${cell(record.game_id)}\u0000${team}`;
    const order = Number(cell(record.order_sequence) || Number.MAX_SAFE_INTEGER);
    const held = this.first.get(key);
    if (held && held.order <= order) return;
    this.first.set(key, {
      order,
      row: {
        name: cell(scramble ? record.rusher_player_name : record.passer_player_name),
        player_id: this.opts.crosswalk.get(sourceId) ?? `gsis:${sourceId}`,
        team,
        week,
      },
    });
  }

  finish(): StarterRow[] {
    return [...this.first.values()]
      .map((entry) => entry.row)
      .sort((left, right) => left.team.localeCompare(right.team) || left.week - right.week);
  }
}
