import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { gunzipSync, gzipSync } from 'node:zlib';
import { afterEach, describe, expect, it, vi } from 'vitest';
import * as rosterHistory from '../nflverse/roster-history';
import { sourceContract } from '../nflverse/source-contract';
import { NFLVERSE_TEAM_CODES } from '../nflverse/team-codes';
import { FileSystemStatFileTarget, MemoryStatFileTarget } from '../stat-files/targets';
import {
  createRosterTarget,
  parseRosterBuildArgs,
  ROSTER_MANIFEST_KEY,
  rosterKey,
  runRosterFileBuild,
  type RosterFilesManifest,
} from './publish';

const CODES =
  'ARI ATL BAL BUF CAR CHI CIN CLE DAL DEN DET GB HOU IND JAX KC LA LAC LV MIA MIN NE NO NYG NYJ PHI PIT SEA SF TB TEN WAS'.split(
    ' '
  );

const ROSTER_HEADER =
  'season,team,position,depth_chart_position,jersey_number,full_name,height,weight,college,gsis_id,espn_id,headshot_url';

function csv(header: string, rows: string[]): string {
  return `${[header, ...rows].join('\n')}\n`;
}

function rosterCsv(season: number, codes = CODES, extra: string[] = []): string {
  const teams = season < 2002 ? codes.filter((code) => code !== 'HOU') : codes;
  const rows = teams.map(
    (code, i) => `${season},${code},QB,QB,3,Player ${code},71,206,State,g-${code},${100 + i},`
  );
  return csv(ROSTER_HEADER, [...rows, ...extra]);
}

const STATS_CSV = csv(sourceContract('stats_player_reg').columns.join(','), [
  sourceContract('stats_player_reg')
    .columns.map((column) => (column === 'player_id' ? 'g-SEA' : '0'))
    .join(','),
]);

const DEPTH_CSV = csv(
  'season,club_code,week,game_type,depth_team,formation,gsis_id,depth_position',
  ['2013,SEA,1,REG,1,Offense,g-SEA,QB']
);

const SNAPSHOT_DEPTH_CSV = csv('dt,team,gsis_id,pos_grp,pos_abb,pos_rank', [
  '2026-09-01T00:00:00Z,SEA,g-SEA,Base 4-3 D,LDE,1',
]);

function sources(seasons: number[], overrides: Record<string, string | null> = {}) {
  const files: Record<string, string | null> = {
    'players.csv': csv('gsis_id,pfr_id,espn_id', ['g-SEA,p,127']),
  };
  for (const season of seasons) {
    files[`roster_${season}.csv`] = rosterCsv(season);
    files[`stats_player_reg_${season}.csv`] = STATS_CSV;
    if (season >= 2001) {
      files[`depth_charts_${season}.csv`] = season > 2024 ? SNAPSHOT_DEPTH_CSV : DEPTH_CSV;
    }
  }
  Object.assign(files, overrides);
  const requested: string[] = [];
  const fetchText = async (url: string): Promise<string> => {
    const file = url.slice(url.lastIndexOf('/') + 1);
    requested.push(file);
    const text = files[file];
    if (text === undefined || text === null) throw new Error(`404 ${url}`);
    return text;
  };
  return { fetchText, requested };
}

function run(
  target: MemoryStatFileTarget | FileSystemStatFileTarget,
  seasons: number[],
  overrides: Record<string, string | null> = {},
  options: { overlays?: unknown; now?: string } = {}
) {
  return runRosterFileBuild({
    target,
    seasons,
    fetchText: sources(seasons, overrides).fetchText,
    overlays: options.overlays ?? {},
    completedSeason: 2025,
    now: options.now ?? '2026-01-01T00:00:00.000Z',
  });
}

async function text(target: MemoryStatFileTarget | FileSystemStatFileTarget, key: string) {
  const bytes = await target.get(key);
  if (!bytes) throw new Error(`missing ${key}`);
  return gunzipSync(bytes).toString('utf8');
}

async function manifest(target: MemoryStatFileTarget): Promise<RosterFilesManifest> {
  return JSON.parse(await text(target, ROSTER_MANIFEST_KEY));
}

afterEach(() => vi.restoreAllMocks());

