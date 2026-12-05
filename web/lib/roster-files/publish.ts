// Builds every requested season in memory, checks all of them, and only then writes the
// `v1/rosters/` objects and their manifest. Previously published rosters are read from the
// same target and merged, so a rebuild never discards a published value.

import { resolve } from 'node:path';
import { gunzipSync, gzipSync } from 'node:zlib';
import { SEASONS_MIN } from '../nflverse/roster-history';
import { NFLVERSE_TEAM_CODES, resolveTeamCode } from '../nflverse/team-codes';
import { cacheControlFor, STAT_FILES_SCHEMA_VERSION } from '../stat-files/layout';
import type { StatFileTarget } from '../stat-files/publish';
import { FileSystemStatFileTarget, r2StatFileTargetFromEnv } from '../stat-files/targets';
import { parseSeasonsArg } from '../utils/ingest/seasons-arg';
import { assertConserved } from '../utils/ingest/drops';
import { buildSeasonRosters } from './build';
import { compareText, encodeRoster } from './encode';
import { parsePriorRoster, type TeamSeasonRoster } from './model';
import {
  fetchPlayers,
  fetchSeasonSources,
  type FetchText,
  type SourceStatus,
} from '../nflverse/roster-sources';

export const ROSTER_MANIFEST_KEY = `v${STAT_FILES_SCHEMA_VERSION}/rosters/manifest.json`;

export function rosterKey(season: number, teamId: string): string {
  return `v${STAT_FILES_SCHEMA_VERSION}/rosters/${season}/${teamId}.json`;
}

const TEAM_IDS = [...new Set(Object.values(NFLVERSE_TEAM_CODES))].sort(compareText);
// Teams that did not play every season from the first one published.
const FIRST_SEASON: Record<string, number> = { texans: 2002 };

export interface RosterSeasonSummary {
  /** Source roster rows; always `written + dropped`. */
  input: number;
  written: number;
  dropped: number;
  unresolved_espn_id: number;
  dropped_by_reason: Record<string, number>;
  team_ids: string[];
  sources: Record<'players' | 'rosters' | 'stats_player_reg' | 'depth_charts', SourceStatus>;
}

export interface RosterFilesManifest {
  schema_version: number;
  generated_at: string;
  seasons: number[];
  by_season: Record<string, RosterSeasonSummary>;
}

export interface RosterFileBuildOptions {
  target: StatFileTarget;
  seasons: number[];
  fetchText: FetchText;
  overlays: unknown;
  completedSeason: number;
  /** ISO timestamp recorded as the manifest's `generated_at`. */
  now: string;
}

async function readJson(target: StatFileTarget, key: string) {
  const bytes = await target.get(key);
  if (!bytes) return null;
  try {
    const text = gunzipSync(bytes).toString('utf8');
    return { text, value: JSON.parse(text) as unknown };
  } catch (error) {
    throw new Error(`${key}: unreadable published object (${(error as Error).message})`, {
      cause: error,
    });
  }
}

async function readManifest(target: StatFileTarget): Promise<RosterFilesManifest | null> {
  const stored = await readJson(target, ROSTER_MANIFEST_KEY);
  if (!stored) return null;
  const manifest = stored.value as Partial<RosterFilesManifest> | null;
  if (manifest?.schema_version !== STAT_FILES_SCHEMA_VERSION || !manifest.by_season) {
    throw new Error(`${ROSTER_MANIFEST_KEY}: not a v${STAT_FILES_SCHEMA_VERSION} roster manifest`);
  }
  return manifest as RosterFilesManifest;
}

async function readPublishedSeason(
  target: StatFileTarget,
  season: number,
  listedTeamIds: string[]
): Promise<{ rosters: unknown[]; bodies: Map<string, string> }> {
  const rosters: unknown[] = [];
  const bodies = new Map<string, string>();
  await Promise.all(
    TEAM_IDS.map(async (teamId) => {
      const key = rosterKey(season, teamId);
      const stored = await readJson(target, key);
      if (!stored) {
        if (listedTeamIds.includes(teamId)) {
          throw new Error(`${key}: listed in the manifest but missing from the target`);
        }
        return;
      }
      if (parsePriorRoster(stored.value, season).team_id !== teamId) {
        throw new Error(`${key}: holds another team's roster`);
      }
      rosters.push(stored.value);
      bodies.set(key, stored.text);
    })
  );
  return { rosters, bodies };
}

// A season is publishable only when the new source itself covers every team that played it.
function assertTeamCoverage(
  season: number,
  rosterRows: Record<string, string>[],
  rosters: TeamSeasonRoster[]
): void {
  const inSource = new Set(rosterRows.map((row) => resolveTeamCode(row.team?.trim() ?? '')));
  const built = new Set(rosters.map((roster) => roster.team_id));
  const missing = TEAM_IDS.filter(
    (teamId) =>
      season >= (FIRST_SEASON[teamId] ?? SEASONS_MIN) &&
      (!inSource.has(teamId) || !built.has(teamId))
  );
  if (missing.length) {
    throw new Error(`${season}: source coverage is missing team(s) ${missing.join(', ')}`);
  }
}

