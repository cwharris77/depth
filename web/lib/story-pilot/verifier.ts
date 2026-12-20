// Asks a second model whether one drafted sentence is supported by the facts. Anything other
// than an explicit yes counts as unsupported.

import type { Fact } from './writer';

export interface Verdict {
  supported: boolean;
  reason: string;
}

export const VERIFIER_SYSTEM = `You fact-check one sentence against a list of facts about an NFL game.
Check which team or player did each thing, which side had more, every number, and every negation.
Judge only the factual claims and ignore opinion and framing; a line with no factual claim is supported.
Any factual claim the facts do not state or directly imply is unsupported.
Reply with only this JSON object, reason first:
{"reason": "one short line", "supported": true or false}`;

export interface Context {
  /** Nickname of the team whose fan the line is written for. */
  reader?: string;
  headline?: boolean;
}

export function verifierPrompt(facts: Fact[], line: string, context: Context = {}): string {
  const { reader, headline } = context;
  return [
    `Facts:\n${facts.map((fact) => `- ${fact.text}`).join('\n')}`,
    reader &&
      `The writing is for a fan of the ${reader}, so "we", "us" and "our" mean the ${reader}.`,
    headline &&
      'This is the headline. Loose or colorful wording is fine. It is unsupported only if the facts contradict it, or it claims a record, ranking or first that they do not state.',
    `${headline ? 'Headline' : 'Sentence'}: ${line}`,
  ]
    .filter(Boolean)
    .join('\n\n');
}

export function parseVerdict(content: string): Verdict {
  try {
    const reply = JSON.parse(unfence(content)) as Partial<Verdict>;
    return { supported: reply.supported === true, reason: String(reply.reason ?? '') };
  } catch {
    return { supported: false, reason: 'unreadable reply' };
  }
}

export const CLAIMS_SYSTEM = `You fact-check one line against a list of facts about an NFL game.
First split the line into its separate factual claims, including any hidden in descriptive words:
who did it, which side had more, each number, each negation, and anything about history or firsts.
Leave out pure opinion. For each claim copy the fact that states it, or use "" when none does.
Reply with only this JSON object, and an empty list if the line makes no factual claim:
{"claims": [{"claim": "...", "fact": "...", "supported": true or false}]}`;

export function parseClaims(content: string): Verdict {
  try {
    const { claims } = JSON.parse(unfence(content)) as {
      claims?: { claim?: string; supported?: unknown }[];
    };
    if (!Array.isArray(claims)) return { supported: false, reason: 'unreadable reply' };
    const failed = claims.filter((claim) => claim.supported !== true);
    return {
      supported: failed.length === 0,
      reason: failed.map((claim) => String(claim.claim ?? '')).join('; '),
    };
  } catch {
    return { supported: false, reason: 'unreadable reply' };
  }
}

/** Strips the code fence a model may wrap around JSON. */
export const unfence = (content: string): string =>
  content.replace(/^\s*```(?:json)?|```\s*$/g, '').trim();
