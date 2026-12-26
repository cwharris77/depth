import { describe, expect, it } from 'vitest';

import {
  draftPrompt,
  parseClaims,
  parseDraftVerdicts,
  parseVerdict,
  verifierPrompt,
} from './verifier';

describe('verifierPrompt', () => {
  it('gives the facts and the one sentence under review', () => {
    const prompt = verifierPrompt([{ id: 'score', text: 'A beat B.' }], 'B beat A.');
    expect(prompt).toContain('A beat B.');
    expect(prompt).toContain('Sentence: B beat A.');
  });
});

describe('verifierPrompt context', () => {
  const facts = [{ id: 'score', text: 'A beat B.' }];

  it('says who "we" means', () => {
    expect(verifierPrompt(facts, 'We lost.', { reader: 'B' })).toContain(
      '"we", "us" and "our" mean the B.'
    );
  });

  it('judges a headline by what it gets wrong', () => {
    const prompt = verifierPrompt(facts, 'A Wild One', { headline: true });
    expect(prompt).toContain('This is the headline.');
    expect(prompt).toContain('record');
    expect(prompt).toContain('Headline: A Wild One');
  });
});

describe('parseVerdict', () => {
  it('reads a supported verdict, fenced or not', () => {
    const reply = '```json\n{"reason": "stated", "supported": true}\n```';
    expect(parseVerdict(reply)).toEqual({ supported: true, reason: 'stated' });
  });

  it.each(['not json', '{"supported": "yes"}', '{}'])('rejects %s', (reply) => {
    expect(parseVerdict(reply).supported).toBe(false);
  });
});

describe('parseClaims', () => {
  const reply = (claims: unknown) => JSON.stringify({ claims });
  const ok = { claim: 'A beat B', fact: 'A beat B.', supported: true };

  it('supports a line only when every claim is', () => {
    expect(parseClaims(reply([ok])).supported).toBe(true);
    const bad = { claim: 'first ever start', fact: '', supported: false };
    expect(parseClaims(reply([ok, bad]))).toEqual({ supported: false, reason: 'first ever start' });
  });

  it('supports a line with no factual claim', () => {
    expect(parseClaims(reply([])).supported).toBe(true);
  });

  it.each(['not json', '{}', '{"claims": "none"}', '{"claims": [{}]}'])('rejects %s', (text) => {
    expect(parseClaims(text).supported).toBe(false);
  });
});

describe('draftPrompt', () => {
  it('numbers the lines and marks the headline', () => {
    const lines = [{ text: 'A Wild One', headline: true }, { text: 'A won.' }];
    const prompt = draftPrompt([{ id: 'score', text: 'A beat B.' }], lines, 'B');
    expect(prompt).toContain('- A beat B.');
    expect(prompt).toContain('mean the B.');
    expect(prompt).toContain('1. (headline) A Wild One\n2. A won.');
  });
});

describe('draftPrompt without a reader', () => {
  it('does not name a team as the audience', () => {
    const prompt = draftPrompt([{ id: 'score', text: 'A beat B.' }], [{ text: 'A won.' }]);
    expect(prompt).not.toContain('fan of');
    expect(prompt).toContain('Story:\n1. A won.');
  });
});

describe('parseDraftVerdicts', () => {
  const line = (n: number, supported: unknown) => ({ line: n, reason: `r${n}`, supported });
  const reply = (...lines: object[]) => JSON.stringify({ lines });

  it('returns a verdict per line in order', () => {
    expect(parseDraftVerdicts(reply(line(2, false), line(1, true)), 2)).toEqual([
      { supported: true, reason: 'r1' },
      { supported: false, reason: 'r2' },
    ]);
  });

  it.each([
    ['a missing line', reply(line(1, true))],
    ['an extra line', reply(line(1, true), line(2, true), line(3, true))],
    ['a repeated line', reply(line(1, true), line(1, true))],
    ['prose', 'All good'],
  ])('supports nothing given %s', (_, content) => {
    const verdicts = parseDraftVerdicts(content, 2);
    expect(verdicts.map(({ supported }) => supported)).toEqual([false, false]);
  });

  it('needs an explicit yes', () => {
    expect(parseDraftVerdicts(reply(line(1, 'yes')), 1)[0].supported).toBe(false);
  });
});
