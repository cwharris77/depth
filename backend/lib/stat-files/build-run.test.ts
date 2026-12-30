import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import {
  mergeManifestSources,
  MissingCheckpointError,
  runStatFileBuild,
  UPLOAD_CONCURRENCY,
  ShrinkGuardError,
  type SeasonBuild,
} from './build-run';
import {
  manifestKey,
  playerHighlightsKey,
  playerSeasonsKey,
  recordCheckpointKey,
  recordsKey,
  seasonCheckpointKey,
  seasonLeadersKey,
  starterCheckpointKey,
  teamCheckpointKey,
  teamSeasonStatsKey,
  usageCheckpointKey,
  teamSeasonsKey,
} from './layout';
import type { PlayerGameRow } from './player-games';
import type { PlayerSeasonRow } from './player-seasons';
import type { RecordGameRow } from './records';
import type { StatFileHeaders, StatFileTarget } from './publish';
import { MemoryStatFileTarget } from './targets';
import type { TeamGameRow } from './team-seasons';

/** A memory target that records every `put`, so a test can assert nothing was uploaded. */
class RecordingTarget extends MemoryStatFileTarget {
  puts: string[] = [];
  override async put(key: string, body: Uint8Array, headers: StatFileHeaders): Promise<void> {
    this.puts.push(key);
    await super.put(key, body, headers);
  }
}

/** A recording target that can pretend an object was never written. */
class HidingTarget extends RecordingTarget {
  hidden = new Set<string>();
  override async get(key: string): Promise<Uint8Array | null> {
    return this.hidden.has(key) ? null : super.get(key);
  }
}

function seasonRows(season: number, players: number): PlayerSeasonRow[] {
  return Array.from({ length: players }, (_, i) => ({
    player_id: `p${i}`,
    season,
    season_type: 'REG' as const,
    team: 'bills',
    box: { passing_yards: season + i },
    pfr: { carries: i },
  }));
}

function gameRows(season: number, players: number): PlayerGameRow[] {
  return seasonRows(season, players).map((row) => ({
    player_id: row.player_id,
    season,
    season_type: 'REG' as const,
    week: 1,
    team: row.team,
    box: { passing_yards: 1 },
  }));
}

const SOURCES = { stats_player_week: { min_season: 2023, max_season: 2025, crosswalk_misses: 0 } };

function options(
  target: StatFileTarget,
  seasons: number[],
  build: (season: number) => Promise<SeasonBuild> = async (season) => ({
    rows: seasonRows(season, 20),
    games: gameRows(season, 20),
  }),
  extra: Partial<Parameters<typeof runStatFileBuild>[0]> = {}
) {
  return {
    target,
    seasons,
    expectedSeasons: [2023, 2024, 2025],
    completedSeason: 2025,
    buildSeason: build,
    sources: () => SOURCES,
    now: () => new Date('2026-01-01T00:00:00Z'),
    ...extra,
  };
}

const body = async (target: StatFileTarget, key: string) =>
  gunzipSync(Buffer.from((await target.get(key))!)).toString('utf8');

