// Drafts both team angles for each packet labelled `publish` in labels.json with local Ollama
// models, and saves each run with its prompt, settings, check results and timing.
//
//   npm run story:drafts -- <model>...

import { createHash } from 'node:crypto';
import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import type { Packet } from '@/lib/story-pilot/packet';
import { checkDraft, packetFacts, type Draft } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const OLLAMA = process.env.OLLAMA_HOST ?? 'http://localhost:11434';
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

async function draft(model: string, prompt: string) {
  const started = Date.now();
  const response = await fetch(`${OLLAMA}/api/chat`, {
    method: 'POST',
    body: JSON.stringify({
      model,
      stream: false,
      think: false,
      options,
      messages: [
        { role: 'system', content: SYSTEM },
        { role: 'user', content: prompt },
      ],
    }),
  });
  if (!response.ok) throw new Error(`${response.status} ${await response.text()}`);
  const body = (await response.json()) as { message: { content: string } };
  // Some builds cannot constrain output, so the reply may be wrapped in a code fence.
  const content = body.message.content.replace(/^\s*```(?:json)?|```\s*$/g, '').trim();
  return { content, seconds: (Date.now() - started) / 1000 };
}

const models = process.argv.slice(2);
if (models.length === 0) throw new Error('pass at least one model name');
const labels = JSON.parse(await readFile(path.join(root, 'labels.json'), 'utf8')) as Record<
  string,
  { expected: 'publish' | 'skip'; confirmed: boolean }
>;
const packets = (await latestPackets()).filter(
  (packet) => labels[packet.gameId]?.confirmed && labels[packet.gameId].expected === 'publish'
);

for (const model of models) {
  for (const packet of packets) {
    const facts = packetFacts(packet);
    for (const team of [packet.away, packet.home]) {
      const prompt = `Reader: a ${team} fan.\nFacts:\n${facts.map((f) => `[${f.id}] ${f.text}`).join('\n')}`;
      const { content, seconds } = await draft(model, prompt);
      let output: Draft | null = null;
      let problems: string[];
      try {
        output = { ...(JSON.parse(content) as Omit<Draft, 'decision'>), decision: 'publish' };
        problems = checkDraft(output, facts);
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
      const run = { model, options, system: SYSTEM, prompt, digest: packet.digest, seconds };
      await writeFile(file, `${JSON.stringify({ ...run, content, output, problems }, null, 2)}\n`);
      console.log(
        `${model} ${packet.gameId} ${team} ` +
          `${problems.length} problem(s) ${seconds.toFixed(0)}s`
      );
    }
  }
}
