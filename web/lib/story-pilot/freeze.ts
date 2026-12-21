// Decides whether held-out games may be drafted: only with the frozen models, prompts and code, and
// only once every game on the label sheet has a confirmed label.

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
  gameIds: string[];
  pairs: string[][];
  writerPrompt: string;
  checkerPrompt: string;
  /** Story files that differ from the frozen commit. */
  changedFiles: string[];
  labels: Record<string, { confirmed: boolean; set?: string }>;
}

const LABEL_SET = 'round-3';
const SHEET_SIZE = 16;

export const isHeldOut = (gameId: string) => /^2026_1[456]_/.test(gameId);

const sha256 = (text: string) => createHash('sha256').update(text).digest('hex');

export function freezeProblems(frozen: Frozen, current: FreezeCheck): string[] {
  const { pairs, changedFiles, labels } = current;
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

  const sheet = Object.entries(labels).filter(([, label]) => label.set === LABEL_SET);
  const confirmed = sheet.filter(([, label]) => label.confirmed).length;
  if (sheet.length !== SHEET_SIZE || confirmed !== SHEET_SIZE) {
    problems.push(`${confirmed} of ${SHEET_SIZE} labels are confirmed`);
  }
  const offSheet = current.gameIds.filter((id) => labels[id]?.set !== LABEL_SET);
  if (offSheet.length) problems.push(`not on the label sheet: ${offSheet.join(', ')}`);
  return problems;
}
