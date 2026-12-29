// Turns nflverse's stats_player_reg_<season>.csv rows into player_stats upsert rows.
// Pure: no fetch, no DB. Joins each row's gsis_id (nflverse's key) to our players.id
// (ESPN athlete id) via the crosswalk built in crosswalk.ts, and drops -- with a
// reason code, never a guess -- rows whose gsis_id has no crosswalk match at all. With
// `requireCurrentRoster` (default true, the daily job's behavior), a crosswalk match
// still isn't enough -- the resolved ESPN id must also be in `knownPlayerIds`
// (`players`, current-roster-scoped). A `--seasons` historic backfill passes
// `requireCurrentRoster: false` to accept any crosswalk match regardless of `players`
// membership.
//
// `recent_team` (nflverse's own team code for that season/season_type, e.g. `LAR`) is
// resolved to our team_id via the caller-supplied `resolveTeamCode` (same function
// ingest-nflverse.mts already passes to toScheduleAndGameRows -- lib/nflverse/team-
// codes.ts). An unresolvable or missing code degrades the row's team_id to null rather
// than dropping the whole stats row -- team is display
// context here, not row identity.

import type { Drop } from '../utils/ingest/drops';

export interface PlayerStatsInsert {
  player_id: string;
  season: number;
  season_type: string;
  team_id: string | null;
  games: number | null;
  completions: number | null;
  attempts: number | null;
  passing_yards: number | null;
  passing_tds: number | null;
  passing_interceptions: number | null;
  carries: number | null;
  rushing_yards: number | null;
  rushing_tds: number | null;
  receptions: number | null;
  targets: number | null;
  receiving_yards: number | null;
  receiving_tds: number | null;
  def_tackles_solo: number | null;
  def_sacks: number | null;
  def_interceptions: number | null;
  fg_made: number | null;
  fg_att: number | null;
  // Same-source columns for positions the original frame dropped. Snap totals
  // are NOT here: they come from the separate snap_counts dataset and are merged onto the
  // row by scripts/ingest-nflverse.mts, so this transform never touches them.
  def_tackle_assists: number | null;
  def_tackles_for_loss: number | null;
  def_qb_hits: number | null;
  def_pass_defended: number | null;
  def_fumbles_forced: number | null;
  def_tds: number | null;
  def_safeties: number | null;
  fumble_recovery_opp: number | null;
  fumble_recovery_tds: number | null;
  punt_returns: number | null;
  punt_return_yards: number | null;
  kickoff_returns: number | null;
  kickoff_return_yards: number | null;
  special_teams_tds: number | null;
  penalties: number | null;
  penalty_yards: number | null;
  pat_made: number | null;
  pat_att: number | null;
  fg_long: number | null;
}

// '' -> null (nflverse's empty-cell convention for "not applicable to this position"),
// else Number(...); a malformed cell (NaN) also degrades to null rather than throwing.
function toNullableNumber(value: string | undefined): number | null {
  if (value === undefined || value.trim() === '') return null;
  const n = Number(value);
  return Number.isNaN(n) ? null : n;
}

// Exported as the source contract's required-column list: the header check
// must require exactly the columns this transform reads, so a rename can't silently
// become a null. Keep the two in lockstep.
export const NUMERIC_COLUMNS = [
  'games',
  'completions',
  'attempts',
  'passing_yards',
  'passing_tds',
  'passing_interceptions',
  'carries',
  'rushing_yards',
  'rushing_tds',
  'receptions',
  'targets',
  'receiving_yards',
  'receiving_tds',
  'def_tackles_solo',
  'def_sacks',
  'def_interceptions',
  'fg_made',
  'fg_att',
  'def_tackle_assists',
  'def_tackles_for_loss',
  'def_qb_hits',
  'def_pass_defended',
  'def_fumbles_forced',
  'def_tds',
  'def_safeties',
  'fumble_recovery_opp',
  'fumble_recovery_tds',
  'punt_returns',
  'punt_return_yards',
  'kickoff_returns',
  'kickoff_return_yards',
  'special_teams_tds',
  'penalties',
  'penalty_yards',
  'pat_made',
  'pat_att',
  'fg_long',
] as const;

