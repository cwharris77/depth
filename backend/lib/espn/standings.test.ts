import { describe, it, expect } from 'vitest';
import { parseStandings, parseTeamStats } from './standings';

// Shape mirrors ESPN's site standings endpoint (?level=3): conferences → divisions →
// standings.entries[].team. One fetch maps every team id to its conference + division,
// so conf/div come from ESPN instead of being hand-curated in lib/teams/league.ts.
const FIXTURE = {
  children: [
    {
      name: 'American Football Conference',
      children: [
        {
          name: 'AFC West',
          standings: {
            entries: [
              { team: { id: '12', abbreviation: 'KC' } },
              { team: { id: '7', abbreviation: 'DEN' } },
            ],
          },
        },
      ],
    },
    {
      name: 'National Football Conference',
      children: [
        {
          name: 'NFC West',
          standings: { entries: [{ team: { id: '26', abbreviation: 'SEA' } }] },
        },
      ],
    },
  ],
};

describe('parseStandings', () => {
  it('maps each ESPN team id to its conference and division', () => {
    const map = parseStandings(FIXTURE);
    expect(map.get('12')).toEqual({ conference: 'AFC', division: 'West' });
    expect(map.get('7')).toEqual({ conference: 'AFC', division: 'West' });
    expect(map.get('26')).toEqual({ conference: 'NFC', division: 'West' });
  });

  it('covers every team exactly once', () => {
    const map = parseStandings(FIXTURE);
    expect(map.size).toBe(3);
  });
});

function statEntry(type: string, value: number | undefined, displayValue: string) {
  return { type, value, displayValue };
}

const STATS_FIXTURE = {
  children: [
    {
      name: 'American Football Conference',
      children: [
        {
          name: 'AFC East',
          standings: {
            season: 2025,
            entries: [
              {
                team: { id: '12' },
                stats: [
                  statEntry('wins', 14, '14'),
                  statEntry('losses', 3, '3'),
                  statEntry('ties', 0, '0'),
                  statEntry('winpercent', 0.8235294, '.824'),
                  statEntry('streak', 3, 'W3'),
                  statEntry('playoffseed', 2, '2'),
                  statEntry('pointsfor', 490, '490'),
                  statEntry('pointsagainst', 320, '320'),
                  statEntry('pointdifferential', 170, '+170'),
                  statEntry('total', undefined, '14-3'),
                  statEntry('home', undefined, '6-3'),
                  statEntry('road', undefined, '8-0'),
                  statEntry('vsdiv', undefined, '5-1'),
                  statEntry('vsconf', undefined, '9-3'),
                ],
              },
              {
                // No standings entry -> no team id at all, must not appear in the map.
                team: { id: '7' },
                // stats array missing entirely.
              },
              {
                team: { id: '9' },
                // Partial: missing 'road' -> the whole team must be skipped, not
                // half-filled.
                stats: [
                  statEntry('wins', 5, '5'),
                  statEntry('losses', 12, '12'),
                  statEntry('ties', 0, '0'),
                  statEntry('winpercent', 0.294, '.294'),
                  statEntry('streak', 1, 'L1'),
                  statEntry('playoffseed', 16, '16'),
                  statEntry('pointsfor', 280, '280'),
                  statEntry('pointsagainst', 400, '400'),
                  statEntry('pointdifferential', -120, '-120'),
                  statEntry('total', undefined, '5-12'),
                  statEntry('home', undefined, '3-5'),
                  statEntry('vsdiv', undefined, '2-4'),
                  statEntry('vsconf', undefined, '4-8'),
                ],
              },
              {
                team: { id: '20' },
                // Complete stats, but division record has a tie ("5-1-1").
                // splitRecord must tolerate the three-part format and extract wins/losses.
                stats: [
                  statEntry('wins', 10, '10'),
                  statEntry('losses', 7, '7'),
                  statEntry('ties', 0, '0'),
                  statEntry('winpercent', 0.588, '.588'),
                  statEntry('streak', 2, 'W2'),
                  statEntry('playoffseed', 8, '8'),
                  statEntry('pointsfor', 400, '400'),
                  statEntry('pointsagainst', 350, '350'),
                  statEntry('pointdifferential', 50, '+50'),
                  statEntry('total', undefined, '10-7'),
                  statEntry('home', undefined, '5-3'),
                  statEntry('road', undefined, '5-4'),
                  statEntry('vsdiv', undefined, '5-1-1'),
                  statEntry('vsconf', undefined, '7-5'),
                ],
              },
              {
                team: { id: '21' },
                // Complete stats, but playoffseed 0 -- ESPN's stub for "this season
                // hasn't been seeded yet" (pre-kickoff, and off-season churn). 0 is the
                // read side's "missed the playoffs" sentinel, so the team must be
                // skipped, never written, preserving a prior good seed.
                stats: [
                  statEntry('wins', 11, '11'),
                  statEntry('losses', 6, '6'),
                  statEntry('ties', 0, '0'),
                  statEntry('winpercent', 0.647, '.647'),
                  statEntry('streak', 1, 'W1'),
                  statEntry('playoffseed', 0, '0'),
                  statEntry('pointsfor', 410, '410'),
                  statEntry('pointsagainst', 360, '360'),
                  statEntry('pointdifferential', 50, '+50'),
                  statEntry('total', undefined, '11-6'),
                  statEntry('home', undefined, '6-2'),
                  statEntry('road', undefined, '5-4'),
                  statEntry('vsdiv', undefined, '4-2'),
                  statEntry('vsconf', undefined, '7-5'),
                ],
              },
            ],
          },
        },
      ],
    },
  ],
};

