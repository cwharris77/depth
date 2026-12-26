import { describe, expect, it } from 'vitest';
import { advanceSnapshot, parseStoredSnapshot } from './snapshot-changes';
import { advanceStarters } from './starter-changes';
import type { SnapshotState, StarterState, TeamObservation } from './types';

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
  // `null` injuries are a report that never arrived.
  runs: { injuries: Record<string, string[]> | null; slots?: typeof chart; hours?: number }[],
  strip = false
) {
  let state: SnapshotState | null = null;
  let starterState: StarterState[] = [];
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
        designations: run.injuries && (run.injuries[s.playerId] ?? []),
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
    const starters = advanceStarters({
      teamId: observed.teamId,
      teamName: observed.teamName,
      previous: starterState,
      observed: slots.filter((s) => s.depthRank === 1),
      now: observed.observedAt,
    });
    starterState = starters.next;
    const result = advanceSnapshot({ previous, observed, starterEvents: starters.events });
    state = result.next;
    return [...result.starterEvents, ...result.events];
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
    expect(runs[3]).toEqual([]);
  });
  it('waits for a real report before counting a clear run', () => {
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: {} },
      { injuries: null },
      { injuries: {} },
    ]);
    expect(runs[3]).toEqual([]);
    expect(runs[4].map((e) => e.payload.direction)).toEqual(['back']);
  });
  it.each(['Doubtful', 'Physically Unable to Perform'])('does not call %s a return', (listed) => {
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: { A: [listed] } },
      { injuries: { A: [listed] } },
      { injuries: { A: [listed] } },
    ]);
    expect(
      runs
        .slice(2)
        .flat()
        .map((e) => e.type)
    ).toEqual(['injury_change']);
  });
  it('does not repeat the change when the chart catches up with it', () => {
    const swapped = [slot('B', 1), slot('A', 2), slot('C', 3)];
    const runs = play([
      { injuries: {} },
      { injuries: OUT, slots: swapped },
      { injuries: OUT, slots: swapped },
      { injuries: OUT, slots: swapped },
    ]);
    expect(runs[1].map((e) => e.type)).toEqual(['starter_availability']);
    expect(runs.slice(2).flat()).toEqual([]);
  });
  it('still announces a new starter who is not the replacement it named', () => {
    const other = [slot('C', 1), slot('B', 2), slot('A', 3)];
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: OUT, slots: other },
      { injuries: OUT, slots: other },
    ]);
    expect(runs[3].filter((e) => e.type === 'starter_change').map((e) => e.playerId)).toEqual([
      'C',
    ]);
  });
  it('stays quiet when an absent starter goes back on top of the chart', () => {
    const swapped = [slot('B', 1), slot('A', 2), slot('C', 3)];
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: OUT, slots: swapped },
      { injuries: OUT, slots: swapped },
      { injuries: OUT },
      { injuries: OUT },
    ]);
    expect(runs.slice(2).flat()).toEqual([]);
  });
  it('announces a return through the chart once', () => {
    const swapped = [slot('B', 1), slot('A', 2), slot('C', 3)];
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: OUT, slots: swapped },
      { injuries: OUT, slots: swapped },
      { injuries: {}, slots: chart },
      { injuries: {}, slots: chart },
      { injuries: {}, slots: chart },
      { injuries: {}, slots: chart },
    ]);
    expect(
      runs
        .slice(4)
        .flat()
        .filter((e) => e.type !== 'injury_change')
    ).toMatchObject([{ type: 'starter_change', playerId: 'A' }]);
  });
  it('ignores a position the chart no longer has', () => {
    const before = [slot('A', 1, 'LB'), slot('B', 2, 'LB')];
    const after = [slot('A', 1, 'LILB'), slot('C', 2, 'LILB')];
    const runs = play([
      { injuries: {}, slots: before },
      { injuries: {}, slots: after },
      { injuries: OUT, slots: after },
    ]);
    expect(runs[2].map((e) => e.payload.position)).toEqual(['LILB']);
  });
  it('keeps a starter who is out through a run without his position', () => {
    const runs = play([
      { injuries: {} },
      { injuries: OUT },
      { injuries: {}, slots: [slot('Q', 1, 'QB')] },
      { injuries: OUT, hours: 24 * 20 },
    ]);
    expect(runs.slice(2).flat()).toEqual([]);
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
  it('keeps each receiver with the replacement already named', () => {
    const slots = [1, 2, 3, 4, 5].map((n) => slot(`W${n}`, n, 'WR'));
    const runs = play([
      { injuries: {}, slots },
      { injuries: { W3: ['Out'] }, slots },
      { injuries: { W1: ['Out'], W3: ['Out'] }, slots, hours: 24 * 20 },
      { injuries: { W1: ['Out'] }, slots },
      { injuries: { W1: ['Out'] }, slots },
    ]);
    const told = (i: number) =>
      runs[i].map((e) => [e.payload.starter_id, e.payload.direction, e.payload.replacement_id]);
    expect(told(1)).toEqual([['W3', 'out', 'W4']]);
    expect(told(2)).toEqual([['W1', 'out', 'W5']]);
    expect(told(3)).toEqual([]);
    expect(told(4)).toEqual([['W3', 'back', 'W4']]);
  });
  it('names who is next on a questionable starter', () => {
    const [, out] = play([{ injuries: {} }, { injuries: { A: ['Questionable'] } }]);
    expect(out[0]).toMatchObject({
      type: 'injury_change',
      payload: { position: 'LT', replacement_id: 'B', replacement_name: 'Player B' },
    });
  });
});
