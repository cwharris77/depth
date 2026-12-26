// Drafts one league-wide story for each game that has a rare fact, and saves each run with its prompt,
// settings, check results and timing. Code writes the headline and card and decides which stats may
// be credited for a win; the model only joins the given facts into sentences.
//
//   npm run story:drafts -- <writer>=<verifier>[+<verifier>]... [game_id...]
//
// e.g. claude:claude-opus-5-5=codex:gpt-6.1-sol. `claude:` and `codex:` models run through their
// signed-in CLIs, any other name through local Ollama. A line passes only if every verifier agrees.
// Without game ids, drafts the games labelled `publish` in labels.json, limited to the labelled
// set named by STORY_SET when it is set. Held-out games run only while everything matches
// round-3/frozen.json, and each of their drafts is written once.

import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { freezeProblems, isHeldOut, type Frozen } from '@/lib/story-pilot/freeze';
import { checkSubscription, cliVersion, hostedChat, isHosted } from '@/lib/story-pilot/hosted';
import { nickname } from '@/lib/story-pilot/nickname';
import { chat } from '@/lib/story-pilot/ollama';
import { latestPacket, type Packet } from '@/lib/story-pilot/packet';
import { card, headline, SOURCE_LINE } from '@/lib/story-pilot/story';
import {
  DRAFT_SCHEMA,
  DRAFT_SYSTEM,
  draftPrompt,
  parseDraftVerdicts,
  unfence,
} from '@/lib/story-pilot/verifier';
import { checkStory, packetFacts, starters, type Draft, type Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
// Local models only: the hosted CLIs do not expose these.
const options = { temperature: 0.3, seed: 1, num_ctx: 8192 };

const SYSTEM = `You write the body of a short postgame story for casual NFL fans across the league, who may
follow neither team. The headline and a stat card are already written and sit above your text.
Write 2 or 3 sentences, never 1, that sound like a person telling a friend what happened, using numbers.
- The headline already gives the main fact. Come at it from the side named under "Open with" and add
  what the headline leaves out, such as the score or when a streak began. Do not reword the headline.
- Then pick the one or two numbers that would surprise someone. A season high or low is the best
  kind, because a reader could not see it in a box score. Leave the other numbers out.
- After a shutout, say how long the league had gone without one, if a fact gives it and the headline
  does not.
- Give each number some meaning by setting it beside the other team's or the team's own season. Do
  not list stats, and use at most two of them in a sentence besides the score.
- For a first, put the first up front: "It was the first time this season they weren't sacked", never
  "they weren't sacked for the first time".
- Say zero in words: "never turned it over", not "turned it over 0 times".
- Vary how you name things: a team by nickname or city, a player by full name first and then last
  name. The Rams, Chargers, Giants and Jets share a city, so never call them by it. Vary how
  sentences start. Keep them short enough to say out loud.
- Name a starting quarterback only if a fact about that starter is given.
- Do not mention this game's week number or year. The page shows them.
- No opinions, no guesses about why anything happened, no judgments like "ugly", "gutsy" or
  "impressive".
- If a fact says a stat "contributed to their win", you may say that once, citing that fact. Never
  say any other stat contributed, helped or mattered, and never say what decided the game.
A fact-checker who sees only these facts will reject the whole story over one bad sentence, so:
- Use only the facts given. Do not add players, plays, injuries, history or who led when, so no "held off",
  "rallied" or "pulled away".
- Give counts their exact meaning. "Only 8 times since 2015, counting this one" can be "only the 8th
  time since 2015 that a team has...", never "the 8th team", and it keeps its limits: regular season,
  the starting year and "or more" or "or fewer". Say it only if it adds to the headline.
- A season high is "so far this season", and only for what the fact counts.
- A streak keeps the words "regular-season" if its fact calls it that and the years differ.
- A streak that began in week 14 includes week 14, so never write "hadn't lost since week 14".
- Team totals belong to the team, so do not credit or blame one player for them.
- Do not work out new numbers, such as the gap between two totals.
- Say "at home" or "on the road", not the name of the place.
- Do not say what usually, normally or typically happens in football.
- Do not write: because, due to, thanks to, led to, cost, forced, proved, the difference, debut,
  historic, ever, finally, rare.
List the ids of every fact each sentence uses, including the one that names each person or number.
Reply with only this JSON object:
{"sentences": [{"text": "...", "facts": ["score"]}]}`;

const SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['sentences'],
  properties: {
    sentences: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['text', 'facts'],
        properties: {
          text: { type: 'string' },
          facts: { type: 'array', items: { type: 'string' } },
        },
      },
    },
  },
};

