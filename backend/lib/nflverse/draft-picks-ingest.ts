import { parseCsv, parseCsvHeader } from './csv';
import { assertHeader, sourceContract } from './source-contract';
import { toDraftPickRows, type DraftPickInsert } from './transform';
import { assertConserved, countByReason, type Drop } from '../utils/ingest/drops';

export class DraftPicksIngestError extends Error {
  constructor(
    message: string,
    readonly dropped: Drop[]
  ) {
    super(message);
    this.name = 'DraftPicksIngestError';
  }
}

export async function ingestDraftPicks(options: {
  csv: string;
  crosswalk: Map<string, string>;
  knownPlayerIds: Set<string>;
  upsert?: (rows: DraftPickInsert[]) => Promise<void>;
}) {
  assertHeader(sourceContract('draft_picks'), parseCsvHeader(options.csv));
  const csvRows = parseCsv(options.csv);
  const result = toDraftPickRows(csvRows, options.crosswalk, options.knownPlayerIds);
  assertConserved('draft_picks', csvRows.length, result.rows.length, result.dropped);
  if (result.rows.length === 0) {
    throw new DraftPicksIngestError(
      `draft_picks produced zero eligible picks from ${csvRows.length} rows: ` +
        JSON.stringify(countByReason(result.dropped)),
      result.dropped
    );
  }
  if (options.upsert) {
    try {
      await options.upsert(result.rows);
    } catch (error) {
      throw new DraftPicksIngestError(
        error instanceof Error ? error.message : String(error),
        result.dropped
      );
    }
  }
  return result;
}
