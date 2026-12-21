import { createHash } from 'node:crypto';

import { describe, expect, it } from 'vitest';

import { freezeProblems, isHeldOut, type FreezeCheck, type Frozen } from './freeze';

const sha = (text: string) => createHash('sha256').update(text).digest('hex');
const frozen: Frozen = {
  status: 'frozen',
  commit: 'abc',
  writer: 'claude:w',
  checker: 'codex:c',
  writerPromptSha256: sha('write'),
  checkerPromptSha256: sha('check'),
};
const ids = Array.from({ length: 16 }, (_, index) => `2026_14_A${index}_B`);
const labels = Object.fromEntries(ids.map((id) => [id, { confirmed: true, set: 'round-3' }]));
const current: FreezeCheck = {
  gameIds: [ids[0]],
  pairs: [['claude:w', 'codex:c']],
  writerPrompt: 'write',
  checkerPrompt: 'check',
  changedFiles: [],
  labels,
};

describe('isHeldOut', () => {
  it('covers weeks 14 to 16 of 2026 only', () => {
    expect(['2026_14_A_B', '2026_15_A_B', '2026_16_A_B'].every(isHeldOut)).toBe(true);
    expect(['2026_13_A_B', '2026_17_A_B', '2025_14_A_B'].some(isHeldOut)).toBe(false);
  });
});

describe('freezeProblems', () => {
  it('passes when everything matches the frozen record', () => {
    expect(freezeProblems(frozen, current)).toEqual([]);
  });

  it.each<[string, Partial<FreezeCheck>, string]>([
    ['another writer', { pairs: [['claude:x', 'codex:c']] }, 'models'],
    ['another checker', { pairs: [['claude:w', 'codex:c+claude:w']] }, 'models'],
    ['a second pair', { pairs: [...current.pairs, ...current.pairs] }, 'models'],
    ['an edited writer prompt', { writerPrompt: 'write!' }, 'writer prompt'],
    ['an edited checker prompt', { checkerPrompt: 'check!' }, 'checker prompt'],
    ['edited code', { changedFiles: ['web/lib/a.ts'] }, 'web/lib/a.ts'],
    ['a game off the label sheet', { gameIds: ['2026_14_X_Y'] }, '2026_14_X_Y'],
    ['missing labels', { labels: { [ids[0]]: labels[ids[0]] } }, '1 of 16'],
    [
      'an unconfirmed label',
      { labels: { ...labels, [ids[1]]: { confirmed: false, set: 'round-3' } } },
      '15 of 16',
    ],
  ])('refuses %s', (_, change, expected) => {
    const problems = freezeProblems(frozen, { ...current, ...change });
    expect(problems).toHaveLength(1);
    expect(problems[0]).toContain(expected);
  });

  it('refuses a record that is only a candidate', () => {
    const [problem] = freezeProblems({ ...frozen, status: 'candidate' }, current);
    expect(problem).toContain('not frozen');
  });
});
