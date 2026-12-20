// Asks a second model whether one drafted sentence is supported by the facts. Anything other
// than an explicit yes counts as unsupported.

import type { Fact } from './writer';

export interface Verdict {
  supported: boolean;
  reason: string;
}

export const VERIFIER_SYSTEM = `You fact-check one sentence against a list of facts about an NFL game.
Check which team or player did each thing, which side had more, every number, and every negation.
Opinion words are fine. Any factual claim the facts do not state or directly imply is unsupported.
Reply with only this JSON object, reason first:
{"reason": "one short line", "supported": true or false}`;

export const verifierPrompt = (facts: Fact[], sentence: string): string =>
  `Facts:\n${facts.map((fact) => `- ${fact.text}`).join('\n')}\n\nSentence: ${sentence}`;

export function parseVerdict(content: string): Verdict {
  try {
    const reply = JSON.parse(unfence(content)) as Partial<Verdict>;
    return { supported: reply.supported === true, reason: String(reply.reason ?? '') };
  } catch {
    return { supported: false, reason: 'unreadable reply' };
  }
}

/** Strips the code fence a model may wrap around JSON. */
export const unfence = (content: string): string =>
  content.replace(/^\s*```(?:json)?|```\s*$/g, '').trim();