export type PlayerStatsDropReason =
  'missing_player_id' | 'no_crosswalk_match' | 'not_on_current_roster' | 'invalid_season';

export function toPlayerStatsRows(
  statsCsvRows: Record<string, string>[],
  crosswalk: Map<string, string>,
  knownPlayerIds: Set<string>,
  resolveTeamCode: (code: string) => string | null,
  opts?: { requireCurrentRoster?: boolean }
): { rows: PlayerStatsInsert[]; dropped: Drop<PlayerStatsDropReason>[] } {
  const requireCurrentRoster = opts?.requireCurrentRoster ?? true;
  const rows: PlayerStatsInsert[] = [];
  const dropped: Drop<PlayerStatsDropReason>[] = [];

  for (const [index, row] of statsCsvRows.entries()) {
    const gsisId = row.player_id?.trim();
    if (!gsisId) {
      dropped.push({ reason: 'missing_player_id', key: `row:${index}` });
      continue;
    }
    const espnId = crosswalk.get(gsisId);
    if (!espnId) {
      dropped.push({ reason: 'no_crosswalk_match', key: gsisId });
      continue;
    }
    if (requireCurrentRoster && !knownPlayerIds.has(espnId)) {
      dropped.push({ reason: 'not_on_current_roster', key: gsisId });
      continue;
    }
    const season = Number(row.season);
    if (Number.isNaN(season)) {
      dropped.push({ reason: 'invalid_season', key: gsisId, value: row.season });
      continue;
    }

    const numeric = Object.fromEntries(
      NUMERIC_COLUMNS.map((col) => [col, toNullableNumber(row[col])])
    ) as Record<(typeof NUMERIC_COLUMNS)[number], number | null>;

    const teamCode = row.recent_team?.trim();
    rows.push({
      player_id: espnId,
      season,
      season_type: row.season_type?.trim() || 'REG',
      team_id: teamCode ? resolveTeamCode(teamCode) : null,
      ...numeric,
    });
  }

  return { rows, dropped };
}

export interface DraftPickInsert {
  player_id: string;
  season: number;
  round: number | null;
  pick: number | null;
  team_abbrev: string | null;
  college: string | null;
  probowls: number | null;
  allpro: number | null;
}

function draftSmallInt(value: string | undefined): number | null {
  const number = Number(value);
  return Number.isInteger(number) && number > 0 && number <= 32767 ? number : null;
}

function draftText(value: string | undefined): string | null {
  const text = value?.trim();
  return !text || text === 'NA' ? null : text;
}

/** A career count, where zero is a real answer. */
function honorCount(value: string | undefined): number | null {
  return value?.trim() === '0' ? 0 : draftSmallInt(value);
}

export function toDraftPickRows(
  csvRows: Record<string, string>[],
  gsisToEspn: Map<string, string>,
  knownPlayerIds: Set<string>
): { rows: DraftPickInsert[]; dropped: Drop[] } {
  const byPlayer = new Map<string, DraftPickInsert>();
  const dropped: Drop[] = [];
  for (const [index, row] of csvRows.entries()) {
    const gsisId = draftText(row.gsis_id);
    if (!gsisId) {
      dropped.push({ reason: 'missing_player_id', key: `row:${index}` });
      continue;
    }
    const playerId = gsisToEspn.get(gsisId);
    if (!playerId) {
      dropped.push({ reason: 'no_crosswalk_match', key: gsisId });
      continue;
    }
    if (!knownPlayerIds.has(playerId)) {
      dropped.push({ reason: 'unknown_player', key: gsisId });
      continue;
    }
    const season = draftSmallInt(row.season);
    if (season === null) {
      dropped.push({ reason: 'invalid_season', key: gsisId, value: row.season });
      continue;
    }
    const previous = byPlayer.get(playerId);
    if (previous) {
      dropped.push({ reason: 'duplicate_player', key: gsisId });
      if (previous.season >= season) continue;
    }
    byPlayer.set(playerId, {
      player_id: playerId,
      season,
      round: draftSmallInt(row.round),
      pick: draftSmallInt(row.pick),
      team_abbrev: draftText(row.team),
      college: draftText(row.college),
      probowls: honorCount(row.probowls),
      allpro: honorCount(row.allpro),
    });
  }
  return { rows: [...byPlayer.values()], dropped };
}
