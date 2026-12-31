// Turns one game's play-by-play and player totals into plain facts a writer can build a story from:
// who scored and when, what each turnover led to, the biggest plays and how the game ended.

import { nickname } from './nickname';
import { MIN_EARLIER_GAMES, type HighStat, type Packet } from './packet';
import { conference, roundOf, superBowl } from './rounds';
import { packetFacts, type Fact } from './writer';

type Row = Record<string, string>;

export interface GameRows {
  plays: Row[];
  playerWeeks: Row[];
  /** Full names by player id. */
  playerNames: Map<string, string>;
  games: Row[];
}

const n = (value: string | undefined) => Number(value || 0);
const the = (team: string) => `the ${nickname(team)}`;
const The = (team: string) => `The ${nickname(team)}`;
const plural = (count: number, word: string) => `${count} ${word}${count === 1 ? '' : 's'}`;

const PERIODS = [
  '',
  'the first quarter',
  'the second quarter',
  'the third quarter',
  'the fourth quarter',
  'overtime',
  'the second overtime',
];
const when = (play: Row) => {
  const period = PERIODS[n(play.qtr)] ?? 'a later overtime';
  return `With ${play.time.replace(/^0(\d)/, '$1')} left in ${period}`;
};

const MIN_BIG_PLAY = 35;
const SWING_PLAYS = 4;
const PLAYER_ROWS = { rushing: 2, receiving: 3 };

const SCRIMMAGE = ['pass', 'run', 'punt', 'field_goal', 'qb_kneel', 'qb_spike'];

const DRIVE_ENDS: Record<string, string> = {
  Touchdown: 'scored a touchdown',
  'Field goal': 'kicked a field goal',
  Punt: 'punted',
  Turnover: 'turned the ball over',
  'Turnover on downs': 'turned the ball over on downs',
  'Missed field goal': 'missed a field goal',
  'Opp touchdown': 'gave up a touchdown on a turnover or return',
  Safety: 'gave up a safety',
};

