import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import { checkDraft, numbers, packetFacts } from './writer';

const packet: Packet = {
  gameId: 'g',
  season: 2026,
  seasonType: 'REG',
  week: 3,
  gameday: '2026-09-28',
  home: 'CHI',
  away: 'PHI',
  score: { PHI: 7, CHI: 27 },
  claims: [
    {
      id: 'turnovers:PHI',
      team: 'PHI',
      value: 3,
      status: 'ok',
      operands: { passing_interceptions: 2, fumbles_lost_total: 1 },
      comparator: { gameIds: ['a', 'b'], values: [0, 2] },
    },
    { id: 'turnovers:CHI', team: 'CHI', value: null, status: 'held' },
    {
      id: 'starting_qb:CHI',
      team: 'CHI',
      value: 'Case Keenum',
      status: 'ok',
      comparator: { gameIds: ['a', 'b'], values: ['Caleb Williams', 'Caleb Williams'] },
    },
  ],
  teamRows: { CHI: { passing_yards: '201', carries: null }, PHI: {} },
  boxScoreTurnovers: {},
  missing: [],
  sources: [],
  digest: 'd',
};

const facts = packetFacts(packet);
const draft = (text: string, ids: string[]) => ({
  decision: 'publish' as const,
  headline: 'Chicago wins',
  sentences: [{ text, facts: ids }],
});

describe('packetFacts', () => {
  it('states the result with team names', () => {
    expect(facts.find((f) => f.id === 'score')?.text).toContain('Bears beat the Eagles 27-7');
  });

  it('counts earlier starts for each quarterback', () => {
    expect(facts.find((f) => f.id === 'starting_qb:CHI')?.text).toBe(
      'Case Keenum started at quarterback for the Bears, the first start that season for Case Keenum. Earlier starts that season: Caleb Williams 2.'
    );
  });

  it('counts a returning starter including this game', () => {
    const returning: Packet = {
      ...packet,
      claims: [
        {
          id: 'starting_qb:CHI',
          team: 'CHI',
          value: 'Caleb Williams',
          status: 'ok',
          comparator: {
            gameIds: ['a', 'b', 'c'],
            values: ['Caleb Williams', 'Case Keenum', 'Caleb Williams'],
          },
        },
      ],
    };
    expect(packetFacts(returning).find((f) => f.id === 'starting_qb:CHI')?.text).toBe(
      'Caleb Williams started at quarterback for the Bears, making 3 starts in 4 games that season. Earlier starts that season: Caleb Williams 2, Case Keenum 1.'
    );
  });

  it('gives the winning margin', () => {
    expect(facts.find((f) => f.id === 'score')?.text).toContain('a margin of 20 points');
  });

  it('names both the home and the road team', () => {
    expect(facts.find((f) => f.id === 'score')?.text).toContain(
      'The Bears were the home team and the Eagles were the road team.'
    );
  });

  it('leaves out held claims and missing stats', () => {
    expect(facts.map((f) => f.id)).not.toContain('turnovers:CHI');
    expect(facts.find((f) => f.id === 'offense:CHI')?.text).not.toContain('carries');
  });
});

describe('rare facts', () => {
  it('lead the fact list', () => {
    const rare = {
      kind: 'winner-sacks-taken' as const,
      team: 'CHI',
      value: 8,
      since: 2015,
      comparison: [],
    };
    const [first] = packetFacts({ ...packet, rareFacts: [rare] });
    expect(first.id).toBe('rare:winner-sacks-taken:CHI');
    expect(first.text).toContain('8');
  });
});

