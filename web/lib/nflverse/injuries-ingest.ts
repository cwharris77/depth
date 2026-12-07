// Orchestrates one season of injury reports: fetch, header check, transform, upsert, then
// prune. It never throws: injury detail is supplementary, so a failure is returned for the
// run record and the last good rows stay. Pruning runs only after a non-empty write.
import type { SupabaseClient } from '@supabase/supabase-js';
import type { Database } from '@/lib/database.types';
import { parseCsv, parseCsvHeader } from './csv';
import {
  toInjuryReportRows,
  type InjuryReportDiagnostics,
  type InjuryReportInsert,
} from './injuries';
import { assertHeader, sourceContract } from './source-contract';

export interface InjuryPrune {
  season: number;
  teamIds: string[];
  ingestedBefore: string;
}

/**
 * Removes what a successful write superseded: rows of the reported teams that this run did
 * not rewrite (older weeks, players who left the report), and seasons before the previous one.
 */
export async function pruneInjuryReports(
  db: SupabaseClient<Database>,
  { season, teamIds, ingestedBefore }: InjuryPrune
): Promise<void> {
  const stale = await db
    .from('player_injury_reports')
    .delete()
    .eq('season', season)
    .in('team_id', teamIds)
    .lt('ingested_at', ingestedBefore);
  if (stale.error) throw new Error(`injury prune: ${stale.error.message}`);
  const old = await db
    .from('player_injury_reports')
    .delete()
    .lt('season', season - 1);
  if (old.error) throw new Error(`injury prune: ${old.error.message}`);
}

export interface InjuryIngestResult {
  season: number;
  rows: InjuryReportInsert[];
  rowsWritten: number;
  diagnostics: InjuryReportDiagnostics | null;
  failure: string | null;
}

export async function ingestInjuryReports(options: {
  season: number;
  fetchSource: () => Promise<{ csv: string; sourceUpdatedAt: string }>;
  gsisToEspn: ReadonlyMap<string, string>;
  resolveTeam: (code: string) => string | null;
  ingestedAt: string;
  upsert?: (rows: Array<InjuryReportInsert & { ingested_at: string }>) => Promise<void>;
  prune?: (scope: InjuryPrune) => Promise<void>;
}): Promise<InjuryIngestResult> {
  const { season, ingestedAt } = options;
  const result: InjuryIngestResult = {
    season,
    rows: [],
    rowsWritten: 0,
    diagnostics: null,
    failure: null,
  };
  try {
    const { csv, sourceUpdatedAt } = await options.fetchSource();
    assertHeader(sourceContract('injuries'), parseCsvHeader(csv));
    const { rows, diagnostics } = toInjuryReportRows(
      parseCsv(csv),
      options.gsisToEspn,
      options.resolveTeam,
      sourceUpdatedAt
    );
    result.diagnostics = diagnostics;
    if (rows.length === 0) throw new Error(`injuries ${season} produced zero reports`);
    result.rows = rows;

    if (options.upsert) {
      await options.upsert(rows.map((row) => ({ ...row, ingested_at: ingestedAt })));
      result.rowsWritten = rows.length;
      await options.prune?.({
        season,
        teamIds: [...new Set(rows.map((row) => row.team_id))],
        ingestedBefore: ingestedAt,
      });
    }
  } catch (error) {
    result.failure = error instanceof Error ? error.message : String(error);
  }
  return result;
}
