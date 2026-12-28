// DE/DT/LB/CB/S remain valid alongside their granular splits below: ESPN's per-athlete
// bio abbreviation (the fallback path in lib/espn/positions.ts's BIO_POSITION) carries
// no side/role info for a lineman, linebacker, or corner, so those fall back to the
// generic code; nflverse's roster CSVs also still emit some of these directly. SS/FS/
// NT/FB do have a distinguishable bio abbreviation, so those always resolve granular.
export type Position =
  | 'QB'
  | 'RB'
  | 'FB'
  | 'WR'
  | 'TE'
  | 'LT'
  | 'LG'
  | 'C'
  | 'RG'
  | 'RT'
  | 'OT'
  | 'G'
  | 'DE'
  | 'LDE'
  | 'RDE'
  | 'DT'
  | 'NT'
  | 'LB'
  | 'WLB'
  | 'LILB'
  | 'RILB'
  | 'SLB'
  | 'CB'
  | 'LCB'
  | 'RCB'
  | 'NB'
  | 'S'
  | 'SS'
  | 'FS'
  | 'DB'
  | 'K'
  | 'P'
  | 'LS'
  | 'KR'
  | 'PR';

// The broad depth-chart family a granular Position belongs to. nflverse's real-formation
// participation data (defense_personnel/offense_personnel counts) has no per-player
// archetype info — it can't say which linebacker is strongside vs weak, or which safety
// is strong vs free — so the count-driven formation resolvers in lib/utils/depth-chart/formations.ts match
// on this broader group instead of the exact granular Position everywhere else uses.
// 'OL' lets the five line slots seat a generic OT/G (historical rosters carry no side).
export type PositionGroup = 'OL' | 'DL' | 'LB' | 'CB' | 'S' | 'RB';

export type PlayerStatus = 'starter' | 'backup' | 'rookie' | 'injured';

export type Unit = 'offense' | 'defense' | 'special';

export type Conference = 'AFC' | 'NFC';
export type Division = 'North' | 'South' | 'East' | 'West';

export interface Player {
  id: string;
  name: string;
  number: number;
  position: Position;
  depthRank: number;
  status: PlayerStatus;
  // ESPN's injury designation (Questionable, Out, Injured Reserve, ...) when the athlete is
  // on its injury report. Refines the injured status; undefined for everyone else.
  injuryDesignation?: string;
  // Set only on players reordered by a user depth override (lib/utils/depth-chart/depth-overrides.ts):
  // a full-precision within-position rank that getPlayersByPosition prefers over the
  // jersey-number tiebreak, so a custom order is honored past the top 3. Undefined for
  // source data, which keeps the default jersey-number tiebreak.
  order?: number;
  age: number;
  college: string;
  experience: number;
  height: string;
  weight: number;
  bio: string;
  photoUrl?: string;
  stats?: Record<string, string | number>;
}

// Field coords are percentages (0–100). y=0 top, y=100 bottom. Scrimmage line at y=50.

// FormationSlot = a spot in the SHARED offense/defense layout. It resolves to a
// player by position group + depth index, so any roster fills the same formation
// with zero per-team layout work. index 0 = first at that position, 1 = second, ...
export interface FormationSlot {
  id: string;
  position: Position;
  index: number;
  // Set on slots built by lib/utils/depth-chart/formations.ts's real-formation resolvers
  // (buildDlSlots/buildLbSlots/buildDbSlots, buildRealFormation's RB slots) and on
  // OFFENSE_FORMATION's RB slot. When present, resolveUnit fills the slot via
  // resolveGroupedSlots (broad group + optional preferredPosition) instead of an exact
  // match on `position`/`index` alone — nflverse's count-only personnel data can't say
  // which specific granular position a player fills. Unset (BASE_DEFENSE and every other
  // Position on the offense side) keeps the plain exact-match behavior.
  group?: PositionGroup;
  // Only meaningful alongside `group`. When a group slot's label names a specific
  // granular position (e.g. DB_SLOTS' "SS"/"FS"/"LCB"/"RCB"/"NB"), resolveUnit tries an
  // exact match on this first — a roster's real free safety fills the FS-labeled slot
  // even though nflverse's count-only data can only say "some safety goes here" — and
  // falls back to next-best-ranked group member only when no player carries the tag
  // (indexing the group pool by raw depth rank ignored the label entirely,
  // so a real FS could land in the SS dot, or left/right corners could swap).
  preferredPosition?: Position;
  // Only meaningful alongside `group`. A generic tag the slot claims after every exact
  // `preferredPosition` match has been seated and before the open fallback: the LT/RT
  // slots take an 'OT', LG/RG a 'G'. Keeps a guard out of a tackle slot while a tackle is
  // still unseated on a roster that carries no sides.
  familyPosition?: Position;
  x: number;
  y: number;
  label: string;
  // True if this slot lines up on the line of scrimmage. Offense must have exactly 7
  // on the line (5 OL + 2 eligible). A quick-fix base look for now; real per-team
  // formations come from nflverse participation data.
  onLine: boolean;
}

