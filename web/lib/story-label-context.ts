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
    let text = format(allowed, stat);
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
      usual: format(stat.value(usual), stat),
      allowed: text,
    };
  });
}
