import { describe, expect, it } from 'vitest';

import { recentStories, type SavedStory } from './saved';
import { availableWriters, writeLongStory, type WriteDeps } from './write-long';

const words = (count: number) => Array.from({ length: count }, () => 'word').join(' ');
const story = (headline: string) => ({
  angle: 'a',
  lead_team: 'Jets',
  headline,
  paragraphs: [{ sentences: [{ text: `${words(130)}.`, facts: [] }] }],
});

/** Replies in order, and rejects any story whose headline says "wrong". */
function fake(replies: string[]) {
  const asked: { model: string; prompt: string }[] = [];
  const deps: WriteDeps = {
    ask: async (model, prompt) => {
      asked.push({ model, prompt });
      const content = replies.shift();
      if (content === undefined) throw new Error('model is down');
      return { content, seconds: 1 };
    },
    factCheck: async ({ headline }) => (headline.includes('wrong') ? ['headline: untrue'] : []),
  };
  return { asked, deps };
}

const good = JSON.stringify(story('right'));
const bad = JSON.stringify(story('wrong'));
const write = (deps: WriteDeps) => writeLongStory(['first', 'backup'], 'PROMPT', [], deps);

describe('writeLongStory', () => {
  it('stops at the first clean draft', async () => {
    const { asked, deps } = fake([good]);
    const rounds = await write(deps);
    expect(rounds).toMatchObject([{ model: 'first', problems: [] }]);
    expect(asked).toHaveLength(1);
  });

  it('hands the problems back to the same writer', async () => {
    const { asked, deps } = fake([bad, good]);
    const rounds = await write(deps);
    expect(rounds.map(({ model }) => model)).toEqual(['first', 'first']);
    expect(asked[1].prompt).toContain('headline: untrue');
    expect(rounds.at(-1)?.problems).toEqual([]);
  });

  it('gives the backup a fresh start after three failed rounds', async () => {
    const { asked, deps } = fake([bad, bad, bad, good]);
    const rounds = await write(deps);
    expect(rounds.at(-1)).toMatchObject({ model: 'backup', problems: [] });
    expect(asked[3]).toEqual({ model: 'backup', prompt: 'PROMPT' });
  });

  it('ends with problems when every writer fails', async () => {
    const { deps } = fake([bad, bad, bad, bad, bad, bad]);
    const rounds = await write(deps);
    expect(rounds).toHaveLength(6);
    expect(rounds.at(-1)?.problems).toEqual(['headline: untrue']);
  });

  it.each([
    'not json',
    '{}',
    JSON.stringify({ ...story('right'), paragraphs: [{ sentences: [] }] }),
  ])('asks again after an unreadable reply: %s', async (reply) => {
    const { deps } = fake([reply, good]);
    const rounds = await write(deps);
    expect(rounds[0]).toMatchObject({ story: null });
    expect(rounds[0].problems[0]).toMatch(/^unreadable/);
    expect(rounds.at(-1)?.problems).toEqual([]);
  });

  it('moves to the backup when a writer cannot be reached', async () => {
    const { deps } = fake([good]);
    const ask = deps.ask;
    deps.ask = async (model, prompt) => {
      if (model === 'first') throw new Error('model is down');
      return ask(model, prompt);
    };
    const rounds = await write(deps);
    expect(rounds).toMatchObject([{ model: 'backup', problems: [] }]);
  });

  it('throws when a model cannot be reached, so the game is retried', async () => {
    await expect(write(fake([]).deps)).rejects.toThrow('model is down');
    const { deps } = fake([good]);
    deps.factCheck = async () => {
      throw new Error('checker is down');
    };
    await expect(write(deps)).rejects.toThrow('checker is down');
  });
});

describe('availableWriters', () => {
  const down = (name: string) => async (model: string) => {
    if (model === name) throw new Error(`${model} is not installed`);
  };

  it('drops a writer that fails its check', async () => {
    await expect(availableWriters(['first', 'backup'], down('first'))).resolves.toEqual(['backup']);
  });

  it('throws when no writer is left', async () => {
    await expect(availableWriters(['first'], down('first'))).rejects.toThrow('not installed');
  });
});

describe('recentStories', () => {
  const saved = (savedAt: string, problems: string[] = []) =>
    ({ savedAt, problems, story: story(savedAt) }) as unknown as SavedStory;

  it('keeps the newest stories that passed, oldest first', () => {
    const days = ['03', '01', '02', '09', '08', '07', '06', '05', '04'];
    const recent = recentStories([...days.map((day) => saved(day)), saved('10', ['untrue'])]);
    expect(recent.map(({ headline }) => headline)).toEqual([
      '02',
      '03',
      '04',
      '05',
      '06',
      '07',
      '08',
      '09',
    ]);
  });
});
