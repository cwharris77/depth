// Playoff rounds: their names, and the team history that is older than the games file.

const ROUNDS = ['WC', 'DIV', 'CON', 'SB'] as const;
export type Round = (typeof ROUNDS)[number];

export const roundOf = (gameType: string | undefined): Round | undefined =>
  ROUNDS.find((round) => round === gameType);

/** The round a week falls in. The regular season grew from 17 weeks to 18 in 2021. */
export const roundIn = (season: number, week: number): Round | undefined =>
  ROUNDS[week - (season >= 2021 ? 19 : 18)];

const AFC = 'BAL BUF CIN CLE DEN HOU IND JAX KC LAC LV MIA NE NYJ PIT TEN'.split(' ');
export const conference = (team: string) => (AFC.includes(team) ? 'AFC' : 'NFC');

const NAMES: Record<Round, (team: string) => string> = {
  WC: () => 'wild-card round',
  DIV: () => 'divisional round',
  CON: (team) => `${conference(team)} championship game`,
  SB: () => 'Super Bowl',
};
const LABELS: Record<Round, string> = {
  WC: 'Wild card',
  DIV: 'Divisional',
  CON: 'Conference title game',
  SB: 'Super Bowl',
};

/** "week 9 of 2019", or "the divisional round of the 2019 season", played the next January by `team`. */
export function whenPlayed(season: number, week: number, team: string): string {
  const round = roundIn(season, week);
  return round ? `the ${NAMES[round](team)} of the ${season} season` : `week ${week} of ${season}`;
}

/** "week 9", or "the divisional round". */
export function weekName(season: number, week: number, team: string): string {
  const round = roundIn(season, week);
  return round ? `the ${NAMES[round](team)}` : `week ${week}`;
}

export function weekLabel(season: number, week: number): string {
  const round = roundIn(season, week);
  return round ? LABELS[round] : `Week ${week}`;
}

/** "Super Bowl LXI" for the 2026 season. */
export function superBowl(season: number): string {
  let number = season - 1965;
  if (number === 50) return 'Super Bowl 50';
  let numeral = '';
  for (const [value, symbol] of [
    [100, 'C'],
    [90, 'XC'],
    [50, 'L'],
    [40, 'XL'],
    [10, 'X'],
    [9, 'IX'],
    [5, 'V'],
    [4, 'IV'],
    [1, 'I'],
  ] as const) {
    while (number >= value) {
      numeral += symbol;
      number -= value;
    }
  }
  return `Super Bowl ${numeral}`;
}

// Winner and loser of each Super Bowl from the 1966 season to the last one before the games file.
const FIRST_SUPER_BOWL = 1966;
const EARLY_SUPER_BOWLS =
  'GB-KC GB-LV NYJ-IND KC-MIN IND-DAL DAL-MIA MIA-WAS MIA-MIN PIT-MIN PIT-DAL LV-MIN DAL-DEN PIT-DAL PIT-LA LV-PHI SF-CIN WAS-MIA LV-WAS SF-MIA CHI-NE NYG-DEN WAS-DEN SF-CIN SF-DEN NYG-BUF WAS-BUF DAL-BUF DAL-BUF SF-LAC DAL-PIT GB-NE DEN-GB DEN-ATL'
    .split(' ')
    .map((game) => game.split('-'));

/** Season of a team's last Super Bowl before 1999, or null if it had not played, or won, one. */
export function earlySuperBowl(team: string, won: boolean): number | null {
  const index = EARLY_SUPER_BOWLS.findLastIndex((game) =>
    won ? game[0] === team : game.includes(team)
  );
  return index === -1 ? null : FIRST_SUPER_BOWL + index;
}

// The teams that have not played for a conference title since the games file starts.
const EARLY_CONFERENCE_GAMES: Record<string, number | null> = {
  CLE: 1989,
  DAL: 1995,
  HOU: null,
  MIA: 1992,
};

/** Undefined when a team's last one before 1999 is not listed, so nothing can be said. */
export const earlyConferenceGame = (team: string): number | null | undefined =>
  EARLY_CONFERENCE_GAMES[team];