// SpecialSlot = a special-teams spot. Returners (KR/PR) are editorial cross-position
// picks that can't be derived from a Position, so special teams carries explicit
// player references in the roster data (source-provided). playerId null → empty slot.
export interface SpecialSlot {
  id: string;
  playerId: string | null;
  x: number;
  y: number;
  label: string;
}

// What the field renderer needs for one dot, after resolution.
export interface RenderSlot {
  key: string;
  x: number;
  y: number;
  label: string;
  player?: Player;
  // On the line of scrimmage. The renderer nudges these dots fully onto their own
  // side so the circle sits behind the line instead of straddling it.
  onLine?: boolean;
}

export interface TeamColors {
  // Shared palette shape. App read models fill it from the selected uniform; ESPN uses
  // the same shape transiently before writing identity colors to brand_colors.
  primary: string;
  secondary: string;
  accent: string;
  // LEGACY COMPATIBILITY ONLY — not jersey facts and not read by any renderer. These were
  // rendering policy stored as data; every surface now resolves from the three colors above
  // through lib/utils/team-surfaces.ts. The columns stay populated so iOS builds already on
  // devices keep decoding (they name ui_accent/on_accent in their selects), their values are
  // frozen in lib/uniforms/legacy-accents.ts, and `JerseyColors` exists so a resolver cannot
  // reach them by accident. onAccent still holds the earlier ground #0a0e1a, which is
  // exactly why a derived value never belonged in a jersey table.
  uiAccent: string;
  onAccent: string;
}

// The three colors that describe a real jersey. Everything the app paints resolves from
// these via lib/utils/team-surfaces.ts. Deliberately excludes uiAccent/onAccent so a
// resolver cannot read the legacy compatibility pair even by accident (see
// lib/uniforms/legacy-accents.ts).
export type JerseyColors = Pick<TeamColors, 'primary' | 'secondary' | 'accent'>;

export interface Team {
  id: string;
  city: string;
  name: string;
  abbrev: string;
  conference: Conference;
  division: Division;
  colors: TeamColors;
  logo?: string;
  logoDark?: string;
}

export type PlayoffStatus = 'bye' | 'division' | 'playoffs' | 'eliminated';

// Season record + standings detail for the stats page. Sourced from the same ESPN standings fetch
// already used for conference/division (lib/espn/standings.ts parseTeamStats) -- one call, more of
// the payload read. A team missing from the standings response (bye-week gap, mid-season expansion)
// has no TeamStats rather than a partially-filled one (invariant 6). `coach` is independently
// optional and hand-curated (the `team_coach_seasons` table) -- unlike every other field here it
// did not come from ESPN, since ESPN's roster endpoint doesn't vary `coach` by season.
export interface TeamStats {
  season: number;
  coach?: { name: string; experience: number };
  overallWins: number;
  overallLosses: number;
  overallTies: number;
  winPercent: number;
  homeWins: number;
  homeLosses: number;
  roadWins: number;
  roadLosses: number;
  divisionWins: number;
  divisionLosses: number;
  conferenceWins: number;
  conferenceLosses: number;
  pointsFor: number;
  pointsAgainst: number;
  pointDifferential: number;
  streak: string;
  playoffSeed: number;
  // Set once a team has clinched or been eliminated.
  playoffStatus?: PlayoffStatus;
  // nflverse-sourced fields (team_season_stats table), optional: nflverse backfill may
  // lag behind ESPN team_stats, so a season can lack passing/rushing values.
  passingYards?: number;
  rushingYards?: number;
  // Bounded nflverse evidence for the Compare lenses. Raw counts remain
  // available beside derived rates so every displayed value is auditable; the whole
  // object is absent when the season has no nflverse row.
  matchupMetrics?: TeamMatchupMetrics;
  // Team-level offensive-line metrics derived from nflverse play-by-play
  // (team_line_stats; lib/nflverse/line-metrics.ts). Absent when the season has no row
  // — including a season whose charted coverage was too sparse to derive one, which is
  // a deliberate no-row rather than a partial metric.
  lineStats?: TeamLineStats;
}

