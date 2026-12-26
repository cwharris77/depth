import { describe, expect, it } from 'vitest';

import { nickname } from './nickname';

// Every team code nflverse uses for current teams.
const CODES =
  'ARI ATL BAL BUF CAR CHI CIN CLE DAL DEN DET GB HOU IND JAX KC LA LAC LV MIA MIN NE NO NYG NYJ PHI PIT SEA SF TB TEN WAS'.split(
    ' '
  );

describe('nickname', () => {
  it.each(CODES)('names %s', (code) => {
    expect(nickname(code)).toBeTruthy();
  });

  it('gives each code its own team', () => {
    expect(new Set(CODES.map(nickname)).size).toBe(32);
    expect(nickname('LA')).toBe('Rams');
    expect(nickname('WAS')).toBe('Commanders');
  });

  it('refuses an unknown code', () => {
    expect(() => nickname('XXX')).toThrow('unknown team XXX');
  });
});