describe('comparison facts', () => {
  const text = (id: string, from = packet) => packetFacts(from).find((f) => f.id === id)?.text;
  const withRows: Packet = {
    ...packet,
    claims: [
      ...packet.claims.filter((c) => c.id !== 'turnovers:CHI'),
      {
        id: 'turnovers:CHI',
        team: 'CHI',
        value: 0,
        status: 'ok',
        comparator: { gameIds: ['a', 'b'], values: [1, 2] },
      },
    ],
    teamRows: { CHI: { sacks_suffered: '0' }, PHI: { sacks_suffered: '2' } },
  };

  it('says which team had more and by what counts', () => {
    expect(text('compare:turnovers', withRows)).toBe(
      'The Eagles turned the ball over more than the Bears, 3 to 0.'
    );
    expect(text('compare:sacks_suffered', withRows)).toBe(
      'The Eagles were sacked more often than the Bears, 2 to 0.'
    );
  });

  it('places a turnover count against earlier games', () => {
    expect(text('context:turnovers:PHI')).toBe(
      "The Eagles' 3 turnovers were their most of the season so far, more than in any of their 2 earlier games that season."
    );
    expect(text('context:turnovers:CHI', withRows)).toContain('their fewest of the season so far');
  });

  it('omits a comparison when one side is missing', () => {
    expect(text('compare:turnovers')).toBeUndefined();
    expect(text('compare:rushing_yards', withRows)).toBeUndefined();
  });
});

describe('swing facts', () => {
  const swing = (rows: Packet['teamRows'], turnovers: [number, number] = [3, 0]) =>
    packetFacts({
      ...packet,
      claims: [
        { id: 'turnovers:PHI', team: 'PHI', value: turnovers[0], status: 'ok' },
        { id: 'turnovers:CHI', team: 'CHI', value: turnovers[1], status: 'ok' },
      ],
      teamRows: rows,
    }).filter((f) => f.id.startsWith('swing:'));
  const even = { sacks_suffered: '1', def_tds: '0', special_teams_tds: '0' };

  it('credits the winner with a takeaway edge of 2 or more', () => {
    expect(swing({ CHI: even, PHI: even })).toEqual([
      {
        id: 'swing:takeaways:CHI',
        text: 'The Bears took the ball away 3 times and turned it over 0 times, which contributed to their win.',
      },
    ]);
    expect(swing({ CHI: even, PHI: even }, [2, 1])).toEqual([]);
  });

  it('credits the winner with a sack edge of 3 or more', () => {
    const [fact] = swing({ CHI: even, PHI: { ...even, sacks_suffered: '4' } }, [0, 0]);
    expect(fact).toEqual({
      id: 'swing:sacks:CHI',
      text: 'The Bears sacked the Eagles 4 times and were sacked once, which contributed to their win.',
    });
    expect(swing({ CHI: even, PHI: { ...even, sacks_suffered: '3' } }, [0, 0])).toEqual([]);
  });

  it('credits the winner with more defensive and special teams touchdowns', () => {
    const [fact] = swing({ CHI: { ...even, special_teams_tds: '1' }, PHI: even }, [0, 0]);
    expect(fact.text).toBe(
      'The Bears scored 1 defensive or special teams touchdown, which contributed to their win.'
    );
  });

  it('never credits the losing team or a held turnover count', () => {
    expect(swing({ CHI: even, PHI: even }, [0, 3])).toEqual([]);
    const held = packetFacts({ ...packet, teamRows: { CHI: even, PHI: even } });
    expect(held.filter((f) => f.id.startsWith('swing:'))).toEqual([]);
  });

  it('skips a stat that is missing', () => {
    expect(swing({ CHI: {}, PHI: {} }, [0, 0])).toEqual([]);
  });
});

