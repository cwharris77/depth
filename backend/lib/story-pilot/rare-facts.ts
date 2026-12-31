// Finds the facts that make one game unusual across many seasons: extreme team stats for that
// result, ended runs, first quarterback starts that were wins, and playoff wins a team had waited
// for. Only games played on an earlier date are compared. A regular-season game is compared with
// regular-season games, and a playoff game with every game.

import { earlyConferenceGame, earlySuperBowl, roundOf, type Round } from './rounds';

type Row = Record<string, string>;

export type RareKind =
  | 'winner-turnovers'
  | 'winner-turnover-margin'
  | 'winner-sacks-taken'
  | 'winner-fewest-yards'
  | 'loser-most-yards'
  | 'loser-most-rushing-yards'
  | 'first-start-win'
  | 'losing-run-ended'
  | 'winning-run-ended'
  | 'opponent-run-ended'
  | 'team-best'
  | 'playoff-first';

/** What a playoff win got a team: the win itself, a place in a later game, or the title. */
export type Milestone = 'win' | 'conference-game' | 'super-bowl' | 'title';

/** What a `team-best` measures. The last four are only read for a win. */
export type TeamStat =
  | 'points'
  | 'passing_yards'
  | 'rushing_yards'
  | 'total_yards'
  | 'sacks'
  | 'takeaways'
  | 'points_allowed'
  | 'yards_allowed'
  | 'margin';

export interface PastGame {
  gameId: string;
  team: string;
  value: number;
}

export interface RareFact {
  kind: RareKind;
  team: string;
  value: number;
  /** First season the comparison covers. For a team best, the season it was last matched. */
  since: number;
  /**
   * Earlier games at least as extreme, newest first. For a run, the games in it. For a team best,
   * the closest games since `since`.
   */
  comparison: PastGame[];
  /** Team best only. No `match` means nothing in the data equals it. */
  stat?: TeamStat;
  match?: PastGame;
  /** Shutouts only: the league's previous one, and how many it has had this season with this one. */
  league?: { last: string; count: number };
  player?: string;
  /** Playoff firsts only. `last` is the season it last happened, or null for never. */
  milestone?: { kind: Milestone; last: number | null };
  /** Runs only: a tie, or the start of the data, came just before, so the wait was longer. */
  longer?: boolean;
  /** Runs only: a playoff game came just before the run, which counts regular-season games. */
  playoffs?: boolean;
}

/** First season of weekly team stats used for comparisons. */
export const STATS_SINCE = 2015;
const GAMES_SINCE = 1999;
const MAX_MATCHES = 9;
const MIN_RUN = 6;
// A run this long outranks a team best; a shorter one does not.
const LONG_RUN = 8;
const TEAM_BEST_SEASONS = 5;
const TEAM_BEST_ROWS = 4;
const PLAYOFF_WAIT = 5;
const PLAYOFF_ROWS = 4;

const MILESTONES: Record<Round, Milestone[]> = {
  WC: ['win'],
  DIV: ['conference-game', 'win'],
  CON: ['super-bowl'],
  SB: ['title'],
};

// games.csv keeps the code a team used at the time; the weekly stats use the current one.
const CURRENT_CODE: Record<string, string> = { OAK: 'LV', SD: 'LAC', STL: 'LA' };
export const code = (team: string) => CURRENT_CODE[team] ?? team;

interface Side {
  gameId: string;
  date: string;
  season: number;
  team: string;
  opponent: string;
  points: number;
  /** Points for minus points against. */
  margin: number;
  qbId: string;
  qbName: string;
}

const sum = (row: Row, columns: string[]): number => {
  const values = columns.map((column) => (row[column] ? Number(row[column]) : NaN));
  return values.reduce((total, value) => total + value, 0);
};
const turnovers = (row: Row) => sum(row, ['passing_interceptions', 'fumbles_lost_total']);
// sack_yards_lost is stored as a negative number.
const netYards = (row: Row) => sum(row, ['passing_yards', 'rushing_yards', 'sack_yards_lost']);

const STATS: {
  kind: RareKind;
  won: boolean;
  lowest?: boolean;
  read: (own: Row, opponent: Row) => number;
}[] = [
  { kind: 'winner-turnovers', won: true, read: turnovers },
  { kind: 'winner-turnover-margin', won: true, read: (a, b) => turnovers(a) - turnovers(b) },
  { kind: 'winner-sacks-taken', won: true, read: (a) => sum(a, ['sacks_suffered']) },
  { kind: 'winner-fewest-yards', won: true, lowest: true, read: netYards },
  { kind: 'loser-most-yards', won: false, read: netYards },
  { kind: 'loser-most-rushing-yards', won: false, read: (a) => sum(a, ['rushing_yards']) },
];