describe('runStatFileBuild', () => {
  it('publishes season ledgers, game logs, checkpoints and the manifest', async () => {
    const target = new RecordingTarget();
    const result = await runStatFileBuild(options(target, [2023, 2024, 2025]));
    expect(result.playerFiles).toBe(20);
    expect(result.gameFiles).toBe(60);
    expect(target.puts).toContain(playerSeasonsKey('p0'));
    expect(target.puts).toContain(seasonCheckpointKey(2024));
    expect(target.puts[target.puts.length - 2]).toBe(manifestKey());
  });

  it('writes a leaders file for every season, including ones outside the rebuild window', async () => {
    const target = new RecordingTarget();
    const numericIds = async (season: number) => ({
      rows: seasonRows(season, 20).map((row, i) => ({ ...row, player_id: String(i + 1) })),
      games: [],
    });
    await runStatFileBuild(options(target, [2023, 2024, 2025], numericIds));
    const bare = new RecordingTarget();
    for (const season of [2023, 2024, 2025]) {
      const key = seasonCheckpointKey(season);
      await bare.put(key, (await target.get(key))!, {
        contentType: 'application/json',
        cacheControl: 'no-store',
      });
    }
    bare.puts = [];
    await runStatFileBuild(options(bare, [2025], numericIds));
    expect(bare.puts).toContain(seasonLeadersKey(2023));
    expect(JSON.parse(await body(bare, seasonLeadersKey(2025))).players['1']).toEqual([
      0, 0, 2025, 0, 0, 0, 0, 0, 0, 0,
    ]);
    expect(await body(bare, seasonLeadersKey(2025))).not.toContain('\n ');
  });

  it('uploads concurrently but never starts the manifest before the other objects finish', async () => {
    let inFlight = 0;
    let peak = 0;
    let finished = 0;
    let manifestStartedAfter = -1;
    class SlowTarget extends RecordingTarget {
      override async put(key: string, body: Uint8Array, headers: StatFileHeaders): Promise<void> {
        if (key === manifestKey()) manifestStartedAfter = finished;
        inFlight++;
        peak = Math.max(peak, inFlight);
        await new Promise((resolve) => setTimeout(resolve, 1));
        inFlight--;
        finished++;
        await super.put(key, body, headers);
      }
    }
    const target = new SlowTarget();
    await runStatFileBuild(options(target, [2023, 2024, 2025]));
    expect(peak).toBeGreaterThan(1);
    expect(peak).toBeLessThanOrEqual(UPLOAD_CONCURRENCY);
    expect(manifestStartedAfter).toBe(target.puts.length - 2);
  });

  it('fails naming the backfill command when a needed checkpoint is missing, uploading nothing', async () => {
    const target = new RecordingTarget();
    await runStatFileBuild(options(target, [2023, 2024, 2025]));
    const bare = new RecordingTarget();
    await expect(runStatFileBuild(options(bare, [2025]))).rejects.toThrow(MissingCheckpointError);
    await expect(runStatFileBuild(options(bare, [2025]))).rejects.toThrow(
      /--seasons 2023-2024 --target r2/
    );
    expect(bare.puts).toEqual([]);
  });

  it('rebuilds a daily window from stored checkpoints to the same ledgers as a full build', async () => {
    const full = new RecordingTarget();
    await runStatFileBuild(options(full, [2023, 2024, 2025]));
    const before = await body(full, playerSeasonsKey('p3'));

    full.puts = [];
    const daily = await runStatFileBuild(options(full, [2025]));

    expect(await body(full, playerSeasonsKey('p3'))).toBe(before);
    expect(full.puts.filter((key) => key.includes('/players/'))).toEqual([]);
    expect(daily.uploaded).toBe(0);
  });

  it('uploads zero objects when a season fails to build', async () => {
    const target = new RecordingTarget();
    await expect(
      runStatFileBuild(
        options(target, [2023, 2024, 2025], async (season) => {
          if (season === 2025) throw new Error('missing required column');
          return { rows: seasonRows(season, 20), games: [] };
        })
      )
    ).rejects.toThrow('missing required column');
    expect(target.puts).toEqual([]);
  });

  it('uploads zero objects when the shrink guard trips', async () => {
    const target = new RecordingTarget();
    await runStatFileBuild(options(target, [2023, 2024, 2025]));
    target.puts = [];

    await expect(
      runStatFileBuild(
        options(target, [2024], async (season) => ({ rows: seasonRows(season, 10), games: [] }))
      )
    ).rejects.toThrow(ShrinkGuardError);
    expect(target.puts).toEqual([]);
  });

  it('lets --allow-shrink override only the named season', async () => {
    const target = new RecordingTarget();
    await runStatFileBuild(options(target, [2023, 2024, 2025]));
    target.puts = [];
    const shrunk = async (season: number) => ({ rows: seasonRows(season, 10), games: [] });

    const result = await runStatFileBuild(options(target, [2024], shrunk, { allowShrink: [2024] }));
    expect(result.overridden.length).toBeGreaterThan(0);
    expect(target.puts).toContain(seasonCheckpointKey(2024));

    await expect(
      runStatFileBuild(options(target, [2023, 2024], shrunk, { allowShrink: [2024] }))
    ).rejects.toThrow(/2023:/);
  });

  it('treats a season after the completed one as in progress, so it may only grow', async () => {
    const target = new RecordingTarget();
    const run = (players: number) =>
      runStatFileBuild(
        options(
          target,
          [2026],
          async (season) => ({ rows: seasonRows(season, players), games: [] }),
          { expectedSeasons: [2026] }
        )
      );
    await run(20);
    await expect(run(19)).rejects.toThrow(ShrinkGuardError);
    await expect(run(25)).resolves.toBeDefined();
  });

  it('keeps the in-progress season when a partial rebuild leaves it out', async () => {
    const target = new RecordingTarget();
    const teams = {
      expectedSeasons: [2023, 2024, 2025],
      buildSeason: async (season: number): Promise<TeamGameRow[]> => [
        {
          team: 'bills',
          season,
          season_type: 'REG',
          week: 1,
          game_id: `${season}_1`,
          opponent: 'jets',
          offense: { passing_yards: 200 },
          allowed: { passing_yards: 150 },
        },
      ],
    };
    const records = {
      expectedSeasons: [2023, 2024, 2025],
      buildSeason: async (season: number): Promise<RecordGameRow[]> => [
        { player_id: 'p0', season, week: 1, team: 'bills', stats: { rushing_yards: season } },
      ],
    };
    const extra = { teams, records };
    await runStatFileBuild(
      options(target, [2023, 2024, 2025, 2026], undefined, {
        teams: { ...teams, expectedSeasons: [2023, 2024, 2025, 2026] },
        records: { ...records, expectedSeasons: [2023, 2024, 2025, 2026] },
      })
    );
    const keys = [playerSeasonsKey('p0'), teamSeasonsKey('bills'), recordsKey('rushing_yards')];
    const before = await Promise.all(keys.map((key) => body(target, key)));

    await runStatFileBuild(options(target, [2024], undefined, extra));

    expect(await Promise.all(keys.map((key) => body(target, key)))).toEqual(before);
  });
});

