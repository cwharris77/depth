// Writes one long story: a writer drafts it, the checks hand back what is wrong, and the next writer
// takes over if the first cannot get a clean draft.

import { checkLongStory, revisionPrompt, type LongStory } from './long-story';
import { unfence } from './verifier';
import type { Fact } from './writer';

const MAX_ROUNDS = 3;

export interface Round {
  model: string;
  story: LongStory | null;
  problems: string[];
  seconds: number;
}

export interface WriteDeps {
  ask(model: string, prompt: string): Promise<{ content: string; seconds: number }>;
  /** Problems the fact-checking model finds, one per rejected line. */
  factCheck(story: LongStory, facts: Fact[]): Promise<string[]>;
}

function parseStory(content: string): LongStory {
  const story = JSON.parse(unfence(content)) as LongStory;
  const sentences = story.paragraphs?.flatMap((paragraph) => paragraph.sentences ?? []) ?? [];
  if (typeof story.headline !== 'string' || !story.headline.trim() || !sentences.length) {
    throw new Error('empty story');
  }
  if (story.paragraphs.some((paragraph) => !paragraph.sentences?.length)) {
    throw new Error('empty paragraph');
  }
  if (sentences.some(({ text }) => typeof text !== 'string' || !text.trim())) {
    throw new Error('empty sentence');
  }
  return story;
}

/**
 * Every round tried, in order. The last one holds the result, which passed if it has no problems.
 * A model that cannot be reached throws, so the game can be tried again later.
 */
export async function writeLongStory(
  writers: string[],
  prompt: string,
  facts: Fact[],
  deps: WriteDeps
): Promise<Round[]> {
  const rounds: Round[] = [];
  for (const model of writers) {
    let before: Round | undefined;
    for (let round = 0; round < MAX_ROUNDS; round += 1) {
      const input = before?.story ? revisionPrompt(prompt, before.story, before.problems) : prompt;
      const { content, seconds } = await deps.ask(model, input);
      let story: LongStory | null = null;
      let problems: string[];
      try {
        story = parseStory(content);
        problems = checkLongStory(story, facts);
      } catch (error) {
        problems = [`unreadable: ${(error as Error).message}`];
      }
      // Outside the try, so a checker that cannot be reached stops the run.
      if (story) problems.push(...(await deps.factCheck(story, facts)));
      before = { model, story, problems, seconds };
      rounds.push(before);
      if (problems.length === 0) return rounds;
    }
  }
  return rounds;
}
