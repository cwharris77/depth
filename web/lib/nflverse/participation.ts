// Aggregates nflverse participation rows (`pbp_participation_<season>.csv`, FTN-era
// 2023+) into
// every (qbAlignment, personnelCode) combo a team ran that season, each with a usage
// share (no top-N cap -- the coverage/games-played gate below is the only
// filter). FormationAccumulator carries the fold's running state so the ingest script can feed
// it one streamed row at a time (the participation file is ~50MB — never materialize
// the whole row set in memory); tallyFormations is the same fold over an in-memory
// array, for tests and any other small-input caller.
//
// Conservation: the fold collapses many plays into a few tallies, so it is checked as
// rows seen = rows consumed + rows dropped. A row is consumed when it is counted into a
// team whose tallies are written. A row that is counted into a team the coverage gate
// then rejects is dropped as `below_coverage`; every other excluded row is dropped when it
// is read.

import type { Drop } from '../utils/ingest/drops';
import { hasSixOffensiveLinemen, parsePersonnel, personnelCode } from './personnel';

export type FormationDropReason =
  | 'missing_possession_team'
  | 'unknown_team'
  | 'blank_formation'
  | 'invalid_personnel'
  | 'below_coverage';

export interface FormationFoldResult<Tally, Reason extends string> {
  tallies: Tally[];
  skippedTeams: string[];
  /** Rows counted into a team whose tallies were written. */
  consumed: number;
  dropped: Drop<Reason>[];
}

export interface ParticipationRow {
  nflverse_game_id: string;
  possession_team: string;
  offense_formation: string;
  offense_personnel: string;
  // Only consumed by DefenseFormationAccumulator (defense-participation.ts) — optional
  // here so existing offense-only callers/fixtures don't need updating.
  defense_personnel?: string;
}

export interface FormationTally {
  team_id: string;
  season: number;
  rank: number;
  alignment: string;
  personnel: string;
  pct: number;
  ngs_formation?: string | null;
}

// A team/season is "no data" (never built from a sparse sample) when charted games
// cover fewer than half its actual games that season — coverage is thin off-season and
// mid-week during an in-progress week. `gamesPlayedByTeam` is the team's real game
// count for the season (from the already-ingested `games`/`schedules` tables); a team
// missing from that map has an unknown total, so it's included rather than guessed out.
const MIN_COVERAGE = 0.5;

// Keep the established alignment column in its three-value vocabulary.
const NGS_ALIGNMENTS = new Map([
  ['EMPTY', 'SHOTGUN'],
  ['SINGLEBACK', 'UNDER CENTER'],
  ['I_FORM', 'UNDER CENTER'],
  ['JUMBO', 'UNDER CENTER'],
  ['WILDCAT', 'SHOTGUN'],
]);

export class FormationAccumulator {
  private gamesByTeam = new Map<string, Set<string>>();
  private countsByTeam = new Map<string, Map<string, number>>(); // key = `${alignment}|${personnelCode}`
  private totalByTeam = new Map<string, number>();
  private consumedKeysByTeam = new Map<string, string[]>();
  private dropped: Drop<FormationDropReason>[] = [];
  rowsSeen = 0;

  constructor(private resolveCode: (code: string) => string | null) {}

  addRow(row: ParticipationRow): void {
    const rowKey = `${row.nflverse_game_id}#${this.rowsSeen++}`;
    const teamCode = row.possession_team?.trim() ?? '';
    if (!teamCode) {
      this.dropped.push({ reason: 'missing_possession_team', key: rowKey });
      return;
    }
    const teamId = this.resolveCode(teamCode);
    if (!teamId) {
      this.dropped.push({ reason: 'unknown_team', key: rowKey, value: teamCode });
      return;
    }
    if (!this.gamesByTeam.has(teamId)) this.gamesByTeam.set(teamId, new Set());
    this.gamesByTeam.get(teamId)!.add(row.nflverse_game_id);

    const alignment = row.offense_formation?.trim();
    if (!alignment) {
      // Blank alignment: kneel-downs / no-charting, excluded.
      this.dropped.push({ reason: 'blank_formation', key: rowKey });
      return;
    }

    const counts = parsePersonnel(row.offense_personnel);
    const skillCount = counts ? counts.rb + counts.te + counts.wr : 0;
    const heavy = skillCount === 4 && hasSixOffensiveLinemen(row.offense_personnel);
    if (!counts || (skillCount !== 5 && !heavy)) {
      // Malformed or non-offensive-personnel row (e.g. a mislabeled ST snap).
      this.dropped.push({ reason: 'invalid_personnel', key: rowKey, value: row.offense_personnel });
      return;
    }

    const personnel = heavy
      ? `${counts.rb} RB, ${counts.te} TE, ${counts.wr} WR`
      : personnelCode(counts);
    const key = `${alignment}|${personnel}`;
    const teamCounts = this.countsByTeam.get(teamId) ?? new Map<string, number>();
    teamCounts.set(key, (teamCounts.get(key) ?? 0) + 1);
    this.countsByTeam.set(teamId, teamCounts);
    this.totalByTeam.set(teamId, (this.totalByTeam.get(teamId) ?? 0) + 1);
    const consumedKeys = this.consumedKeysByTeam.get(teamId) ?? [];
    consumedKeys.push(rowKey);
    this.consumedKeysByTeam.set(teamId, consumedKeys);
  }

  finish(
    season: number,
    gamesPlayedByTeam: Map<string, number>
  ): FormationFoldResult<FormationTally, FormationDropReason> {
    const tallies: FormationTally[] = [];
    const skippedTeams: string[] = [];
    const dropped = [...this.dropped];
    let consumed = 0;

    for (const [teamId, teamCounts] of this.countsByTeam) {
      const totalGames = gamesPlayedByTeam.get(teamId);
      const gamesWithData = this.gamesByTeam.get(teamId)?.size ?? 0;
      const consumedKeys = this.consumedKeysByTeam.get(teamId) ?? [];
      if (totalGames && gamesWithData / totalGames < MIN_COVERAGE) {
        skippedTeams.push(teamId);
        for (const key of consumedKeys)
          dropped.push({ reason: 'below_coverage', key, value: teamId });
        continue;
      }
      consumed += consumedKeys.length;

      const total = this.totalByTeam.get(teamId) ?? 0;
      const ranked = [...teamCounts.entries()].sort(
        (a, b) => b[1] - a[1] || a[0].localeCompare(b[0])
      );
      ranked.forEach(([key, count], i) => {
        const [sourceAlignment, personnel] = key.split('|');
        const alignment = season <= 2022 ? NGS_ALIGNMENTS.get(sourceAlignment) : undefined;
        tallies.push({
          team_id: teamId,
          season,
          rank: i + 1,
          alignment: alignment ?? sourceAlignment,
          ...(alignment ? { ngs_formation: sourceAlignment } : {}),
          personnel,
          pct: Math.round((count / total) * 100),
        });
      });
    }

    return { tallies, skippedTeams, consumed, dropped };
  }
}

export function tallyFormations(
  rows: ParticipationRow[],
  season: number,
  resolveCode: (code: string) => string | null,
  gamesPlayedByTeam: Map<string, number>
): FormationFoldResult<FormationTally, FormationDropReason> {
  const acc = new FormationAccumulator(resolveCode);
  for (const row of rows) acc.addRow(row);
  return acc.finish(season, gamesPlayedByTeam);
}
