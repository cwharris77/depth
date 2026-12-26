// Pure conversion of one season's nflverse roster rows, the previously published rosters and
// the overlay into team-season roster objects. Each field resolves overlay first, then the
// published value, then the new source, so a source only ever fills an unknown field.

import { toRosterHistoryRows } from '../nflverse/roster-history';
import type { RosterDropReason, RosterHistoryInsert } from '../nflverse/roster-history';
import type { Position } from '../types';
import { assertConserved, countByReason, type Drop } from '../utils/ingest/drops';
import { compareSeats, compareText } from './encode';
import { ESPN_ID_PATTERN, parseOverlays, parsePriorRoster, SIDES } from './model';
import type {
  OverlayPlayer,
  RosterIdentity,
  RosterPlayer,
  RosterSeat,
  TeamSeasonRoster,
  ValueEntry,
} from './model';

// No sided depth-chart source exists up to this season.
const LAST_UNSIDED_SEASON = 2000;

export type RosterFileDropReason = RosterDropReason | 'unresolved_espn_id';

export interface BuildSeasonInput {
  season: number;
  rosterRows: Record<string, string>[];
  statsRows: Record<string, string>[];
  resolveTeamCode: (code: string) => string | null;
  /** gsis_id -> espn_id, used where the roster CSV carries no espn_id. */
  crosswalk?: Map<string, string>;
  /** team_id|gsis_id -> sided position. Ignored for seasons without a sided source. */
  depthChartPositions?: Map<string, Position>;
  /** Previously published roster objects of this season, as parsed JSON. */
  prior?: unknown[];
  /** Parsed overlay file; validated here. */
  overlays: unknown;
}

export interface BuildSeasonResult {
  /** Sorted by team_id. */
  rosters: TeamSeasonRoster[];
  /** Roster CSV rows read; always `written + dropped.length`. */
  input: number;
  written: number;
  dropped: Drop<RosterFileDropReason>[];
  droppedByReason: Record<string, number>;
}

// The shared transform reads a fractional number as unknown; here it fails the build.
function assertIntegerColumns(season: number, rows: Record<string, string>[]): void {
  for (const [index, row] of rows.entries()) {
    for (const column of ['jersey_number', 'weight']) {
      const text = row[column]?.trim();
      if (!text) continue;
      const value = Number(text);
      if (!Number.isNaN(value) && !Number.isInteger(value)) {
        throw new Error(`${season} row:${index}: ${column} is not an integer (${text})`);
      }
    }
  }
}

function fromSource<T>(value: T): ValueEntry<T> {
  return { value, provenance: 'source' };
}

function sourceIdentity(row: RosterHistoryInsert): RosterIdentity {
  const identity: RosterIdentity = {
    gsis_id: fromSource(row.gsis_id),
    name: fromSource(row.name),
  };
  if (row.number !== null) identity.number = fromSource(row.number);
  if (row.college !== null) identity.college = fromSource(row.college);
  if (row.height !== null) identity.height = fromSource(row.height);
  if (row.weight !== null) identity.weight = fromSource(row.weight);
  if (row.headshot_url !== null) identity.headshot_url = fromSource(row.headshot_url);
  return identity;
}

function sourceSeat(row: RosterHistoryInsert): RosterSeat {
  const position = row.position as Position;
  const seat: RosterSeat = {
    position: fromSource(position),
    depth_rank: fromSource(row.depth_rank),
    player_order: fromSource(row.player_order),
  };
  if (row.season <= LAST_UNSIDED_SEASON && SIDES[position]) {
    seat.sided_position = { state: 'verified_absent', provenance: 'overlay' };
  }
  return seat;
}

