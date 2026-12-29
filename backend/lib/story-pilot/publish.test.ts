import { describe, expect, it } from 'vitest';

import type { Packet } from './packet';
import { storyRow, type StoryDraft } from './publish';

const packet = {
  gameId: '2026_16_NE_NYJ',
  season: 2026,
  week: 16,
  away: 'NE',
  home: 'NYJ',
  score: { NE: 0, NYJ: 34 },
  digest: 'abc',
} as unknown as Packet;

const draft: StoryDraft = {
  digest: 'abc',
  card: { title: 'Jets', kind: 'ranked', rows: [{ label: 'vs NE', value: '0', highlight: true }] },
  source: 'Data: nflverse',
  output: {
    headline: 'Jets shut out the Patriots',
    sentences: [{ text: 'One.' }, { text: 'Two.' }],
  },
  problems: [],
};

describe('storyRow', () => {
  it('turns a checked draft into a row', () => {
    expect(storyRow(draft, packet)).toEqual({
      game_id: '2026_16_NE_NYJ',
      season: 2026,
      week: 16,
      team_id: 'jets',
      away_team_id: 'patriots',
      home_team_id: 'jets',
      away_score: 0,
      home_score: 34,
      headline: 'Jets shut out the Patriots',
      body: 'One. Two.',
      card: draft.card,
      source_line: 'Data: nflverse',
    });
  });

  it('leads with the team the headline starts with, even in a loss', () => {
    const headline = 'Patriots lose to the Jets';
    const row = storyRow({ ...draft, output: { ...draft.output!, headline } }, packet);
    expect(row.team_id).toBe('patriots');
  });

  it.each([
    ['failed its checks', { problems: ['sentence 1: unsupported'] }],
    ['has no readable output', { output: null }],
    ['was built from another packet', { digest: 'other' }],
    ['has no sentences', { output: { headline: 'Jets', sentences: [] } }],
  ])('refuses a draft that %s', (_, change) => {
    expect(() => storyRow({ ...draft, ...change }, packet)).toThrow();
  });

  it('refuses a game without both scores', () => {
    expect(() => storyRow(draft, { ...packet, score: { NYJ: 34 } })).toThrow();
  });
});
