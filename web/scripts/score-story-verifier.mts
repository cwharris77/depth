// Runs a verifier model over hand-labelled sentences and counts what it lets through.
//
//   npm run story:score -- <model>
//
// Reads sentences.json from the pilot directory: [{ "facts": [...], "text": "...", "bad": true }].

import { readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { chat } from '@/lib/story-pilot/ollama';
import { parseVerdict, VERIFIER_SYSTEM, verifierPrompt } from '@/lib/story-pilot/verifier';
import { nickname, type Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const model = process.argv[2];
if (!model) throw new Error('pass a model name');

const sentences = JSON.parse(await readFile(path.join(root, 'sentences.json'), 'utf8')) as {
  facts: Fact[];
  text: string;
  bad: boolean;
  /** `<model>/<gameId>/<team>#<line>`, where line 0 is the headline. */
  source: string;
}[];
const results = [];
for (const { facts, text, bad, source } of sentences) {
  const [, team, line] = /\/(\w+)#(\d+)$/.exec(source) ?? [];
  const context = { reader: team && nickname(team), headline: line === '0' };
  const { content, seconds } = await chat(
    model,
    VERIFIER_SYSTEM,
    verifierPrompt(facts, text, context),
    {
      temperature: 0,
      seed: 1,
      num_ctx: 8192,
    }
  );
  results.push({ text, bad, seconds, ...parseVerdict(content) });
}

const bad = results.filter((r) => r.bad);
const good = results.filter((r) => !r.bad);
const slug = model.replace(/\W+/g, '-');
await writeFile(path.join(root, `scores-${slug}.json`), `${JSON.stringify(results, null, 2)}\n`);
console.log(
  `${model}: accepted ${bad.filter((r) => r.supported).length} of ${bad.length} bad sentences, ` +
    `rejected ${good.filter((r) => !r.supported).length} of ${good.length} good ones`
);
