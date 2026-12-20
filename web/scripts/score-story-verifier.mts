// Runs a verifier model over hand-labelled sentences and counts what it lets through.
//
//   npm run story:score -- <model> [claims] [think]
//
// A `claude:<id>` or `codex:<id>` model runs through its signed-in CLI and judges a whole draft
// per call. Local models judge one line per call: `claims` asks for a verdict per factual claim,
// `think` turns on model reasoning. Also reports the result when a line must pass the code checks.
//
// Reads sentences.json from the pilot directory: [{ "facts": [...], "text": "...", "bad": true }].

import { readFile, writeFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { chat } from '@/lib/story-pilot/ollama';
import {
  CLAIMS_SYSTEM,
  DRAFT_SCHEMA,
  DRAFT_SYSTEM,
  draftPrompt,
  parseClaims,
  parseDraftVerdicts,
  parseVerdict,
  type Verdict,
  VERIFIER_SYSTEM,
  verifierPrompt,
} from '@/lib/story-pilot/verifier';
import { checkSubscription, hostedChat, isHosted } from '@/lib/story-pilot/hosted';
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
const parse = (source: string) => {
  const [, team, line] = /\/(\w+)#(\d+)$/.exec(source) ?? [];
  return { team, headline: line === '0' };
};

async function judgeLine({ facts, text, source }: (typeof sentences)[number]) {
  const { team, headline } = parse(source);
  const { content, seconds } = await chat(
    model,
    claims ? CLAIMS_SYSTEM : VERIFIER_SYSTEM,
    verifierPrompt(facts, text, { reader: team && nickname(team), headline }),
    { temperature: 0, seed: 1, num_ctx: 8192 },
    think
  );
  return [{ seconds, ...(claims ? parseClaims : parseVerdict)(content) }];
}

async function judgeDraft(lines: typeof sentences) {
  const { team } = parse(lines[0].source);
  const prompt = draftPrompt(
    lines[0].facts,
    lines.map(({ text, source }) => ({ text, headline: parse(source).headline })),
    nickname(team)
  );
  const { content, seconds } = await hostedChat(model, DRAFT_SYSTEM, prompt, DRAFT_SCHEMA);
  return parseDraftVerdicts(content, lines.length).map((verdict) => ({ seconds, ...verdict }));
}

const groups = new Map<string, typeof sentences>();
for (const sentence of sentences) {
  const key = isHosted(model) ? sentence.source.split('#')[0] : sentence.source;
  groups.set(key, [...(groups.get(key) ?? []), sentence]);
}
if (isHosted(model)) await checkSubscription(model);
const results: (Verdict & { text: string; bad: boolean; seconds: number; code: string[] })[] = [];
for (const lines of groups.values()) {
  const verdicts = isHosted(model) ? await judgeDraft(lines) : await judgeLine(lines[0]);
  lines.forEach(({ facts, text, bad }, index) => {
    const draft = { decision: 'publish' as const, headline: text, sentences: [] };
    results.push({ text, bad, code: checkDraft(draft, facts), ...verdicts[index] });
  });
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
