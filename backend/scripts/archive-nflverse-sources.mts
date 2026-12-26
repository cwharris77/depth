// Archives the nflverse files the stat-file build never reads into the stat bucket's `_raw/`
// prefix, and reads each one back. Publishes nothing under `v1/`.
//
// Usage (from backend/):
//   npm run stat-files:archive -- --seasons 1999-2026 --bucket <name>
//
// R2 credentials come from the R2_* environment, never arguments.

import { archiveUnbuiltSources } from '@/lib/stat-files/archive-sources';
import { getText, releaseUpdatedAt } from '@/lib/stat-files/live-source';
import { createRawArchive } from '@/lib/stat-files/raw-archive';
import { r2StatFileTargetFromEnv } from '@/lib/stat-files/targets';
import { parseSeasonsArg } from '@/lib/utils/ingest/seasons-arg';
import { nflSeasonState } from '@/lib/utils/team/season-state';

const seasons = parseSeasonsArg(process.argv);
if (!seasons) throw new Error('--seasons is required, e.g. --seasons 1999-2026');
const bucketIndex = process.argv.indexOf('--bucket');
const bucket = bucketIndex === -1 ? undefined : process.argv[bucketIndex + 1];

const result = await archiveUnbuiltSources({
  seasons,
  latestCompletedSeason: nflSeasonState().completedSeason,
  archive: createRawArchive(
    r2StatFileTargetFromEnv({ ...process.env, ...(bucket ? { R2_BUCKET: bucket } : {}) })
  ),
  fetch: getText,
  releaseUpdatedAt,
});

for (const url of result.archived) console.log(`archived ${url}`);
for (const url of result.skipped) console.log(`not published yet ${url}`);
console.log(`${result.archived.length} files archived and read back`);
