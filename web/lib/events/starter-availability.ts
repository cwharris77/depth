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

/** Listed, but expected to be able to play. */
function canPlay(designations: readonly string[]): boolean {
  return designations.every((d) => ['questionable', 'probable'].includes(d.toLowerCase()));
}

/**
 * Each seated starter at a position, with the player who takes the seat if he can't play.
 * `named` maps an absent starter to the replacement already announced for him. Where several
 * starters share a bench he keeps that one, so a second absence doesn't reshuffle the first.
 */
export function seatsWithReplacements(
  slots: readonly ObservedDepthSlot[],
  position: string,
  designations: ReadonlyMap<string, readonly string[]>,
  named: ReadonlyMap<string, string> = new Map()
): { starter: ObservedDepthSlot; next: ObservedDepthSlot | null }[] {
  const mapped = mapDepthchartPosition(position);
  if (mapped === null) return [];
  const ordered = slots
    .filter((s) => s.position === position)
    .sort((a, b) => a.depthRank - b.depthRank);
  const seats = SEATS[mapped] ?? 1;
  const starters = ordered.slice(0, seats);
  const bench = ordered.slice(seats).filter((s) => !isSidelined(designations.get(s.playerId)));
  const taken = new Map<string, ObservedDepthSlot>();
  const absent = starters.filter((s) => isSidelined(designations.get(s.playerId)));
  const take = (starter: ObservedDepthSlot, index: number) => {
    if (index >= 0) taken.set(starter.playerId, bench.splice(index, 1)[0]);
  };
  if (seats > 1)
    for (const s of absent)
      take(
        s,
        bench.findIndex((b) => b.playerId === named.get(s.playerId))
      );
  for (const s of absent) if (!taken.has(s.playerId)) take(s, bench.length ? 0 : -1);
  return starters.map((starter) => ({
    starter,
    next: absent.includes(starter) ? (taken.get(starter.playerId) ?? null) : (bench[0] ?? null),
  }));
}

/** The replacement announced for each absent starter at a position. */
export function namedReplacements(
  outs: readonly StarterOut[],
  position: string
): Map<string, string> {
  return new Map(
    outs
      .filter((o) => o.active && o.position === position)
      .map((o) => [o.playerId, o.replacementId] as const)
  );
}

/**
 * Whether a new name on top of the chart only repeats what an availability event says: the
 * replacement moving up behind an absent starter, or a starter listed first while still out.
 */
export function repeatsAvailability(
  change: TeamEvent,
  outs: readonly StarterOut[],
  designations: ReadonlyMap<string, readonly string[]>
): boolean {
  if (change.playerId && isSidelined(designations.get(change.playerId))) return true;
  return outs.some(
    (o) =>
      o.active &&
      o.position === change.payload.position &&
      o.playerId === change.payload.previous_player_id &&
      o.replacementId === change.playerId
  );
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
  /** Positions this run's chart lists. Others keep what was known about them. */
  coveredPositions: readonly string[];
  designations: ReadonlyMap<string, readonly string[]>;
  /** What each player was listed as before this run. */
  previousDesignations: ReadonlyMap<string, readonly string[]>;
  /** Players this run's injury report covers. */
  reportedPlayerIds: ReadonlySet<string>;
  /** Changes on top of the chart in this run. */
  starterChanges: readonly TeamEvent[];
}): { next: StarterOut[]; events: TeamEvent[]; handledPlayerIds: Set<string> } {
  const { teamId, teamName, revision, observedAt, slots, designations } = args;
  const now = Date.parse(observedAt);
  // A return the chart announces is not announced again from the injury report.
  const previous =
    args.previous?.map((o) =>
      o.active &&
      !isSidelined(designations.get(o.playerId)) &&
      args.starterChanges.some(
        (c) => c.playerId === o.playerId && c.payload.position === o.position
      )
        ? { ...o, active: false, clearRuns: 0 }
        : o
    ) ?? null;
  const isRecent = (o: StarterOut) => now - Date.parse(o.outAt) < REPEAT_WINDOW_MS;
  const seated = new Set<StarterOut>();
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

  for (const position of new Set(args.coveredPositions)) {
    for (const { starter, next: replacement } of seatsWithReplacements(
      slots,
      position,
      designations,
      namedReplacements(previous ?? [], position)
    )) {
      const prior = previous?.find(
        (o) => o.position === position && o.playerId === starter.playerId
      );
      if (prior) seated.add(prior);
      const current = designations.get(starter.playerId) ?? [];
      if (isSidelined(current)) {
        if (!replacement) {
          if (prior) next.push({ ...prior, clearRuns: 0 });
          continue;
        }
        if (prior?.active && prior.replacementId === replacement.playerId) {
          // The clear run was not announced, so its end isn't either.
          if (prior.clearRuns > 0 && !args.previousDesignations.get(starter.playerId)?.length)
            handledPlayerIds.add(starter.playerId);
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
        if (previous === null) continue;
        const isRepeat = prior !== undefined && isRecent(prior);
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
        if (!args.reportedPlayerIds.has(starter.playerId)) {
          next.push(prior);
          continue;
        }
        if (!canPlay(current)) {
          next.push({ ...prior, clearRuns: 0 });
          continue;
        }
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
      } else if (prior && isRecent(prior)) {
        next.push(prior);
      }
    }
  }
  // Someone who lost his seat, or whose position this chart skipped, may come back to it.
  for (const o of previous ?? []) {
    if (seated.has(o)) continue;
    const isSkipped = !args.coveredPositions.includes(o.position);
    if (isSkipped || isRecent(o) || isSidelined(designations.get(o.playerId))) next.push(o);
  }
  return { next, events, handledPlayerIds };
}
