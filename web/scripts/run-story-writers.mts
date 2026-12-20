// Drafts both team angles for each packet labelled `publish` in labels.json with local Ollama
// models (only those in the labelled set named by STORY_SET, when it is set), and saves each run with its prompt, settings, check results and timing.
//
//   npm run story:drafts -- <writer>=<verifier>[+<verifier>]...
//
// e.g. qwen3.8:27b-mlx=qwen3.5:9b+qwen3.8:27b-mlx. A line passes only if every verifier agrees.

import { createHash } from 'node:crypto';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import type { Packet } from '@/lib/story-pilot/packet';
import { chat } from '@/lib/story-pilot/ollama';
import { parseVerdict, unfence, VERIFIER_SYSTEM, verifierPrompt } from '@/lib/story-pilot/verifier';
import { nickname } from '@/lib/story-pilot/nickname';
import { checkDraft, packetFacts, type Draft, type Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const options = { temperature: 0.3, seed: 1, num_ctx: 8192 };

const SYSTEM = `You write short postgame takes for a casual NFL fan of one team.
Use only the numbered facts you are given. Do not add players, numbers, plays, injuries or history.
Say what a box score reader might miss, in plain conversational English.
Include the strongest fact that cuts against your own reading.
The facts cannot show why a team won, so never state a cause. Offer a reading as one possibility.
Write a headline and 3 to 5 sentences, each listing the ids of every fact it uses.
Reply with only this JSON object:
{"headline": "...", "sentences": [{"text": "...", "facts": ["score"]}]}`;

async function latestPackets(): Promise<Packet[]> {
  const packets: Packet[] = [];
  for (const entry of await readdir(root, { withFileTypes: true })) {
    if (!entry.isDirectory() || entry.name === 'raw' || entry.name === 'drafts') continue;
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

/** Every line a verifier does not support, headline included. */
async function verify(models: string[], facts: Fact[], output: Draft, reader: string) {
  const problems: string[] = [];
  const lines = [output.headline, ...output.sentences.map((sentence) => sentence.text)];
  for (const [index, line] of lines.entries()) {
    const label = index === 0 ? 'headline' : `sentence ${index}`;
    for (const model of models) {
      const prompt = verifierPrompt(facts, line, { reader, headline: index === 0 });
      const { content } = await chat(model, VERIFIER_SYSTEM, prompt, {
        ...options,
        temperature: 0,
      });
      const verdict = parseVerdict(content);
      if (!verdict.supported) problems.push(`${label}: ${model} rejects: ${verdict.reason}`);
    }
  }
  return problems;
}

const pairs = process.argv.slice(2).map((pair) => pair.split('='));
if (pairs.length === 0 || pairs.some((pair) => pair.length !== 2)) {
  throw new Error('pass at least one <writer>=<verifier> pair');
}
const labels = JSON.parse(await readFile(path.join(root, 'labels.json'), 'utf8')) as Record<
  string,
  { expected: 'publish' | 'skip'; confirmed: boolean; set?: string }
>;
const packets = (await latestPackets()).filter(
  (packet) =>
    labels[packet.gameId]?.confirmed &&
    labels[packet.gameId].expected === 'publish' &&
    (!process.env.STORY_SET || labels[packet.gameId].set === process.env.STORY_SET)
);

for (const [model, verifier] of pairs) {
  for (const packet of packets) {
    const facts = packetFacts(packet);
    for (const team of [packet.away, packet.home]) {
      const prompt = `Reader: a ${team} fan.\nFacts:\n${facts.map((f) => `[${f.id}] ${f.text}`).join('\n')}`;
      const reply = await chat(model, SYSTEM, prompt, options);
      const content = unfence(reply.content);
      const { seconds } = reply;
      let output: Draft | null = null;
      let problems: string[];
      try {
        output = { ...(JSON.parse(content) as Omit<Draft, 'decision'>), decision: 'publish' };
        problems = checkDraft(output, facts);
        if (problems[0] !== 'draft has the wrong shape') {
          problems.push(...(await verify(verifier.split('+'), facts, output, nickname(team))));
        }
      } catch (error) {
        problems = [`unreadable output: ${(error as Error).message}`];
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
        options,
        system: SYSTEM,
        prompt,
        digest: packet.digest,
        seconds,
      };
      await writeFile(file, `${JSON.stringify({ ...run, content, output, problems }, null, 2)}\n`);
      console.log(
        `${model} ${packet.gameId} ${team} ` +
          `${problems.length} problem(s) ${seconds.toFixed(0)}s`
      );
    }
  }
}
