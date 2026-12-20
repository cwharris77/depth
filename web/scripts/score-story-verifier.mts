// Runs a verifier model over hand-labelled sentences and counts what it lets through.
//
//   npm run story:score -- <model> [claims] [think]
//
// `claims` asks for a verdict per factual claim, `think` turns on model reasoning. Also reports
// the result when a line must pass the code checks too.
//
// Reads sentences.json from the pilot directory: [{ "facts": [...], "text": "...", "bad": true }].

import { readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { chat } from '@/lib/story-pilot/ollama';
import {
  CLAIMS_SYSTEM,
  parseClaims,
  parseVerdict,
  type Verdict,
  VERIFIER_SYSTEM,
  verifierPrompt,
} from '@/lib/story-pilot/verifier';
import { nickname } from '@/lib/story-pilot/nickname';
import { checkDraft, type Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const [model, ...flags] = process.argv.slice(2);
if (!model) throw new Error('pass a model name');
const claims = flags.includes('claims');
const think = flags.includes('think');

const sentences = JSON.parse(await readFile(path.join(root, 'sentences.json'), 'utf8')) as {
  facts: Fact[];
  text: string;
  bad: boolean;
  /** `<model>/<gameId>/<team>#<line>`, where line 0 is the headline. */
  source: string;
}[];
const results: (Verdict & { text: string; bad: boolean; seconds: number; code: string[] })[] = [];
for (const { facts, text, bad, source } of sentences) {
  const [, team, line] = /\/(\w+)#(\d+)$/.exec(source) ?? [];
  const context = { reader: team && nickname(team), headline: line === '0' };
  const { content, seconds } = await chat(
    model,
    claims ? CLAIMS_SYSTEM : VERIFIER_SYSTEM,
    verifierPrompt(facts, text, context),
    { temperature: 0, seed: 1, num_ctx: 8192 },
    think
  );
  const verdict = (claims ? parseClaims : parseVerdict)(content);
  const draft = { decision: 'publish' as const, headline: text, sentences: [] };
  const code = checkDraft(draft, facts);
  results.push({ text, bad, seconds, code, ...verdict });
}

const bad = results.filter((r) => r.bad);
const good = results.filter((r) => !r.bad);
const slug = [model, ...flags].join('-').replace(/\W+/g, '-');
await writeFile(path.join(root, `scores-${slug}.json`), `${JSON.stringify(results, null, 2)}\n`);
const count = (passed: (r: (typeof results)[number]) => boolean) =>
  `accepted ${bad.filter(passed).length} of ${bad.length} bad sentences, ` +
  `rejected ${good.filter((r) => !passed(r)).length} of ${good.length} good ones`;
console.log(`${slug}: ${count((r) => r.supported)}`);
console.log(`${slug} with code checks: ${count((r) => r.supported && r.code.length === 0)}`);
