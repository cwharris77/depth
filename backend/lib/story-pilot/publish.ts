// Turns one checked draft and the packet it was written from into a `postgame_stories` row.

import type { Database } from '@/lib/database.types';
import { resolveTeamCode } from '@/lib/nflverse/team-codes';

import { nickname } from './nickname';
import type { Packet } from './packet';
import type { Card } from './story';

export type StoryRow = Database['public']['Tables']['postgame_stories']['Insert'];

export interface StoryDraft {
  digest: string;
  card: Card;
  source: string;
  output: { headline: string; sentences: { text: string }[] } | null;
  problems: string[];
}

function teamId(code: string): string {
  const id = resolveTeamCode(code);
  if (!id) throw new Error(`unknown team ${code}`);
  return id;
}

export function storyRow(draft: StoryDraft, packet: Packet): StoryRow {
  const { gameId, away, home, score } = packet;
  const { output } = draft;
  if (draft.problems.length || !output?.sentences.length) {
    throw new Error(`${gameId}: the draft did not pass its checks`);
  }
  if (draft.digest !== packet.digest) {
    throw new Error(`${gameId}: the draft was written from another packet`);
  }
  if (score[away] === undefined || score[home] === undefined) {
    throw new Error(`${gameId}: the packet has no final score`);
  }
  const winner = score[home] >= score[away] ? home : away;
  const lead = [away, home].find((code) => output.headline.startsWith(nickname(code))) ?? winner;
  return {
    game_id: gameId,
    season: packet.season,
    week: packet.week,
    team_id: teamId(lead),
    away_team_id: teamId(away),
    home_team_id: teamId(home),
    away_score: score[away],
    home_score: score[home],
    headline: output.headline,
    body: output.sentences.map((sentence) => sentence.text).join(' '),
    card: { ...draft.card, rows: draft.card.rows.map((row) => ({ ...row })) },
    source_line: draft.source,
  };
}
