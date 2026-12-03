import { describe, expect, it } from 'vitest';
import { archiveUnbuiltSources } from './archive-sources';
import { createRawArchive } from './raw-archive';
import { MemoryStatFileTarget } from './targets';

const RELEASE = 'https://github.com/nflverse/nflverse-data/releases/download';

function setup(missing: string[] = []) {
  const archive = createRawArchive(new MemoryStatFileTarget());
  const fetched: string[] = [];
  const fetch = async (url: string) => {
    fetched.push(url);
    if (missing.some((name) => url.endsWith(name))) throw new Error(`404 ${url}`);
    return `season,week\n2024,1\n`;
  };
  return { archive, fetch, fetched };
}

describe('archiveUnbuiltSources', () => {
  it('archives season stats and charting per season, and season QBR once', async () => {
    const { archive, fetch, fetched } = setup();
    const result = await archiveUnbuiltSources({
      seasons: [2021, 2022],
      latestCompletedSeason: 2025,
      archive,
      fetch,
    });
    expect(fetched).toEqual([
      `${RELEASE}/stats_player/stats_player_regpost_2021.csv`,
      `${RELEASE}/stats_player/stats_player_regpost_2022.csv`,
      `${RELEASE}/ftn_charting/ftn_charting_2022.csv`,
      `${RELEASE}/espn_data/qbr_season_level.csv`,
    ]);
    expect(result.archived).toEqual(fetched);
    expect(await archive.read(fetched[2])).toBe('season,week\n2024,1\n');
  });

  it('skips a file the in-progress season has not published yet', async () => {
    const { archive, fetch } = setup(['ftn_charting_2026.csv']);
    const result = await archiveUnbuiltSources({
      seasons: [2026],
      latestCompletedSeason: 2025,
      archive,
      fetch,
    });
    expect(result.skipped).toEqual([`${RELEASE}/ftn_charting/ftn_charting_2026.csv`]);
    expect(result.archived).toHaveLength(2);
  });

  it('fails when a published season is missing', async () => {
    const { archive, fetch } = setup(['stats_player_regpost_2024.csv']);
    await expect(
      archiveUnbuiltSources({ seasons: [2024], latestCompletedSeason: 2025, archive, fetch })
    ).rejects.toThrow('404');
  });

  it('fails when a stored file does not read back', async () => {
    const { archive, fetch } = setup();
    await expect(
      archiveUnbuiltSources({
        seasons: [2024],
        latestCompletedSeason: 2025,
        archive: { ...archive, read: async () => null },
        fetch,
      })
    ).rejects.toThrow('did not read back');
  });
});