export function gameFacts(packet: Packet, rows: GameRows): Fact[] {
  const { home, away, score, gameId } = packet;
  const other = (team: string) => (team === home ? away : home);
  const plays = rows.plays
    .filter((play) => play.game_id === gameId)
    .sort((a, b) => n(a.play_id) - n(b.play_id));
  if (plays.length === 0) throw new Error(`no play-by-play for ${gameId}`);
  const last = plays[plays.length - 1];
  if (n(last.total_home_score) !== score[home] || n(last.total_away_score) !== score[away]) {
    throw new Error(`play-by-play does not end on the final score of ${gameId}`);
  }

  const name = (id: string, short: string) => rows.playerNames.get(id) ?? short;
  const at = (index: number) => ({
    [home]: n(plays[index]?.total_home_score),
    [away]: n(plays[index]?.total_away_score),
  });
  const standing = (points: Record<string, number>) => {
    if (points[home] === points[away]) return `the score tied ${points[home]}-${points[away]}`;
    const leader = points[home] > points[away] ? home : away;
    return `${the(leader)} ahead ${points[leader]}-${points[other(leader)]}`;
  };
  // A spot like "CAR 2" in the play text, in words. Zero or below is inside the end zone.
  const spot = (text: string | undefined) => {
    const [, team, yard] = /^([A-Z]{2,3}) (-?\d+)$/.exec(text ?? '') ?? [];
    if (text === '50') return ' at midfield';
    if (!team || ![home, away].includes(team)) return '';
    return Number(yard) <= 0
      ? ` in the ${nickname(team)}' end zone`
      : ` at the ${nickname(team)}' ${yard}-yard line`;
  };

  const facts: Fact[] = [];
  const timeline: { index: number; text: string }[] = [];
  const told = new Set<number>();
  const tell = (index: number, text: string) => {
    told.add(index);
    timeline.push({ index, text });
  };

  const live = (play: Row) => play.play_type !== 'no_play' && play.play_deleted !== '1';
  const driveEnd = (drive: number) =>
    plays.find((play) => n(play.fixed_drive) === drive && play.posteam)?.fixed_drive_result;

  /** What a drive came to, given its number. */
  const driveResult = (drive: number) =>
    plays.some((play) => n(play.fixed_drive) === drive && play.field_goal_result === 'blocked')
      ? 'had a field goal blocked'
      : DRIVE_ENDS[driveEnd(drive) ?? ''];

  /** Who took the ball from whom, and what came of it. Null when the data does not say. */
  function turnover(play: Row, index: number): string | null {
    const intercepted = play.interception === '1';
    // The offense can fumble, recover and fumble again. Only the last one loses the ball.
    const again =
      !intercepted &&
      (!play.fumble_recovery_1_team || play.fumble_recovery_1_team === play.fumbled_1_team);
    const loser = intercepted
      ? play.posteam
      : again
        ? play.fumbled_2_team || play.fumbled_1_team
        : play.fumbled_1_team;
    if (![home, away].includes(loser)) return null;
    const taker = other(loser);
    const outOfBounds = again && play.touchback === '1';
    if (again && !outOfBounds && play.fumble_recovery_2_team !== taker) return null;
    const givenBack = intercepted
      ? play.fumbled_1_team === taker && play.fumble_recovery_1_team === loser
      : !again && play.fumbled_2_team === taker && play.fumble_recovery_2_team === loser;

    const place = intercepted
      ? spot(/INTERCEPTED by .*? at ((?:[A-Z]{2,3} -?\d+)|50)\b/.exec(play.desc)?.[1])
      : spot(/RECOVERED by .*? at ((?:[A-Z]{2,3} -?\d+)|50)\b/.exec(play.desc)?.[1]);
    const gain = n(play.yards_gained);
    const fumbler =
      again && play.fumbled_2_player_id
        ? name(play.fumbled_2_player_id, play.fumbled_2_player_name)
        : name(play.fumbled_1_player_id, play.fumbled_1_player_name);
    const how =
      play.play_type === 'kickoff'
        ? ' on the kickoff'
        : !again && gain >= 10
          ? ` at the end of a ${gain}-yard gain`
          : '';
    const what = intercepted
      ? `${name(play.interception_player_id, play.interception_player_name)} of ${the(taker)} intercepted ${name(play.passer_player_id, play.passer_player_name)}${place}`
      : outOfBounds
        ? `${fumbler} of ${the(loser)} fumbled the ball out of the end zone, which gave ${the(taker)} the ball`
        : `${fumbler} of ${the(loser)} lost a fumble${how}, and ${the(taker)} recovered it${place}`;
    if (givenBack) {
      return `${what}, but ${the(taker)} fumbled it right back to ${the(loser)} on the same play.`;
    }
    // Only the very next possession came from the turnover, and halftime takes it away.
    const next = plays.find(
      (row, i) => i > index && live(row) && SCRIMMAGE.includes(row.play_type) && row.posteam
    );
    const result =
      next?.posteam === taker && next.game_half === play.game_half
        ? driveResult(n(next.fixed_drive))
        : undefined;
    return `${what}.${result ? ` ${The(taker)} ${result} on the drive that followed.` : ''}`;
  }

  let points = { [home]: 0, [away]: 0 };
  let leadChanges = 0;
  let leader: string | null = null;
  const deficit = { [home]: 0, [away]: 0 };
  const after: { index: number; points: Record<string, number> }[] = [];

  plays.forEach((play, index) => {
    if (!live(play)) return;

    const passer = () => name(play.passer_player_id, play.passer_player_name);
    const rusher = () => name(play.rusher_player_id, play.rusher_player_name);
    const receiver = () => name(play.receiver_player_id, play.receiver_player_name);
    const yards = `${play.yards_gained}-yard`;

    if (play.sp === '1' && !play.extra_point_result && !play.two_point_conv_result) {
      let end = index;
      if (play.touchdown === '1') {
        // The try belongs to the touchdown, so the score is read once it is over.
        const next = plays.findIndex(
          (row, i) =>
            i > index && live(row) && (row.extra_point_result || row.two_point_conv_result)
        );
        const kickoff = plays.findIndex((row, i) => i > index && row.play_type === 'kickoff');
        if (next !== -1 && (kickoff === -1 || next < kickoff)) end = next;
      }
      const now = at(end);
      const scorer = play.touchdown === '1' ? play.td_team : now[home] > points[home] ? home : away;
      let what: string;
      if (play.field_goal_result === 'made') {
        what = `${name(play.kicker_player_id, play.kicker_player_name)} made a ${play.kick_distance}-yard field goal for ${the(scorer)}`;
      } else if (play.touchdown === '1') {
        const player = name(play.td_player_id, play.td_player_name);
        const offense = play.td_team === play.posteam;
        what =
          offense && play.play_type === 'pass' && play.td_player_id === play.receiver_player_id
            ? `${passer()} threw a ${yards} touchdown pass to ${receiver()} for ${the(scorer)}`
            : offense && play.play_type === 'run' && play.td_player_id === play.rusher_player_id
              ? `${rusher()} scored on a ${yards} touchdown run for ${the(scorer)}`
              : play.interception === '1'
                ? `${player} returned an interception of ${passer()} for a touchdown for ${the(scorer)}`
                : play.blocked_player_name
                  ? `${player} scored a touchdown for ${the(scorer)} on a blocked ${play.play_type === 'punt' ? 'punt' : 'field goal'}`
                  : play.play_type === 'punt' || play.play_type === 'kickoff'
                    ? `${player} scored a touchdown for ${the(scorer)} on a ${play.play_type}`
                    : `${player} scored a touchdown for ${the(scorer)}${play.fumble === '1' ? ` after ${name(play.fumbled_1_player_id, play.fumbled_1_player_name)} fumbled` : ''}`;
        const tried = plays[end];
        if (end !== index && now[other(scorer)] > points[other(scorer)]) {
          what += `, but the try after it failed and ${the(other(scorer))} returned it for two points`;
        } else if (end !== index && tried.two_point_conv_result) {
          what += `, and the two-point try ${tried.two_point_conv_result === 'success' ? 'was good' : 'failed'}`;
        } else if (end !== index && tried.extra_point_result !== 'good') {
          what += ', and the extra point was no good';
        }
      } else {
        what = `${the(scorer)} got a safety`;
      }
      const ahead = now[home] === now[away] ? null : now[home] > now[away] ? home : away;
      if (ahead && leader && ahead !== leader) leadChanges += 1;
      if (ahead) leader = ahead;
      for (const team of [home, away]) {
        deficit[team] = Math.max(deficit[team], now[other(team)] - now[team]);
      }
      points = now;
      after.push({ index, points: now });
      tell(index, `${when(play)}, ${what}. That left ${standing(now)}.`);
      return;
    }

    if (play.interception === '1' || play.fumble_lost === '1') {
      const text = turnover(play, index);
      if (text) tell(index, `${when(play)} and ${standing(at(index))}, ${text}`);
      return;
    }

    if (play.field_goal_result === 'missed' || play.field_goal_result === 'blocked') {
      const kicker = `${name(play.kicker_player_id, play.kicker_player_name)} of ${the(play.posteam)}`;
      const by = play.blocked_player_name
        ? ` by ${name(play.blocked_player_id, play.blocked_player_name)}`
        : '';
      const text =
        play.field_goal_result === 'missed'
          ? `${kicker} missed a ${play.kick_distance}-yard field goal`
          : `${kicker} had a ${play.kick_distance}-yard field goal blocked${by}`;
      tell(index, `${when(play)} and ${standing(at(index))}, ${text}.`);
    }
  });

  const describe = (play: Row): string | null => {
    const passer = name(play.passer_player_id, play.passer_player_name);
    const gain = n(play.yards_gained);
    const needed = play.down
      ? ` on ${['', 'first', 'second', 'third', 'fourth'][n(play.down)]} down with ${plural(n(play.ydstogo), 'yard')} to go`
      : '';
    if (play.sack === '1') {
      const by = play.sack_player_id && name(play.sack_player_id, play.sack_player_name);
      return by
        ? `${by} of ${the(play.defteam)} sacked ${passer}${needed}`
        : `${the(play.defteam)} sacked ${passer}${needed}`;
    }
    if (play.play_type === 'pass' && play.receiver_player_id && gain !== 0) {
      return `${passer} of ${the(play.posteam)} completed a ${gain}-yard pass to ${name(play.receiver_player_id, play.receiver_player_name)}${needed}`;
    }
    if (play.play_type === 'pass' && play.incomplete_pass === '1') {
      return `${passer} of ${the(play.posteam)} threw an incomplete pass${needed}`;
    }
    if (play.play_type === 'run' && play.rusher_player_id) {
      return gain > 0
        ? `${name(play.rusher_player_id, play.rusher_player_name)} of ${the(play.posteam)} ran for ${plural(gain, 'yard')}${needed}`
        : `${name(play.rusher_player_id, play.rusher_player_name)} of ${the(play.posteam)} was stopped for no gain or a loss${needed}`;
    }
    return null;
  };
  // Yards on a lateral or a fumble belong to more than one player, and a try is told with its score.
  const ordinary = (play: Row) =>
    ['pass', 'run'].includes(play.play_type) &&
    !play.two_point_conv_result &&
    ['fumble', 'lateral_reception', 'lateral_rush', 'aborted_play'].every(
      (column) => play[column] !== '1'
    );
  const rest = plays
    .map((play, index) => ({ play, index }))
    .filter(({ play, index }) => live(play) && !told.has(index) && ordinary(play));
  // Early plays move the odds too, but nobody retells them.
  const swings = rest
    .filter(({ play }) => n(play.qtr) >= 3)
    .sort((a, b) => Math.abs(n(b.play.wpa)) - Math.abs(n(a.play.wpa)))
    .slice(0, SWING_PLAYS);
  const notable = new Map(
    [
      ...swings,
      ...rest.filter(({ play }) => n(play.yards_gained) >= MIN_BIG_PLAY),
      ...rest.filter(({ play }) => n(play.qtr) >= 4 && play.fourth_down_failed === '1'),
    ].map((entry) => [entry.index, entry])
  );
  for (const { play, index } of notable.values()) {
    const text = describe(play);
    if (text) tell(index, `${when(play)} and ${standing(at(index))}, ${text}.`);
  }

  timeline
    .sort((a, b) => a.index - b.index)
    .forEach(({ text }, index) => facts.push({ id: `play:${index + 1}`, text }));

  // How the lead moved, and how the game ended.
  const winner = score[home] === score[away] ? null : score[home] > score[away] ? home : away;
  if (winner) {
    const behind = deficit[winner];
    const clinch = after.findLastIndex(({ points: now }) => now[winner] <= now[other(winner)]);
    const goAhead = plays[after[clinch + 1].index];
    facts.push({
      id: 'lead',
      text:
        `${behind ? `${The(winner)} trailed by as many as ${behind}.` : `${The(winner)} never trailed.`} ` +
        `They took the lead for good ${when(goAhead).replace('With', 'with')}. ` +
        `The lead changed hands ${leadChanges === 0 ? 'zero times' : leadChanges === 1 ? 'once' : `${leadChanges} times`}.`,
    });
  }
  const half = plays.findLastIndex((play) => n(play.qtr) <= 2);
  facts.push({ id: 'halftime', text: `Halftime came with ${standing(at(half))}.` });

  const lateDrives = [
    ...new Set(
      plays.filter((play) => n(play.qtr) >= 4 && play.posteam).map((play) => n(play.fixed_drive))
    ),
  ].slice(-4);
  for (const drive of lateDrives) {
    const first = plays.find(
      (play) =>
        n(play.fixed_drive) === drive && play.posteam && live(play) && play.play_type !== 'kickoff'
    );
    if (!first || first.time === '00:00') continue;
    const end = driveResult(drive);
    if (!end && first.fixed_drive_result !== 'End of half') continue;
    const text =
      first.fixed_drive_result === 'End of half' ? 'had the ball when the clock ran out' : end;
    facts.push({
      id: `drive:${drive}`,
      text: `${The(first.posteam)} got the ball ${when(first).replace('With', 'with')} and ${standing(at(plays.indexOf(first)))}, and ${text}.`,
    });
  }

  // One line per player, from the official totals.
  const lines = rows.playerWeeks.filter((row) => row.game_id === gameId);
  if (lines.length === 0) throw new Error(`no player stats for ${gameId}`);
  for (const team of [away, home]) {
    const own = lines.filter((row) => row.team === team);
    const top = (column: string, count: number) =>
      [...own]
        .sort((a, b) => n(b[column]) - n(a[column]))
        .slice(0, count)
        .filter((row) => n(row[column]) > 0);
    for (const row of own.filter((entry) => n(entry.attempts) >= 5)) {
      facts.push({
        id: `player:passing:${row.player_id}`,
        text: `${row.player_display_name} of ${the(team)} completed ${row.completions} of ${row.attempts} passes for ${row.passing_yards} yards, ${plural(n(row.passing_tds), 'touchdown')} and ${plural(n(row.passing_interceptions), 'interception')}, ${n(row.sacks_suffered) ? `and was sacked ${n(row.sacks_suffered) === 1 ? 'once' : `${row.sacks_suffered} times`}` : 'and was not sacked'}.`,
      });
    }
    for (const row of top('rushing_yards', PLAYER_ROWS.rushing)) {
      facts.push({
        id: `player:rushing:${row.player_id}`,
        text: `${row.player_display_name} of ${the(team)} ran ${plural(n(row.carries), 'time')} for ${row.rushing_yards} yards and ${plural(n(row.rushing_tds), 'touchdown')}.`,
      });
    }
    for (const row of top('receiving_yards', PLAYER_ROWS.receiving)) {
      facts.push({
        id: `player:receiving:${row.player_id}`,
        text: `${row.player_display_name} of ${the(team)} caught ${plural(n(row.receptions), 'pass').replace('passs', 'passes')} for ${row.receiving_yards} yards and ${plural(n(row.receiving_tds), 'touchdown')}.`,
      });
    }
    for (const row of own) {
      const did = [
        n(row.def_sacks) >= 1.5 && `had ${row.def_sacks} sacks`,
        n(row.def_interceptions) >= 2 && `had ${row.def_interceptions} interceptions`,
        n(row.def_fumbles_forced) >= 2 && `forced ${row.def_fumbles_forced} fumbles`,
      ].filter(Boolean);
      if (did.length) {
        facts.push({
          id: `player:defense:${row.player_id}`,
          text: `${row.player_display_name} of ${the(team)} ${did.join(' and ')}.`,
        });
      }
    }
    facts.push({ id: `record:${team}`, text: recordText(packet, team, rows.games) });
  }

  return [...baseFacts(packet), ...playoffFacts(packet), ...facts];
}