const TEAM_STATS: {
  stat: TeamStat;
  lowest?: boolean;
  wonOnly?: boolean;
  /** Read from the final score, which goes back further than the weekly stats. */
  read: (side: Side) => number | ((own: Row, opponent: Row) => number);
}[] = [
  { stat: 'points', read: (side) => side.points },
  { stat: 'passing_yards', read: () => (own) => sum(own, ['passing_yards']) },
  { stat: 'rushing_yards', read: () => (own) => sum(own, ['rushing_yards']) },
  { stat: 'total_yards', read: () => netYards },
  { stat: 'sacks', wonOnly: true, read: () => (_, other) => sum(other, ['sacks_suffered']) },
  { stat: 'takeaways', wonOnly: true, read: () => (_, other) => turnovers(other) },
  {
    stat: 'points_allowed',
    lowest: true,
    wonOnly: true,
    read: (side) => side.points - side.margin,
  },
  { stat: 'yards_allowed', lowest: true, wonOnly: true, read: () => (_, other) => netYards(other) },
  { stat: 'margin', wonOnly: true, read: (side) => side.margin },
];

function sides(game: Row): Side[] {
  const margin = Number(game.home_score) - Number(game.away_score);
  const shared = { gameId: game.game_id, date: game.gameday, season: Number(game.season) };
  const home = code(game.home_team);
  const away = code(game.away_team);
  return [
    {
      ...shared,
      team: home,
      opponent: away,
      points: Number(game.home_score),
      margin,
      qbId: game.home_qb_id,
      qbName: game.home_qb_name,
    },
    {
      ...shared,
      team: away,
      opponent: home,
      points: Number(game.away_score),
      margin: -margin,
      qbId: game.away_qb_id,
      qbName: game.away_qb_name,
    },
  ];
}

/** The unbroken run of wins or losses at the end of a list sorted newest first. */
function currentRun(history: Side[], won: boolean): Side[] {
  const end = history.findIndex(({ margin }) => (won ? margin <= 0 : margin >= 0));
  return end === -1 ? history : history.slice(0, end);
}

