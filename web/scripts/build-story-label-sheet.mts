// Builds a blind label sheet from frozen packets, and records the answers.
//
//   npm run story:labels -- --build <season>:<week>...
//   npm run story:labels -- --record <answers.txt>
//
// Every game in the weeks needs a packet. The page goes to round-3/label-sheet.html, and the games
// code selected go to round-3/label-key.json, which stays closed until the labels are recorded.
// Output never says how many games were selected.

import { randomInt } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { parseCsv } from '@/lib/nflverse/csv';
import {
  parseAnswers,
  pickGames,
  sheetHtml,
  type SheetGame,
  type SheetTeam,
} from '@/lib/story-label-sheet';
import type { Packet } from '@/lib/story-pilot/packet';
import { LEAGUE } from '@/lib/teams/league';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const round = path.join(root, 'round-3');
const sheetFile = path.join(round, 'label-sheet.html');
const keyFile = path.join(round, 'label-key.json');
const labelsFile = path.join(root, 'labels.json');
const LABEL_SET = 'round-3';
const STATS: [label: string, column: string][] = [
  ['Passing yards', 'passing_yards'],
  ['Rushing yards', 'rushing_yards'],
  ['Interceptions thrown', 'passing_interceptions'],
  ['Fumbles lost', 'fumbles_lost_total'],
  ['Sacks taken', 'sacks_suffered'],
];

function teamName(code: string): string {
  // nflverse says LA where the league seed says LAR.
  const abbrev = code === 'LA' ? 'LAR' : code;
  const entry = LEAGUE.find(({ team }) => team.abbrev === abbrev);
  if (!entry) throw new Error(`unknown team ${code}`);
  return entry.team.name;
}

const readJson = async <T,>(file: string) => JSON.parse(await readFile(file, 'utf8')) as T;

async function latestPacket(gameId: string): Promise<Packet | undefined> {
  const folder = path.join(root, gameId);
  if (!existsSync(folder)) return undefined;
  const packets = await Promise.all(
    (await readdir(folder)).map((digest) =>
      readJson<Packet>(path.join(folder, digest, 'packet.json'))
    )
  );
  return packets.sort((a, b) => a.sources[0].fetchedAt.localeCompare(b.sources[0].fetchedAt)).pop();
}

function sheetTeam(packet: Packet, team: string): SheetTeam {
  const starter = packet.claims.find((claim) => claim.id === `starting_qb:${team}`)?.value;
  return {
    name: teamName(team),
    score: packet.score[team],
    starter: String(starter ?? 'Unknown'),
    stats: Object.fromEntries(
      STATS.map(([label, column]) => [label, packet.teamRows[team]?.[column] ?? 'Unknown'])
    ),
  };
}

function sheetGame(packet: Packet): SheetGame {
  const event = packet.sources
    .map(({ url }) => /[?&]event=(\d+)/.exec(url)?.[1])
    .find((id) => id !== undefined);
  if (!event) throw new Error(`no recap link for ${packet.gameId}`);
  return {
    id: packet.gameId,
    week: packet.week,
    recap: `https://www.espn.com/nfl/recap/_/gameId/${event}`,
    away: sheetTeam(packet, packet.away),
    home: sheetTeam(packet, packet.home),
  };
}

/** Lists the scheduled games from the newest games file any packet was built with. */
async function scheduled(weeks: string[], packetIds: string[]): Promise<string[]> {
  const packets = (await Promise.all(packetIds.map(latestPacket))).filter((p) => p !== undefined);
  const sources = packets.flatMap((packet) => packet.sources);
  const newest = sources
    .filter(({ url }) => url.endsWith('/games.csv'))
    .sort((a, b) => a.fetchedAt.localeCompare(b.fetchedAt))
    .pop();
  if (!newest) throw new Error('no packets found');
  const rows = parseCsv(await readFile(path.join(root, 'raw', newest.sha256), 'utf8'));
  return weeks.flatMap((entry) => {
    const [season, week] = entry.split(':');
    const games = rows.filter(
      (row) => row.season === season && row.week === week && row.game_type === 'REG'
    );
    if (games.length === 0) throw new Error(`no games for ${entry}, expected <season>:<week>`);
    return games.map((row) => row.game_id);
  });
}

async function build(weeks: string[]) {
  if (existsSync(sheetFile) || existsSync(keyFile)) throw new Error('a sheet already exists');
  const packetIds = (await readdir(root)).filter((name) => /^\d{4}_\d{2}_/.test(name));
  const gameIds = await scheduled(weeks, packetIds);
  const packets = new Map<string, Packet>();
  for (const gameId of gameIds) {
    const packet = await latestPacket(gameId);
    if (packet) packets.set(gameId, packet);
  }
  const missing = gameIds.filter((gameId) => !packets.has(gameId));
  if (missing.length) throw new Error(`no packet for ${missing.join(', ')}`);

  const qualifies = (gameId: string) => Boolean(packets.get(gameId)?.rareFacts?.length);
  const qualifying = gameIds.filter(qualifies);
  const seed = randomInt(2 ** 32);
  const others = gameIds.filter((gameId) => !qualifies(gameId));
  const games = pickGames(qualifying, others, seed);
  // Rendered before anything is written, so a failure never leaves a key without its sheet.
  const sheet = sheetHtml(games.map((gameId) => sheetGame(packets.get(gameId) as Packet)));
  await mkdir(round, { recursive: true });
  const key = { seed, weeks, games, qualifying };
  await writeFile(keyFile, `${JSON.stringify(key, null, 2)}\n`, { flag: 'wx' });
  await writeFile(sheetFile, sheet, { flag: 'wx' });
  console.log(`${games.length} of ${gameIds.length} games on the sheet: ${sheetFile}`);
}

async function record(file: string) {
  const { games } = await readJson<{ games: string[] }>(keyFile);
  const answers = parseAnswers(await readFile(file, 'utf8'), games);
  const labels = await readJson<Record<string, unknown>>(labelsFile);
  const already = games.filter((gameId) => gameId in labels);
  if (already.length) throw new Error(`already labelled: ${already.join(', ')}`);
  for (const gameId of games) {
    labels[gameId] = { expected: answers[gameId], confirmed: true, set: LABEL_SET };
  }
  await writeFile(labelsFile, `${JSON.stringify(labels, null, 2)}\n`);
  console.log(`recorded ${games.length} labels`);
}

const [mode, ...args] = process.argv.slice(2);
if (mode === '--build' && args.length) await build(args);
else if (mode === '--record' && args.length === 1) await record(args[0]);
else throw new Error('pass --build <season>:<week>... or --record <answers.txt>');
