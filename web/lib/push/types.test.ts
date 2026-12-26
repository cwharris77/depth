// @vitest-environment node
import { describe, expect, it } from 'vitest';
import { fromPushDeviceRow } from './types';

describe('fromPushDeviceRow', () => {
  it('gives one entry per team, each with its own level and cutoff', () => {
    const shared = {
      id: 'd1',
      apnsToken: 'aa',
      bundleId: 'com.cwharris.depth',
      apnsEnvironment: 'production',
    };
    expect(
      fromPushDeviceRow({
        id: 'd1',
        apns_token: 'aa',
        bundle_id: 'com.cwharris.depth',
        apns_environment: 'production',
        push_device_teams: [
          { team_id: 'rams', tier: 'everything', notify_after: '2026-10-01T00:00:00Z' },
          { team_id: 'bills', tier: 'big_moments', notify_after: '2026-10-02T00:00:00Z' },
        ],
      })
    ).toEqual([
      { ...shared, teamId: 'rams', tier: 'everything', notifyAfter: '2026-10-01T00:00:00Z' },
      { ...shared, teamId: 'bills', tier: 'big_moments', notifyAfter: '2026-10-02T00:00:00Z' },
    ]);
  });
});
