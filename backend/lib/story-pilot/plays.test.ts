import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import { gameFacts, type GameRows } from './plays';

const packet = {
  gameId: 'g',
  season: 2026,
  week: 16,
  gameday: '2026-12-27',
  away: 'NE',
  home: 'NYJ',
  score: { NE: 0, NYJ: 10 },
  claims: [],
  teamRows: {},
  rareFacts: [],
} as unknown as Packet;

const base = {
  game_id: 'g',
  qtr: '1',
  time: '10:00',
  total_home_score: '0',
  total_away_score: '0',
};
const plays = [
  {
    ...base,
    play_id: '1',
    play_type: 'pass',
    posteam: 'NE',
    defteam: 'NYJ',
    interception: '1',
    interception_player_id: 'd1',
    interception_player_name: 'S.Gardner',
    passer_player_name: 'T.DeVito',
    fixed_drive: '1',
    fixed_drive_result: 'Turnover',
    desc: 'T.DeVito pass INTERCEPTED by S.Gardner at NE 30. S.Gardner to NE 30.',
  },
  {
    ...base,
    play_id: '2',
    time: '08:00',
    play_type: 'run',
    posteam: 'NYJ',
    defteam: 'NE',
    sp: '1',
    touchdown: '1',
    td_team: 'NYJ',
    td_player_id: 'r1',
    rusher_player_id: 'r1',
    rusher_player_name: 'B.Hall',
    yards_gained: '5',
    fixed_drive: '2',
    fixed_drive_result: 'Touchdown',
    total_home_score: '6',
  },
  {
    ...base,
    play_id: '3',
    time: '08:00',
    play_type: 'extra_point',
    posteam: 'NYJ',
    sp: '1',
    extra_point_result: 'good',
    total_home_score: '7',
  },
  {
    ...base,
    play_id: '4',
    qtr: '4',
    time: '00:31',
    play_type: 'field_goal',
    posteam: 'NYJ',
    sp: '1',
    field_goal_result: 'made',
    kick_distance: '40',
    kicker_player_name: 'J.Sanders',
    fixed_drive: '3',
    fixed_drive_result: 'Field goal',
    total_home_score: '10',
  },
] as unknown as GameRows['plays'];

const rows: GameRows = {
  plays,
  playerWeeks: [
    {
      game_id: 'g',
      team: 'NYJ',
      player_id: 'r1',
      player_display_name: 'Breece Hall',
      carries: '20',
      rushing_yards: '88',
      rushing_tds: '1',
    },
  ],
  playerNames: new Map([['r1', 'Breece Hall']]),
  games: [
    {
      season: '2026',
      game_type: 'REG',
      gameday: '2026-12-27',
      home_team: 'NYJ',
      away_team: 'NE',
      home_score: '10',
      away_score: '0',
    },
  ],
};

