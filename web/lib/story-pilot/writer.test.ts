import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import { checkDraft, checkStory, numbers, packetFacts, starters } from './writer';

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
      comparator: { gameIds: ['a', 'b', 'c', 'd', 'e'], values: [0, 2, 1, 1, 0] },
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

  describe('starting quarterbacks', () => {
    const start = (value: string, earlier: string[]) => {
      const gameIds = earlier.map((_, n) => `2026_0${n + 1}_CHI_GB`);
      const claims: Packet['claims'] = [
        {
          id: 'starting_qb:CHI',
          team: 'CHI',
          value,
          status: 'ok',
          comparator: { gameIds, values: earlier },
        },
      ];
      return packetFacts({ ...packet, claims }).find((f) => f.id === 'starting_qb:CHI')?.text;
    };
    const [W, K] = ['Caleb Williams', 'Case Keenum'];

    it('names a first start of the season', () => {
      expect(start(K, [W, W])).toBe(
        'Case Keenum started at quarterback for the Bears, the first start that season for Case Keenum. Earlier starts for the Bears that season: Caleb Williams 2.'
      );
    });

    it('says when a returning starter last started', () => {
      expect(start(W, [W, K, K])).toBe(
        'Caleb Williams started at quarterback for the Bears, the first start for Caleb Williams since week 1. Earlier starts for the Bears that season: Caleb Williams 1, Case Keenum 2.'
      );
    });

    it('counts a new starter up to a third straight start', () => {
      expect(start(K, [W, W, K])).toContain('start number 2 in a row for Case Keenum');
      expect(start(K, [W, K, K])).toContain('start number 3 in a row for Case Keenum');
      expect(start(K, [W, K, K, K])).toBeUndefined();
    });

    it('leaves out a starter who already started for another team', () => {
      const claim = packet.claims.find(({ id }) => id === 'starting_qb:CHI') as Packet['claims'][0];
      const moved = { ...claim, startedElsewhere: true };
      expect(packetFacts({ ...packet, claims: [moved] }).map(({ id }) => id)).not.toContain(
        moved.id
      );
    });

    it('leaves out a starter who has not changed', () => {
      expect(start(W, [W, W])).toBeUndefined();
      expect(start(W, [])).toBeUndefined();
    });
  });

  it('gives the winning margin', () => {
    expect(facts.find((f) => f.id === 'score')?.text).toContain('a margin of 20 points');
  });

  it('names both the home and the road team', () => {
    expect(facts.find((f) => f.id === 'score')?.text).toContain(
      'The Bears were the home team and the Eagles were the road team.'
    );
  });

  it('names no home team at a neutral site', () => {
    const text = packetFacts({ ...packet, neutral: true }).find((f) => f.id === 'score')?.text;
    expect(text).toContain('The game was at a neutral site.');
    expect(text).not.toContain('home team');
  });

  it('states season highs and lows', () => {
    const highs: Packet['highs'] = [
      { team: 'CHI', stat: 'points', value: 27, extreme: 'most', games: 9 },
      { team: 'PHI', stat: 'rushing_yards', value: 40, extreme: 'fewest', games: 9 },
    ];
    const texts = packetFacts({ ...packet, highs }).map((f) => f.text);
    expect(texts).toContain(
      "The Bears' 27 points were their most in a game so far this season, through 9 games."
    );
    expect(texts).toContain(
      "The Eagles' 40 rushing yards were their fewest in a game so far this season, through 9 games."
    );
  });

  it('says a zero as a first, not as a low count', () => {
    const highs: Packet['highs'] = [
      { team: 'CHI', stat: 'sacks_suffered', value: 0, extreme: 'fewest', games: 9 },
      { team: 'PHI', stat: 'points', value: 0, extreme: 'fewest', games: 9 },
    ];
    const claims: Packet['claims'] = [
      {
        ...packet.claims[0],
        value: 0,
        comparator: { gameIds: ['a', 'b', 'c', 'd', 'e'], values: [1, 2, 1, 1, 3] },
      },
    ];
    const texts = packetFacts({ ...packet, claims, highs }).map((f) => f.text);
    expect(texts).toContain(
      "This was the first of the Bears' 9 games this season in which they were not sacked."
    );
    expect(texts).toContain(
      "This was the first of the Eagles' 9 games this season in which they did not score."
    );
    expect(texts).toContain(
      "This was the first of the Eagles' 6 games this season in which they did not turn the ball over."
    );
  });

  it('gives two team bests for one team their own ids', () => {
    const best = (stat: 'points' | 'total_yards') => ({
      kind: 'team-best' as const,
      stat,
      team: 'CHI',
      value: 27,
      since: 2019,
      comparison: [],
    });
    const ids = packetFacts({
      ...packet,
      rareFacts: [best('points'), best('total_yards')],
    }).map((f) => f.id);
    expect(new Set(ids).size).toBe(ids.length);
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
        comparator: { gameIds: ['a', 'b', 'c', 'd', 'e'], values: [1, 2, 1, 1, 3] },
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
      "The Eagles' 3 turnovers were their most in a game so far this season, more than in any of their 5 earlier games."
    );
    expect(text('context:turnovers:CHI', withRows)).toContain(
      "first of the Bears' 6 games this season in which they did not turn the ball over"
    );
  });

  it('calls nothing a season high before a sixth game', () => {
    const early: Packet = {
      ...packet,
      claims: [
        {
          ...packet.claims[0],
          comparator: { gameIds: ['a', 'b', 'c', 'd'], values: [0, 2, 1, 1] },
        },
      ],
    };
    expect(text('context:turnovers:PHI', early)).toBeUndefined();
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
        text: 'The Bears took the ball away 3 times without turning it over, which contributed to their win.',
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
      expect(
        checkDraft(draft(text, ['score']), packetFacts(withPlayer), starters(withPlayer))
      ).toHaveLength(1);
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

  it('allows a season high only when a cited fact states it', () => {
    const text = 'The Eagles turned it over 3 times, their most in any game this season.';
    expect(checkDraft(draft(text, ['turnovers:PHI', 'context:turnovers:PHI']), facts)).toEqual([]);
    expect(checkDraft(draft(text, ['turnovers:PHI']), facts)).toEqual([
      'sentence 1: claims history: "most"',
    ]);
    const loose = 'The Eagles turned it over 3 times, their most of the season.';
    expect(checkDraft(draft(loose, ['turnovers:PHI']), facts)).toHaveLength(1);
  });

  it('flags a starter who is in no fact', () => {
    const text = 'Jalen Hurts and the Eagles turned it over 3 times.';
    expect(checkDraft(draft(text, ['turnovers:PHI']), facts, ['Jalen Hurts'])).toEqual([
      'sentence 1: name not in cited facts: Hurts',
    ]);
  });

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

  it('reads "once" and "twice" in a fact as counts', () => {
    const sacks = [{ id: 'swing:sacks:CHI', text: 'The Bears had 9 sacks and were sacked once.' }];
    expect(checkDraft(draft('The Bears won it 9 to 1.', ['swing:sacks:CHI']), sacks)).toEqual([]);
    const text = 'The Bears were not sacked once in 9 tries.';
    const none = [{ id: 'score', text: 'The Bears had 0 sacks taken in 9.' }];
    expect(checkDraft(draft(text, ['score']), none)).toEqual([]);
  });

  it('reads number words, ordinals and "twice"', () => {
    expect(numbers('They turned it over twice and were sacked once.')).toEqual([2, 1]);
    expect(numbers('They scored thirty-one points on twenty carries.')).toEqual([31, 20]);
    expect(numbers('It was their second straight win and fifteenth start.')).toEqual([2, 15]);
    expect(numbers('Not once did they punt, and once again they won.')).toEqual([]);
  });

  it('does not read "the two teams" as a count', () => {
    expect(numbers('The two teams turned it over 3 times each.')).toEqual([3]);
    expect(numbers('Both came in two games.')).toEqual([2]);
  });

  it('wants two or three sentences', () => {
    const line = { text: 'The Eagles turned it over 3 times.', facts: ['turnovers:PHI'] };
    const story = (count: number) => ({
      ...draft('', []),
      sentences: Array.from({ length: count }, () => line),
    });
    expect(checkStory(story(1), facts)).toEqual(['story: has 1 sentences, not 2 or 3']);
    expect(checkStory(story(2), facts)).toEqual([]);
    expect(checkStory(story(4), facts)).toHaveLength(1);
  });

  it('accepts a skip with no sentences', () => {
    expect(checkDraft({ decision: 'skip', headline: '', sentences: [] }, facts)).toEqual([]);
  });
});
