// Decides whether held-out games may be drafted: only with the frozen models, prompts and code.

import { createHash } from 'node:crypto';

export interface Frozen {
  status: string;
  commit: string;
  writer: string;
  checker: string;
  writerPromptSha256: string;
  checkerPromptSha256: string;
}

export interface FreezeCheck {
  pairs: string[][];
  writerPrompt: string;
  checkerPrompt: string;
  /** Story files that differ from the frozen commit. */
  changedFiles: string[];
}

export const isHeldOut = (gameId: string) => /^2026_16_/.test(gameId);

const sha256 = (text: string) => createHash('sha256').update(text).digest('hex');

export function freezeProblems(frozen: Frozen, current: FreezeCheck): string[] {
  const { pairs, changedFiles } = current;
  const problems: string[] = [];
  if (frozen.status !== 'frozen') problems.push(`the record is not frozen: ${frozen.status}`);
  const [writer, checker] = pairs[0] ?? [];
  if (pairs.length !== 1 || writer !== frozen.writer || checker !== frozen.checker) {
    problems.push(`the models must be ${frozen.writer}=${frozen.checker}`);
  }
  if (sha256(current.writerPrompt) !== frozen.writerPromptSha256) {
    problems.push('the writer prompt changed');
  }
  if (sha256(current.checkerPrompt) !== frozen.checkerPromptSha256) {
    problems.push('the checker prompt changed');
  }
  if (changedFiles.length) problems.push(`code changed: ${changedFiles.join(', ')}`);
  return problems;
}
