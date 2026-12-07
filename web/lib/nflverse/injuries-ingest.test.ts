import { describe, expect, it, vi } from 'vitest';
import { ingestInjuryReports } from './injuries-ingest';

const HEADER =
  'season,game_type,team,week,gsis_id,report_primary_injury,report_secondary_injury,' +
  'report_status,practice_primary_injury,practice_secondary_injury,practice_status';
const CSV = `${HEADER}\n2026,REG,SEA,13,00-1,Knee,,Out,Knee,,Did Not Participate In Practice\n`;
const STARTED = '2026-12-06T09:00:00.000Z';

function options(overrides: Partial<Parameters<typeof ingestInjuryReports>[0]> = {}) {
  return {
    season: 2026,
    fetchSource: async () => ({ csv: CSV, sourceUpdatedAt: '2026-12-06T07:01:07.000Z' }),
    gsisToEspn: new Map([['00-1', 'p1']]),
    resolveTeam: () => 'seahawks',
    ingestedAt: STARTED,
    ...overrides,
  };
}

describe('ingestInjuryReports', () => {
  it('upserts stamped rows, then prunes what the run did not rewrite', async () => {
    const calls: string[] = [];
    const upsert = vi.fn(async () => void calls.push('upsert'));
    const prune = vi.fn(async () => void calls.push('prune'));

    const result = await ingestInjuryReports(options({ upsert, prune }));

    expect(calls).toEqual(['upsert', 'prune']);
    expect(upsert).toHaveBeenCalledWith([
      expect.objectContaining({ player_id: 'p1', ingested_at: STARTED }),
    ]);
    expect(prune).toHaveBeenCalledWith({
      season: 2026,
      teamIds: ['seahawks'],
      ingestedBefore: STARTED,
    });
    expect(result).toMatchObject({ rowsWritten: 1, failure: null });
  });

  it('writes and prunes nothing when the transform yields no rows', async () => {
    const upsert = vi.fn(async () => {});
    const prune = vi.fn(async () => {});
    const result = await ingestInjuryReports(
      options({
        fetchSource: async () => ({ csv: `${HEADER}\n`, sourceUpdatedAt: STARTED }),
        upsert,
        prune,
      })
    );
    expect(upsert).not.toHaveBeenCalled();
    expect(prune).not.toHaveBeenCalled();
    expect(result.failure).toContain('zero reports');
  });

  it('reports a renamed column as a failure instead of throwing', async () => {
    const upsert = vi.fn(async () => {});
    const result = await ingestInjuryReports(
      options({
        fetchSource: async () => ({
          csv: CSV.replace('report_status', 'game_status'),
          sourceUpdatedAt: STARTED,
        }),
        upsert,
      })
    );
    expect(upsert).not.toHaveBeenCalled();
    expect(result.failure).toContain('report_status');
  });

  it('does not prune when the upsert fails', async () => {
    const prune = vi.fn(async () => {});
    const result = await ingestInjuryReports(
      options({
        upsert: async () => {
          throw new Error('boom');
        },
        prune,
      })
    );
    expect(prune).not.toHaveBeenCalled();
    expect(result).toMatchObject({ rowsWritten: 0, failure: 'boom' });
  });

  it('returns rows without writing in seed mode', async () => {
    const result = await ingestInjuryReports(options());
    expect(result.rows).toHaveLength(1);
    expect(result.rowsWritten).toBe(0);
  });
});
