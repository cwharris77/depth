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

export const DRAFT_SYSTEM = `You fact-check a short story about an NFL game against a list of facts.
Judge every numbered line on its own. Use only the facts given, never your own knowledge.
Check which team or player did each thing, which side had more, every number, every negation, and
any claim hidden in a descriptive word, including records, rankings and firsts.
Opinion is fine when it does not imply a fact. A line is unsupported if any factual claim in it is
not stated or directly implied by the facts, or if it would mislead a reader about them.
Return one entry per line, in order, with a one-line reason before the verdict.`;

/** Strict enough for both hosted CLIs: every field is required and no others are allowed. */
export const DRAFT_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['lines'],
  properties: {
    lines: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['line', 'reason', 'supported'],
        properties: {
          line: { type: 'integer' },
          reason: { type: 'string' },
          supported: { type: 'boolean' },
        },
      },
    },
  },
};

export function draftPrompt(
  facts: Fact[],
  lines: { text: string; headline?: boolean }[],
  reader?: string
): string {
  return [
    `Facts:\n${facts.map((fact) => `- ${fact.text}`).join('\n')}`,
    reader &&
      `The writing is for a fan of the ${reader}, so "we", "us" and "our" mean the ${reader}.`,
    `Story:\n${lines
      .map(({ text, headline }, index) => `${index + 1}. ${headline ? '(headline) ' : ''}${text}`)
      .join('\n')}`,
  ]
    .filter(Boolean)
    .join('\n\n');
}

const UNREADABLE = 'unreadable reply';

/** Whether the checker's reply could not be read, which says nothing about the story. */
export const unreadable = (verdicts: Verdict[]): boolean =>
  verdicts.every(({ supported, reason }) => !supported && reason === UNREADABLE);

/** Reads one verdict per line. Any gap or extra entry leaves every line unsupported. */
export function parseDraftVerdicts(content: string, count: number): Verdict[] {
  const none = Array.from({ length: count }, () => ({
    supported: false,
    reason: UNREADABLE,
  }));
  try {
    const { lines } = JSON.parse(unfence(content)) as {
      lines: { line: number; reason?: string; supported?: unknown }[];
    };
    if (lines.length !== count) return none;
    const sorted = [...lines].sort((a, b) => a.line - b.line);
    if (sorted.some(({ line }, index) => line !== index + 1)) return none;
    return sorted.map(({ supported, reason }) => ({
      supported: supported === true,
      reason: String(reason ?? ''),
    }));
  } catch {
    return none;
  }
}

/** Strips the code fence a model may wrap around JSON. */
export const unfence = (content: string): string =>
  content.replace(/^\s*```(?:json)?|```\s*$/g, '').trim();