export function findRareFacts(
  gameId: string,
  games: Row[],
  teamWeeks: Row[],
  /** Off when replaying a packet frozen without team bests. */
  teamBests = false
): RareFact[] {
  const target = games.find((game) => game.game_id === gameId);
  if (!target || !target.home_score || !target.away_score) {
    throw new Error(`no final score for ${gameId}`);
  }
  const round = roundOf(target.game_type);
  const counted = (game: Row) => Boolean(round) || game.game_type === 'REG';

  const played = games
    .filter((game) => game.home_score && game.away_score && game.gameday < target.gameday)
    .sort((a, b) => b.gameday.localeCompare(a.gameday));
  const allEarlier = played.flatMap(sides);
  const earlier = played.filter(counted).flatMap(sides);
  const postseason = new Set(
    played.filter((game) => game.game_type !== 'REG').map((game) => game.game_id)
  );
  // Playoff starts count, so a quarterback's first start is never claimed twice.
  const started = new Set(played.flatMap((game) => [game.home_qb_id, game.away_qb_id]));
  const rows = new Map(teamWeeks.map((row) => [`${row.game_id}:${row.team}`, row]));
  // Same-day games count for the league-wide extremes, since none of them came first.
  const sameDay = games.filter(
    (game) =>
      game.game_id !== gameId &&
      game.gameday === target.gameday &&
      Boolean(game.home_score && game.away_score)
  );
  const compared = [...(teamBests ? sameDay.filter(counted).flatMap(sides) : []), ...earlier];
  const measure = (
    side: Side,
    label: string,
    read: (own: Row, opponent: Row) => number
  ): number => {
    const own = rows.get(`${side.gameId}:${side.team}`);
    const other = rows.get(`${side.gameId}:${side.opponent}`);
    const value = own && other ? read(own, other) : NaN;
    // A gap would make "only N teams" wrong, so it stops the comparison.
    if (!Number.isFinite(value)) throw new Error(`no ${label} count for ${side.gameId}`);
    return value;
  };

  const isShutout = (game: Row) => Number(game.home_score) === 0 || Number(game.away_score) === 0;
  const shutouts = played.filter(isShutout);
  // Two on one day have no known order, so neither can be called the first since the last.
  const league =
    shutouts.length && !sameDay.some(isShutout)
      ? {
          last: shutouts[0].game_id,
          count: shutouts.filter((game) => game.season === target.season).length + 1,
        }
      : undefined;

  /** The team's best in at least five seasons, playoffs included, or any shutout. */
  const teamBest = (side: Side, { stat, lowest, read }: (typeof TEAM_STATS)[number]) => {
    const get = (past: Side): number => {
      const value = read(past);
      return typeof value === 'number' ? value : measure(past, stat, value);
    };
    const start = typeof read(side) === 'number' ? GAMES_SINCE : STATS_SINCE;
    const value = get(side);
    const history = allEarlier
      .filter((past) => past.team === side.team && past.season >= start)
      .map((past) => ({ ...past, value: get(past) }));
    if (history.length === 0) return null;
    const matched = history.findIndex((past) =>
      lowest ? past.value <= value : past.value >= value
    );
    const last = matched === -1 ? undefined : history[matched];
    const since = last?.season ?? history[history.length - 1].season;
    const shutout = stat === 'points_allowed' && value === 0;
    if (!shutout && side.season - since < TEAM_BEST_SEASONS) return null;
    const past = (game: (typeof history)[number]): PastGame => ({
      gameId: game.gameId,
      team: game.team,
      value: game.value,
    });
    const closest = history
      .slice(0, matched === -1 ? undefined : matched)
      .sort((a, b) => (a.value - b.value) * (lowest ? 1 : -1));
    const fact: RareFact = {
      kind: 'team-best',
      stat,
      team: side.team,
      value,
      since,
      comparison: [...(last ? [last] : []), ...closest].slice(0, TEAM_BEST_ROWS).map(past),
      ...(last ? { match: past(last) } : {}),
      ...(shutout && league ? { league } : {}),
    };
    return fact;
  };

  /** A playoff win, or what it leads to, that the team had not had in years. */
  const playoffFirst = (side: Side, kind: Milestone): RareFact | null => {
    const past = allEarlier.filter(
      ({ team, gameId }) => team === side.team && postseason.has(gameId)
    );
    const types = new Map(played.map((game) => [game.game_id, game.game_type]));
    const reached = past.find(({ gameId, margin }) => {
      const type = types.get(gameId);
      if (kind === 'win') return margin > 0;
      if (kind === 'conference-game') return type === 'CON';
      return type === 'SB' && (kind === 'super-bowl' || margin > 0);
    });
    const last =
      reached?.season ??
      (kind === 'win'
        ? undefined
        : kind === 'conference-game'
          ? earlyConferenceGame(side.team)
          : earlySuperBowl(side.team, kind === 'title'));
    // A last time from before the games file is unknown, so nothing can be claimed.
    if (last === undefined) return null;
    if (kind !== 'title' && last !== null && side.season - last < PLAYOFF_WAIT) return null;
    return {
      kind: 'playoff-first',
      team: side.team,
      value: 1,
      since: GAMES_SINCE,
      comparison: past
        .slice(0, PLAYOFF_ROWS)
        .map(({ gameId, team, margin }) => ({ gameId, team, value: margin })),
      milestone: { kind, last },
    };
  };

  const firsts: RareFact[] = [];
  const extremes: RareFact[] = [];
  const bests: RareFact[] = [];
  const others: RareFact[] = [];
  for (const side of sides(target)) {
    if (side.margin === 0) continue;
    const won = side.margin > 0;
    const { team } = side;

    if (round && won) {
      for (const kind of MILESTONES[round]) {
        const first = playoffFirst(side, kind);
        if (first) firsts.push(first);
      }
    }

    for (const stat of STATS) {
      if (stat.won !== won) continue;
      const value = measure(side, stat.kind, stat.read);
      const comparison = compared
        .filter(({ season, margin }) => season >= STATS_SINCE && (won ? margin > 0 : margin < 0))
        .map((past) => ({
          gameId: past.gameId,
          team: past.team,
          value: measure(past, stat.kind, stat.read),
        }))
        .filter((past) => (stat.lowest ? past.value <= value : past.value >= value));
      if (comparison.length <= MAX_MATCHES) {
        extremes.push({ kind: stat.kind, team, value, since: STATS_SINCE, comparison });
      }
    }

    if (teamBests) {
      for (const stat of TEAM_STATS) {
        const best = stat.wonOnly && !won ? null : teamBest(side, stat);
        if (best) bests.push(best);
      }
    }

    const addRun = (kind: RareKind, history: Side[]) => {
      const run = currentRun(history, !won);
      if (run.length < MIN_RUN) return;
      const comparison = run.map((past) => ({
        gameId: past.gameId,
        team: past.team,
        value: past.margin,
      }));
      const began = run[run.length - 1].date;
      const before = allEarlier.find((past) => past.team === team && past.date < began);
      const longer = teamBests && !history[run.length]?.margin;
      const playoffs =
        !round &&
        teamBests &&
        kind !== 'opponent-run-ended' &&
        before &&
        postseason.has(before.gameId);
      others.push({
        kind,
        team,
        value: run.length,
        since: GAMES_SINCE,
        comparison,
        ...(longer ? { longer } : {}),
        ...(playoffs ? { playoffs } : {}),
      });
    };
    const history = earlier.filter((past) => past.team === team);
    addRun(won ? 'losing-run-ended' : 'winning-run-ended', history);
    if (won) {
      addRun(
        'opponent-run-ended',
        history.filter((past) => past.opponent === side.opponent)
      );
      if (side.qbId && !started.has(side.qbId)) {
        others.push({
          kind: 'first-start-win',
          team,
          value: 1,
          since: GAMES_SINCE,
          comparison: [],
          player: side.qbName,
        });
      }
    }
  }
  extremes.sort((a, b) => a.comparison.length - b.comparison.length);
  if (!teamBests) return [...extremes, ...others];
  const shutout = ({ stat, value }: RareFact) => stat === 'points_allowed' && value === 0;
  bests.sort((a, b) => Number(shutout(b)) - Number(shutout(a)) || a.since - b.since);
  const short = ({ kind, value }: RareFact) => kind.endsWith('run-ended') && value < LONG_RUN;
  return [
    ...firsts,
    ...extremes,
    ...others.filter((fact) => !short(fact)),
    ...bests,
    ...others.filter(short),
  ];
}
