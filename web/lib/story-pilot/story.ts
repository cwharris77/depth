// Words the parts of a story that must never be wrong: the headline, the stat card and the fact
// behind them. All three come straight from a rare fact, with no model involved.

import { nickname } from './nickname';
import type { Packet } from './packet';
import type { RareFact, RareKind } from './rare-facts';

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
  'first-start-win' | 'losing-run-ended' | 'winning-run-ended' | 'opponent-run-ended'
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

const isStat = (kind: RareKind): kind is StatKind => kind in STAT_WORDS;
const opponentOf = (team: string, { home, away }: Packet) => (team === home ? away : home);

export function headline(fact: RareFact, packet: Packet): string {
  const team = `The ${nickname(fact.team)}`;
  const opponent = nickname(opponentOf(fact.team, packet));
  const { value } = fact;
  switch (fact.kind) {
    case 'winner-turnovers':
      return `${team} turned it over ${value} times and still won`;
    case 'winner-turnover-margin':
      return `${team} won with ${value} more turnovers than the ${opponent}`;
    case 'winner-sacks-taken':
      return `${team} won while taking ${value} sacks`;
    case 'winner-fewest-yards':
      return `${team} won with only ${value} yards`;
    case 'loser-most-yards':
      return `${team} gained ${value} yards and still lost`;
    case 'loser-most-rushing-yards':
      return `${team} ran for ${value} yards and still lost`;
    case 'losing-run-ended':
      return `${team}' ${value}-game regular-season losing streak is over`;
    case 'winning-run-ended':
      return `${team}' ${value}-game regular-season winning streak is over`;
    case 'opponent-run-ended':
      return `${team} beat the ${opponent} after ${value} straight regular-season losses to them`;
    case 'first-start-win':
      return `${fact.player} wins first NFL start`;
  }
}

/** Splits `2025_08_IND_HOU` into its season, week and the team's opponent. */
function gameParts(gameId: string, team: string) {
  const [season, week, away, home] = gameId.split('_');
  return { season: Number(season), week: Number(week), opponent: home === team ? away : home };
}

export function factText(fact: RareFact, packet: Packet): string {
  const team = nickname(fact.team);
  const { kind, value, since, comparison } = fact;
  if (isStat(kind)) {
    const { verb, amount, atLeast } = STAT_WORDS[kind];
    const lead = `The ${team} ${verb} with ${amount(value)}.`;
    const game = `${verb} a regular-season game with ${value} ${atLeast}`;
    return comparison.length
      ? `${lead} Teams have ${game} only ${comparison.length + 1} times since ${since}, counting this one.`
      : `${lead} No other team has ${game} since ${since}.`;
  }
  if (kind === 'first-start-win') {
    return `This was the first NFL start for ${fact.player}, and the ${team} won.`;
  }
  const { season, week } = gameParts(comparison[comparison.length - 1].gameId, fact.team);
  const began = `of ${value} games that began in week ${week} of ${season}`;
  if (kind === 'opponent-run-ended') {
    const opponent = nickname(opponentOf(fact.team, packet));
    return `The ${team}' win ended a regular-season losing streak against the ${opponent} ${began}.`;
  }
  return kind === 'losing-run-ended'
    ? `The ${team}' win ended a regular-season losing streak ${began}.`
    : `The ${team}' loss ended a regular-season winning streak ${began}.`;
}

function rankedRows(fact: RareFact, packet: Packet): CardRow[] {
  const target = { gameId: packet.gameId, team: fact.team, value: fact.value };
  const direction = fact.kind === 'winner-fewest-yards' ? 1 : -1;
  // The sort is stable, so this game leads any it ties with.
  const ranked = [target, ...fact.comparison].sort((a, b) => (a.value - b.value) * direction);
  const shown = ranked.slice(0, RANKED_ROWS);
  if (!shown.includes(target)) shown[RANKED_ROWS - 1] = target;
  return shown.map((game) => {
    const { season, week } = gameParts(game.gameId, game.team);
    return {
      label: `${game.team}, week ${week}, ${season}`,
      value: String(game.value),
      ...(game === target ? { highlight: true } : {}),
    };
  });
}

function logLabel(gameId: string, team: string): string {
  const { season, week, opponent } = gameParts(gameId, team);
  return `Week ${week}, ${season} vs ${opponent}`;
}

const result = (margin: number) =>
  margin === 0 ? 'Tied' : `${margin > 0 ? 'Won' : 'Lost'} by ${Math.abs(margin)}`;

export function card(fact: RareFact, packet: Packet): Card {
  const { kind, team } = fact;
  if (isStat(kind)) {
    const title = `${STAT_WORDS[kind].title} since ${fact.since}`;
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
        : `${nickname(team)}, last ${earlier.length + 1} games`,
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
