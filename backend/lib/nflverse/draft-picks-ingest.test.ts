import { describe, expect, it } from 'vitest';
import { ingestDraftPicks } from './draft-picks-ingest';

const header = 'gsis_id,season,round,pick,team,college,probowls,allpro';
const crosswalk = new Map([['gsis', 'espn']]);
const knownPlayerIds = new Set(['espn']);

describe('ingestDraftPicks', () => {
  it.each([
    header,
    `${header}\nmissing,2020,1,12,OAK,Alabama`,
    `${header}\ngsis,invalid,1,12,OAK,Alabama`,
  ])('rejects a source with zero eligible picks before writing (%s)', async (csv) => {
    const writes: unknown[] = [];
    await expect(
      ingestDraftPicks({
        csv,
        crosswalk,
        knownPlayerIds,
        upsert: async (rows) => {
          writes.push(rows);
        },
      })
    ).rejects.toThrow(/zero.*draft|draft.*zero/i);
    expect(writes).toEqual([]);
  });

  it('writes only eligible picks and retains source team codes', async () => {
    const writes: unknown[] = [];
    const result = await ingestDraftPicks({
      csv: `${header}\ngsis,2020,1,12,OAK,Alabama,4,0\nmissing,2021,2,40,LV,Other`,
      crosswalk,
      knownPlayerIds,
      upsert: async (rows) => {
        writes.push(rows);
      },
    });
    expect(writes).toEqual([
      [
        {
          player_id: 'espn',
          season: 2020,
          round: 1,
          pick: 12,
          team_abbrev: 'OAK',
          college: 'Alabama',
          probowls: 4,
          allpro: 0,
        },
      ],
    ]);
    expect(result.dropped).toEqual([{ reason: 'no_crosswalk_match', key: 'missing' }]);
  });

  it('rejects a missing source column before writing', async () => {
    const writes: unknown[] = [];
    await expect(
      ingestDraftPicks({
        csv: 'gsis_id,season,round,pick,team\ngsis,2020,1,12,OAK',
        crosswalk,
        knownPlayerIds,
        upsert: async (rows) => {
          writes.push(rows);
        },
      })
    ).rejects.toThrow(/college/);
    expect(writes).toEqual([]);
  });

  it('rejects an empty known-player match before writing', async () => {
    const writes: unknown[] = [];
    await expect(
      ingestDraftPicks({
        csv: `${header}\ngsis,2020,1,12,OAK,Alabama`,
        crosswalk,
        knownPlayerIds: new Set(),
        upsert: async (rows) => {
          writes.push(rows);
        },
      })
    ).rejects.toThrow(/zero/);
    expect(writes).toEqual([]);
  });

  it('propagates a failed database write', async () => {
    await expect(
      ingestDraftPicks({
        csv: `${header}\ngsis,2020,1,12,OAK,Alabama`,
        crosswalk,
        knownPlayerIds,
        upsert: async () => {
          throw new Error('database unavailable');
        },
      })
    ).rejects.toMatchObject({ message: 'database unavailable', dropped: [] });
  });
});