describe('mergeManifestSources', () => {
  it('widens coverage and keeps sources a window did not touch', () => {
    expect(
      mergeManifestSources(
        {
          a: { min_season: 1999, max_season: 2024, crosswalk_misses: 5 },
          b: { min_season: 2016, max_season: 2024, crosswalk_misses: 1 },
        },
        { a: { min_season: 2025, max_season: 2025, crosswalk_misses: 2 } }
      )
    ).toEqual({
      a: { min_season: 1999, max_season: 2025, crosswalk_misses: 2 },
      b: { min_season: 2016, max_season: 2024, crosswalk_misses: 1 },
    });
  });
});

describe('runStatFileBuild team files', () => {
  const teamRows = (season: number, games: number): TeamGameRow[] =>
    Array.from({ length: games }, (_, i) => ({
      team: 'bills',
      season,
      season_type: 'REG' as const,
      week: i + 1,
      game_id: `${season}_${i}`,
      opponent: 'jets',
      offense: { passing_yards: 200 },
      allowed: { passing_yards: 150 },
    }));
  const teamsOption = (built: number[], games = 4) => ({
    expectedSeasons: [2023, 2024, 2025],
    buildSeason: async (season: number) => {
      built.push(season);
      return teamRows(season, games);
    },
  });

  it('publishes a file per team with checkpoints in the same upload', async () => {
    const target = new RecordingTarget();
    const built: number[] = [];
    const result = await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { teams: teamsOption(built) })
    );
    expect(result.teamFiles).toBe(1);
    expect(built).toEqual([2023, 2024, 2025]);
    expect(target.puts).toContain(teamSeasonsKey('bills'));
    expect(target.puts).toContain(teamCheckpointKey(2024));
    const file = JSON.parse(await body(target, teamSeasonsKey('bills')));
    expect(file.seasons.map((s: { season: number }) => s.season)).toEqual([2025, 2024, 2023]);
  });

  it('writes no team keys unless team files are enabled', async () => {
    const target = new RecordingTarget();
    const result = await runStatFileBuild(options(target, [2023, 2024, 2025]));
    expect(result.teamFiles).toBe(0);
    expect(
      target.puts.filter((key) => key.includes('/teams/') || key.includes('team-rows'))
    ).toEqual([]);
  });

  it('reads stored team checkpoints outside the window and builds a missing one', async () => {
    const target = new HidingTarget();
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { teams: teamsOption([]) })
    );
    const built: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { teams: teamsOption(built) }));
    expect(built).toEqual([2025]);

    target.hidden.add(teamCheckpointKey(2023));
    const healed: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { teams: teamsOption(healed) }));
    expect(healed).toEqual([2023, 2025]);
  });

  const withUsage = (built: number[]) => ({
    ...teamsOption([]),
    buildUsageSeason: async (season: number) => {
      built.push(season);
      return [{ name: 'A', player_id: 'a', stats: { attempts: 30 }, team: 'bills', week: 1 }];
    },
  });

  it('checkpoints usage rows, rereading stored ones and building a missing one', async () => {
    const target = new HidingTarget();
    const first: number[] = [];
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { teams: withUsage(first) })
    );
    expect(first).toEqual([2023, 2024, 2025]);
    expect(await target.get(usageCheckpointKey(2024))).not.toBeNull();

    const built: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { teams: withUsage(built) }));
    expect(built).toEqual([2025]);

    target.hidden.add(usageCheckpointKey(2023));
    const healed: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { teams: withUsage(healed) }));
    expect(healed).toEqual([2023, 2025]);
    const file = JSON.parse(await body(target, teamSeasonsKey('bills')));
    expect(file.seasons[0].derived.factors[0].kind).toBe('qb-starts');
  });

  it('checkpoints starters and credits the start to them', async () => {
    const target = new HidingTarget();
    const built: number[] = [];
    const withStarters = {
      ...withUsage([]),
      buildStarterSeason: async (season: number) => {
        built.push(season);
        return [{ name: 'B', player_id: 'b', team: 'bills', week: 1 }];
      },
    };
    await runStatFileBuild(options(target, [2023, 2024, 2025], undefined, { teams: withStarters }));
    expect(await target.get(starterCheckpointKey(2024))).not.toBeNull();
    built.length = 0;
    await runStatFileBuild(options(target, [2025], undefined, { teams: withStarters }));
    expect(built).toEqual([2025]);
    const file = JSON.parse(await body(target, teamSeasonsKey('bills')));
    expect(file.seasons[0].derived.factors[0].player.espn_id).toBe('b');
  });

  it('uploads nothing when a season of starters shrinks past the guard', async () => {
    const target = new RecordingTarget();
    const starters = (count: number) => ({
      ...withUsage([]),
      buildStarterSeason: async () =>
        Array.from({ length: count }, (_, i) => ({
          name: 'B',
          player_id: 'b',
          team: 'bills',
          week: i + 1,
        })),
    });
    await runStatFileBuild(options(target, [2023, 2024, 2025], undefined, { teams: starters(10) }));
    const before = target.puts.length;
    await expect(
      runStatFileBuild(options(target, [2024], undefined, { teams: starters(3) }))
    ).rejects.toBeInstanceOf(ShrinkGuardError);
    expect(target.puts.length).toBe(before);
  });

  it('uploads nothing when a team season shrinks past the guard', async () => {
    const target = new RecordingTarget();
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { teams: teamsOption([], 10) })
    );
    const before = target.puts.length;
    await expect(
      runStatFileBuild(options(target, [2024], undefined, { teams: teamsOption([], 5) }))
    ).rejects.toBeInstanceOf(ShrinkGuardError);
    expect(target.puts.length).toBe(before);
  });

  const rankRows = {
    record: [
      {
        team_id: 'bills',
        season: 2023,
        win_percent: 0.5,
        points_for: 300,
        points_against: 250,
        point_differential: 50,
      },
      {
        team_id: 'jets',
        season: 2023,
        win_percent: 0.5,
        points_for: 250,
        points_against: 270,
        point_differential: 0,
      },
    ],
    metrics: [],
    line: [],
  };

  it('stages slim team-season files beside seasons.json with the same derived block', async () => {
    const target = new RecordingTarget();
    const result = await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, {
        teams: { ...teamsOption([]), rankRows },
      })
    );
    expect(result.teamSeasonStatsFiles).toBe(4);
    expect(target.puts).toContain(teamSeasonStatsKey('bills', 2025));
    expect(target.puts).toContain(teamSeasonStatsKey('jets', 2023));
    const seasons = JSON.parse(await body(target, teamSeasonsKey('bills')));
    const slim = JSON.parse(await body(target, teamSeasonStatsKey('bills', 2025)));
    expect(slim.season).toBe(2025);
    expect(slim.team_id).toBe('bills');
    expect(slim.schema_version).toBe(1);
    expect(slim.derived).toEqual(
      seasons.seasons.find((entry: { season: number }) => entry.season === 2025).derived
    );
    expect(slim).not.toHaveProperty('games');
    expect(slim).not.toHaveProperty('league_ranks');
    const ranked = JSON.parse(await body(target, teamSeasonStatsKey('bills', 2023)));
    expect(ranked.league_ranks).toEqual({
      point_differential: 1,
      points_against: 1,
      points_for: 1,
      tied: ['win_percent'],
      win_percent: 1,
    });
    const ranksOnly = JSON.parse(await body(target, teamSeasonStatsKey('jets', 2023)));
    expect(ranksOnly).not.toHaveProperty('derived');
    expect(ranksOnly.league_ranks.win_percent).toBe(1);
  });

  it('writes derived-only slim files without rank inputs and skips unchanged uploads', async () => {
    const target = new RecordingTarget();
    const blind = await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { teams: teamsOption([]) })
    );
    expect(blind.teamSeasonStatsFiles).toBe(3);
    const slim = JSON.parse(await body(target, teamSeasonStatsKey('bills', 2025)));
    expect(slim.derived).toBeDefined();
    expect(slim).not.toHaveProperty('league_ranks');

    const ranked = new RecordingTarget();
    await runStatFileBuild(
      options(ranked, [2023, 2024, 2025], undefined, {
        teams: { ...teamsOption([]), rankRows },
      })
    );
    const again = await runStatFileBuild(
      options(ranked, [2023, 2024, 2025], undefined, {
        teams: { ...teamsOption([]), rankRows },
      })
    );
    expect(again.uploaded).toBe(0);
    expect(again.skipped).toBeGreaterThan(0);
  });
});

