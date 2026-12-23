import { mapDepthchartPosition } from '@/lib/espn/positions';
import type { Position } from '@/lib/types';
import { starterBackCopy, starterOutCopy } from './copy';
import type { ObservedDepthSlot, StarterOut, TeamEvent } from './types';

const REPEAT_WINDOW_MS = 14 * 24 * 60 * 60 * 1000;
const RUNS_BEFORE_BACK = 2;
/** The field seats three receivers from one chart position; every other position seats one. */
const SEATS: Partial<Record<Position, number>> = { WR: 3 };

export function isSidelined(designations: readonly string[] | undefined): boolean {
  return (designations ?? []).some((d) => ['out', 'injured reserve'].includes(d.toLowerCase()));
}

/** Each seated starter at a position, with the player who takes the seat if he can't play. */
export function seatsWithReplacements(
  slots: readonly ObservedDepthSlot[],
  position: string,
  designations: ReadonlyMap<string, readonly string[]>
): { starter: ObservedDepthSlot; next: ObservedDepthSlot | null }[] {
  const mapped = mapDepthchartPosition(position);
  if (mapped === null) return [];
  const ordered = slots
    .filter((s) => s.position === position)
    .sort((a, b) => a.depthRank - b.depthRank);
  const seats = SEATS[mapped] ?? 1;
  const bench = ordered.slice(seats).filter((s) => !isSidelined(designations.get(s.playerId)));
  let used = 0;
  return ordered.slice(0, seats).map((starter) => ({
    starter,
    next: (isSidelined(designations.get(starter.playerId)) ? bench[used++] : bench[used]) ?? null,
  }));
}

/**
 * Follows starters in and out of the lineup. `previous` is null the first time a team is seen
 * by this detector: starters who are already out are recorded without an event.
 */
export function advanceStarterAvailability(args: {
  previous: readonly StarterOut[] | null;
  teamId: string;
  teamName: string;
  revision: number;
  observedAt: string;
  slots: readonly ObservedDepthSlot[];
  designations: ReadonlyMap<string, readonly string[]>;
}): { next: StarterOut[]; events: TeamEvent[]; handledPlayerIds: Set<string> } {
  const { teamId, teamName, revision, observedAt, slots, designations } = args;
  const now = Date.parse(observedAt);
  const next: StarterOut[] = [];
  const events: TeamEvent[] = [];
  const handledPlayerIds = new Set<string>();
  const event = (
    direction: 'out' | 'back',
    tier: TeamEvent['tier'],
    position: string,
    starter: ObservedDepthSlot,
    replacement: { id: string; name: string },
    designation: string
  ): TeamEvent => ({
    dedupeKey: `starter_availability:${teamId}:${position}:${starter.playerId}:${direction}:${revision}`,
    type: 'starter_availability',
    tier,
    teamId,
    playerId: direction === 'out' ? replacement.id : starter.playerId,
    ...(direction === 'out'
      ? starterOutCopy({
          teamName,
          position,
          playerName: starter.playerName,
          replacementName: replacement.name,
          designation,
        })
      : starterBackCopy({ teamName, position, playerName: starter.playerName })),
    payload: {
      position,
      direction,
      designation,
      player_name: starter.playerName,
      starter_id: starter.playerId,
      replacement_id: replacement.id,
      replacement_name: replacement.name,
    },
    source: 'espn_injuries',
    occurredAt: observedAt,
  });

  for (const position of new Set(slots.map((s) => s.position))) {
    for (const { starter, next: replacement } of seatsWithReplacements(
      slots,
      position,
      designations
    )) {
      const prior = args.previous?.find(
        (o) => o.position === position && o.playerId === starter.playerId
      );
      const current = designations.get(starter.playerId) ?? [];
      if (isSidelined(current)) {
        if (!replacement) {
          if (prior) next.push({ ...prior, clearRuns: 0 });
          continue;
        }
        if (prior?.active && prior.replacementId === replacement.playerId) {
          next.push({ ...prior, clearRuns: 0 });
          continue;
        }
        next.push({
          position,
          playerId: starter.playerId,
          replacementId: replacement.playerId,
          replacementName: replacement.playerName,
          outAt: observedAt,
          active: true,
          clearRuns: 0,
        });
        if (args.previous === null) continue;
        const isRepeat = prior !== undefined && now - Date.parse(prior.outAt) < REPEAT_WINDOW_MS;
        handledPlayerIds.add(starter.playerId);
        events.push(
          event(
            'out',
            isRepeat ? 'everything' : 'big_moments',
            position,
            starter,
            { id: replacement.playerId, name: replacement.playerName },
            current.join(', ')
          )
        );
      } else if (prior?.active) {
        // Clearing the report is announced as the return, not as an injury update as well.
        if (current.length === 0) handledPlayerIds.add(starter.playerId);
        const clearRuns = prior.clearRuns + 1;
        if (clearRuns < RUNS_BEFORE_BACK) {
          next.push({ ...prior, clearRuns });
          continue;
        }
        next.push({ ...prior, active: false, clearRuns: 0 });
        events.push(
          event(
            'back',
            'everything',
            position,
            starter,
            { id: prior.replacementId, name: prior.replacementName },
            current.join(', ')
          )
        );
      } else if (prior && now - Date.parse(prior.outAt) < REPEAT_WINDOW_MS) {
        next.push(prior);
      }
    }
  }
  return { next, events, handledPlayerIds };
}