// The offensive line has no free per-player source (PFF/SIS/FTN Data are paid, PFR is
// CAPTCHA-gated, ESPN's block win rates are proprietary), so these are *unit* metrics
// derived from nflverse play-by-play (lib/nflverse/line-metrics.ts). Adjusted Line Yards
// and the run-family rates follow Football Outsiders' published definitions. The
// pass-protection pressure columns come from nflverse pbp's FTN-charted
// `was_pressure`/`time_to_throw`/`number_of_pass_rushers`, so wherever they surface the
// UI must attribute them to nflverse / FTN charting. Every value is nullable: a family
// with no sample stays absent rather than zero.
export interface TeamLineStats {
  source: 'nflverse';
  season: number;
  updatedAt: string;
  rushes?: number;
  lineYards?: number;
  adjustedLineYards?: number;
  stuffedRate?: number;
  powerSuccessRate?: number;
  secondLevelYards?: number;
  secondLevelYardsPerRush?: number;
  openFieldYards?: number;
  openFieldYardsPerRush?: number;
  dropbacks?: number;
  sacksAllowed?: number;
  sackRate?: number;
  pressuresAllowed?: number;
  pressureRate?: number;
  avgTimeToThrow?: number;
  avgPassRushers?: number;
}

export interface TeamMatchupMetrics {
  source: 'nflverse';
  season: number;
  updatedAt: string;
  games?: number;
  passingEpa?: number;
  rushingEpa?: number;
  passAttempts?: number;
  rushAttempts?: number;
  sacksSuffered?: number;
  offensiveEpa?: number;
  offensivePlays?: number;
  offensiveEpaPerPlay?: number;
  // Sacks as a share of dropbacks (0-1, not a percentage). Compare computed this inline
  // in its own catalog; the Stats page ranks it league-wide, so it belongs on the
  // contract rather than being recomputed per surface.
  sackRate?: number;
  passingInterceptions?: number;
  fumblesLost?: number;
  giveaways?: number;
  // Takeaways won minus giveaways conceded. Signed, and absent unless BOTH halves are
  // known — a team with an unknown giveaway count has an unknown margin, not one equal
  // to its takeaways.
  turnoverMargin?: number;
  defensiveSacks?: number;
  quarterbackHits?: number;
  quarterbackHitsPerGame?: number;
  defensiveInterceptions?: number;
  defensiveFumbleRecoveries?: number;
  defensiveFumblesForced?: number;
  defensiveTakeaways?: number;
  defensiveTakeawaysPerGame?: number;
  fieldGoalsMade?: number;
  fieldGoalsAttempted?: number;
  fieldGoalPercentage?: number;
  puntAttempts?: number;
  netPuntYards?: number;
  netPuntYardsPerAttempt?: number;
  puntReturns?: number;
  puntReturnYards?: number;
  puntReturnYardsPerAttempt?: number;
  kickoffReturns?: number;
  kickoffReturnYards?: number;
  kickoffReturnYardsPerAttempt?: number;
  specialTeamsTouchdowns?: number;
}

export interface ParticipationUnit {
  snaps: number;
  percentage?: number;
}

export interface PlayerRecentParticipation {
  playerId: string;
  offense: ParticipationUnit;
  defense: ParticipationUnit;
  specialTeams: ParticipationUnit;
}

