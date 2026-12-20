import { describe, expect, it } from 'vitest';

import { parseVerdict, verifierPrompt } from './verifier';

describe('verifierPrompt', () => {
  it('gives the facts and the one sentence under review', () => {
    const prompt = verifierPrompt([{ id: 'score', text: 'A beat B.' }], 'B beat A.');
    expect(prompt).toContain('A beat B.');
    expect(prompt).toContain('Sentence: B beat A.');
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
