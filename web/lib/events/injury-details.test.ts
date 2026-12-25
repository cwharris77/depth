import { describe, expect, it } from 'vitest';
import { parseInjuryDetails, withInjuryDetails } from './injury-details';
import type { TeamEvent } from './types';

const entry = (id: string, details: unknown) => ({
  athlete: { links: [{ href: `https://www.espn.com/nfl/player/_/id/${id}/some-player` }] },
  details,
});
const feed = (...injuries: unknown[]) => ({ injuries: [{ injuries }] });
const event = (over: Partial<TeamEvent>): TeamEvent => ({
  dedupeKey: 'k',
  type: 'injury_change',
  tier: 'everything',
  teamId: 'seahawks',
  playerId: '1',
  headline: '',
  detail: null,
  payload: { designation: 'Out' },
  source: 'espn_injuries',
  occurredAt: '2026-12-24T00:00:00Z',
  ...over,
});

describe('parseInjuryDetails', () => {
  it('reads what is hurt and the return date, keeping the first entry per player', () => {
    const details = parseInjuryDetails(
      feed(
        entry('1', { type: 'Knee', returnDate: '2027-01-10' }),
        entry('1', { type: 'Ankle', returnDate: '2026-11-01' })
      )
    );
    expect(details).toEqual(new Map([['1', { injury: 'Knee', returnsOn: '2027-01-10' }]]));
  });

  it('keeps the date of an absence that is not an injury', () => {
    const details = parseInjuryDetails(
      feed(entry('1', { type: 'Personal', returnDate: '2027-01-10' }))
    );
    expect(details.get('1')).toEqual({ injury: null, returnsOn: '2027-01-10' });
  });

  it.each([
    null,
    'text',
    {},
    { injuries: {} },
    { injuries: [null, { injuries: 'x' }] },
    feed(null, {}, entry('1', undefined), entry('1', { type: 4, returnDate: 'soon' })),
    feed({ athlete: { links: [{ href: 'https://example.com' }] }, details: { type: 'Knee' } }),
  ])('finds nothing in malformed input', (input) => {
    expect(parseInjuryDetails(input).size).toBe(0);
  });
});

describe('withInjuryDetails', () => {
  const details = new Map([['1', { injury: 'Knee', returnsOn: '2027-01-10' }]]);
  const added = { injury: 'Knee', returns_on: '2027-01-10' };

  it('adds them to an injury and to the starter an absence is about', () => {
    expect(withInjuryDetails(event({}), details).payload).toMatchObject(added);
    const payload = { designation: 'Out', direction: 'out', starter_id: '1' };
    const out = event({ type: 'starter_availability', playerId: '2', payload });
    expect(withInjuryDetails(out, details).payload).toMatchObject(added);
  });

  it('leaves recoveries, returns and other news alone', () => {
    for (const other of [
      event({ payload: { designation: '' } }),
      event({ playerId: '9' }),
      event({ type: 'depth_change' }),
      event({
        type: 'starter_availability',
        payload: { designation: '', direction: 'back', starter_id: '1' },
      }),
    ])
      expect(withInjuryDetails(other, details)).toBe(other);
  });
});