const ask = (model: string, system: string, prompt: string, schema: object, temperature: number) =>
  isHosted(model)
    ? hostedChat(model, system, prompt, schema)
    : chat(model, system, prompt, { ...options, temperature });

/** Whether a game has any draft, even one from an older prompt or packet. */
const drafted = async (folder: string) => existsSync(folder) && (await readdir(folder)).length > 0;

async function latestPackets(): Promise<Packet[]> {
  const packets: Packet[] = [];
  for (const entry of await readdir(root, { withFileTypes: true })) {
    if (!entry.isDirectory() || !/^\d{4}_/.test(entry.name)) continue;
    const digests = await readdir(path.join(root, entry.name));
    const versions = await Promise.all(
      digests.map(async (digest) => {
        const file = path.join(root, entry.name, digest, 'packet.json');
        return JSON.parse(await readFile(file, 'utf8')) as Packet;
      })
    );
    const latest = latestPacket(versions);
    if (latest) packets.push(latest);
  }
  return packets;
}

/** Every sentence a verifier does not support. The headline comes from code, so it is not asked. */
async function verify(models: string[], facts: Fact[], output: Draft) {
  const problems: string[] = [];
  const prompt = draftPrompt(facts, output.sentences);
  for (const model of models) {
    const { content } = await ask(model, DRAFT_SYSTEM, prompt, DRAFT_SCHEMA, 0);
    parseDraftVerdicts(content, output.sentences.length).forEach(({ supported, reason }, index) => {
      if (!supported) problems.push(`sentence ${index + 1}: ${model} rejects: ${reason}`);
    });
  }
  return problems;
}

const args = process.argv.slice(2);
const pairs = args.filter((arg) => arg.includes('=')).map((pair) => pair.split('='));
const gameIds = args.filter((arg) => !arg.includes('='));
if (pairs.length === 0 || pairs.some((pair) => pair.length !== 2 || pair.includes(''))) {
  throw new Error('pass at least one <writer>=<verifier> pair');
}
const labels = JSON.parse(await readFile(path.join(root, 'labels.json'), 'utf8')) as Record<
  string,
  { expected: 'publish' | 'skip'; confirmed: boolean; set?: string }
>;
const chosen = (gameId: string) => {
  if (gameIds.length) return gameIds.includes(gameId);
  const label = labels[gameId];
  return (
    label?.confirmed &&
    label.expected === 'publish' &&
    (!process.env.STORY_SET || label.set === process.env.STORY_SET)
  );
};

const backend = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');

/** Files that decide what a draft says, compared with the frozen commit, uncommitted edits included. */
function changedSince(commit: string): string[] {
  const files = ['lib/story-pilot', 'lib/nflverse', 'lib/teams/league.ts'];
  const scripts = ['scripts/run-story-writers.mts', 'scripts/build-story-packets.mts'];
  const args = ['diff', '--name-only', commit, '--', ...files, ...scripts, ':(exclude)*.test.ts'];
  return execFileSync('git', args, { cwd: backend, encoding: 'utf8' }).split('\n').filter(Boolean);
}

const requested = gameIds.length ? gameIds : Object.keys(labels).filter(chosen);
const heldOut = requested.filter(isHeldOut);
if (heldOut.length) {
  const record = path.join(root, 'round-3', 'frozen.json');
  const frozen = JSON.parse(await readFile(record, 'utf8')) as Frozen;
  const problems = freezeProblems(frozen, {
    pairs,
    writerPrompt: SYSTEM,
    checkerPrompt: DRAFT_SYSTEM,
    changedFiles: changedSince(frozen.commit),
  });
  if (problems.length) throw new Error(`held-out games are locked: ${problems.join('; ')}`);
}