/** What the result of a playoff game meant for both teams. */
function playoffFacts({ seasonType, season, home, away, score }: Packet): Fact[] {
  const round = roundOf(seasonType);
  if (!round) return [];
  const [winner, loser] = score[home] > score[away] ? [home, away] : [away, home];
  const league = conference(winner);
  const meant = {
    WC: `This was a playoff game, in the wild-card round. ${The(winner)} advanced to the divisional round, and the loss ended ${the(loser)}' season.`,
    DIV: `This was a playoff game, in the divisional round. ${The(winner)} advanced to the ${league} championship game, and the loss ended ${the(loser)}' season.`,
    CON: `This was the ${league} championship game. ${The(winner)} won the ${league} and advanced to ${superBowl(season)}, and the loss ended ${the(loser)}' season.`,
    SB: `This was ${superBowl(season)}. ${The(winner)} won the NFL championship.`,
  };
  return [{ id: `round:${round}`, text: meant[round] }];
}

function recordText(packet: Packet, team: string, games: Row[]): string {
  const record = [0, 0, 0];
  for (const game of games) {
    if (n(game.season) !== packet.season || game.game_type !== 'REG' || !game.home_score) continue;
    if (game.gameday > packet.gameday || ![game.home_team, game.away_team].includes(team)) continue;
    const margin = (n(game.home_score) - n(game.away_score)) * (game.home_team === team ? 1 : -1);
    record[margin > 0 ? 0 : margin < 0 ? 1 : 2] += 1;
  }
  const text = record[2] ? record.join('-') : record.slice(0, 2).join('-');
  return roundOf(packet.seasonType)
    ? `${The(team)} went ${text} in the regular season.`
    : `The result left ${the(team)} with a record of ${text}.`;
}

