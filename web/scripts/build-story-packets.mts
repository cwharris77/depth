// Freezes evidence packets for the given games into a local directory outside the repo.
//
//   npm run story:packets -- <game_id>...
//   npm run story:packets -- --week <season>:<week>...   (every regular-season game)
//   npm run story:packets -- --extend <packet.json>...   (rebuilds offline with season extras)
//   npm run story:packets -- --replay <packet.json>...   (rebuilds offline, checks the digest)
//
// Source bytes are kept by hash under `raw/`; each packet is written once under
// `<game_id>/<digest>/`, so a corrected source adds a packet beside the old one.

import { createHash } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { assetUrl } from '@/lib/nflverse/assets';
import { parseCsv } from '@/lib/nflverse/csv';
import { buildPacket, type Packet, type PacketSource } from '@/lib/story-pilot/packet';
import { findRareFacts, STATS_SINCE } from '@/lib/story-pilot/rare-facts';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const GAMES_URL = 'https://github.com/nflverse/nfldata/raw/master/data/games.csv';
const teamWeekUrl = (season: string | number) =>
  assetUrl('stats_team', `stats_team_week_${season}.csv`);
const BOX_SCORE_URL = 'https://site.api.espn.com/apis/site/v2/sports/football/nfl/summary';
const boxScoreUrl = (event: string) => `${BOX_SCORE_URL}?event=${event}`;
// ESPN abbreviations that differ from nflverse's.
const ESPN_TEAMS: Record<string, string> = { LAR: 'LA', WSH: 'WAS' };

/** Writes a file only if it is absent, so frozen bytes are never replaced. */
async function freeze(file: string, text: string) {
  await mkdir(path.dirname(file), { recursive: true });
  await writeFile(file, text, { flag: 'wx' }).catch((error: NodeJS.ErrnoException) => {
    if (error.code !== 'EEXIST') throw error;
  });
}

type Loaded = { text: string; source: PacketSource };

const hash = (text: string) => createHash('sha256').update(text).digest('hex');
const cache = new Map<string, Promise<Loaded>>();

function fetchSource(url: string) {
  let hit = cache.get(url);
  if (!hit) {
    hit = (async () => {
      const response = await fetch(url);
      if (!response.ok) throw new Error(`${response.status} ${url}`);
      const text = await response.text();
      const sha256 = hash(text);
      await freeze(path.join(root, 'raw', sha256), text);
      return { text, source: { url, sha256, fetchedAt: new Date().toISOString() } };
    })();
    cache.set(url, hit);
  }
  return hit;
}

interface BoxScore {
  boxscore: {
    teams: {
      team: { abbreviation: string };
      statistics: { name: string; displayValue: string }[];
    }[];
  };
}

function turnoversByTeam({ boxscore }: BoxScore): Record<string, number> {
  return Object.fromEntries(
    boxscore.teams.flatMap(({ team, statistics }) => {
      const turnovers = statistics.find((stat) => stat.name === 'turnovers')?.displayValue;
      const abbreviation = ESPN_TEAMS[team.abbreviation] ?? team.abbreviation;
      return turnovers ? [[abbreviation, Number(turnovers)]] : [];
    })
  );
}

const parsed = new Map<string, Record<string, string>[]>();

/** Parses each source once, since a week of packets shares the same season files. */
function rowsOf({ text, source }: Loaded) {
  let rows = parsed.get(source.sha256);
  if (!rows) {
    rows = parseCsv(text);
    parsed.set(source.sha256, rows);
  }
  return rows;
}

