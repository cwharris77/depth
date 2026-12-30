// Tries the longer play-by-play stories on saved packets. Trial only: nothing here publishes.
//
//   npx tsx scripts/try-long-stories.mts <data dir> <out dir> <checker> <writer>... -- <game_id>...
//
// The data dir holds nflverse's pbp.csv.gz, pw.csv (player weeks), ro.csv (rosters) and games.csv.

import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { gunzipSync } from 'node:zlib';

import { parseCsv } from '@/lib/nflverse/csv';
import { hostedChat, isHosted } from '@/lib/story-pilot/hosted';
import {
  checkLongStory,
  lines,
  LONG_STORY_CHECKER,
  LONG_STORY_SCHEMA,
  LONG_STORY_SYSTEM,
  longStoryPrompt,
  pickExamples,
  revisionPrompt,
  wordCount,
  type Example,
  type LongStory,
  type RecentStory,
} from '@/lib/story-pilot/long-story';
import { chat } from '@/lib/story-pilot/ollama';
import { latestPacket, type Packet } from '@/lib/story-pilot/packet';
import { gameFacts } from '@/lib/story-pilot/plays';
import { DRAFT_SCHEMA, draftPrompt, parseDraftVerdicts, unfence } from '@/lib/story-pilot/verifier';
import type { Fact } from '@/lib/story-pilot/writer';

const root = process.env.STORY_PILOT_DIR;
if (!root) throw new Error('set STORY_PILOT_DIR to the folder holding the packets');
const [data, out, checker, ...rest] = process.argv.slice(2);
const split = rest.indexOf('--');
const [writers, gameIds] = [rest.slice(0, split), rest.slice(split + 1)];

const MAX_ROUNDS = 3;
const examples = JSON.parse(
  await readFile(path.join(root, 'style-examples.json'), 'utf8')
) as Example[];
const text = (name: string) => readFile(path.join(data, name), 'utf8');
const rows = {
  plays: parseCsv(gunzipSync(await readFile(path.join(data, 'pbp.csv.gz'))).toString()),
  playerWeeks: parseCsv(await text('pw.csv')),
  playerNames: new Map(parseCsv(await text('ro.csv')).map((row) => [row.gsis_id, row.full_name])),
  games: parseCsv(await text('games.csv')),
};

const ask = (model: string, prompt: string) =>
  isHosted(model)
    ? hostedChat(model, LONG_STORY_SYSTEM, prompt, LONG_STORY_SCHEMA)
    : chat(
        model,
        LONG_STORY_SYSTEM,
        prompt,
        { temperature: 0.7, seed: 1, num_ctx: 32768 },
        process.env.THINK === '1',
        LONG_STORY_SCHEMA
      );

async function check(story: LongStory, facts: Fact[]): Promise<string[]> {
  const all = lines(story);
  const { content } = await hostedChat(
    checker,
    LONG_STORY_CHECKER,
    draftPrompt(facts, all),
    DRAFT_SCHEMA
  );
  const rejected = parseDraftVerdicts(content, all.length).flatMap(
    ({ supported, reason }, index) =>
      supported
        ? []
        : [`${index ? `line ${index + 1}` : 'headline'} ("${all[index].text}"): ${reason}`]
  );
  return [...checkLongStory(story, facts), ...rejected];
}

for (const model of writers) {
  const recent: RecentStory[] = [];
  for (const [turn, gameId] of gameIds.entries()) {
    const folder = path.join(root, gameId);
    const packets = await Promise.all(
      (await readdir(folder)).map(
        async (digest) =>
          JSON.parse(await readFile(path.join(folder, digest, 'packet.json'), 'utf8')) as Packet
      )
    );
    const facts = gameFacts(latestPacket(packets) as Packet, rows);
    const prompt = longStoryPrompt(facts, recent, pickExamples(examples, turn));
    const rounds: { story: LongStory | null; problems: string[]; seconds: number; raw?: string }[] =
      [];
    for (let round = 0; round < MAX_ROUNDS; round += 1) {
      const before = rounds[round - 1];
      const input = before?.story ? revisionPrompt(prompt, before.story, before.problems) : prompt;
      const { content, seconds } = await ask(model, input);
      try {
        const story = JSON.parse(unfence(content)) as LongStory;
        if (!story.headline || !story.paragraphs?.length) throw new Error('empty story');
        rounds.push({ story, problems: await check(story, facts), seconds });
      } catch (error) {
        const problems = [`unreadable: ${(error as Error).message}`];
        rounds.push({ story: null, problems, seconds, raw: content });
      }
      if (rounds[round].problems.length === 0) break;
    }
    const final = rounds[rounds.length - 1];
    if (final.story) {
      recent.push({
        headline: final.story.headline,
        angle: final.story.angle,
        opening: final.story.paragraphs[0].sentences[0].text,
      });
    }
    await mkdir(path.join(out, gameId), { recursive: true });
    const file = path.join(out, gameId, `${model.replace(/\W+/g, '-')}.json`);
    const saved = { model, checker, system: LONG_STORY_SYSTEM, prompt, rounds };
    await writeFile(file, `${JSON.stringify(saved, null, 2)}\n`);
    const summary = rounds.map(
      ({ problems, seconds }) => `${problems.length} in ${seconds.toFixed(0)}s`
    );
    console.log(
      model,
      gameId,
      final.story ? wordCount(final.story) : 0,
      'words;',
      summary.join(', ')
    );
  }
}