describe('record files', () => {
  const recordRows = (season: number, rows = 4): RecordGameRow[] =>
    Array.from({ length: rows }, (_, i) => ({
      player_id: `p${i}`,
      season,
      week: 1,
      team: 'bills',
      stats: { rushing_yards: 50 + i * 10 + (season - 2022) },
    }));
  const recordsOption = (built: number[], rows = 4) => ({
    expectedSeasons: [2023, 2024, 2025],
    buildSeason: async (season: number) => {
      built.push(season);
      return recordRows(season, rows);
    },
  });

  it('publishes a file per stat and a highlights file per player, with checkpoints', async () => {
    const target = new RecordingTarget();
    const built: number[] = [];
    const result = await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { records: recordsOption(built) })
    );
    expect(result.recordFiles).toBe(6);
    expect(result.highlightFiles).toBe(4);
    expect(built).toEqual([2023, 2024, 2025]);
    expect(target.puts).toContain(recordsKey('rushing_yards'));
    expect(target.puts).toContain(playerHighlightsKey('p3'));
    expect(target.puts).toContain(recordCheckpointKey(2024));
    const file = JSON.parse(await body(target, recordsKey('rushing_yards')));
    expect(file.coverage).toEqual({ from_season: 2023, to_season: 2025 });
    expect(file.scope).toBe('REG');
  });

  it('hands the built records and every season of rows to onBuilt', async () => {
    const target = new RecordingTarget();
    const calls: { stats: number; seasons: number[] }[] = [];
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, {
        records: {
          ...recordsOption([]),
          onBuilt: (built, rowsBySeason) => {
            calls.push({
              stats: built.records.size,
              seasons: [...rowsBySeason.keys()].sort((a, b) => a - b),
            });
          },
        },
      })
    );
    expect(calls).toEqual([{ stats: 6, seasons: [2023, 2024, 2025] }]);
  });

  it('writes no record keys unless record files are enabled', async () => {
    const target = new RecordingTarget();
    const result = await runStatFileBuild(options(target, [2023, 2024, 2025]));
    expect(result.recordFiles).toBe(0);
    expect(
      target.puts.filter((key) => key.includes('/records/') || key.includes('record-rows'))
    ).toEqual([]);
  });

  it('reads stored record checkpoints outside the window and builds a missing one', async () => {
    const target = new HidingTarget();
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { records: recordsOption([]) })
    );
    const built: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { records: recordsOption(built) }));
    expect(built).toEqual([2025]);

    target.hidden.add(recordCheckpointKey(2023));
    const healed: number[] = [];
    await runStatFileBuild(options(target, [2025], undefined, { records: recordsOption(healed) }));
    expect(healed).toEqual([2023, 2025]);
  });

  it('uploads nothing when a record season shrinks past the guard', async () => {
    const target = new RecordingTarget();
    await runStatFileBuild(
      options(target, [2023, 2024, 2025], undefined, { records: recordsOption([], 10) })
    );
    const before = target.puts.length;
    await expect(
      runStatFileBuild(options(target, [2024], undefined, { records: recordsOption([], 5) }))
    ).rejects.toBeInstanceOf(ShrinkGuardError);
    expect(target.puts.length).toBe(before);
  });
});
