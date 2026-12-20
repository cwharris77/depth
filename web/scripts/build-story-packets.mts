// Freezes evidence packets for the given games into a local directory outside the repo.
//
//   npm run story:packets -- <game_id>...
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

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const GAMES_URL = 'https://github.com/nflverse/nfldata/raw/master/data/games.csv';
const teamWeekUrl = (season: string) => assetUrl('stats_team', `stats_team_week_${season}.csv`);
const boxScoreUrl = (event: string) =>
  `https://site.api.espn.com/apis/site/v2/sports/football/nfl/summary?event=${event}`;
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

function packetFrom(gameId: string, [games, teamWeeks, boxScore]: Loaded[]) {
  return buildPacket({
    gameId,
    games: parseCsv(games.text),
    teamWeeks: parseCsv(teamWeeks.text),
    boxScoreTurnovers: turnoversByTeam(JSON.parse(boxScore.text) as BoxScore),
    sources: [games.source, teamWeeks.source, boxScore.source],
  });
}

async function build(gameId: string) {
  const games = await fetchSource(GAMES_URL);
  const game = parseCsv(games.text).find((row) => row.game_id === gameId);
  if (!game) throw new Error(`unknown game_id ${gameId}`);
  const packet = packetFrom(gameId, [
    games,
    await fetchSource(teamWeekUrl(game.season)),
    await fetchSource(boxScoreUrl(game.espn)),
  ]);
  const file = path.join(root, gameId, packet.digest, 'packet.json');
  await freeze(file, `${JSON.stringify(packet, null, 2)}\n`);
  const held = packet.claims.filter((claim) => claim.status === 'held').map((claim) => claim.id);
  console.log(`${file}${held.length ? `  held: ${held.join(', ')}` : ''}`);
}

async function replay(file: string) {
  const frozen = JSON.parse(await readFile(file, 'utf8')) as Packet;
  const loaded = await Promise.all(
    frozen.sources.map(async (source) => {
      const text = await readFile(path.join(root, 'raw', source.sha256), 'utf8');
      if (hash(text) !== source.sha256) throw new Error(`raw bytes changed for ${source.url}`);
      return { text, source };
    })
  );
  const { digest } = packetFrom(frozen.gameId, loaded);
  if (digest !== frozen.digest) throw new Error(`replay differs for ${file}`);
  console.log(`replayed ${frozen.gameId} ${digest.slice(0, 12)}`);
}

const args = process.argv.slice(2);
const replaying = args[0] === '--replay';
const targets = replaying ? args.slice(1) : args;
if (targets.length === 0) throw new Error('pass at least one game_id or packet.json');
for (const target of targets) await (replaying ? replay(target) : build(target));
