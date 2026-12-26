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
const current: FreezeCheck = {
  pairs: [['claude:w', 'codex:c']],
  writerPrompt: 'write',
  checkerPrompt: 'check',
  changedFiles: [],
};

describe('isHeldOut', () => {
  it('covers week 16 of 2026 only', () => {
    expect(isHeldOut('2026_16_A_B')).toBe(true);
    expect(['2026_14_A_B', '2026_15_A_B', '2026_17_A_B', '2025_16_A_B'].some(isHeldOut)).toBe(
      false
    );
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
    ['edited code', { changedFiles: ['backend/lib/a.ts'] }, 'backend/lib/a.ts'],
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