describe('runRosterFileBuild', () => {
  it('covers every team code in the fixtures', () => {
    expect(new Set(CODES.map((code) => NFLVERSE_TEAM_CODES[code])).size).toBe(32);
  });

  it('writes gzip roster objects and the roster manifest to a local directory', async () => {
    const dir = await mkdtemp(join(tmpdir(), 'roster-files-'));
    try {
      const target = new FileSystemStatFileTarget(dir);
      const result = await run(target, [2013]);

      expect(result).toEqual({ uploaded: 32, skipped: 0 });
      const roster = JSON.parse(await text(target, 'v1/rosters/2013/seahawks.json'));
      expect(Object.keys(roster.players)).toEqual(['127']);
      expect(await target.headersFor(rosterKey(2013, 'seahawks'))).toEqual({
        contentType: 'application/json',
        contentEncoding: 'gzip',
        cacheControl: 'public, max-age=3600',
      });
      const bytes = await readFile(join(dir, 'v1/rosters/manifest.json'));
      expect(JSON.parse(gunzipSync(bytes).toString('utf8')).seasons).toEqual([2013]);
      expect(await target.get('v1/manifest.json')).toBeNull();

      const first = await text(target, rosterKey(2013, 'seahawks'));
      expect(await run(target, [2013])).toEqual({ uploaded: 0, skipped: 32 });
      expect(await text(target, rosterKey(2013, 'seahawks'))).toBe(first);
    } finally {
      await rm(dir, { recursive: true, force: true });
    }
  });

  it('keeps every roster body identical on a second run', async () => {
    const target = new MemoryStatFileTarget();
    await run(target, [1999, 2013]);
    const keys = target.keys().filter((key) => key !== ROSTER_MANIFEST_KEY);
    const before = await Promise.all(keys.map((key) => text(target, key)));

    await run(target, [1999, 2013], {}, { now: '2026-02-01T00:00:00.000Z' });

    expect(keys).toHaveLength(63);
    expect(await Promise.all(keys.map((key) => text(target, key)))).toEqual(before);
    expect((await manifest(target)).generated_at).toBe('2026-02-01T00:00:00.000Z');
  });

  it('reports counts and source coverage per season', async () => {
    const target = new MemoryStatFileTarget();
    const extra = [
      '1999,SEA,QB,QB,4,No Espn,71,206,State,g-none,,',
      '1999,XXX,QB,QB,4,No Team,71,206,State,g-x,5,',
    ];
    await run(target, [1999], { 'roster_1999.csv': rosterCsv(1999, CODES, extra) });

    const entry = (await manifest(target)).by_season['1999'];
    expect(entry).toMatchObject({
      input: 33,
      written: 31,
      dropped: 2,
      unresolved_espn_id: 1,
      dropped_by_reason: { unknown_team: 1, unresolved_espn_id: 1 },
      sources: {
        players: { status: 'fetched', rows: 1 },
        rosters: { status: 'fetched', rows: 33 },
        stats_player_reg: { status: 'fetched', rows: 1 },
        depth_charts: { status: 'verified_absent', rows: 0 },
      },
    });
    expect(Object.keys(entry.dropped_by_reason)).toEqual(['unknown_team', 'unresolved_espn_id']);
    expect(entry.team_ids).toHaveLength(31);
  });

  it('fetches players.csv once and no depth chart before 2001', async () => {
    const { fetchText, requested } = sources([2000, 2001]);
    await runRosterFileBuild({
      target: new MemoryStatFileTarget(),
      seasons: [2000, 2001],
      fetchText,
      overlays: {},
      completedSeason: 2025,
      now: '2026-01-01T00:00:00.000Z',
    });
    expect(requested.filter((file) => file === 'players.csv')).toHaveLength(1);
    expect(requested).not.toContain('depth_charts_2000.csv');
    expect(requested).toContain('depth_charts_2001.csv');
  });

  it('tolerates unpublished stats only for a season that has not completed', async () => {
    const target = new MemoryStatFileTarget();
    await run(target, [2026], { 'stats_player_reg_2026.csv': null });
    expect((await manifest(target)).by_season['2026'].sources.stats_player_reg).toEqual({
      status: 'not_yet_published',
      rows: 0,
    });
  });

  it('preserves manifest entries and files of seasons outside the window', async () => {
    const target = new MemoryStatFileTarget();
    await run(target, [2014]);
    const earlier = (await manifest(target)).by_season['2014'];
    await run(target, [2013]);

    const next = await manifest(target);
    expect(next.seasons).toEqual([2013, 2014]);
    expect(next.by_season['2014']).toEqual(earlier);
    expect(target.keys()).toContain(rosterKey(2014, 'seahawks'));
  });

  it.each([
    ['a missing roster', { 'roster_2014.csv': null }, /404/],
    ['missing completed-season stats', { 'stats_player_reg_2014.csv': null }, /404/],
    ['a missing depth chart', { 'depth_charts_2014.csv': null }, /404/],
    ['a missing players file', { 'players.csv': null }, /404/],
    ['a malformed roster', { 'roster_2014.csv': '<html></html>\n' }, /missing column/],
    ['a malformed depth chart', { 'depth_charts_2014.csv': '<html></html>\n' }, /missing column/],
    ['malformed stats', { 'stats_player_reg_2014.csv': 'a,b\n1,2\n' }, /missing column/],
    ['an empty players file', { 'players.csv': 'gsis_id,pfr_id,espn_id\n' }, /players/],
    [
      'a season missing a team',
      { 'roster_2014.csv': rosterCsv(2014, CODES.slice(1)) },
      /cardinals/,
    ],
  ])('writes nothing after %s', async (_, overrides, message) => {
    const target = new MemoryStatFileTarget();
    await expect(run(target, [2013, 2014], overrides)).rejects.toThrow(message);
    expect(target.keys()).toEqual([]);
  });

  it('writes nothing when a source row vanishes without a drop reason', async () => {
    const transform = rosterHistory.toRosterHistoryRows;
    vi.spyOn(rosterHistory, 'toRosterHistoryRows').mockImplementation((...args) => {
      const result = transform(...args);
      return { ...result, rows: result.rows.slice(1) };
    });
    const target = new MemoryStatFileTarget();
    await expect(run(target, [2013])).rejects.toThrow(/conservation/);
    expect(target.keys()).toEqual([]);
  });

  it('writes nothing for an overlay naming an unknown player', async () => {
    const target = new MemoryStatFileTarget();
    const overlays = { '2013': { seahawks: { '999': { identity: {} } } } };
    await expect(run(target, [2013], {}, { overlays })).rejects.toThrow(/overlay/);
    expect(target.keys()).toEqual([]);
  });

  it('merges previously published values over new source values', async () => {
    const target = new MemoryStatFileTarget();
    const overlays = {
      '2013': {
        seahawks: {
          '127': { identity: { college: { state: 'verified_absent', provenance: 'overlay' } } },
        },
      },
    };
    await run(target, [2013], {}, { overlays });
    await run(target, [2013]);

    const roster = JSON.parse(await text(target, rosterKey(2013, 'seahawks')));
    expect(roster.players['127'].identity.college.state).toBe('verified_absent');
  });

  it('fails when a previously published team file has disappeared', async () => {
    const target = new MemoryStatFileTarget();
    await run(target, [2013]);
    const copy = new MemoryStatFileTarget();
    for (const key of target.keys()) {
      if (key === rosterKey(2013, 'seahawks')) continue;
      const body = await target.get(key);
      const stored = target.headersFor(key);
      if (!body || !stored) throw new Error(`missing ${key}`);
      await copy.put(key, body, stored);
    }
    const keys = copy.keys();

    await expect(run(copy, [2013])).rejects.toThrow(/seahawks/);
    expect(copy.keys()).toEqual(keys);
  });

  it('fails on an unreadable previously published file instead of overwriting it', async () => {
    const target = new MemoryStatFileTarget();
    const headers = { contentType: 'application/json', cacheControl: 'no-store' };
    await target.put(rosterKey(2013, 'seahawks'), gzipSync('not json'), headers);
    await expect(run(target, [2013])).rejects.toThrow(/seahawks/);
    expect(target.keys()).toEqual([rosterKey(2013, 'seahawks')]);
  });
});

