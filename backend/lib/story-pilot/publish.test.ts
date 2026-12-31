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
  story: {
    angle: 'a shutout',
    lead_team: 'Jets',
    headline: 'Klubnik throws two touchdowns in a shutout',
    paragraphs: [
      {
        sentences: [
          { text: 'One.', facts: [] },
          { text: 'Two.', facts: [] },
        ],
      },
      { sentences: [{ text: 'Three.', facts: [] }] },
    ],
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
      headline: 'Klubnik throws two touchdowns in a shutout',
      body: 'One. Two.\n\nThree.',
      card: draft.card,
      source_line: 'Data: nflverse',
    });
  });

  it('stands beside the team the story is about, even in a loss', () => {
    const row = storyRow({ ...draft, story: { ...draft.story!, lead_team: 'Patriots' } }, packet);
    expect(row.team_id).toBe('patriots');
  });

  it('stands beside the team the headline starts with, whoever the story is about', () => {
    const headline = 'Jets shut out the Patriots';
    const change = { ...draft.story!, headline, lead_team: 'Patriots' };
    expect(storyRow({ ...draft, story: change }, packet).team_id).toBe('jets');
  });

  it('falls back to the winner when the story names neither team', () => {
    const row = storyRow({ ...draft, story: { ...draft.story!, lead_team: 'NFL' } }, packet);
    expect(row.team_id).toBe('jets');
  });

  it.each([
    ['failed its checks', { problems: ['sentence 1: unsupported'] }],
    ['has no readable output', { story: null }],
    ['was built from another packet', { digest: 'other' }],
    ['has no paragraphs', { story: { ...draft.story!, paragraphs: [] } }],
  ])('refuses a draft that %s', (_, change) => {
    expect(() => storyRow({ ...draft, ...change }, packet)).toThrow();
  });

  it('refuses a game without both scores', () => {
    expect(() => storyRow(draft, { ...packet, score: { NYJ: 34 } })).toThrow();
  });
});
