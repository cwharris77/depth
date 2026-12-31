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