/**
 * The packet's facts with each stat told once. The packet states a count, its comparison and its
 * season high separately, which reads as three things to say.
 */
function baseFacts(packet: Packet): Fact[] {
  const { home, away, teamRows, claims, highs = [] } = packet;
  const kept = packetFacts(packet).filter(({ id }) => /^(rare|score|starting_qb)\b/.test(id));
  const high = (team: string, stat: HighStat) => {
    const found = highs.find((entry) => entry.team === team && entry.stat === stat);
    if (!found) return '';
    return found.value === 0
      ? ` (the first time in ${found.games} games this season)`
      : ` (their ${found.extreme} in a game so far this season)`;
  };
  const stat = (id: string, label: string, column: HighStat) => {
    const part = (team: string) => `${the(team)} ${teamRows[team]?.[column]}${high(team, column)}`;
    return [away, home].some((team) => (teamRows[team]?.[column] ?? null) === null)
      ? []
      : [{ id, text: `${label}: ${part(away)}, ${part(home)}.` }];
  };

  const turnovers = (team: string) => claims.find((claim) => claim.id === `turnovers:${team}`);
  const [a, h] = [turnovers(away), turnovers(home)];
  const battle: Fact[] = [];
  if (a?.status === 'ok' && h?.status === 'ok') {
    const [lost, won] = Number(a.value) >= Number(h.value) ? [a, h] : [h, a];
    const [gave, took] = [Number(won.value), Number(lost.value)];
    const context = (claim: typeof a) => {
      const values = claim.comparator?.values ?? [];
      // One unknown earlier game means the season's most cannot be known.
      const earlier = values.filter((entry): entry is number => typeof entry === 'number');
      const value = Number(claim.value);
      if (earlier.length < MIN_EARLIER_GAMES || earlier.length < values.length) return '';
      if (value > Math.max(...earlier)) {
        return ` The ${value} giveaways were ${the(claim.team)}' most in a game so far this season.`;
      }
      return value === 0 && Math.min(...earlier) > 0
        ? ` It was the first time in ${earlier.length + 1} games this season that ${the(claim.team)} did not turn the ball over.`
        : '';
    };
    battle.push({
      id: 'turnovers',
      text:
        (gave === took
          ? `The turnover battle was even, ${gave} each.`
          : `${The(won.team)} won the turnover battle: ${plural(took, 'takeaway')} and ${gave ? plural(gave, 'giveaway') : 'no giveaways'}, or +${took - gave}.`) +
        context(a) +
        context(h),
    });
  }
  const scoring = highs
    .filter((entry) => entry.stat === 'points')
    .map(({ team, value, extreme, games }) => ({
      id: `points:${team}`,
      text: value
        ? `The ${value} points were ${the(team)}' ${extreme} in a game so far this season.`
        : `It was the first time in ${games} games this season that ${the(team)} did not score.`,
    }));
  return [
    ...kept,
    ...battle,
    ...scoring,
    ...stat('passing', 'Passing yards', 'passing_yards'),
    ...stat('rushing', 'Rushing yards', 'rushing_yards'),
    ...stat('sacks', 'Times sacked', 'sacks_suffered'),
  ];
}
