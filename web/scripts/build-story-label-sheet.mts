// Builds a blind label sheet from frozen packets, and records the answers.
//
//   npm run story:labels -- --build <season>:<week>...
//   npm run story:labels -- --rebuild              (new page, same games in the same order)
//   npm run story:labels -- --record <answers.txt>
//
// Pressures and time to throw come from the nflverse files advstats_week_pass_<season>.csv and
// ngs_passing.csv.gz, saved by hand in round-3/label-extra.
// Every game in the weeks needs a packet. The page goes to round-3/label-sheet.html, and the games
// code selected go to round-3/label-key.json, which stays closed until the labels are recorded.
// Output never says how many games were selected.

import { randomInt } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';
import { gunzipSync } from 'node:zlib';

import { parseCsv } from '@/lib/nflverse/csv';
import { addPassRush, teamLines } from '@/lib/story-label-context';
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

const parsed = new Map<string, Record<string, string>[]>();

/** The season's weekly team stats, from the bytes saved with the packet. */
async function seasonRows(packet: Packet) {
  const name = `/stats_team_week_${packet.season}.csv`;
  const source = packet.sources.find(({ url }) => url.endsWith(name));
  if (!source) throw new Error(`no weekly stats saved for ${packet.gameId}`);
  let rows = parsed.get(source.sha256);
  if (!rows) {
    const extra = path.join(round, 'label-extra');
    const pressures = await readFile(
      path.join(extra, `advstats_week_pass_${packet.season}.csv`),
      'utf8'
    );
    const throws = gunzipSync(await readFile(path.join(extra, 'ngs_passing.csv.gz'))).toString();
    const weekly = parseCsv(await readFile(path.join(root, 'raw', source.sha256), 'utf8'));
    rows = addPassRush(weekly, parseCsv(pressures), parseCsv(throws));
    parsed.set(source.sha256, rows);
  }
  return rows;
}

function sheetTeam(packet: Packet, team: string, rows: Record<string, string>[]): SheetTeam {
  const claim = packet.claims.find(({ id }) => id === `starting_qb:${team}`);
  const starts = new Map<string, number>();
  for (const name of claim?.comparator?.values ?? []) {
    const starter = String(name ?? 'Unknown');
    starts.set(starter, (starts.get(starter) ?? 0) + 1);
  }
  return {
    name: teamName(team),
    score: packet.score[team],
    starter: String(claim?.value ?? 'Unknown'),
    earlierStarters: [...starts].map(([name, count]) => `${name} ${count}`).join(', ') || 'none',
    lines: teamLines(rows, packet.gameId, team),
  };
}

async function sheetGame(packet: Packet): Promise<SheetGame> {
  const event = packet.sources
    .map(({ url }) => /[?&]event=(\d+)/.exec(url)?.[1])
    .find((id) => id !== undefined);
  if (!event) throw new Error(`no recap link for ${packet.gameId}`);
  const rows = await seasonRows(packet);
  return {
    id: packet.gameId,
    week: packet.week,
    recap: `https://www.espn.com/nfl/recap/_/gameId/${event}`,
    away: sheetTeam(packet, packet.away, rows),
    home: sheetTeam(packet, packet.home, rows),
  };
}

async function render(gameIds: string[]): Promise<string> {
  const games: SheetGame[] = [];
  for (const gameId of gameIds) {
    const packet = await latestPacket(gameId);
    if (!packet) throw new Error(`no packet for ${gameId}`);
    games.push(await sheetGame(packet));
  }
  return sheetHtml(games);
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
  const sheet = await render(games);
  await mkdir(round, { recursive: true });
  const key = { seed, weeks, games, qualifying };
  await writeFile(keyFile, `${JSON.stringify(key, null, 2)}\n`, { flag: 'wx' });
  await writeFile(sheetFile, sheet, { flag: 'wx' });
  console.log(`${games.length} of ${gameIds.length} games on the sheet: ${sheetFile}`);
}

async function rebuild() {
  const { games } = await readJson<{ games: string[] }>(keyFile);
  await writeFile(sheetFile, await render(games));
  console.log(`rebuilt ${games.length} games: ${sheetFile}`);
}

async function record(file: string) {
  const { games } = await readJson<{ games: string[] }>(keyFile);
  const answers = parseAnswers(await readFile(file, 'utf8'), games);
  const labels = await readJson<Record<string, unknown>>(labelsFile);
  const already = games.filter((gameId) => gameId in labels);
  if (already.length) throw new Error(`already labelled: ${already.join(', ')}`);
  for (const gameId of games) {
    const { answer, why } = answers[gameId];
    labels[gameId] = { expected: answer, ...(why ? { why } : {}), confirmed: true, set: LABEL_SET };
  }
  await writeFile(labelsFile, `${JSON.stringify(labels, null, 2)}\n`);
  console.log(`recorded ${games.length} labels`);
}

const [mode, ...args] = process.argv.slice(2);
if (mode === '--build' && args.length) await build(args);
else if (mode === '--rebuild' && args.length === 0) await rebuild();
else if (mode === '--record' && args.length === 1) await record(args[0]);
else throw new Error('pass --build <season>:<week>..., --rebuild or --record <answers.txt>');