const models = new Set(pairs.flatMap(([writer, verifiers]) => [writer, ...verifiers.split('+')]));
const versions: Record<string, string> = {};
for (const model of [...models].filter(isHosted)) {
  await checkSubscription(model);
  versions[model] = await cliVersion(model);
}

const allPackets = await latestPackets();
const packets = allPackets.filter((packet) => chosen(packet.gameId));

/** Steps through the wordings in game order, so stories of one kind take turns with them. */
function headlineVariant({ gameId, rareFacts }: Packet): number {
  const kind = rareFacts?.[0]?.kind;
  return allPackets.filter((other) => other.gameId < gameId && other.rareFacts?.[0]?.kind === kind)
    .length;
}
const unknown = gameIds.filter((id) => !packets.some((packet) => packet.gameId === id));
if (unknown.length) throw new Error(`no packet for ${unknown.join(', ')}`);

// A packet built by other code would slip past the lock, so held-out ones must rebuild exactly.
const locked = packets
  .filter(({ gameId }) => isHeldOut(gameId))
  .map(({ gameId, digest }) => path.join(root, gameId, digest, 'packet.json'));
if (locked.length) {
  const script = path.join(backend, 'scripts/build-story-packets.mts');
  execFileSync(process.execPath, [...process.execArgv, script, '--replay', ...locked], {
    cwd: backend,
    stdio: 'inherit',
  });
}

for (const [model, verifier] of pairs) {
  for (const packet of packets) {
    const rare = packet.rareFacts?.[0];
    if (!rare) {
      console.log(`${packet.gameId} has no rare fact, skipped`);
      continue;
    }
    const facts = packetFacts(packet);
    const title = headline(rare, packet, headlineVariant(packet));
    const names = [packet.away, packet.home].map(nickname);
    const opener = names.find((name) => !title.startsWith(name));
    const prompt = `Headline: ${title}\nOpen with: the ${opener}\nFacts:\n${facts.map((f) => `[${f.id}] ${f.text}`).join('\n')}`;
    const version = createHash('sha256').update(SYSTEM).update(prompt).digest('hex').slice(0, 8);
    const file = path.join(
      root,
      'drafts',
      packet.gameId,
      `${model.replace(/\W+/g, '-')}-league-${version}.json`
    );
    // Written only after every check has run, so a call that failed can still be retried.
    if (isHeldOut(packet.gameId) && (await drafted(path.dirname(file)))) {
      console.log(`${model} ${packet.gameId} already drafted, skipped`);
      continue;
    }
    const { content: reply, seconds } = await ask(
      model,
      SYSTEM,
      prompt,
      SCHEMA,
      options.temperature
    );
    const content = unfence(reply);
    let output: Draft | null = null;
    let problems: string[];
    try {
      const { sentences } = JSON.parse(content) as Pick<Draft, 'sentences'>;
      output = { decision: 'publish', headline: title, sentences };
      problems = checkStory(output, facts, starters(packet));
    } catch (error) {
      problems = [`unreadable output: ${(error as Error).message}`];
    }
    // Outside the try, so a model that cannot be reached stops the run.
    if (output && problems[0] !== 'draft has the wrong shape') {
      problems.push(...(await verify(verifier.split('+'), facts, output)));
    }
    await mkdir(path.dirname(file), { recursive: true });
    const run = {
      model,
      verifier,
      versions,
      options,
      system: SYSTEM,
      verifierSystem: DRAFT_SYSTEM,
      prompt,
      digest: packet.digest,
      seconds,
      card: card(rare, packet),
      source: SOURCE_LINE,
    };
    await writeFile(file, `${JSON.stringify({ ...run, content, output, problems }, null, 2)}\n`);
    console.log(
      `${model} ${packet.gameId} ` + `${problems.length} problem(s) ${seconds.toFixed(0)}s`
    );
  }
}