export interface RecentParticipation {
  teamId: string;
  season: number;
  windowStartWeek: number;
  windowEndWeek: number;
  gameIds: string[];
  source: 'nflverse / Pro Football Reference';
  updatedAt: string;
  players: PlayerRecentParticipation[];
}

// A kit's UI category. Every row is curated in lib/uniforms/data.ts. Not a required set
// per team — only `home` is guaranteed; a team has whatever kits it actually wears.
export type UniformKind = 'home' | 'away' | 'throwback' | 'color-rush' | 'alternate';

// A named kit in a team's uniform archive. yearEnd null and isCurrent
// true identify the current kit; the database enforces that those states agree.
export interface Uniform {
  id: string;
  teamId: string;
  kind: UniformKind;
  name: string;
  yearStart: number;
  yearEnd: number | null;
  isCurrent: boolean;
  colors: TeamColors;
  // Path to a committed jersey image (public/uniforms/…). Undefined → the UI draws a
  // jersey silhouette from `colors` instead (PR2).
  imagePath?: string;
}

export interface TeamRoster {
  team: Team;
  players: Player[];
  // Offense/defense come from the shared formation (lib/formations). Special teams is
  // per-team and editorial, so it lives here.
  specialTeams: SpecialSlot[];
  // The team's kits: synthesized Home first (from team.colors), then hand-curated
  // alternates/throwbacks. Default rendered kit is uniforms[0].
  uniforms: Uniform[];
  // Where each athlete lines up, kept separate from who they are. Optional for
  // the same reason as TeamRosterSeed's -- see seatsOf.
  depthChart?: DepthSeat[];
}

// The bundled registry (lib/teams) is a build-time seed for the ESPN ingestion, not the
// app's source of truth. It omits conference/division because those come from ESPN's
// standings at ingest time (see lib/espn/standings.ts), not hand-curated.
export type TeamSeed = Omit<Team, 'conference' | 'division'>;
// One seat on the depth chart: a position slot, its rank, and who fills it. Mirrors a
// `depth_chart_entries` row.
//
// Identity and seat are separate concerns. `Player` carries exactly one row per
// athlete; a seat says where that athlete lines up. An athlete can hold more than one --
// ESPN cross-lists a swing tackle at LT2 and RT1 -- which `Player.position` alone cannot
// express, and which is why formations used to come up a man short.
export interface DepthSeat {
  position: Position;
  depthRank: number;
  playerId: string;
}

export interface TeamRosterSeed {
  team: TeamSeed;
  players: Player[];
  specialTeams: SpecialSlot[];
  // Optional: historical rosters (roster_history) have no depth_chart_entries to read,
  // so they fall back to one seat per player derived from Player.position/depthRank --
  // see seatsOf in lib/utils/roster/roster.ts.
  depthChart?: DepthSeat[];
}

// One of every real formation a team ran that season, per unit (nflverse participation
// ingestion). For `unit: 'offense'`,
// `alignment` is FTN's charted offense_formation ('SHOTGUN' | 'UNDER CENTER' | 'PISTOL')
// and `personnel` the standard shorthand ({RB count}{TE count}, e.g. '11'), feeding
// lib/utils/depth-chart/formations.ts's buildRealFormation. For `unit: 'defense'`, `alignment` is the
// derived front label ('Base' | 'Nickel' | 'Dime' | 'Quarter' | 'Goal Line',
// lib/nflverse/defense-personnel.ts's defenseAlignmentLabel) and `personnel` the
// "{DL}-{LB}-{DB}" shorthand, feeding buildRealDefenseFormation. `pct` is an integer
// share of the team's charted plays that season. A team with insufficient participation
// coverage has zero rows for that unit, not a sparse-sample one (see
// lib/nflverse/participation.ts).
export interface TeamFormation {
  season: number;
  rank: number;
  unit: 'offense' | 'defense';
  alignment: string;
  personnel: string;
  pct: number;
}