describe('checkDraft', () => {
  it('accepts a sentence that stays inside its cited facts', () => {
    const text = 'The Eagles turned it over three times.';
    expect(checkDraft(draft(text, ['turnovers:PHI']), facts)).toEqual([]);
  });

  it.each([
    ['cites nothing', 'The Eagles struggled.', []],
    ['cites an unknown fact', 'The Eagles struggled.', ['nope']],
    ['uses a number its facts lack', 'The Eagles turned it over 4 times.', ['turnovers:PHI']],
    ['names an uncited player', 'Keenum watched the Eagles give it away.', ['turnovers:PHI']],
    ['names an uncited team', 'The Bears took it.', ['turnovers:PHI']],
    ['claims a cause', 'The Eagles lost because of 3 turnovers.', ['turnovers:PHI']],
  ])('flags a sentence that %s', (_, text, ids) => {
    expect(checkDraft(draft(text, ids), facts)).toHaveLength(1);
  });

  it('does not read a team nickname as a count', () => {
    const sf = [{ id: 'score', text: 'The 49ers won.' }];
    expect(checkDraft(draft('The 49ers won.', ['score']), sf)).toEqual([]);
    expect(numbers('The 49ers took 3 sacks.')).toEqual([3]);
  });

  it.each(['Michael Penix Jr.', 'Kenneth Walker III', 'Amon-Ra St. Brown'])(
    'flags an uncited player named %s',
    (player) => {
      const withPlayer: Packet = {
        ...packet,
        claims: [{ id: 'starting_qb:CHI', team: 'CHI', value: player, status: 'ok' }],
      };
      const surname =
        player
          .replace(/ (Jr\.|III)$/, '')
          .split(' ')
          .pop() ?? '';
      const text = `${surname} played.`;
      expect(checkDraft(draft(text, ['score']), packetFacts(withPlayer))).toHaveLength(1);
    }
  );

  it.each([
    'Keenum made his debut.',
    'A historic day for Keenum.',
    'Keenum ended the streak.',
    'A record-setting day for Keenum.',
    'Keenum finally started.',
    'A rare start for Keenum.',
    'Keenum is part of a rotation.',
    'The first ever start for Keenum.',
  ])('flags history the facts do not hold: %s', (text) => {
    expect(checkDraft(draft(text, ['starting_qb:CHI']), facts)).toEqual([
      expect.stringContaining('claims history'),
    ]);
  });

  it('allows a history word only when a cited fact uses it', () => {
    const streak = [
      ...facts,
      { id: 'rare:losing-run-ended', text: 'The Bears ended a losing streak of 6 games.' },
    ];
    const text = 'The Bears finished off a streak of 6 losses.';
    expect(checkDraft(draft(text, ['rare:losing-run-ended']), streak)).toEqual([]);
    expect(checkDraft(draft('The Bears ended a streak.', ['score']), streak)).toEqual([
      'sentence 1: claims history: "streak"',
    ]);
  });

  it.each(['The first Bears win.', 'The most points the Bears have scored since March.'])(
    'flags a ranking the cited facts do not state: %s',
    (text) => {
      expect(checkDraft(draft(text, ['score']), facts)).toEqual([
        expect.stringContaining('claims history'),
      ]);
    }
  );

  it('reads "since" as history only before a time', () => {
    const flagged = (text: string) => checkDraft(draft(text, ['score']), facts);
    expect(flagged('A sloppy one, since the Bears were at home.')).toEqual([]);
    expect(flagged('Unseen since March.')).toEqual(['sentence 1: claims history: "since"']);
    expect(flagged('Unseen since last season.')).toHaveLength(1);
  });

  it.each([
    'The Bears were clean in their first two games.',
    'Level through the first 3 games.',
    'Most of it came early for the Bears.',
  ])('does not read a ranking into ordinary wording: %s', (text) => {
    const games = [{ id: 'score', text: 'The Bears won 3 of 2.' }];
    expect(checkDraft(draft(text, ['score']), games)).toEqual([]);
  });

  it('does not read history into ordinary words', () => {
    const text = 'Whatever happens next, Keenum started.';
    expect(checkDraft(draft(text, ['starting_qb:CHI']), facts)).toEqual([]);
  });

  it('allows "contributed" only when a swing fact is cited', () => {
    const withSwing = [
      ...facts,
      {
        id: 'swing:takeaways:CHI',
        text: 'The Bears took the ball away 3 times, which contributed to their win.',
      },
    ];
    const text = 'Taking it away 3 times contributed to the Bears win.';
    expect(checkDraft(draft(text, ['swing:takeaways:CHI']), withSwing)).toEqual([]);
    expect(
      checkDraft(draft('Taking it away contributed to the Bears win.', ['score']), withSwing)
    ).toEqual(['sentence 1: credits a stat without a swing fact: "contributed"']);
    expect(checkDraft(draft('That helped the Bears.', ['score']), withSwing)).toEqual([
      'sentence 1: credits a stat without a swing fact: "helped"',
    ]);
  });

  it('accepts a skip with no sentences', () => {
    expect(checkDraft({ decision: 'skip', headline: '', sentences: [] }, facts)).toEqual([]);
  });
});