function mergePlayer(
  source: RosterPlayer | undefined,
  prior: RosterPlayer | undefined,
  overlay: OverlayPlayer | undefined
): RosterPlayer {
  const sourceSeats = new Map(source?.seats.map((seat) => [seat.position.value, seat]));
  const priorSeats = new Map(prior?.seats.map((seat) => [seat.position.value, seat]));
  const overlaySeats = overlay?.seats ?? {};

  // A side verified absent on a generic seat also rules out adding the sided seat itself.
  for (const [generic, sides] of Object.entries(SIDES) as [Position, Position[]][]) {
    const side = overlaySeats[generic]?.sided_position ?? priorSeats.get(generic)?.sided_position;
    if (side && 'state' in side) sides.forEach((position) => sourceSeats.delete(position));
  }

  const positions = new Set([
    ...sourceSeats.keys(),
    ...priorSeats.keys(),
    ...(Object.keys(overlaySeats) as Position[]),
  ]);
  const seats = [...positions].map((position): RosterSeat => ({
    position: { value: position, provenance: 'overlay' },
    ...sourceSeats.get(position),
    ...priorSeats.get(position),
    ...overlaySeats[position],
  }));

  return {
    identity: { ...source?.identity, ...prior?.identity, ...overlay?.identity },
    seats: seats.sort(compareSeats),
  };
}

export function buildSeasonRosters(input: BuildSeasonInput): BuildSeasonResult {
  const { season, rosterRows } = input;
  const overlays = parseOverlays(input.overlays);
  assertIntegerColumns(season, rosterRows);

  const prior = new Map<string, TeamSeasonRoster>();
  for (const raw of input.prior ?? []) {
    const roster = parsePriorRoster(raw, season);
    if (prior.has(roster.team_id)) throw new Error(`prior: duplicate team ${roster.team_id}`);
    prior.set(roster.team_id, roster);
  }

  const transformed = toRosterHistoryRows(
    season,
    rosterRows,
    input.statsRows,
    input.resolveTeamCode,
    input.crosswalk,
    season > LAST_UNSIDED_SEASON ? input.depthChartPositions : undefined,
    undefined,
    { seatPerPosition: true }
  );
  const dropped: Drop<RosterFileDropReason>[] = [...transformed.dropped];

  const source = new Map<string, Map<string, RosterPlayer>>();
  let written = 0;
  for (const row of transformed.rows) {
    const espnId = row.espn_id;
    if (!espnId || !ESPN_ID_PATTERN.test(espnId)) {
      dropped.push({ reason: 'unresolved_espn_id', key: row.gsis_id });
      continue;
    }
    const team = source.get(row.team_id) ?? new Map<string, RosterPlayer>();
    source.set(row.team_id, team);
    const player = team.get(espnId) ?? { identity: sourceIdentity(row), seats: [] };
    const published = prior.get(row.team_id)?.players[espnId]?.identity.gsis_id;
    // An overlay-corrected published id is expected to differ from the source.
    for (const known of [player.identity.gsis_id, published]) {
      if (known && 'value' in known && known.provenance === 'source') {
        if (known.value !== row.gsis_id) {
          throw new Error(
            `${season} ${row.team_id}: ESPN id ${espnId} is shared by GSIS ids ` +
              `${known.value} and ${row.gsis_id}`
          );
        }
      }
    }
    player.seats.push(sourceSeat(row));
    team.set(espnId, player);
    written++;
  }
  assertConserved(`${season} roster files`, rosterRows.length, written, dropped);

  const seasonOverlays = overlays[String(season)] ?? {};
  for (const [teamId, players] of Object.entries(seasonOverlays)) {
    for (const espnId of Object.keys(players)) {
      if (!source.get(teamId)?.has(espnId) && !prior.get(teamId)?.players[espnId]) {
        throw new Error(
          `overlay.${season}.${teamId}.${espnId}: no source or previously published player`
        );
      }
    }
  }

  const teamIds = [...new Set([...source.keys(), ...prior.keys()])].sort(compareText);
  const rosters = teamIds.map((teamId): TeamSeasonRoster => {
    const fresh = source.get(teamId);
    const published = prior.get(teamId)?.players ?? {};
    const espnIds = [...new Set([...(fresh?.keys() ?? []), ...Object.keys(published)])];
    return {
      season,
      team_id: teamId,
      players: Object.fromEntries(
        espnIds
          .sort(compareText)
          .map((espnId) => [
            espnId,
            mergePlayer(fresh?.get(espnId), published[espnId], seasonOverlays[teamId]?.[espnId]),
          ])
      ),
    };
  });

  return {
    rosters,
    input: rosterRows.length,
    written,
    dropped,
    droppedByReason: countByReason(dropped),
  };
}
