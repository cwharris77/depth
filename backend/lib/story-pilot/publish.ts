// Turns one checked draft and the packet it was written from into a `postgame_stories` row.

import type { Database } from '@/lib/database.types';
import { resolveTeamCode } from '@/lib/nflverse/team-codes';

import { nickname } from './nickname';
import type { Packet } from './packet';
import type { SavedStory } from './saved';

export type StoryRow = Database['public']['Tables']['postgame_stories']['Insert'];

export type StoryDraft = Pick<SavedStory, 'digest' | 'card' | 'source' | 'story' | 'problems'>;

function teamId(code: string): string {
  const id = resolveTeamCode(code);
  if (!id) throw new Error(`unknown team ${code}`);
  return id;
}

export function storyRow(draft: StoryDraft, packet: Packet): StoryRow {
  const { gameId, away, home, score } = packet;
  const { story } = draft;
  if (draft.problems.length || !story?.paragraphs.length) {
    throw new Error(`${gameId}: the draft did not pass its checks`);
  }
  if (draft.digest !== packet.digest) {
    throw new Error(`${gameId}: the draft was written from another packet`);
  }
  if (score[away] === undefined || score[home] === undefined) {
    throw new Error(`${gameId}: the packet has no final score`);
  }
  const winner = score[home] >= score[away] ? home : away;
  // The logo sits beside the headline, so the team named first there wins.
  const lead =
    [away, home].find((code) => story.headline.startsWith(nickname(code))) ??
    [away, home].find((code) => nickname(code) === story.lead_team) ??
    winner;
  return {
    game_id: gameId,
    season: packet.season,
    week: packet.week,
    team_id: teamId(lead),
    away_team_id: teamId(away),
    home_team_id: teamId(home),
    away_score: score[away],
    home_score: score[home],
    headline: story.headline,
    body: story.paragraphs
      .map(({ sentences }) => sentences.map(({ text }) => text.trim()).join(' '))
      .join('\n\n'),
    card: { ...draft.card, rows: draft.card.rows.map((row) => ({ ...row })) },
    source_line: draft.source,
  };
}
