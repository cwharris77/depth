// ESPN's league injury list -> what is hurt and when the player is expected back. Pure: no
// fetch, no DB. The list is untrusted: an entry that does not parse is skipped.
import { isSidelined } from './starter-availability';
import type { TeamEvent } from './types';

export interface InjuryDetail {
  injury: string | null;
  returnsOn: string | null;
}

const PLAYER_LINK = /\/player\/_\/id\/(\d+)(?:\/|$)/;
// Reasons for an absence that are not injuries.
const NOT_INJURIES = new Set(['not specified', 'personal', 'undisclosed', 'suspension', 'coach']);

function record(value: unknown): Record<string, unknown> {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}
function list(value: unknown): unknown[] {
  return Array.isArray(value) ? value : [];
}

/** The list names no athlete id outside the link to his page. */
function athleteId(athlete: unknown): string | null {
  for (const link of list(record(athlete).links)) {
    const href = record(link).href;
    const id = typeof href === 'string' ? PLAYER_LINK.exec(href)?.[1] : undefined;
    if (id) return id;
  }
  return null;
}

/** Newest entry first in the feed, so the first one with details wins. */
export function parseInjuryDetails(feed: unknown): Map<string, InjuryDetail> {
  const found = new Map<string, InjuryDetail>();
  for (const team of list(record(feed).injuries)) {
    for (const entry of list(record(team).injuries)) {
      const id = athleteId(record(entry).athlete);
      const { type, returnDate } = record(record(entry).details);
      const injury =
        typeof type === 'string' &&
        type.trim() &&
        type.length <= 40 &&
        !NOT_INJURIES.has(type.trim().toLowerCase())
          ? type.trim()
          : null;
      const returnsOn =
        typeof returnDate === 'string' &&
        /^\d{4}-\d{2}-\d{2}$/.test(returnDate) &&
        Number.isFinite(Date.parse(returnDate))
          ? returnDate
          : null;
      if (id && !found.has(id) && (injury || returnsOn)) found.set(id, { injury, returnsOn });
    }
  }
  return found;
}

/** Adds the hurt player's details to news of his absence, and to no other event. */
export function withInjuryDetails(
  event: TeamEvent,
  details: ReadonlyMap<string, InjuryDetail>
): TeamEvent {
  const { designation, direction, starter_id: starterId } = event.payload;
  const hurtId =
    event.type === 'injury_change' && designation
      ? event.playerId
      : event.type === 'starter_availability' &&
          direction === 'out' &&
          typeof designation === 'string' &&
          isSidelined(designation.split(', '))
        ? starterId
        : null;
  const detail = typeof hurtId === 'string' ? details.get(hurtId) : undefined;
  if (!detail) return event;
  return {
    ...event,
    payload: {
      ...event.payload,
      ...(detail.injury && { injury: detail.injury }),
      ...(detail.returnsOn && { returns_on: detail.returnsOn }),
    },
  };
}
