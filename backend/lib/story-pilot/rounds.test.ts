import { describe, expect, it } from 'vitest';

import { earlySuperBowl, superBowl, weekLabel, weekName, whenPlayed } from './rounds';

describe('rounds', () => {
  it('knows when each season left the regular season', () => {
    expect(whenPlayed(2020, 18, 'KC')).toBe('the wild-card round of the 2020 season');
    expect(whenPlayed(2021, 18, 'KC')).toBe('week 18 of 2021');
    expect(weekName(2026, 19, 'KC')).toBe('the wild-card round');
    expect(whenPlayed(2015, 20, 'CAR')).toBe('the NFC championship game of the 2015 season');
    expect(weekLabel(2015, 21)).toBe('Super Bowl');
    expect(weekLabel(2026, 21)).toBe('Conference title game');
    expect(weekLabel(2026, 9)).toBe('Week 9');
  });

  it('numbers the Super Bowl', () => {
    expect([2013, 2015, 2024, 2026].map(superBowl)).toEqual([
      'Super Bowl XLVIII',
      'Super Bowl 50',
      'Super Bowl LIX',
      'Super Bowl LXI',
    ]);
  });

  it('lists every Super Bowl before the games file', () => {
    expect(earlySuperBowl('DEN', true)).toBe(1998);
    expect(earlySuperBowl('ATL', false)).toBe(1998);
    expect(earlySuperBowl('NYJ', true)).toBe(1968);
    expect(earlySuperBowl('BUF', false)).toBe(1993);
    expect(earlySuperBowl('BUF', true)).toBeNull();
    expect(earlySuperBowl('DET', false)).toBeNull();
  });
});
