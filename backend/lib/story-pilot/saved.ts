// The record kept for each written story, and what the next story is told about earlier ones.

import type { LongStory, RecentStory } from './long-story';
import type { Card } from './story';
import type { Round } from './write-long';

export interface SavedStory {
  gameId: string;
  digest: string;
  savedAt: string;
  /** The writer of the final round. */
  model: string;
  checker: string;
  options: Record<string, number>;
  system: string;
  checkerSystem: string;
  prompt: string;
  rounds: Round[];
  card: Card;
  source: string;
  story: LongStory | null;
  problems: string[];
}

const RECENT_SHOWN = 8;

/** The newest stories that passed their checks, oldest first. */
export const recentStories = (saved: SavedStory[]): RecentStory[] =>
  saved
    .filter(({ story, problems }) => story && !problems.length)
    .sort((a, b) => a.savedAt.localeCompare(b.savedAt))
    .slice(-RECENT_SHOWN)
    .flatMap(({ story }) =>
      story
        ? [
            {
              headline: story.headline,
              angle: story.angle,
              opening: story.paragraphs[0].sentences[0].text,
            },
          ]
        : []
    );
