import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

// Guard: UI-chrome colors must come from components/ui/tokens.ts, never raw literals in
// another component. Team colors (lib/utils/colors.ts) are dynamic and not matched.
const CHROME_HEX =
  /#(?:f0f4ff|dfe5f0|a5acaf|7d848c|5a616a|8a9199|868d95|5b6478|5f6b7a|1a1e23|212434|2d333d|15161a|6e8cae|ff6b6b|4fc3f7|ef5350|c8cdd6)\b/i;
const WHITE_ALPHA = /rgba\(255,\s*255,\s*255,/i;
const BLACK_ALPHA = /rgba\(0,\s*0,\s*0,/i;

const ROOTS = ['components'];
const EXEMPT = new Set(['components/ui/tokens.ts']);

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p, out);
    else if (/\.(tsx?|css)$/.test(name)) out.push(p);
  }
  return out;
}

function hasChromeLiteral(src: string): boolean {
  return CHROME_HEX.test(src) || WHITE_ALPHA.test(src) || BLACK_ALPHA.test(src);
}

describe('design-token guard', () => {
  const files = ROOTS.flatMap((r) => walk(r)).filter((f) => !EXEMPT.has(f));

  it('no chrome literals outside tokens.ts', () => {
    const offenders = files.filter((f) => hasChromeLiteral(readFileSync(f, 'utf8')));
    expect(offenders, `Migrate these to tokens.ts imports:\n${offenders.join('\n')}`).toEqual([]);
  });
});
