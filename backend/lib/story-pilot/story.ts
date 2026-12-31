// Words the parts of a story that must never be wrong: the headline, the stat card and the fact
// behind them. All three come straight from a rare fact, with no model involved.

import { nickname } from './nickname';
import type { Packet } from './packet';
import { code, type Milestone, type RareFact, type RareKind, type TeamStat } from './rare-facts';
import { conference, roundIn, roundOf, superBowl, weekLabel, weekName, whenPlayed } from './rounds';

export interface CardRow {
  label: string;
  value: string;
  highlight?: boolean;
}

export interface Card {
  title: string;
  kind: 'ranked' | 'game-log';
  rows: CardRow[];
}

export const SOURCE_LINE = 'Data: nflverse';

const RANKED_ROWS = 5;
const LOG_ROWS = 5;

type StatKind = Exclude<
  RareKind,
  | 'first-start-win'
  | 'losing-run-ended'
  | 'winning-run-ended'
  | 'opponent-run-ended'
  | 'team-best'
  | 'playoff-first'
>;

const STAT_WORDS: Record<
  StatKind,
  { verb: 'won' | 'lost'; amount: (value: number) => string; atLeast: string; title: string }
> = {
  'winner-turnovers': {
    verb: 'won',
    amount: (n) => `${n} turnovers`,
    atLeast: 'or more turnovers',
    title: 'Most turnovers in a regular-season win',
  },
  'winner-turnover-margin': {
    verb: 'won',
    amount: (n) => `${n} more turnovers than their opponent`,
    atLeast: 'or more extra turnovers',
    title: 'Most extra turnovers in a regular-season win',
  },
  'winner-sacks-taken': {
    verb: 'won',
    amount: (n) => `${n} sacks taken`,
    atLeast: 'or more sacks taken',
    title: 'Most sacks taken in a regular-season win',
  },
  'winner-fewest-yards': {
    verb: 'won',
    amount: (n) => `${n} net yards`,
    atLeast: 'or fewer net yards',
    title: 'Fewest net yards in a regular-season win',
  },
  'loser-most-yards': {
    verb: 'lost',
    amount: (n) => `${n} net yards`,
    atLeast: 'or more net yards',
    title: 'Most net yards in a regular-season loss',
  },
  'loser-most-rushing-yards': {
    verb: 'lost',
    amount: (n) => `${n} rushing yards`,
    atLeast: 'or more rushing yards',
    title: 'Most rushing yards in a regular-season loss',
  },
};

type CountStat = Exclude<TeamStat, 'points_allowed' | 'yards_allowed' | 'margin'>;

const COUNT_WORDS: Record<CountStat, string> = {
  points: 'points',
  passing_yards: 'passing yards',
  rushing_yards: 'rushing yards',
  total_yards: 'yards of total offense',
  sacks: 'sacks',
  takeaways: 'takeaways',
};

const BEST_TITLES: Record<TeamStat, string> = {
  points: 'most points',
  passing_yards: 'most passing yards',
  rushing_yards: 'most rushing yards',
  total_yards: 'most total yards',
  sacks: 'most sacks',
  takeaways: 'most takeaways',
  points_allowed: 'fewest points allowed',
  yards_allowed: 'fewest yards allowed',
  margin: 'biggest wins',
};

// Shorter gaps between shutouts are common.
const MIN_SHUTOUT_GAP = 4;

/** Words how long it has been. The data has a first season, so with no match only a span is known. */
const sinceText = (fact: RareFact, packet: Packet, known: string) =>
  fact.match ? `since ${known}` : `in more than ${packet.season - fact.since - 1} years`;

/** When the league last had a shutout, if that was long enough ago for a headline. */
function leagueShutout({ league }: RareFact, packet: Packet): string | null {
  if (!league) return null;
  const [season, week] = league.last.split('_').map(Number);
  if (season === packet.season) {
    return packet.week - week >= MIN_SHUTOUT_GAP ? `week ${week}` : null;
  }
  return season === packet.season - 1 ? 'last season' : String(season);
}

