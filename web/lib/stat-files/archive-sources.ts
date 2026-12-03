// Archives the nflverse files no stat-file build reads, so they sit under `_raw/` beside the
// ones it does: season-grain player stats, play charting and season QBR.

import { assetUrl } from '@/lib/nflverse/assets';
import { parseCsvHeader } from '@/lib/nflverse/csv';
import type { SourceId } from '@/lib/nflverse/source-contract';
import { classifyMissingAsset, isPublishedSeason } from '@/lib/nflverse/source-coverage';
import type { RawArchive } from './raw-archive';

interface Asset {
  source: SourceId;
  season: number;
  url: string;
}

function unbuiltAssets(seasons: readonly number[]): Asset[] {
  const perSeason = (source: SourceId, tag: string, prefix: string): Asset[] =>
    seasons
      .filter((season) => isPublishedSeason(source, season))
      .map((season) => ({ source, season, url: assetUrl(tag, `${prefix}_${season}.csv`) }));
  return [
    ...perSeason('stats_player_regpost', 'stats_player', 'stats_player_regpost'),
    ...perSeason('ftn_charting', 'ftn_charting', 'ftn_charting'),
    // One whole-history file; the season only matters for classifying a 404.
    {
      source: 'espn_qbr_season',
      season: Math.max(...seasons),
      url: assetUrl('espn_data', 'qbr_season_level.csv'),
    },
  ];
}

export async function archiveUnbuiltSources(opts: {
  seasons: readonly number[];
  latestCompletedSeason: number;
  archive: RawArchive;
  fetch: (url: string) => Promise<string>;
  releaseUpdatedAt?: (url: string) => Promise<string | undefined>;
}): Promise<{ archived: string[]; skipped: string[] }> {
  const archived: string[] = [];
  const skipped: string[] = [];
  for (const { source, season, url } of unbuiltAssets(opts.seasons)) {
    let text: string;
    try {
      text = await opts.fetch(url);
    } catch (error) {
      const missing = /^404\b/.test((error as Error).message);
      if (missing && classifyMissingAsset(source, season, opts.latestCompletedSeason) === 'skip') {
        skipped.push(url);
        continue;
      }
      throw error;
    }
    await opts.archive.store(url, text, {
      headerColumns: parseCsvHeader(text),
      releaseUpdatedAt: await opts.releaseUpdatedAt?.(url),
    });
    if ((await opts.archive.read(url)) !== text) {
      throw new Error(`archived copy of ${url} did not read back`);
    }
    archived.push(url);
  }
  return { archived, skipped };
}
