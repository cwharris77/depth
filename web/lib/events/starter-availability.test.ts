import { describe, expect, it } from 'vitest';
import { advanceSnapshot, parseStoredSnapshot } from './snapshot-changes';
import type { SnapshotState, TeamObservation } from './types';

const start = Date.parse('2026-12-01T15:00:00Z');
const slot = (id: string, depthRank: number, position = 'LT') => ({
  position,
  depthRank,
  playerId: id,
  playerName: `Player ${id}`,
});
const chart = [slot('A', 1), slot('B', 2), slot('C', 3)];

/** Plays runs one hour apart (or `hours`), returning each run's events. */
function play(
  runs: { injuries: Record<string, string[]>; slots?: typeof chart; hours?: number }[],
  strip = false
) {
  let state: SnapshotState | null = null;
  let hours = 0;
  return runs.map((run, i) => {
    hours += run.hours ?? 1;
    const slots = run.slots ?? chart;
    const observed: TeamObservation = {
      teamId: 'seahawks',
      teamName: 'Seahawks',
      observedAt: new Date(start + hours * 3_600_000).toISOString(),
      slots,
      coveredPositions: [...new Set(slots.map((s) => s.position))],
      injuries: slots.map((s) => ({
        playerId: s.playerId,
        playerName: s.playerName,
        designations: run.injuries[s.playerId] ?? [],
      })),
    };
    const previous =
      state &&
      parseStoredSnapshot({
        revision: i,
        observed_at: new Date(start + (hours - (run.hours ?? 1)) * 3_600_000).toISOString(),
        state: JSON.parse(JSON.stringify(state)),
      });
    if (strip && previous) delete previous.state.starterOuts;
    const result = advanceSnapshot({ previous, observed, starterEvents: [] });
    state = result.next;
    return result.events;
  });
}
const OUT = { A: ['Out'] };

describe('starter availability', () => {
  it('names the replacement once and writes no second injury row', () => {
    const [, out, again] = play([{ injuries: {} }, { injuries: OUT }, { injuries: OUT }]);
    expect(out).toHaveLength(1);
    expect(out[0]).toMatchObject({
      type: 'starter_availability',
      tier: 'big_moments',
      playerId: 'B',
      headline: 'Player A is out. Player B is up at left tackle.',
      detail: 'Player A is listed as Out.',
      payload: { direction: 'out', position: 'LT', starter_id: 'A', replacement_id: 'B' },
    });
    expect(again).toEqual([]);
  });
  it('skips a backup who is out too, and says nothing when nobody is left', () => {
    const [, out] = play([
      { injuries: { B: ['Injured Reserve'] } },
      { injuries: { ...OUT, B: ['Injured Reserve'] } },
    ]);
    expect(out[0].payload.replacement_id).toBe('C');
    const alone = [slot('A', 1)];
    const [, none] = play([
      { injuries: {}, slots: alone },
      { injuries: OUT, slots: alone },
    ]);
    expect(none.map((e) => e.type)).toEqual(['injury_change']);
  });
  it('announces a return after two clear runs, not one', () => {
    const [, , first, second, third] = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: {} },
      { injuries: {} },
      { injuries: {} },
    ]);
    expect(first).toEqual([]);
    expect(second).toHaveLength(1);
    expect(second[0]).toMatchObject({
      tier: 'everything',
      playerId: 'A',
      headline: 'Player A is back at left tackle.',
      payload: { direction: 'back' },
    });
    expect(third).toEqual([]);
  });
  it('ignores a one-run gap in the designation', () => {
    const runs = play([{ injuries: {} }, { injuries: OUT }, { injuries: {} }, { injuries: OUT }]);
    expect(runs[2]).toEqual([]);
    expect(runs[3].filter((e) => e.type === 'starter_availability')).toEqual([]);
  });
  it('lowers a repeat within 14 days to Everything', () => {
    const cycle = (hours: number) =>
      play([
        { injuries: {} },
        { injuries: OUT },
        { injuries: {} },
        { injuries: {} },
        { injuries: OUT, hours },
      ])[4];
    expect(cycle(24 * 7)[0].tier).toBe('everything');
    expect(cycle(24 * 15)[0].tier).toBe('big_moments');
  });
  it('writes a new event when the replacement goes out as well', () => {
    const runs = play([{ injuries: {} }, { injuries: OUT }, { injuries: { ...OUT, B: ['Out'] } }]);
    expect(runs[2].find((e) => e.type === 'starter_availability')?.payload.replacement_id).toBe(
      'C'
    );
  });
  it('baselines silently for a team already missing a starter', () => {
    expect(play([{ injuries: OUT }, { injuries: OUT }]).flat()).toEqual([]);
    // A snapshot stored before this detector existed.
    expect(play([{ injuries: OUT }, { injuries: OUT }], true).flat()).toEqual([]);
  });
  it('counts all three receivers as starters', () => {
    const slots = [1, 2, 3, 4, 5].map((n) => slot(`W${n}`, n, 'WR'));
    const [, out] = play([
      { injuries: {}, slots },
      { injuries: { W2: ['Out'], W3: ['Out'], W5: ['Out'] }, slots },
    ]);
    expect(
      out.filter((e) => e.type === 'starter_availability').map((e) => e.payload.replacement_id)
    ).toEqual(['W4']);
  });
  it('names who is next on a questionable starter', () => {
    const [, out] = play([{ injuries: {} }, { injuries: { A: ['Questionable'] } }]);
    expect(out[0]).toMatchObject({
      type: 'injury_change',
      payload: { position: 'LT', replacement_id: 'B', replacement_name: 'Player B' },
    });
  });
});
