// Writes the story for each named game from its newest packet and nflverse's play-by-play, and saves
// every round with its prompt, check results and timing. A game with no rare fact gets no file.
//
//   npm run story:write -- <writer>[,<backup writer>]=<checker> <game_id>...
//
// `claude:` and `codex:` models run through their signed-in CLIs, any other name through local
// Ollama. A local model can end in `@<digest>`, and it is skipped if the installed one differs. A
// writer that fails its startup check is skipped; the checker must pass.
//
// STORY_PILOT_DIR holds the packets, the saved stories and style-examples.json.

import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';
import { gunzipSync } from 'node:zlib';

import { assetUrl } from '@/lib/nflverse/assets';
import { parseCsv } from '@/lib/nflverse/csv';
import { checkSubscription, hostedChat, isHosted } from '@/lib/story-pilot/hosted';
import {
  lines,
  LONG_STORY_CHECKER,
  LONG_STORY_SCHEMA,
  LONG_STORY_SYSTEM,
  longStoryPrompt,
  pickExamples,
  wordCount,
  type Example,
  type LongStory,
} from '@/lib/story-pilot/long-story';
import { chat, checkInstalled } from '@/lib/story-pilot/ollama';
import { latestPacket, type Packet } from '@/lib/story-pilot/packet';
import { gameFacts, type GameRows } from '@/lib/story-pilot/plays';
import { recentStories, type SavedStory } from '@/lib/story-pilot/saved';
import { card, SOURCE_LINE } from '@/lib/story-pilot/story';
import {
  DRAFT_SCHEMA,
  draftPrompt,
  parseDraftVerdicts,
  unreadable,
} from '@/lib/story-pilot/verifier';
import { availableWriters, writeLongStory } from '@/lib/story-pilot/write-long';
import type { Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const stories = path.join(root, 'stories');
const OPTIONS = { temperature: 0.7, seed: 1, num_ctx: 32768 };
const GAMES_URL = 'https://github.com/nflverse/nfldata/raw/master/data/games.csv';

const [pair, ...gameIds] = process.argv.slice(2);
const [writerList, checker] = (pair ?? '').split('=');
const writers = writerList.split(',').filter(Boolean);
if (!writers.length || !checker || !gameIds.length) {
  throw new Error('pass <writer>[,<backup>]=<checker> and at least one game_id');
}

const json = async <T,>(file: string) => JSON.parse(await readFile(file, 'utf8')) as T;
const list = (folder: string) =>
  readdir(folder).catch((error: NodeJS.ErrnoException) => {
    if (error.code === 'ENOENT') return [];
    throw error;
  });

async function download(url: string): Promise<Buffer> {
  const response = await fetch(url, { signal: AbortSignal.timeout(120_000) });
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return Buffer.from(await response.arrayBuffer());
}

const seasons = new Map<number, Promise<GameRows>>();
function seasonRows(season: number): Promise<GameRows> {
  const load = async () => {
    const [plays, playerWeeks, rosters, games] = await Promise.all([
      download(assetUrl('pbp', `play_by_play_${season}.csv.gz`)).then((file) => gunzipSync(file)),
      download(assetUrl('stats_player', `stats_player_week_${season}.csv`)),
      download(assetUrl('rosters', `roster_${season}.csv`)),
      download(GAMES_URL),
    ]).then((files) => files.map((file) => parseCsv(file.toString())));
    const playerNames = new Map(rosters.map((row) => [row.gsis_id, row.full_name]));
    return { plays, playerWeeks, playerNames, games };
  };
  let rows = seasons.get(season);
  if (!rows) {
    rows = load();
    seasons.set(season, rows);
  }
  return rows;
}

async function packetFor(gameId: string): Promise<Packet> {
  const folder = path.join(root, gameId);
  const packets = await Promise.all(
    (await list(folder)).map((digest) => json<Packet>(path.join(folder, digest, 'packet.json')))
  );
  const latest = latestPacket(packets);
  if (!latest) throw new Error(`no packet for ${gameId}`);
  return latest;
}

async function savedStories(): Promise<SavedStory[]> {
  const folders = await list(stories);
  const files = await Promise.all(
    folders.map(async (gameId) =>
      (await list(path.join(stories, gameId))).map((name) => path.join(stories, gameId, name))
    )
  );
  return Promise.all(files.flat().map((file) => json<SavedStory>(file)));
}

const ask = (model: string, prompt: string) =>
  isHosted(model)
    ? hostedChat(model, LONG_STORY_SYSTEM, prompt, LONG_STORY_SCHEMA)
    : chat(model.split('@')[0], LONG_STORY_SYSTEM, prompt, OPTIONS, false, LONG_STORY_SCHEMA);

async function factCheck(story: LongStory, facts: Fact[]): Promise<string[]> {
  const all = lines(story);
  const { content } = await hostedChat(
    checker,
    LONG_STORY_CHECKER,
    draftPrompt(facts, all),
    DRAFT_SCHEMA
  );
  const verdicts = parseDraftVerdicts(content, all.length);
  if (unreadable(verdicts)) throw new Error('the checker gave no readable reply');
  return verdicts.flatMap(({ supported, reason }, index) =>
    supported
      ? []
      : [`${index ? `line ${index + 1}` : 'headline'} ("${all[index].text}"): ${reason}`]
  );
}

const check = (model: string) =>
  isHosted(model) ? checkSubscription(model) : checkInstalled(model);
await check(checker);
const ready = await availableWriters(writers, check);
const examples = await json<Example[]>(path.join(root, 'style-examples.json'));
if (!examples.length) throw new Error('style-examples.json is empty');

for (const gameId of gameIds) {
  const packet = await packetFor(gameId);
  const rare = packet.rareFacts?.[0];
  if (!rare) {
    console.log(`${gameId} has no rare fact, skipped`);
    continue;
  }
  const facts = gameFacts(packet, await seasonRows(packet.season));
  const others = (await savedStories()).filter((story) => story.gameId !== gameId);
  const prompt = longStoryPrompt(
    facts,
    recentStories(others),
    pickExamples(examples, others.length)
  );
  const rounds = await writeLongStory(ready, prompt, facts, { ask, factCheck });
  const { model, story, problems } = rounds[rounds.length - 1];
  const saved: SavedStory = {
    gameId,
    digest: packet.digest,
    savedAt: new Date().toISOString(),
    model,
    checker,
    options: OPTIONS,
    system: LONG_STORY_SYSTEM,
    checkerSystem: LONG_STORY_CHECKER,
    prompt,
    rounds,
    card: card(rare, packet),
    source: SOURCE_LINE,
    story,
    problems,
  };
  const folder = path.join(stories, gameId);
  await mkdir(folder, { recursive: true });
  await writeFile(
    path.join(folder, `${packet.digest}.json`),
    `${JSON.stringify(saved, null, 2)}\n`
  );
  const tried = rounds.map((round) => `${round.model} ${round.problems.length}`).join(', ');
  console.log(`${gameId} ${story ? wordCount(story) : 0} words; problems by round: ${tried}`);
}