function bestHeadlines(fact: RareFact, packet: Packet): string[] {
  const { value, stat = 'points' } = fact;
  const team = nickname(fact.team);
  const other = opponentOf(fact.team, packet);
  const opponent = `the ${nickname(other)}`;
  const since = sinceText(fact, packet, String(fact.since));
  switch (stat) {
    case 'points_allowed':
      if (value === 0) {
        const shutout = `${team} shut out ${opponent}`;
        const last = leagueShutout(fact, packet);
        return [
          fact.since < packet.season ? `${shutout}, the ${team}' first shutout ${since}` : shutout,
          ...(last ? [`${shutout} in the league's first shutout since ${last}`] : []),
        ];
      }
      return [
        `${team} hold ${opponent} to ${value} points, the fewest they have allowed ${since}`,
        `${team} beat ${opponent} and allow just ${value} points, their fewest ${since}`,
      ];
    case 'yards_allowed':
      return [
        `${team} hold ${opponent} to ${value} yards, the fewest they have allowed ${since}`,
        `${team} beat ${opponent} and allow just ${value} yards, their fewest ${since}`,
      ];
    case 'margin':
      return [
        `${team} beat ${opponent} by ${value}, their biggest win ${since}`,
        `${team} win by ${value} over ${opponent}, their biggest win ${since}`,
      ];
  }
  const amount = `${value} ${COUNT_WORDS[stat]}`;
  if (packet.score[fact.team] < packet.score[other]) {
    return [`${team} lose to ${opponent} despite ${amount}, their most ${since}`];
  }
  const second =
    stat === 'sacks'
      ? `${team} sack ${opponent} ${value} times`
      : stat === 'takeaways'
        ? `${team} take the ball away from ${opponent} ${value} times`
        : `${team} put up ${amount} on ${opponent}`;
  return [
    `${team} beat ${opponent} with ${amount}, their most ${since}`,
    `${second}, their most ${since}`,
  ];
}

function bestText(fact: RareFact, packet: Packet): string {
  const { value, match, stat = 'points' } = fact;
  const team = nickname(fact.team);
  const opponent = nickname(opponentOf(fact.team, packet));
  const played = match && gameParts(match.gameId, fact.team);
  const since = sinceText(
    fact,
    packet,
    played ? whenPlayed(played.season, played.week, fact.team) : ''
  );
  const scope = `That counts playoff games.`;
  if (stat === 'points_allowed' && value === 0) {
    const last = fact.league?.last.split('_').map(Number);
    const league = last
      ? ` It was the league's first shutout since ${whenPlayed(last[0], last[1], code(fact.league?.last.split('_')[3] ?? ''))}, and number ${fact.league?.count} in the league this season.`
      : '';
    return `The ${team} shut out the ${opponent}. It was their first shutout ${since}. ${scope}${league}`;
  }
  if (stat === 'margin') {
    return `The ${team} beat the ${opponent} by ${value} points, their biggest win ${since}. ${scope}`;
  }
  const before = match
    ? `, when they ${stat.endsWith('allowed') ? 'allowed' : 'had'} ${match.value}`
    : '';
  if (stat === 'points_allowed' || stat === 'yards_allowed') {
    const unit = stat === 'points_allowed' ? 'points' : 'net yards';
    return `The ${team} allowed ${value} ${unit}, the fewest they have allowed in a game ${since}${before}. ${scope}`;
  }
  return `The ${team}' ${value} ${COUNT_WORDS[stat]} were their most in a game ${since}${before}. ${scope}`;
}

const isStat = (kind: RareKind): kind is StatKind => kind in STAT_WORDS;
const opponentOf = (team: string, { home, away }: Packet) => (team === home ? away : home);

const isPlayoff = (packet: Packet) => Boolean(roundOf(packet.seasonType));

/** A run in a playoff game counts every game. */
const meetings = (packet: Packet) => (isPlayoff(packet) ? '' : 'regular-season ');

/** Other runs leave out playoff games, so one that spans or follows some says what it counts. */
const scope = (fact: RareFact, packet: Packet) =>
  !isPlayoff(packet) &&
  (fact.playoffs || fact.comparison.some(({ gameId }) => !gameId.startsWith(`${packet.season}_`)))
    ? 'regular-season '
    : '';