function canonicalBody(roster: TeamSeasonRoster): string {
  const body = encodeRoster(roster);
  if (encodeRoster(parsePriorRoster(JSON.parse(body), roster.season)) !== body) {
    throw new Error(`${roster.season} ${roster.team_id}: encoding is not canonical`);
  }
  return body;
}

export async function runRosterFileBuild(
  options: RosterFileBuildOptions
): Promise<{ uploaded: number; skipped: number }> {
  const { target, fetchText, completedSeason } = options;
  const previous = await readManifest(target);
  const players = await fetchPlayers(fetchText);

  const staged: { key: string; body: string }[] = [];
  const bySeason: Record<string, RosterSeasonSummary> = { ...previous?.by_season };
  let skipped = 0;
  for (const season of options.seasons) {
    const sources = await fetchSeasonSources(season, completedSeason, fetchText);
    const published = await readPublishedSeason(
      target,
      season,
      previous?.by_season[season]?.team_ids ?? []
    );
    const result = buildSeasonRosters({
      season,
      rosterRows: sources.rosterRows,
      statsRows: sources.statsRows,
      resolveTeamCode,
      crosswalk: players.crosswalk,
      depthChartPositions: sources.depthChartPositions,
      prior: published.rosters,
      overlays: options.overlays,
    });
    assertConserved(
      `${season} roster files`,
      sources.rosterRows.length,
      result.written,
      result.dropped
    );
    assertTeamCoverage(season, sources.rosterRows, result.rosters);

    for (const roster of result.rosters) {
      const key = rosterKey(season, roster.team_id);
      const body = canonicalBody(roster);
      if (published.bodies.get(key) === body) skipped++;
      else staged.push({ key, body });
    }
    bySeason[season] = {
      input: result.input,
      written: result.written,
      dropped: result.dropped.length,
      unresolved_espn_id: result.droppedByReason.unresolved_espn_id ?? 0,
      dropped_by_reason: result.droppedByReason,
      team_ids: result.rosters.map((roster) => roster.team_id),
      sources: { players: players.coverage, ...sources.coverage },
    };
  }

  const put = (key: string, body: string) =>
    target.put(key, gzipSync(Buffer.from(body, 'utf8'), { level: 9 }), {
      contentType: 'application/json',
      contentEncoding: 'gzip',
      cacheControl: cacheControlFor(key, completedSeason),
    });
  for (const { key, body } of staged) await put(key, body);

  // Written last, so it never lists a roster that failed to upload.
  const manifest: RosterFilesManifest = {
    schema_version: STAT_FILES_SCHEMA_VERSION,
    generated_at: options.now,
    seasons: Object.keys(bySeason)
      .map(Number)
      .sort((a, b) => a - b),
    by_season: bySeason,
  };
  await put(ROSTER_MANIFEST_KEY, `${JSON.stringify(manifest, null, 2)}\n`);

  return { uploaded: staged.length, skipped };
}

export type RosterBuildArgs =
  | { seasons: number[]; target: 'fs'; out: string }
  | { seasons: number[]; target: 'r2'; bucket: string };

type Env = Record<string, string | undefined>;

const FLAGS = ['--seasons', '--out', '--target', '--bucket'];

export function parseRosterBuildArgs(argv: string[], env: Env): RosterBuildArgs {
  const values: Record<string, string> = {};
  for (let i = 0; i < argv.length; i += 2) {
    if (!FLAGS.includes(argv[i])) throw new Error(`unknown argument: ${argv[i]}`);
    const value = argv[i + 1];
    if (!value || value.startsWith('--')) throw new Error(`${argv[i]} requires a value`);
    values[argv[i]] = value;
  }

  const seasons = parseSeasonsArg(argv);
  if (!seasons) throw new Error('--seasons is required, e.g. --seasons 1999-2025');
  if (seasons.some((season) => season < SEASONS_MIN)) {
    throw new Error(`--seasons cannot start before ${SEASONS_MIN}`);
  }

  const target = values['--target'] ?? 'fs';
  if (target === 'fs') return { seasons, target, out: values['--out'] ?? '.stat-files' };
  if (target !== 'r2') throw new Error(`--target must be fs or r2: ${target}`);

  const bucket = values['--bucket'];
  if (!bucket) throw new Error('--target r2 requires --bucket');
  const staging = env.R2_BUCKET_STAGING;
  if (!staging)
    throw new Error('--target r2 requires R2_BUCKET_STAGING to name the staging bucket');
  if (staging === env.R2_BUCKET_PROD) {
    throw new Error('R2_BUCKET_STAGING names the production bucket');
  }
  if (bucket !== staging) {
    throw new Error(`--bucket must be the staging bucket (R2_BUCKET_STAGING): ${bucket}`);
  }
  return { seasons, target, bucket };
}

export function createRosterTarget(args: RosterBuildArgs, env: Env): StatFileTarget {
  if (args.target === 'fs') return new FileSystemStatFileTarget(resolve(args.out));
  return r2StatFileTargetFromEnv({ ...env, R2_BUCKET: args.bucket });
}
