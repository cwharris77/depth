import { describe, expect, it } from 'vitest';

import { checkLongStory, longStoryPrompt, pickExamples, type LongStory } from './long-story';

const filler = Array.from({ length: 125 }, () => 'word').join(' ');
const story = (text: string, headline = 'Jets win'): LongStory => ({
  angle: 'a',
  lead_team: 'Jets',
  headline,
  paragraphs: [{ sentences: [{ text: `${filler}. ${text}`, facts: [] }] }],
});
const facts = [{ id: 'score', text: 'The Jets beat the Patriots 34-0.' }];

describe('checkLongStory', () => {
  it('passes a story whose numbers are in the facts', () => {
    expect(checkLongStory(story('They won 34-0.'), facts)).toEqual([]);
  });

  it.each([
    ['a number the facts do not have', story('He ran for 87 yards.'), '87'],
    ['a banned phrase', story('That contributed to the win.'), 'contributed'],
    ['a long headline', story('', Array(16).fill('word').join(' ')), 'headline: too long'],
    ['points given twice', story('', 'Jets score 34 to win 34-0'), 'same points twice'],
    ['a streak of no kind', story('', 'Jets end streak'), 'winning or a losing'],
    [
      'two season bests',
      story('It was their most points this season. It was their fewest yards this season.'),
      'more than one',
    ],
  ])('reports %s', (_, bad, expected) => {
    expect(checkLongStory(bad, facts).join()).toContain(expected);
  });

  it('wants the round named early in a playoff story', () => {
    const check = (round: string, text: string) =>
      checkLongStory(story(text), [...facts, { id: `round:${round}`, text: 'x' }]).join();
    expect(check('SB', 'They won the Super Bowl.')).toBe('');
    expect(check('CON', 'They won the NFC title game.')).toBe('');
    expect(check('DIV', 'They reached the AFC championship game.')).toContain('playoff round');
    expect(check('WC', 'They won.')).toContain('playoff round');
  });

  it('reports a story that is too short or too long', () => {
    const short = { ...story(''), paragraphs: [{ sentences: [{ text: 'Short.', facts: [] }] }] };
    expect(checkLongStory(short, facts).join()).toContain('only 1 words');
    expect(checkLongStory(story(`${filler} ${filler}`), facts).join()).toContain('under 250');
  });
});

describe('the prompt', () => {
  const examples = ['a', 'b', 'c', 'd'].map((headline) => ({ headline, body: 'x' }));

  it('takes turns with the examples', () => {
    const shown = (turn: number) => pickExamples(examples, turn).map(({ headline }) => headline);
    expect(shown(0)).toEqual(['a', 'b', 'c']);
    expect(shown(1)).toEqual(['d', 'a', 'b']);
  });

  it('shows recent stories and labels each fact', () => {
    const recent = [{ headline: 'Bears lose', angle: 'a streak', opening: 'It ended.' }];
    const prompt = longStoryPrompt(facts, recent, examples);
    expect(prompt).toContain('Bears lose');
    expect(prompt).toContain('[score] The Jets beat the Patriots 34-0.');
  });

  it('adds the playoff rules only to a playoff game', () => {
    const playoff = [...facts, { id: 'round:WC', text: 'This was a playoff game.' }];
    expect(longStoryPrompt(playoff, [])).toContain('Name the round');
    expect(longStoryPrompt(facts, [])).not.toContain('playoff');
  });
});
