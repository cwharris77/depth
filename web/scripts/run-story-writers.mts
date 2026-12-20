// Drafts both team angles for each game that has a rare fact, and saves each run with its prompt,
// settings, check results and timing. Code writes the headline and card; the model writes the rest.
//
//   npm run story:drafts -- <writer>=<verifier>[+<verifier>]... [game_id...]
//
// e.g. claude:claude-opus-5-5=codex:gpt-6.1-sol. `claude:` and `codex:` models run through their
// signed-in CLIs, any other name through local Ollama. A line passes only if every verifier agrees.
// Without game ids, drafts the games labelled `publish` in labels.json, limited to the labelled
// set named by STORY_SET when it is set.

import { createHash } from 'node:crypto';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { checkSubscription, cliVersion, hostedChat, isHosted } from '@/lib/story-pilot/hosted';
import { nickname } from '@/lib/story-pilot/nickname';
import { chat } from '@/lib/story-pilot/ollama';
import type { Packet } from '@/lib/story-pilot/packet';
import { card, headline, SOURCE_LINE } from '@/lib/story-pilot/story';
import {
  DRAFT_SCHEMA,
  DRAFT_SYSTEM,
  draftPrompt,
  parseDraftVerdicts,
  unfence,
} from '@/lib/story-pilot/verifier';
import { checkDraft, packetFacts, type Draft, type Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
// Local models only: the hosted CLIs do not expose these.
const options = { temperature: 0.3, seed: 1, num_ctx: 8192 };

const SYSTEM = `You write the body of a short postgame story for a casual NFL fan of one team.
The headline and a stat card are already written and sit above your text. Do not repeat them.
Use only the facts you are given. Do not add players, numbers, plays, injuries or history.
Write 2 or 3 sentences in plain conversational English, the way one fan would explain it to another.
Say why the headline is surprising or what it changes about how the game looks, and include the
strongest fact that cuts against that reading. Pick the few numbers that matter; do not list stats.
The facts cannot show why a team won, so never state a cause. Offer a reading as one possibility.
List the ids of every fact each sentence uses.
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
    versions.sort((a, b) => a.sources[0].fetchedAt.localeCompare(b.sources[0].fetchedAt));
    packets.push(versions[versions.length - 1]);
  }
  return packets;
}

/** Every sentence a verifier does not support. The headline comes from code, so it is not asked. */
async function verify(models: string[], facts: Fact[], output: Draft, reader: string) {
  const problems: string[] = [];
  const prompt = draftPrompt(facts, output.sentences, reader);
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
const models = new Set(pairs.flatMap(([writer, verifiers]) => [writer, ...verifiers.split('+')]));
const versions: Record<string, string> = {};
for (const model of [...models].filter(isHosted)) {
  await checkSubscription(model);
  versions[model] = await cliVersion(model);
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
const packets = (await latestPackets()).filter((packet) => chosen(packet.gameId));
const unknown = gameIds.filter((id) => !packets.some((packet) => packet.gameId === id));
if (unknown.length) throw new Error(`no packet for ${unknown.join(', ')}`);

for (const [model, verifier] of pairs) {
  for (const packet of packets) {
    const rare = packet.rareFacts?.[0];
    if (!rare) {
      console.log(`${packet.gameId} has no rare fact, skipped`);
      continue;
    }
    const facts = packetFacts(packet);
    const title = headline(rare, packet);
    for (const team of [packet.away, packet.home]) {
      const reader = nickname(team);
      const prompt = `Reader: a ${reader} fan.\nHeadline: ${title}\nFacts:\n${facts.map((f) => `[${f.id}] ${f.text}`).join('\n')}`;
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
        problems = checkDraft(output, facts);
      } catch (error) {
        problems = [`unreadable output: ${(error as Error).message}`];
      }
      // Outside the try, so a model that cannot be reached stops the run.
      if (output && problems[0] !== 'draft has the wrong shape') {
        problems.push(...(await verify(verifier.split('+'), facts, output, reader)));
      }
      const version = createHash('sha256').update(SYSTEM).update(prompt).digest('hex').slice(0, 8);
      const file = path.join(
        root,
        'drafts',
        packet.gameId,
        `${model.replace(/\W+/g, '-')}-${team}-${version}.json`
      );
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
        `${model} ${packet.gameId} ${team} ` +
          `${problems.length} problem(s) ${seconds.toFixed(0)}s`
      );
    }
  }
}
