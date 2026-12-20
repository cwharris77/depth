// Finds the facts that make one regular-season game unusual across many seasons: extreme team
// stats for that result, ended runs, and first quarterback starts that were wins. Only games
// played on an earlier date are compared.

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
  | 'opponent-run-ended';

export interface RareFact {
  kind: RareKind;
  team: string;
  value: number;
  /** First season the comparison covers. */
  since: number;
  /** Earlier games at least as extreme, newest first. For a run, the games in it. */
  comparison: { gameId: string; team: string; value: number }[];
  player?: string;
}

/** First season of weekly team stats used for comparisons. */
export const STATS_SINCE = 2015;
const GAMES_SINCE = 1999;
const MAX_MATCHES = 9;
const MIN_RUN = 6;

// games.csv keeps the code a team used at the time; the weekly stats use the current one.
const CURRENT_CODE: Record<string, string> = { OAK: 'LV', SD: 'LAC', STL: 'LA' };
const code = (team: string) => CURRENT_CODE[team] ?? team;

interface Side {
  gameId: string;
  date: string;
  season: number;
  team: string;
  opponent: string;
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
      margin,
      qbId: game.home_qb_id,
      qbName: game.home_qb_name,
    },
    {
      ...shared,
      team: away,
      opponent: home,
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

export function findRareFacts(gameId: string, games: Row[], teamWeeks: Row[]): RareFact[] {
  const target = games.find((game) => game.game_id === gameId);
  if (!target || !target.home_score || !target.away_score) {
    throw new Error(`no final score for ${gameId}`);
  }
  if (target.game_type !== 'REG') return [];

  const played = games
    .filter((game) => game.home_score && game.away_score && game.gameday < target.gameday)
    .sort((a, b) => b.gameday.localeCompare(a.gameday));
  const earlier = played.filter((game) => game.game_type === 'REG').flatMap(sides);
  // Playoff starts count, so a quarterback's first start is never claimed twice.
  const started = new Set(played.flatMap((game) => [game.home_qb_id, game.away_qb_id]));
  const rows = new Map(teamWeeks.map((row) => [`${row.game_id}:${row.team}`, row]));
  const measure = (side: Side, stat: (typeof STATS)[number]): number => {
    const own = rows.get(`${side.gameId}:${side.team}`);
    const other = rows.get(`${side.gameId}:${side.opponent}`);
    const value = own && other ? stat.read(own, other) : NaN;
    // A gap would make "only N teams" wrong, so it stops the comparison.
    if (!Number.isFinite(value)) throw new Error(`no ${stat.kind} count for ${side.gameId}`);
    return value;
  };

  const extremes: RareFact[] = [];
  const others: RareFact[] = [];
  for (const side of sides(target)) {
    if (side.margin === 0) continue;
    const won = side.margin > 0;
    const { team } = side;

    for (const stat of STATS) {
      if (stat.won !== won) continue;
      const value = measure(side, stat);
      const comparison = earlier
        .filter(({ season, margin }) => season >= STATS_SINCE && (won ? margin > 0 : margin < 0))
        .map((past) => ({ gameId: past.gameId, team: past.team, value: measure(past, stat) }))
        .filter((past) => (stat.lowest ? past.value <= value : past.value >= value));
      if (comparison.length <= MAX_MATCHES) {
        extremes.push({ kind: stat.kind, team, value, since: STATS_SINCE, comparison });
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
      others.push({ kind, team, value: run.length, since: GAMES_SINCE, comparison });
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
  return [...extremes, ...others];
}
