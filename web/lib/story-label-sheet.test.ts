import { describe, expect, it } from 'vitest';

import { parseAnswers, pickGames, sheetHtml, type SheetGame } from './story-label-sheet';

const ids = (prefix: string, count: number) =>
  Array.from({ length: count }, (_, index) => `${prefix}${index}`);

describe('pickGames', () => {
  it('includes every qualifying game and fills up to 16 with others', () => {
    const picked = pickGames(ids('q', 3), ids('o', 27), 7);
    expect(picked).toHaveLength(16);
    expect(new Set(picked).size).toBe(16);
    expect(picked.filter((id) => id.startsWith('q')).sort()).toEqual(['q0', 'q1', 'q2']);
  });

  it('keeps at most 12 qualifying games', () => {
    const picked = pickGames(ids('q', 15), ids('o', 15), 7);
    expect(picked.filter((id) => id.startsWith('q'))).toHaveLength(12);
    expect(picked).toHaveLength(16);
  });

  it('repeats for one seed and differs for another', () => {
    const pick = (seed: number) => pickGames(ids('q', 3), ids('o', 27), seed);
    expect(pick(7)).toEqual(pick(7));
    expect(pick(7)).not.toEqual(pick(8));
  });

  it('refuses a pool that cannot fill the sheet', () => {
    expect(() => pickGames(ids('q', 3), ids('o', 5), 7)).toThrow('8 games');
  });
});

describe('sheetHtml', () => {
  const line = { label: 'Sacks taken', game: '5', usual: '2.1', allowed: '3.0 (1st of 32)' };
  const team = {
    name: 'Bears',
    score: 27,
    starter: 'A <B>',
    earlierStarters: 'none',
    lines: [line],
  };
  const game: SheetGame = {
    id: '2026_09_TB_CHI',
    week: 9,
    recap: 'https://example.com/1',
    away: { ...team, name: 'Buccaneers', score: 24 },
    home: team,
  };

  it('shows the teams, scores and recap link, with source text escaped', () => {
    const html = sheetHtml([game]);
    expect(html).toContain('Buccaneers');
    expect(html).toContain('https://example.com/1');
    expect(html).toContain('A &lt;B&gt;');
    expect(html).not.toContain('A <B>');
    expect(html).toContain('3.0 (1st of 32)');
    expect(html).toContain('<textarea name="2026_09_TB_CHI"');
  });
});

describe('parseAnswers', () => {
  it('reads one answer per game', () => {
    expect(parseAnswers('a publish\n b  skip \n\n', ['a', 'b'])).toEqual({
      a: { answer: 'publish' },
      b: { answer: 'skip' },
    });
  });

  it('keeps the reason after the bar', () => {
    expect(parseAnswers('a publish | Nix went deep | twice\nb skip | ', ['a', 'b'])).toEqual({
      a: { answer: 'publish', why: 'Nix went deep | twice' },
      b: { answer: 'skip' },
    });
  });

  it.each([
    ['a publish', 'no answer for b'],
    ['a publish\nb maybe', 'cannot read'],
    ['a publish\nb skip\nc skip', 'not on the sheet: c'],
    ['a publish\na skip\nb skip', 'answered twice: a'],
  ])('refuses %j', (text, message) => {
    expect(() => parseAnswers(text, ['a', 'b'])).toThrow(message);
  });
});
