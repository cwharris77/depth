// Builds the historical roster files (`v1/rosters/{season}/{team_id}.json` and
// `v1/rosters/manifest.json`) from nflverse release assets. Run by hand.
//
// Usage (from backend/):
//   npm run roster-files:build -- --seasons 1999-2025 [--out .stat-files]
//   npm run roster-files:build -- --seasons 2025 --target r2 --bucket <staging bucket>
//
// `--target r2` publishes only to the bucket named by R2_BUCKET_STAGING; credentials come
// from the other R2_* environment variables. Nothing is written until every requested
// season has been fetched, built and checked.

import { getText } from '@/lib/stat-files/live-source';
import overlays from '@/lib/roster-files/overlays.json';
import {
  createRosterTarget,
  parseRosterBuildArgs,
  runRosterFileBuild,
} from '@/lib/roster-files/publish';
import { nflSeasonState } from '@/lib/utils/team/season-state';

async function main(): Promise<void> {
  const args = parseRosterBuildArgs(process.argv.slice(2), process.env);
  const destination = args.target === 'fs' ? args.out : `r2 bucket ${args.bucket}`;
  console.log(`building roster files for ${args.seasons.join(', ')} into ${destination}`);
  const result = await runRosterFileBuild({
    target: createRosterTarget(args, process.env),
    seasons: args.seasons,
    fetchText: (url) => getText(url),
    overlays,
    completedSeason: nflSeasonState().completedSeason,
    now: new Date().toISOString(),
  });
  console.log(`published ${result.uploaded} rosters, skipped ${result.skipped} unchanged`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