function packetFrom(gameId: string, loaded: Loaded[], seasonExtras: boolean) {
  const boxScore = loaded.find(({ source }) => source.url.startsWith(BOX_SCORE_URL));
  const games = loaded.find(({ source }) => source.url === GAMES_URL);
  const weeks = loaded.filter((entry) => entry !== boxScore && entry !== games);
  if (!boxScore || !games) throw new Error(`missing sources for ${gameId}`);
  const gameRows = rowsOf(games);
  const teamWeeks = weeks.flatMap(rowsOf);
  return buildPacket({
    gameId,
    games: gameRows,
    teamWeeks,
    boxScoreTurnovers: turnoversByTeam(JSON.parse(boxScore.text) as BoxScore),
    // Packets frozen before earlier seasons were loaded still replay to the same digest.
    ...(weeks.length > 1
      ? { rareFacts: findRareFacts(gameId, gameRows, teamWeeks, seasonExtras) }
      : {}),
    seasonExtras,
    sources: loaded.map(({ source }) => source),
  });
}

async function build(gameId: string) {
  const games = await fetchSource(GAMES_URL);
  const game = rowsOf(games).find((row) => row.game_id === gameId);
  if (!game) throw new Error(`unknown game_id ${gameId}`);
  const seasons = Array.from(
    { length: Number(game.season) - STATS_SINCE + 1 },
    (_, index) => STATS_SINCE + index
  );
  const weeks = await Promise.all(seasons.map((season) => fetchSource(teamWeekUrl(season))));
  const packet = packetFrom(
    gameId,
    [games, ...weeks, await fetchSource(boxScoreUrl(game.espn))],
    true
  );
  await save(packet);
}

async function save(packet: Packet) {
  const file = path.join(root, packet.gameId, packet.digest, 'packet.json');
  await freeze(file, `${JSON.stringify(packet, null, 2)}\n`);
  const held = packet.claims.filter((claim) => claim.status === 'held').map((claim) => claim.id);
  const rare = packet.rareFacts?.map((fact) => fact.kind) ?? [];
  console.log(
    `${file}${held.length ? `  held: ${held.join(', ')}` : ''}${rare.length ? `  rare: ${rare.join(', ')}` : ''}`
  );
}

/** Reads the exact source bytes a packet was built from, so nothing newer can leak in. */
async function frozenSources(frozen: Packet): Promise<Loaded[]> {
  return Promise.all(
    frozen.sources.map(async (source) => {
      const text = await readFile(path.join(root, 'raw', source.sha256), 'utf8');
      if (hash(text) !== source.sha256) throw new Error(`raw bytes changed for ${source.url}`);
      return { text, source };
    })
  );
}

/** Adds the season extras to a frozen packet, saved beside the original. */
async function extend(file: string) {
  const frozen = JSON.parse(await readFile(file, 'utf8')) as Packet;
  await save(packetFrom(frozen.gameId, await frozenSources(frozen), true));
}

async function replay(file: string) {
  const frozen = JSON.parse(await readFile(file, 'utf8')) as Packet;
  const { digest } = packetFrom(
    frozen.gameId,
    await frozenSources(frozen),
    frozen.highs !== undefined
  );
  if (digest !== frozen.digest) throw new Error(`replay differs for ${file}`);
  console.log(`replayed ${frozen.gameId} ${digest.slice(0, 12)}`);
}

async function weekGames(week: string): Promise<string[]> {
  const [season, number] = week.split(':');
  const rows = rowsOf(await fetchSource(GAMES_URL)).filter(
    (row) => row.season === season && row.week === number && row.game_type === 'REG'
  );
  if (rows.length === 0) throw new Error(`no games for ${week}, expected <season>:<week>`);
  return rows.map((row) => row.game_id);
}

const args = process.argv.slice(2);
const mode = args[0]?.startsWith('--') ? args.shift() : undefined;
if (args.length === 0) throw new Error('pass at least one game_id, week or packet.json');
if (mode === '--replay') {
  for (const file of args) await replay(file);
} else if (mode === '--extend') {
  for (const file of args) await extend(file);
} else if (mode === '--week' || mode === undefined) {
  const gameIds = mode ? (await Promise.all(args.map(weekGames))).flat() : args;
  for (const gameId of gameIds) await build(gameId);
} else {
  throw new Error(`unknown option ${mode}`);
}
