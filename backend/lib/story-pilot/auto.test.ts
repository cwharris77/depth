import { describe, expect, it } from 'vitest';

import { publishGame, type Deps, type Draft } from './auto';

const passed: Draft = {
  file: 'stories/2026_17_A_B/d1.json',
  story: { headline: 'Panthers win' },
  problems: [],
};

function fake(draft: Draft | null, failOn?: string) {
  const calls: { script: string; args: string[]; secret: boolean }[] = [];
  const deps: Deps = {
    env: { SUPABASE_SECRET_KEY: 'k', PATH: '/bin' },
    run: async (script, args, env) => {
      calls.push({ script, args, secret: 'SUPABASE_SECRET_KEY' in env });
      if (script === failOn) throw new Error('boom');
    },
    packetDigest: async () => 'd1',
    draft: async (_, digest) => (digest === 'd1' ? draft : null),
  };
  return { calls, deps };
}

const options = { writer: 'claude:w', checker: 'codex:c', write: true };

describe('publishGame', () => {
  it('publishes a draft that passed its checks', async () => {
    const { calls, deps } = fake(passed);
    await expect(publishGame('2026_17_A_B', options, deps)).resolves.toEqual({
      gameId: '2026_17_A_B',
      status: 'published',
      headline: 'Panthers win',
    });
    expect(calls.map((call) => [call.script, call.args])).toEqual([
      ['story:packets', ['2026_17_A_B']],
      ['story:write', ['claude:w=codex:c', '2026_17_A_B']],
      ['story:publish', ['--write', 'stories/2026_17_A_B/d1.json']],
    ]);
  });

  it('gives the database key to the publish step only', async () => {
    const { calls, deps } = fake(passed);
    await publishGame('2026_17_A_B', options, deps);
    expect(calls.map((call) => call.secret)).toEqual([false, false, true]);
  });

  it('writes nothing without the write flag', async () => {
    const { calls, deps } = fake(passed);
    const result = await publishGame('2026_17_A_B', { ...options, write: false }, deps);
    expect(result.status).toBe('passed');
    expect(calls.at(-1)?.args).toEqual(['stories/2026_17_A_B/d1.json']);
  });

  it('does not publish a draft with problems', async () => {
    const { calls, deps } = fake({ ...passed, problems: ['line 2: unsupported'] });
    await expect(publishGame('2026_17_A_B', options, deps)).resolves.toMatchObject({
      status: 'rejected',
      reason: 'line 2: unsupported',
    });
    expect(calls.map((call) => call.script)).not.toContain('story:publish');
  });

  it('reports no story when nothing was written from this packet', async () => {
    const { calls, deps } = fake(null);
    await expect(publishGame('2026_17_A_B', options, deps)).resolves.toMatchObject({
      status: 'no-story',
    });
    expect(calls).toHaveLength(2);
  });

  it('reports a failed step so it can be retried', async () => {
    const { deps } = fake(passed, 'story:write');
    await expect(publishGame('2026_17_A_B', options, deps)).resolves.toEqual({
      gameId: '2026_17_A_B',
      status: 'failed',
      reason: 'boom',
    });
  });
});
