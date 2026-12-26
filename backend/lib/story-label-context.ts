// Puts a team's passing game beside its own earlier games and what the opposing defense had
// allowed, using only weeks before the game.

type Row = Record<string, string>;

export interface StatLine {
  label: string;
  game: string;
  /** The team's average in earlier games that season. */
  usual: string;
  /** What the opposing defense gave up per game before this one, ranked where that has meaning. */
  allowed: string;
}

interface Stat {
  label: string;
  value: (rows: Row[]) => number;
  /** Which end of the league is the better defense. */
  best?: 'low' | 'high';
  digits?: number;
  signed?: boolean;
  game?: (row: Row) => string;
}

const total = (rows: Row[], column: string) =>
  rows.reduce((sum, row) => sum + (row[column] ? Number(row[column]) : NaN), 0);
const perGame = (column: string) => (rows: Row[]) => total(rows, column) / rows.length;
const ratio = (top: string, bottom: string) => (rows: Row[]) =>
  total(rows, top) / total(rows, bottom);

const pressureRate = (rows: Row[]) =>
  (100 * total(rows, 'times_pressured')) /
  (total(rows, 'attempts') + total(rows, 'sacks_suffered'));

const STATS: Stat[] = [
  {
    label: 'Completions / attempts',
    value: (rows) => (100 * total(rows, 'completions')) / total(rows, 'attempts'),
    best: 'low',
    game: (row) => `${row.completions}/${row.attempts}`,
  },
  { label: 'Passing yards', value: perGame('passing_yards'), best: 'low', digits: 0 },
  { label: 'Yards per attempt', value: ratio('passing_yards', 'attempts'), best: 'low' },
  { label: 'Average depth of target', value: ratio('passing_air_yards', 'attempts') },
  {
    label: 'Yards after catch, per completion',
    value: ratio('passing_yards_after_catch', 'completions'),
    best: 'low',
  },
  { label: 'Passing EPA', value: perGame('passing_epa'), best: 'low', signed: true },
  { label: 'Interceptions', value: perGame('passing_interceptions'), best: 'high', digits: 0 },
  { label: 'Sacks taken', value: perGame('sacks_suffered'), best: 'high', digits: 0 },
  {
    label: 'Pressured',
    value: pressureRate,
    best: 'high',
    game: (row) =>
      row.times_pressured ? `${row.times_pressured} (${pressureRate([row]).toFixed(0)}%)` : 'n/a',
  },
  { label: 'Time to throw, seconds', value: ratio('throw_seconds', 'timed_attempts'), digits: 2 },
  { label: 'Rushing yards', value: perGame('rushing_yards'), best: 'low', digits: 0 },
  { label: 'Fumbles lost', value: perGame('fumbles_lost_total'), best: 'high', digits: 0 },
];

function format(value: number, { signed, game }: Stat, digits = 1): string {
  if (!Number.isFinite(value)) return 'n/a';
  const text = value.toFixed(digits);
  return `${signed && value > 0 ? '+' : ''}${text}${game ? '%' : ''}`;
}

function ordinal(rank: number): string {
  const teen = rank % 100 >= 11 && rank % 100 <= 13;
  return `${rank}${(teen ? '' : ['', 'st', 'nd', 'rd'][rank % 10]) || 'th'}`;
}

/**
 * Adds each team's pressures and time to throw to its weekly row. Time to throw covers only passers
 * with enough attempts, so a team can be missing from it for a week.
 */
export function addPassRush(rows: Row[], pressures: Row[], throws: Row[]): Row[] {
  return rows.map((row) => {
    if (row.season_type !== 'REG') return row;
    const passers = pressures.filter(
      ({ game_type, week, team }) => game_type === 'REG' && week === row.week && team === row.team
    );
    // The latest week can be in one source before the other.
    const known = pressures.some(({ week }) => week === row.week);
    if (known && passers.length === 0) {
      throw new Error(`no pressures for ${row.team} in week ${row.week}`);
    }
    // Week 0 holds season totals, which never match a weekly row.
    const timed = throws.filter(
      ({ season, season_type, week, team_abbr }) =>
        season === row.season &&
        season_type === 'REG' &&
        week === row.week &&
        team_abbr === row.team
    );
    const seconds = timed.reduce(
      (sum, passer) => sum + Number(passer.avg_time_to_throw) * Number(passer.attempts),
      0
    );
    return {
      ...row,
      times_pressured: passers.length ? String(total(passers, 'times_pressured')) : '',
      throw_seconds: String(seconds),
      timed_attempts: String(total(timed, 'attempts')),
    };
  });
}

export function teamLines(rows: Row[], gameId: string, team: string): StatLine[] {
  const own = rows.find((row) => row.game_id === gameId && row.team === team);
  if (!own) throw new Error(`no stats for ${team} in ${gameId}`);
  const earlier = rows.filter(
    (row) => row.season_type === 'REG' && Number(row.week) < Number(own.week)
  );
  const usual = earlier.filter((row) => row.team === team);
  const defenses = [...new Set(earlier.map((row) => row.opponent_team))];
  const against = (defense: string) => earlier.filter((row) => row.opponent_team === defense);

  return STATS.map((stat) => {
    const allowed = stat.value(against(own.opponent_team));
    const averageDigits = Math.max(1, stat.digits ?? 1);
    let text = format(allowed, stat, averageDigits);
    if (stat.best && Number.isFinite(allowed)) {
      const better = defenses.filter((defense) => {
        const other = stat.value(against(defense));
        return stat.best === 'low' ? other < allowed : other > allowed;
      });
      text += ` (${ordinal(better.length + 1)} of ${defenses.length})`;
    }
    return {
      label: stat.label,
      game: stat.game?.(own) ?? format(stat.value([own]), stat, stat.digits),
      usual: format(stat.value(usual), stat, averageDigits),
      allowed: text,
    };
  });
}