// One player's season stat line (nflverse ingestion). All stat columns nullable: the
// display set is a subset of nflverse's full frame, and most columns don't apply to
// every position (a WR row's passing_* fields are null). def_sacks is a fraction
// (half-sacks are real), everything else is a whole count.
export interface PlayerSeasonStats {
  season: number;
  seasonType: 'REG' | 'POST';
  // The team that season/season_type is attributed to (nflverse's `recent_team`).
  // One team per row -- a mid-season trade isn't split; null when the source code didn't
  // resolve to a team, or on old rows written before this column existed. teamLogo is
  // ESPN-sourced (teams.logo_url) and can be null even when teamAbbrev resolved -- the
  // logo is the primary display, abbrev is the a11y/fallback label.
  teamAbbrev: string | null;
  teamLogo: string | null;
  games: number | null;
  completions: number | null;
  attempts: number | null;
  passingYards: number | null;
  passingTds: number | null;
  passingInterceptions: number | null;
  carries: number | null;
  rushingYards: number | null;
  rushingTds: number | null;
  receptions: number | null;
  targets: number | null;
  receivingYards: number | null;
  receivingTds: number | null;
  defTacklesSolo: number | null;
  defSacks: number | null;
  defInterceptions: number | null;
  fgMade: number | null;
  fgAtt: number | null;
}

// One game as stored/read from the `games` table (nflverse schedule ingestion). A game is shared
// between two teams — one row, both ids. Scores are null until the game is played (which is how the
// read layer detects an upcoming game). Camel-cased mirror of the DB row.
export interface Game {
  gameId: string;
  season: number;
  gameType: string;
  week: number | null;
  gameday: string | null;
  gametime: string | null;
  homeTeamId: string;
  awayTeamId: string;
  homeScore: number | null;
  awayScore: number | null;
  location: string | null;
  homeMoneyline: number | null;
  awayMoneyline: number | null;
  spreadLine: number | null;
  homeSpreadOdds: number | null;
  awaySpreadOdds: number | null;
  totalLine: number | null;
  underOdds: number | null;
  overOdds: number | null;
  marketUpdatedAt: string | null;
}

// A game's nflverse market snapshot oriented to one team. `teamSpread` uses the
// conventional display sign (favorite negative, underdog positive), while source and
// freshness stay explicit so this cannot be mistaken for Depth's forecast model.
export interface TeamGameMarket {
  teamMoneyline: number | null;
  opponentMoneyline: number | null;
  teamSpread: number | null;
  teamSpreadOdds: number | null;
  opponentSpreadOdds: number | null;
  totalLine: number | null;
  underOdds: number | null;
  overOdds: number | null;
  impliedWinProbability: number | null;
  favoriteTeamId: string | null;
  isPickEm: boolean;
  isNeutralSite: boolean;
  source: 'nflverse';
  updatedAt: string | null;
}

// The opponent identity a schedule/next-game card renders (colored code chip). Resolved
// server-side from the opposing team's metadata; the client never imports all-32 data.
export interface ScheduleOpponent {
  id: string;
  abbrev: string;
  colors: TeamColors;
}

// One week on a team's schedule, from that team's perspective (the weekly card grid). A bye week is
// `isBye: true` with a null opponent — the absence of a game that week, derived, since nflverse has
// no bye row. `result` is null for an upcoming (unplayed) game or a bye.
export interface TeamScheduleGame {
  week: number;
  gameType: string;
  isBye: boolean;
  date: string | null;
  isHome: boolean;
  opponent: ScheduleOpponent | null;
  teamScore: number | null;
  oppScore: number | null;
  result: 'W' | 'L' | 'T' | null;
  market?: TeamGameMarket;
}

export interface TeamSchedule {
  season: number;
  games: TeamScheduleGame[];
}

// Team production leaders for one season, shown on the stats page.
// A single leader per category (passing/rushing/receiving); `line` is the preformatted
// summary the UI renders verbatim (see lib/utils/roster/roster-leaders.ts). Any category can be null
// — a team with no positive yardage in it (e.g. a defense-heavy sample) shows nothing,
// not a zero-filled row (the repo's "show nothing, not zeros" posture).
export interface Leader {
  playerId: string;
  name: string;
  line: string;
}

export interface RosterLeaders {
  season: number;
  passing: Leader | null;
  rushing: Leader | null;
  receiving: Leader | null;
}
