// Canonical bytes for a roster object: equal content always serializes identically, so a
// content hash can tell whether anything changed.

import type { RosterSeat, TeamSeasonRoster } from './model';

export function compareText(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

function numberOf(entry: RosterSeat['depth_rank']): number {
  return entry && 'value' in entry ? entry.value : Number.MAX_SAFE_INTEGER;
}

export function compareSeats(a: RosterSeat, b: RosterSeat): number {
  return (
    compareText(a.position.value, b.position.value) ||
    numberOf(a.depth_rank) - numberOf(b.depth_rank) ||
    numberOf(a.player_order) - numberOf(b.player_order)
  );
}

function canonicalize(value: unknown): unknown {
  if (value === null) throw new Error('roster encoding: null is not allowed');
  if (typeof value === 'number' && !Number.isFinite(value)) {
    throw new Error('roster encoding: numbers must be finite');
  }
  if (Array.isArray(value)) return value.map(canonicalize);
  if (typeof value !== 'object') return value;
  return Object.fromEntries(
    Object.entries(value)
      .filter(([, child]) => child !== undefined)
      .sort(([a], [b]) => compareText(a, b))
      .map(([key, child]) => [key, canonicalize(child)])
  );
}

export function encodeRoster(roster: TeamSeasonRoster): string {
  const players = Object.fromEntries(
    Object.entries(roster.players).map(([espnId, player]) => [
      espnId,
      { ...player, seats: [...player.seats].sort(compareSeats) },
    ])
  );
  return `${JSON.stringify(canonicalize({ ...roster, players }))}\n`;
}