describe('gameFacts', () => {
  const text = (id: string) => gameFacts(packet, rows).find((fact) => fact.id === id)?.text;

  it('tells a turnover with what came of it', () => {
    expect(text('play:1')).toBe(
      "With 10:00 left in the first quarter and the score tied 0-0, S.Gardner of the Jets intercepted T.DeVito at the Patriots' 30-yard line. The Jets scored a touchdown on the drive that followed."
    );
  });

  it('counts the extra point with its touchdown', () => {
    expect(text('play:2')).toBe(
      'With 8:00 left in the first quarter, Breece Hall scored on a 5-yard touchdown run for the Jets. That left the Jets ahead 7-0.'
    );
  });

  /** The first play's fact after changing that play, and any added right behind it. */
  const first = (change: Record<string, string>, after: Record<string, string>[] = []) =>
    gameFacts(packet, {
      ...rows,
      plays: [
        { ...plays[0], ...change },
        ...after.map((play, i) => ({ ...base, play_id: `1.${i + 1}`, ...play })),
        ...plays.slice(1),
      ],
    }).find((fact) => fact.id === 'play:1')?.text;
  const fumble = {
    interception: '',
    fumble: '1',
    fumble_lost: '1',
    fumbled_1_team: 'NE',
    fumbled_1_player_name: 'R.Stevenson',
    fumble_recovery_1_team: 'NYJ',
    desc: 'FUMBLES, RECOVERED by NYJ-1-S.Gardner at NE 20.',
  };

  it('says when a turnover was handed straight back', () => {
    const text = first({
      fumble: '1',
      fumble_lost: '1',
      fumbled_1_team: 'NYJ',
      fumble_recovery_1_team: 'NE',
    });
    expect(text).toContain('fumbled it right back to the Patriots on the same play.');
    expect(text).not.toContain('drive that followed');
  });

  it('gives no result when the other team had the ball first or the half ended', () => {
    const between = { play_type: 'run', posteam: 'NE', fixed_drive: '9' };
    expect(first({}, [between])).not.toContain('drive that followed');
    expect(first({ game_half: 'Half1' })).not.toContain('drive that followed');
  });

  it('tells fumbles lost on kickoffs, out of the end zone and after a recovery', () => {
    expect(first({ ...fumble, play_type: 'kickoff' })).toContain(
      "R.Stevenson of the Patriots lost a fumble on the kickoff, and the Jets recovered it at the Patriots' 20-yard line."
    );
    expect(first({ ...fumble, fumble_recovery_1_team: '', touchback: '1' })).toContain(
      'R.Stevenson of the Patriots fumbled the ball out of the end zone, which gave the Jets the ball.'
    );
    const again = {
      fumble_recovery_1_team: 'NE',
      fumbled_2_team: 'NE',
      fumbled_2_player_id: 'x',
      fumbled_2_player_name: 'H.Henry',
      fumble_recovery_2_team: 'NYJ',
    };
    expect(first({ ...fumble, ...again })).toContain('H.Henry of the Patriots lost a fumble,');
  });

  it('says whose field goal was blocked', () => {
    const kick = {
      interception: '',
      play_type: 'field_goal',
      field_goal_result: 'blocked',
      kick_distance: '49',
      kicker_player_name: 'A.Borregales',
      blocked_player_name: 'W.McDonald',
    };
    expect(first(kick)).toContain(
      'A.Borregales of the Patriots had a 49-yard field goal blocked by W.McDonald.'
    );
  });

  it('leaves tries, fumbles and laterals out of the ordinary plays', () => {
    const late = { qtr: '4', play_type: 'run', posteam: 'NE', yards_gained: '40', wpa: '0.5' };
    const told = (change: object) =>
      gameFacts(packet, {
        ...rows,
        plays: [
          ...plays.slice(0, 3),
          {
            ...base,
            ...late,
            play_id: '3.5',
            total_home_score: '7',
            rusher_player_id: 'r2',
            rusher_player_name: 'R.Two',
            ...change,
          },
          plays[3],
        ],
      }).some((fact) => fact.text.includes('R.Two'));
    expect(told({})).toBe(true);
    expect(told({ two_point_conv_result: 'success' })).toBe(false);
    expect(told({ fumble: '1' })).toBe(false);
    expect(told({ lateral_rush: '1' })).toBe(false);
  });

  it('gives player lines and records', () => {
    expect(text('player:rushing:r1')).toBe(
      'Breece Hall of the Jets ran 20 times for 88 yards and 1 touchdown.'
    );
    expect(text('record:NYJ')).toBe('The result left the Jets with a record of 1-0.');
  });

  it('refuses data that is missing or does not match the final score', () => {
    expect(() => gameFacts(packet, { ...rows, plays: [] })).toThrow('no play-by-play');
    expect(() => gameFacts(packet, { ...rows, plays: plays.slice(0, 3) })).toThrow('final score');
    expect(() => gameFacts(packet, { ...rows, playerWeeks: [] })).toThrow('no player stats');
  });
});

describe('playoff facts', () => {
  const texts = (seasonType: string) =>
    new Map(gameFacts({ ...packet, seasonType }, rows).map(({ id, text }) => [id, text]));

  it('says what the result meant', () => {
    expect(texts('CON').get('round:CON')).toBe(
      "This was the AFC championship game. The Jets won the AFC and advanced to Super Bowl LXI, and the loss ended the Patriots' season."
    );
    expect(texts('SB').get('round:SB')).toBe(
      'This was Super Bowl LXI. The Jets won the NFL championship.'
    );
    expect(texts('REG').size).toBe(texts('WC').size - 1);
  });

  it('does not call the Super Bowl site neutral', () => {
    const text = gameFacts({ ...packet, seasonType: 'SB', neutral: true }, rows).find(
      ({ id }) => id === 'score'
    )?.text;
    expect(text).toContain('do not say where it was played');
    expect(text).not.toContain('neutral');
  });

  it('tells a second overtime from the first', () => {
    const overtime = (qtr: string) =>
      gameFacts(packet, {
        ...rows,
        plays: [...plays.slice(0, 3), { ...plays[3], qtr }],
      }).find(({ text }) => text.includes('field goal') && text.includes('40'))?.text;
    expect(overtime('5')).toContain('left in overtime');
    expect(overtime('6')).toContain('left in the second overtime');
  });

  it('keeps the record to the regular season', () => {
    expect(texts('WC').get('record:NYJ')).toBe('The Jets went 1-0 in the regular season.');
  });
});
