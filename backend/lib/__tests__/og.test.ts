import { describe, it, expect } from 'vitest';
import { readableTextOn, contrastRatio } from '@/lib/utils/colors';
import { TEAMS } from '@/lib/teams';

describe('readableTextOn', () => {
  it('returns dark text on a light background and white on a dark one', () => {
    expect(readableTextOn('#ffffff')).toBe('#15161a');
    expect(readableTextOn('#002244')).toBe('#ffffff');
  });

  it("the chosen text clears large-text AA on every team's brand primary", () => {
    // OG card text is large (132px name / 44px city), so WCAG AA is 3:1, not 4.5.
    // A few brand primaries are mid-tone (teal/blue) where neither pure white nor
    // near-black hits 4.5 — they comfortably clear the large-text bar.
    const LARGE_AA = 3;
    for (const roster of Object.values(TEAMS)) {
      const bg = roster.team.colors.primary;
      expect(
        contrastRatio(readableTextOn(bg), bg),
        `${roster.team.id} primary ${bg}`
      ).toBeGreaterThanOrEqual(LARGE_AA);
    }
  });
});