describe('parseTeamStats', () => {
  it('parses a full standings entry into a TeamStats record', () => {
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.get('12')).toEqual({
      season: 2025,
      overallWins: 14,
      overallLosses: 3,
      overallTies: 0,
      winPercent: 0.8235294,
      homeWins: 6,
      homeLosses: 3,
      roadWins: 8,
      roadLosses: 0,
      divisionWins: 5,
      divisionLosses: 1,
      conferenceWins: 9,
      conferenceLosses: 3,
      pointsFor: 490,
      pointsAgainst: 320,
      pointDifferential: 170,
      streak: 'W3',
      playoffSeed: 2,
    });
  });

  it('skips a team with no stats array at all', () => {
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.has('7')).toBe(false);
  });

  it('skips a team with a partial stats array rather than storing a half-filled row', () => {
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.has('9')).toBe(false);
  });

  it(`skips a complete entry whose playoffseed is 0 (ESPN's "not seeded yet" stub)`, () => {
    // 0 is the read side's "missed the playoffs" sentinel, so writing it over a
    // completed season falsely renders MISSED PLAYOFFS -- a full-but-zero entry must
    // be skipped just like a partial one (shipped bug: Seahawks 2025, fixed 2026-08-28).
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.has('21')).toBe(false);
  });

  it('keeps entries only when their echoed season matches the one requested (expectedSeason)', () => {
    // STATS_FIXTURE's standings.season is 2025, so an exact match keeps the two
    // complete, seed-greater-than-zero teams (12, 20).
    const map = parseTeamStats(STATS_FIXTURE, 2025);
    expect(map.size).toBe(2);
    expect(map.has('12')).toBe(true);
    expect(map.has('20')).toBe(true);
  });

  it('refuses a response whose echoed standings.season is not the one requested (expectedSeason)', () => {
    // The rollover window can relabel a placeholder block; a `?season=` response
    // echoing a different season must never be written under the wrong year.
    const map = parseTeamStats(STATS_FIXTURE, 2024);
    expect(map.size).toBe(0);
  });

  it('covers exactly the teams with a complete stats block', () => {
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.size).toBe(2);
  });

  it('skips every entry in a division whose standings.season is missing', () => {
    const fixture = {
      children: [
        {
          name: 'American Football Conference',
          children: [
            {
              name: 'AFC East',
              standings: {
                // No `season` field at all -- season is part of the composite key, so
                // a division with an unknown season contributes nothing.
                entries: [
                  {
                    team: { id: '99' },
                    stats: [
                      statEntry('wins', 1, '1'),
                      statEntry('losses', 1, '1'),
                      statEntry('ties', 0, '0'),
                      statEntry('winpercent', 0.5, '.500'),
                      statEntry('streak', 1, 'W1'),
                      statEntry('playoffseed', 1, '1'),
                      statEntry('pointsfor', 10, '10'),
                      statEntry('pointsagainst', 10, '10'),
                      statEntry('pointdifferential', 0, '0'),
                      statEntry('total', undefined, '1-1'),
                      statEntry('home', undefined, '1-0'),
                      statEntry('road', undefined, '0-1'),
                      statEntry('vsdiv', undefined, '1-0'),
                      statEntry('vsconf', undefined, '0-1'),
                    ],
                  },
                ],
              },
            },
          ],
        },
      ],
    };
    expect(parseTeamStats(fixture).size).toBe(0);
  });

  it.each([
    ['*', 'bye'],
    ['z', 'division'],
    ['y', 'playoffs'],
    ['x', 'playoffs'],
    ['e', 'eliminated'],
    ['?', undefined],
    [undefined, undefined],
  ])('reads clincher %s as %s', (letter, status) => {
    const fixture = structuredClone(STATS_FIXTURE);
    const stats = fixture.children[0].children[0].standings.entries[0].stats!;
    if (letter) stats.push({ type: 'clincher', value: undefined, displayValue: letter });
    expect(parseTeamStats(fixture).get('12')?.playoffStatus).toBe(status);
  });

  it('handles a tied split record (e.g. "5-1-1") without skipping the team', () => {
    const map = parseTeamStats(STATS_FIXTURE);
    expect(map.get('20')).toEqual({
      season: 2025,
      overallWins: 10,
      overallLosses: 7,
      overallTies: 0,
      winPercent: 0.588,
      homeWins: 5,
      homeLosses: 3,
      roadWins: 5,
      roadLosses: 4,
      divisionWins: 5,
      divisionLosses: 1,
      conferenceWins: 7,
      conferenceLosses: 5,
      pointsFor: 400,
      pointsAgainst: 350,
      pointDifferential: 50,
      streak: 'W2',
      playoffSeed: 8,
    });
  });
});
