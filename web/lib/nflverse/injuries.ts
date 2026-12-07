// Converts nflverse's weekly injury report (injuries_<season>.csv) into one row per player
// for each team's latest reported week. A player missing from that week is not on the report,
// so older weeks are not carried forward. Identity stays on the GSIS-to-ESPN crosswalk (no
// name matching), and a status the report doesn't state is never inferred from another.

export type InjuryReportStatus = 'out' | 'doubtful' | 'questionable';
export type InjuryPracticeStatus = 'did_not_participate' | 'limited' | 'full';

export interface InjuryReportInsert {
  team_id: string;
  season: number;
  week: number;
  player_id: string;
  report_status: InjuryReportStatus | null;
  practice_status: InjuryPracticeStatus | null;
  primary_injury: string | null;
  secondary_injury: string | null;
  source: 'nflverse-injuries';
  source_updated_at: string;
}

export interface InjuryReportDiagnostics {
  fetchedRows: number;
  malformedRows: number;
  unresolvedRows: number;
  noStatusRows: number;
  duplicateRows: number;
  unknownStatusValues: number;
  reports: number;
}

// Keyed by the lowercased published wording ("Did Not Participate In Practice").
const REPORT_STATUSES: Record<string, InjuryReportStatus> = {
  out: 'out',
  doubtful: 'doubtful',
  questionable: 'questionable',
};
const PRACTICE_STATUSES: Record<string, InjuryPracticeStatus> = {
  'did not participate in practice': 'did_not_participate',
  'limited participation in practice': 'limited',
  'full participation in practice': 'full',
};

function positiveInteger(value: string | undefined): number | null {
  const parsed = Number(value?.trim() || NaN);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : null;
}

const text = (value: string | undefined): string | null => value?.trim() || null;

export function toInjuryReportRows(
  csvRows: Record<string, string>[],
  gsisToEspn: ReadonlyMap<string, string>,
  resolveTeam: (code: string) => string | null,
  sourceUpdatedAt: string
): { rows: InjuryReportInsert[]; diagnostics: InjuryReportDiagnostics } {
  const diagnostics: InjuryReportDiagnostics = {
    fetchedRows: csvRows.length,
    malformedRows: 0,
    unresolvedRows: 0,
    noStatusRows: 0,
    duplicateRows: 0,
    unknownStatusValues: 0,
    reports: 0,
  };

  function status<T>(value: string | undefined, known: Record<string, T>): T | null {
    const word = value?.trim().toLowerCase();
    if (!word) return null;
    const mapped = known[word];
    if (mapped === undefined) diagnostics.unknownStatusValues++;
    return mapped ?? null;
  }

  const candidates: InjuryReportInsert[] = [];
  const latestWeek = new Map<string, number>();

  for (const row of csvRows) {
    const season = positiveInteger(row.season);
    const week = positiveInteger(row.week);
    const teamId = row.team?.trim() ? resolveTeam(row.team.trim()) : null;
    const gsisId = row.gsis_id?.trim();
    if (season === null || week === null || week > 22 || !teamId || !gsisId) {
      diagnostics.malformedRows++;
      continue;
    }
    // The team's latest week is decided before identity or status filtering, so a week
    // whose rows are all dropped can't make an older report look current.
    const teamKey = `${season}|${teamId}`;
    latestWeek.set(teamKey, Math.max(week, latestWeek.get(teamKey) ?? 0));

    const playerId = gsisToEspn.get(gsisId);
    if (!playerId) {
      diagnostics.unresolvedRows++;
      continue;
    }
    const reportStatus = status(row.report_status, REPORT_STATUSES);
    const practiceStatus = status(row.practice_status, PRACTICE_STATUSES);
    if (reportStatus === null && practiceStatus === null) {
      diagnostics.noStatusRows++;
      continue;
    }

    candidates.push({
      team_id: teamId,
      season,
      week,
      player_id: playerId,
      report_status: reportStatus,
      practice_status: practiceStatus,
      primary_injury: text(row.report_primary_injury) ?? text(row.practice_primary_injury),
      secondary_injury: text(row.report_secondary_injury) ?? text(row.practice_secondary_injury),
      source: 'nflverse-injuries',
      source_updated_at: sourceUpdatedAt,
    });
  }

  const current = candidates.filter(
    (row) => row.week === latestWeek.get(`${row.season}|${row.team_id}`)
  );
  const keyOf = (row: InjuryReportInsert) =>
    `${row.season}|${row.week}|${row.team_id}|${row.player_id}`;
  const counts = new Map<string, number>();
  for (const row of current) counts.set(keyOf(row), (counts.get(keyOf(row)) ?? 0) + 1);

  // Conflicting copies of one player-week can't be ranked, so none of them is written.
  const rows = current.filter((row) => counts.get(keyOf(row)) === 1);
  diagnostics.duplicateRows = current.length - rows.length;
  diagnostics.reports = rows.length;
  return { rows, diagnostics };
}
