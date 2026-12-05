// The v1 shape of a published team-season roster and of the committed overlay, with the
// validation both go through before a merge. A field is a value with its provenance, an
// explicit verified absence, or omitted when unknown.

import type { Position } from '../types';

export type Provenance = 'source' | 'overlay';

export interface ValueEntry<T> {
  value: T;
  provenance: Provenance;
}

export interface VerifiedAbsent {
  state: 'verified_absent';
  provenance: 'overlay';
}

export type FieldEntry<T> = ValueEntry<T> | VerifiedAbsent;

export interface RosterIdentity {
  gsis_id?: FieldEntry<string>;
  name?: FieldEntry<string>;
  number?: FieldEntry<number>;
  college?: FieldEntry<string>;
  height?: FieldEntry<string>;
  weight?: FieldEntry<number>;
  headshot_url?: FieldEntry<string>;
}

export interface SeatFields {
  depth_rank?: FieldEntry<number>;
  player_order?: FieldEntry<number>;
  // The left or right slot of a generic OT/G seat.
  sided_position?: FieldEntry<Position>;
}

export interface RosterSeat extends SeatFields {
  position: ValueEntry<Position>;
}

export interface RosterPlayer {
  identity: RosterIdentity;
  seats: RosterSeat[];
}

export interface TeamSeasonRoster {
  season: number;
  team_id: string;
  /** Keyed by ESPN id. */
  players: Record<string, RosterPlayer>;
}

export interface OverlayPlayer {
  identity?: RosterIdentity;
  /** Keyed by seat position. */
  seats?: Partial<Record<Position, SeatFields>>;
}

/** season -> team_id -> ESPN id -> corrections */
export type RosterOverlays = Record<string, Record<string, Record<string, OverlayPlayer>>>;

const POSITIONS: Record<Position, true> = {
  QB: true,
  RB: true,
  FB: true,
  WR: true,
  TE: true,
  LT: true,
  LG: true,
  C: true,
  RG: true,
  RT: true,
  OT: true,
  G: true,
  DE: true,
  LDE: true,
  RDE: true,
  DT: true,
  NT: true,
  LB: true,
  WLB: true,
  LILB: true,
  RILB: true,
  SLB: true,
  CB: true,
  LCB: true,
  RCB: true,
  NB: true,
  S: true,
  SS: true,
  FS: true,
  DB: true,
  K: true,
  P: true,
  LS: true,
  KR: true,
  PR: true,
};

export const SIDES: Partial<Record<Position, readonly Position[]>> = {
  OT: ['LT', 'RT'],
  G: ['LG', 'RG'],
};

export const ESPN_ID_PATTERN = /^\d+$/;
const SEASON_PATTERN = /^\d{4}$/;
const TEAM_ID_PATTERN = /^[a-z0-9]+$/;

type Check = (value: unknown) => boolean;

const isText: Check = (value) => typeof value === 'string' && value.trim() !== '';
const isInteger: Check = (value) => Number.isInteger(value);
const isPosition = (value: unknown): value is Position =>
  typeof value === 'string' && Object.hasOwn(POSITIONS, value);

const IDENTITY_CHECKS: Record<keyof RosterIdentity, Check> = {
  gsis_id: isText,
  name: isText,
  number: isInteger,
  college: isText,
  height: isText,
  weight: isInteger,
  headshot_url: isText,
};

const SEAT_FIELDS = ['depth_rank', 'player_order', 'sided_position'] as const;

function fail(path: string, problem: string): never {
  throw new Error(`${path}: ${problem}`);
}

function asObject(
  value: unknown,
  path: string,
  allowed?: readonly string[]
): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    fail(path, 'expected an object');
  }
  const unknownKey = allowed && Object.keys(value).find((key) => !allowed.includes(key));
  if (unknownKey !== undefined) fail(path, `unknown field "${unknownKey}"`);
  return value as Record<string, unknown>;
}

function checkEntry(
  raw: unknown,
  path: string,
  check: Check,
  provenances: readonly Provenance[]
): void {
  const entry = asObject(raw, path, ['value', 'state', 'provenance']);
  if ('state' in entry) {
    if (entry.state !== 'verified_absent' || 'value' in entry || entry.provenance !== 'overlay') {
      fail(path, 'invalid verified absence');
    }
    return;
  }
  if (!provenances.includes(entry.provenance as Provenance)) fail(path, 'invalid provenance');
  if (!check(entry.value)) fail(path, `invalid value ${String(entry.value)}`);
}