describe('parseRosterBuildArgs', () => {
  it('defaults to a local build', () => {
    expect(parseRosterBuildArgs(['--seasons', '2013-2014'], {})).toEqual({
      seasons: [2013, 2014],
      target: 'fs',
      out: '.stat-files',
    });
  });

  it('accepts only the configured staging bucket for r2', () => {
    const env = { R2_BUCKET_STAGING: 'stage', R2_BUCKET: 'prod' };
    const r2 = ['--seasons', '2013', '--target', 'r2'];
    expect(parseRosterBuildArgs([...r2, '--bucket', 'stage'], env)).toMatchObject({
      target: 'r2',
      bucket: 'stage',
    });
    expect(() => parseRosterBuildArgs([...r2, '--bucket', 'prod'], env)).toThrow(/staging/);
    expect(() => parseRosterBuildArgs(r2, env)).toThrow(/--bucket/);
    expect(() => parseRosterBuildArgs([...r2, '--bucket', 'stage'], {})).toThrow(
      /R2_BUCKET_STAGING/
    );
    expect(() =>
      parseRosterBuildArgs([...r2, '--bucket', 'prod'], {
        R2_BUCKET_STAGING: 'prod',
        R2_BUCKET_PROD: 'prod',
      })
    ).toThrow(/production/);
  });

  it.each([
    [[], /--seasons/],
    [['--seasons', '1998'], /1999/],
    [['--seasons', '2013', '--target', 's3'], /--target/],
    [['--seasons', '2013', '--target=r2'], /unknown argument/],
    [['--seasons', '2013', '--out'], /--out/],
  ])('rejects %j', (argv, message) => {
    expect(() => parseRosterBuildArgs(argv, {})).toThrow(message);
  });

  it('creates a filesystem target for a local build', () => {
    const args = parseRosterBuildArgs(['--seasons', '2013'], {});
    expect(createRosterTarget(args, {})).toBeInstanceOf(FileSystemStatFileTarget);
  });
});