/** Several true wordings per fact, so stories about the same kind of game do not read alike. */
function headlines(fact: RareFact, packet: Packet): string[] {
  const { value } = fact;
  const team = nickname(fact.team);
  const opponent = `the ${nickname(opponentOf(fact.team, packet))}`;
  const kindOfGame = scope(fact, packet);
  // A tie just before the run makes the wait longer than the run.
  const wait = (text: string) => (fact.longer ? [] : [text]);
  switch (fact.kind) {
    case 'winner-turnovers':
      return [
        `${team} turn it over ${value} times and still beat ${opponent}`,
        `${team} beat ${opponent} despite ${value} turnovers`,
      ];
    case 'winner-turnover-margin':
      return [
        `${team} win with ${value} more turnovers than ${opponent}`,
        `${team} beat ${opponent} despite turning it over ${value} more times`,
      ];
    case 'winner-sacks-taken':
      return [
        `${team} take ${value} sacks and still beat ${opponent}`,
        `${team} beat ${opponent} despite taking ${value} sacks`,
      ];
    case 'winner-fewest-yards':
      return [
        `${team} beat ${opponent} with only ${value} yards`,
        `${team} gain just ${value} yards and still beat ${opponent}`,
      ];
    case 'loser-most-yards':
      return [
        `${team} lose to ${opponent} despite ${value} yards of total offense`,
        `${team} gain ${value} yards and still lose to ${opponent}`,
      ];
    case 'loser-most-rushing-yards':
      return [
        `${team} run for ${value} yards and still lose to ${opponent}`,
        `${team} lose to ${opponent} despite ${value} rushing yards`,
      ];
    case 'losing-run-ended': {
      const place = packet.neutral ? '' : fact.team === packet.home ? ' at home' : ' on the road';
      return [
        `${team} win${place} to end their ${value}-game ${kindOfGame}losing streak`,
        ...wait(`${team} beat ${opponent} for their first win in ${value + 1} ${kindOfGame}games`),
      ];
    }
    case 'winning-run-ended': {
      const winner = nickname(opponentOf(fact.team, packet));
      return [
        `${winner} end the ${team}' ${value}-game ${kindOfGame}winning streak`,
        `${team}' ${value}-game ${kindOfGame}winning streak ends with a loss to ${opponent}`,
        ...wait(`${winner} hand the ${team} their first loss in ${value + 1} ${kindOfGame}games`),
      ];
    }
    case 'opponent-run-ended':
      return [
        ...wait(
          `${team} beat ${opponent} for the first time in ${value + 1} ${meetings(packet)}meetings`
        ),
        `${team} end a run of ${value} straight ${meetings(packet)}losses to ${opponent}`,
      ];
    case 'first-start-win':
      return [
        `${fact.player} wins first NFL start`,
        `${fact.player} beats ${opponent} in first NFL start`,
      ];
    case 'team-best':
      return bestHeadlines(fact, packet);
    case 'playoff-first':
      return [`${team} beat ${opponent} for ${milestoneText(fact, packet)}`];
  }
}

const MILESTONE_WORDS: Record<Milestone, (team: string) => string> = {
  win: () => 'playoff win',
  'conference-game': (team) => `trip to the ${conference(team)} championship game`,
  'super-bowl': () => 'trip to the Super Bowl',
  title: () => 'Super Bowl title',
};

function milestoneText({ milestone, team }: RareFact, packet: Packet): string {
  if (!milestone) throw new Error(`no milestone for ${packet.gameId}`);
  const { kind, last } = milestone;
  const words = MILESTONE_WORDS[kind](team);
  if (last === null) return `the first ${words} in team history`;
  return last === packet.season - 1
    ? `their second ${words} in two seasons`
    : `their first ${words} since the ${last} season`;
}

export function headline(fact: RareFact, packet: Packet, variant = 0): string {
  const options = headlines(fact, packet);
  return options[variant % options.length];
}

/** Splits `2025_08_IND_HOU` into its season, week and the team's opponent. */
function gameParts(gameId: string, team: string) {
  const [season, week, ...teams] = gameId.split('_');
  // Ids keep the code a team used at the time.
  const [away, home] = teams.map(code);
  return { season: Number(season), week: Number(week), opponent: home === team ? away : home };
}

export function factText(fact: RareFact, packet: Packet): string {
  const team = nickname(fact.team);
  const { kind, value, since, comparison } = fact;
  const playoff = isPlayoff(packet);
  if (isStat(kind)) {
    const { verb, amount, atLeast } = STAT_WORDS[kind];
    const lead = `The ${team} ${verb} with ${amount(value)}.`;
    const game = `${verb} a ${playoff ? '' : 'regular-season '}game with ${value} ${atLeast}`;
    // The season's playoffs run into the next year, so a bare year would claim January games.
    const from = playoff ? `the ${since} season` : since;
    const counting = playoff ? 'counting playoff games and this one' : 'counting this one';
    return comparison.length
      ? `${lead} Teams have ${game} only ${comparison.length + 1} times since ${from}, ${counting}.`
      : `${lead} No other team has ${game} since ${from}${playoff ? ', counting playoff games' : ''}.`;
  }
  if (kind === 'first-start-win') {
    return `This was the first NFL start for ${fact.player}, and the ${team} won.`;
  }
  if (kind === 'team-best') return bestText(fact, packet);
  if (kind === 'playoff-first') {
    const title = fact.milestone?.kind === 'title' ? ` in ${superBowl(packet.season)}` : '';
    return `The ${team} beat the ${nickname(opponentOf(fact.team, packet))}${title} for ${milestoneText(fact, packet)}.`;
  }
  const { season, week } = gameParts(comparison[comparison.length - 1].gameId, fact.team);
  const began = `of ${value} games that began in ${playoff && season === packet.season ? weekName(season, week, fact.team) : whenPlayed(season, week, fact.team)}`;
  const hasPlayoffs = comparison.some(({ gameId }) => {
    const past = gameParts(gameId, fact.team);
    return roundIn(past.season, past.week);
  });
  const counted = playoff && hasPlayoffs ? ' That counts playoff games.' : '';
  if (kind === 'opponent-run-ended') {
    const opponent = nickname(opponentOf(fact.team, packet));
    const ended = `The ${team}' win ended a ${meetings(packet)}losing streak against the ${opponent} ${began}.`;
    return fact.longer
      ? ended + counted
      : `${ended} It was their first win over the ${opponent} in ${value + 1} ${meetings(packet)}meetings.${counted}`;
  }
  const [now, streak] = kind === 'losing-run-ended' ? ['win', 'losing'] : ['loss', 'winning'];
  const ended = `The ${team}' ${now} ended a ${meetings(packet)}${streak} streak ${began}.`;
  return fact.longer
    ? ended + counted
    : `${ended} It was their first ${now} in ${value + 1} ${scope(fact, packet)}games.${counted}`;
}