function checkIdentity(raw: unknown, path: string, provenances: readonly Provenance[]): void {
  const identity = asObject(raw, path, Object.keys(IDENTITY_CHECKS));
  for (const [field, entry] of Object.entries(identity)) {
    const check = IDENTITY_CHECKS[field as keyof RosterIdentity];
    checkEntry(entry, `${path}.${field}`, check, provenances);
  }
}

function checkSeatFields(
  seat: Record<string, unknown>,
  position: Position,
  path: string,
  provenances: readonly Provenance[]
): void {
  const isSide: Check = (value) => SIDES[position]?.includes(value as Position) ?? false;
  for (const field of SEAT_FIELDS) {
    if (seat[field] === undefined) continue;
    const check = field === 'sided_position' ? isSide : isInteger;
    checkEntry(seat[field], `${path}.${field}`, check, provenances);
  }
}

export function parseOverlays(raw: unknown): RosterOverlays {
  const provenances: Provenance[] = ['overlay'];
  for (const [season, teams] of Object.entries(asObject(raw, 'overlay'))) {
    if (!SEASON_PATTERN.test(season)) fail('overlay', `invalid season key "${season}"`);
    for (const [teamId, players] of Object.entries(asObject(teams, `overlay.${season}`))) {
      const teamPath = `overlay.${season}.${teamId}`;
      if (!TEAM_ID_PATTERN.test(teamId)) fail(teamPath, 'invalid team key');
      for (const [espnId, rawPlayer] of Object.entries(asObject(players, teamPath))) {
        const path = `${teamPath}.${espnId}`;
        if (!ESPN_ID_PATTERN.test(espnId)) fail(path, 'invalid ESPN id key');
        const player = asObject(rawPlayer, path, ['identity', 'seats']);
        if (player.identity !== undefined) {
          checkIdentity(player.identity, `${path}.identity`, provenances);
        }
        if (player.seats === undefined) continue;
        for (const [position, rawSeat] of Object.entries(asObject(player.seats, `${path}.seats`))) {
          const seatPath = `${path}.seats.${position}`;
          if (!isPosition(position)) fail(seatPath, 'unknown position');
          checkSeatFields(
            asObject(rawSeat, seatPath, SEAT_FIELDS),
            position,
            seatPath,
            provenances
          );
        }
      }
    }
  }
  return raw as RosterOverlays;
}

/** Validates a previously published roster object of `season`. */
export function parsePriorRoster(raw: unknown, season: number): TeamSeasonRoster {
  const provenances: Provenance[] = ['source', 'overlay'];
  const roster = asObject(raw, 'prior', ['season', 'team_id', 'players']);
  if (roster.season !== season) fail('prior', `expected season ${season}, got ${roster.season}`);
  if (typeof roster.team_id !== 'string' || !TEAM_ID_PATTERN.test(roster.team_id)) {
    fail('prior', 'invalid team_id');
  }
  const teamPath = `prior.${season}.${roster.team_id}`;
  for (const [espnId, rawPlayer] of Object.entries(asObject(roster.players, teamPath))) {
    const path = `${teamPath}.${espnId}`;
    if (!ESPN_ID_PATTERN.test(espnId)) fail(path, 'invalid ESPN id key');
    const player = asObject(rawPlayer, path, ['identity', 'seats']);
    checkIdentity(player.identity, `${path}.identity`, provenances);
    if (!Array.isArray(player.seats)) fail(`${path}.seats`, 'expected an array');
    const seen = new Set<Position>();
    for (const rawSeat of player.seats) {
      const seat = asObject(rawSeat, `${path}.seats`, ['position', ...SEAT_FIELDS]);
      checkEntry(seat.position, `${path}.seats.position`, isPosition, provenances);
      const position = (seat.position as Partial<ValueEntry<Position>>).value;
      if (!position) fail(`${path}.seats.position`, 'a seat position cannot be absent');
      if (seen.has(position)) fail(`${path}.seats`, `duplicate seat ${position}`);
      seen.add(position);
      checkSeatFields(seat, position, `${path}.seats.${position}`, provenances);
    }
  }
  return raw as TeamSeasonRoster;
}
