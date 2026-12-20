import { describe, expect, it } from 'vitest';

import { parseVerdict, verifierPrompt } from './verifier';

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