function rankedRows(fact: RareFact, packet: Packet): CardRow[] {
  const target = { gameId: packet.gameId, team: fact.team, value: fact.value };
  const lowest = fact.kind === 'winner-fewest-yards' || fact.stat?.endsWith('allowed');
  const direction = lowest ? 1 : -1;
  // The sort is stable, so this game leads any it ties with.
  const ranked = [target, ...fact.comparison].sort((a, b) => (a.value - b.value) * direction);
  const shown = ranked.slice(0, RANKED_ROWS);
  if (!shown.includes(target)) shown[RANKED_ROWS - 1] = target;
  return shown.map((game) => {
    const { season, week } = gameParts(game.gameId, game.team);
    return {
      label:
        fact.kind === 'team-best'
          ? logLabel(game.gameId, game.team)
          : `${game.team}, ${lowerFirst(weekLabel(season, week))}, ${season}`,
      value: String(game.value),
      ...(game === target ? { highlight: true } : {}),
    };
  });
}

const lowerFirst = (text: string) =>
  text.startsWith('Super') ? text : text[0].toLowerCase() + text.slice(1);

function logLabel(gameId: string, team: string): string {
  const { season, week, opponent } = gameParts(gameId, team);
  return `${weekLabel(season, week)}, ${season} vs ${opponent}`;
}

const result = (margin: number) =>
  margin === 0 ? 'Tied' : `${margin > 0 ? 'Won' : 'Lost'} by ${Math.abs(margin)}`;

export function card(fact: RareFact, packet: Packet): Card {
  const { kind, team } = fact;
  if (isStat(kind)) {
    const { title: words } = STAT_WORDS[kind];
    const title = `${isPlayoff(packet) ? `${words.replace('regular-season ', '')} since the ${fact.since} season` : `${words} since ${fact.since}`}`;
    return { title, kind: 'ranked', rows: rankedRows(fact, packet) };
  }

  if (kind === 'team-best') {
    const last = fact.match && gameParts(fact.match.gameId, team);
    const since = last ? whenPlayed(last.season, last.week, team) : `the ${fact.since} season`;
    const title = `${nickname(team)}, ${BEST_TITLES[fact.stat ?? 'points']} since ${since}`;
    return { title, kind: 'ranked', rows: rankedRows(fact, packet) };
  }

  const thisGame = { label: logLabel(packet.gameId, team), highlight: true };
  if (kind === 'first-start-win') {
    const starts = packet.claims.find((claim) => claim.id === `starting_qb:${team}`)?.comparator;
    const earlier = (starts?.gameIds ?? []).map((gameId, index) => ({
      label: logLabel(gameId, team),
      value: String(starts?.values[index] ?? 'Unknown'),
    }));
    return {
      title: `${nickname(team)} starting quarterbacks`,
      kind: 'game-log',
      rows: [...earlier.slice(-LOG_ROWS), { ...thisGame, value: fact.player ?? 'Unknown' }],
    };
  }

  const margin = packet.score[team] - packet.score[opponentOf(team, packet)];
  const earlier = fact.comparison.slice(0, LOG_ROWS).reverse();
  return {
    title:
      kind === 'opponent-run-ended'
        ? `${nickname(team)} against the ${nickname(opponentOf(team, packet))}`
        : `${nickname(team)}, last ${earlier.length + 1} ${kind === 'playoff-first' ? 'playoff ' : ''}games`,
    kind: 'game-log',
    rows: [
      ...earlier.map((game) => ({
        label: logLabel(game.gameId, team),
        value: result(game.value),
      })),
      { ...thisGame, value: result(margin) },
    ],
  };
}
