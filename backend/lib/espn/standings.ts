import type { Conference, Division, PlayoffStatus, TeamStats } from '../types';

// Minimal shape of ESPN's site standings endpoint (?level=3) — only what we read.
interface EspnStatEntry {
  type?: string;
  value?: number;
  displayValue?: string;
}
interface StandingsEntry {
  team?: { id?: string };
  stats?: EspnStatEntry[];
}
interface DivisionNode {
  name: string;
  standings?: { season?: number; entries?: StandingsEntry[] };
}
interface ConferenceNode {
  name: string;
  children?: DivisionNode[] | { items?: DivisionNode[] };
}
export interface EspnStandings {
  children?: ConferenceNode[] | { items?: ConferenceNode[] };
}

// ESPN wraps children as either a plain array or { items: [...] } depending on endpoint.
function kids<T>(children: T[] | { items?: T[] } | undefined): T[] {
  if (Array.isArray(children)) return children;
  return children?.items ?? [];
}

// Verified live 2026-07-14 and again 2026-08-19: ?season=YYYY returns the same shape back to at
// least this year. Also happens to be the year the current 8-division/4-team alignment took effect,
// so no division-structure edge case exists at this floor.
export const ESPN_TEAM_STATS_SEASONS_MIN = 2002;

const DIVISIONS: Division[] = ['North', 'South', 'East', 'West'];

// "AFC West" / "National Football Conference West" → the Division enum value (last word).
function divisionFromName(name: string): Division | null {
  const last = name.trim().split(/\s+/).pop() ?? '';
  return DIVISIONS.find((d) => d === last) ?? null;
}

// One standings fetch → every ESPN team id mapped to its conference + division, so
// conf/div is sourced from ESPN rather than hand-curated in lib/teams/league.ts.
export function parseStandings(
  json: EspnStandings
): Map<string, { conference: Conference; division: Division }> {
  const out = new Map<string, { conference: Conference; division: Division }>();
  for (const conf of kids(json.children)) {
    const conference: Conference = conf.name.includes('American') ? 'AFC' : 'NFC';
    for (const div of kids(conf.children)) {
      const division = divisionFromName(div.name);
      if (!division) continue;
      for (const entry of div.standings?.entries ?? []) {
        const id = entry.team?.id;
        if (id) out.set(String(id), { conference, division });
      }
    }
  }
  return out;
}

function statNum(stats: EspnStatEntry[], type: string): number | undefined {
  const s = stats.find((e) => e.type === type);
  return typeof s?.value === 'number' ? s.value : undefined;
}

function statStr(stats: EspnStatEntry[], type: string): string | undefined {
  return stats.find((e) => e.type === type)?.displayValue;
}

// ESPN's `clincher` letters. It leaves the stat out while a team is undecided; a letter not
// listed here is treated the same way.
const PLAYOFF_STATUS = new Map<string, PlayoffStatus>([
  ['*', 'bye'],
  ['z', 'division'],
  ['y', 'playoffs'],
  ['x', 'playoffs'],
  ['e', 'eliminated'],
]);

// ESPN's W-L record fields ("6-3") aren't split into wins/losses server-side.
// Ties are optional ("5-1-1") but only captured if present; split-record ties aren't stored.
function splitRecord(display: string | undefined): { wins: number; losses: number } | undefined {
  const m = display?.match(/^(\d+)-(\d+)(?:-\d+)?$/);
  return m ? { wins: Number(m[1]), losses: Number(m[2]) } : undefined;
}

// Same standings fetch parseStandings reads, mapped to the fuller stat block instead of
// just conference/division. A team whose stats array is missing, partial (bye-week
// ingest gap, mid-season expansion), or carries ESPN's `playoffseed` of 0 is left out of
// the map entirely -- never a half-filled TeamStats (invariant 6) -- so the caller's
// "no entry -> skip the upsert" logic (scripts/ingest-espn.mts) has a clean signal.
// The 0 case is load-bearing: ESPN emits `playoffseed` 0 for seasons it hasn't seeded
// yet (the pre-kickoff window, and off-season churn), and the read side treats 0 as the
// "missed the playoffs" sentinel (`row.playoff_seed ?? 0` in the DB reader). Writing 0
// over a *completed* season's real seed is how the Seahawks' 2025 Super Bowl year got
// rendered "MISSED PLAYOFFS" (fixed 2026-08-28) -- skipping the entry preserves whatever
// good seed the prior run wrote.
//
// `expectedSeason`, when provided, is the season the caller explicitly requested via
// `?season=YYYY`. ESPN echoing a different `standings.season` means the payload isn't what we asked
// for (the rollover window can relabel a placeholder block) -- skip, never write it under the wrong
// season. The calendar (lib/utils/team/season-state.ts) decides what we request; this guard just
// refuses a mislabeled response. `season` is read per-division from `standings.season` (not the
// document's top-level season, which flips to the *next* season once the current one ends --
// verified live 2026-07-14) so this same parser handles both the unparameterized "current" fetch
// and an explicit `?season=YYYY` fetch for prior years. A division missing `standings.season` skips
// all its entries -- season is part of the composite key, so a half-known season is as unusable as
// a half-known stat.
export function parseTeamStats(
  json: EspnStandings,
  expectedSeason?: number
): Map<string, TeamStats> {
  const out = new Map<string, TeamStats>();
  for (const conf of kids(json.children)) {
    for (const div of kids(conf.children)) {
      const season = div.standings?.season;
      if (season === undefined) continue;
      if (expectedSeason !== undefined && season !== expectedSeason) continue;
      for (const entry of div.standings?.entries ?? []) {
        const id = entry.team?.id;
        if (!id) continue;
        const stats = entry.stats ?? [];

        const wins = statNum(stats, 'wins');
        const losses = statNum(stats, 'losses');
        const ties = statNum(stats, 'ties');
        const winPercent = statNum(stats, 'winpercent');
        const pointsFor = statNum(stats, 'pointsfor');
        const pointsAgainst = statNum(stats, 'pointsagainst');
        const pointDifferential = statNum(stats, 'pointdifferential');
        const playoffSeed = statNum(stats, 'playoffseed');
        const playoffStatus = PLAYOFF_STATUS.get(statStr(stats, 'clincher') ?? '');
        const streak = statStr(stats, 'streak');
        const home = splitRecord(statStr(stats, 'home'));
        const road = splitRecord(statStr(stats, 'road'));
        const division = splitRecord(statStr(stats, 'vsdiv'));
        const conference = splitRecord(statStr(stats, 'vsconf'));

        if (
          wins === undefined ||
          losses === undefined ||
          ties === undefined ||
          winPercent === undefined ||
          pointsFor === undefined ||
          pointsAgainst === undefined ||
          pointDifferential === undefined ||
          playoffSeed === undefined ||
          playoffSeed <= 0 || // ESPN's "not seeded yet" stub; 0 means MISSED on read
          streak === undefined ||
          !home ||
          !road ||
          !division ||
          !conference
        ) {
          continue;
        }

        out.set(String(id), {
          season,
          overallWins: wins,
          overallLosses: losses,
          overallTies: ties,
          winPercent,
          homeWins: home.wins,
          homeLosses: home.losses,
          roadWins: road.wins,
          roadLosses: road.losses,
          divisionWins: division.wins,
          divisionLosses: division.losses,
          conferenceWins: conference.wins,
          conferenceLosses: conference.losses,
          pointsFor,
          pointsAgainst,
          pointDifferential,
          streak,
          playoffSeed,
          ...(playoffStatus && { playoffStatus }),
        });
      }
    }
  }
  return out;
}
