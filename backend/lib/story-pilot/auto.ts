// Takes one finished game from packet to published story by running the story scripts in turn.
// Only a draft with no problems is published.

export interface Draft {
  file: string;
  story: { headline: string } | null;
  problems: string[];
}

export interface Deps {
  env: Record<string, string | undefined>;
  run(script: string, args: string[], env: Record<string, string | undefined>): Promise<void>;
  /** Digest of the game's newest packet. */
  packetDigest(gameId: string): Promise<string>;
  /** The story written from that packet, or null when the game had nothing rare to tell. */
  draft(gameId: string, digest: string): Promise<Draft | null>;
}

export interface Options {
  /** One model, or several separated by commas that are tried in order. */
  writer: string;
  checker: string;
  write: boolean;
}

export interface Result {
  gameId: string;
  /** `passed` is a draft that would have been published with the write flag. */
  status: 'published' | 'passed' | 'no-story' | 'rejected' | 'failed';
  headline?: string;
  reason?: string;
}

export async function publishGame(gameId: string, options: Options, deps: Deps): Promise<Result> {
  const { writer, checker, write } = options;
  // The writer and checker CLIs have no use for the database key, so it is left out of their
  // environment.
  const env = { ...deps.env };
  delete env.SUPABASE_SECRET_KEY;
  try {
    await deps.run('story:packets', [gameId], env);
    await deps.run('story:write', [`${writer}=${checker}`, gameId], env);
    const draft = await deps.draft(gameId, await deps.packetDigest(gameId));
    if (!draft) return { gameId, status: 'no-story' };
    if (draft.problems.length || !draft.story) {
      return { gameId, status: 'rejected', reason: draft.problems.join('; ') };
    }
    await deps.run('story:publish', write ? ['--write', draft.file] : [draft.file], deps.env);
    return { gameId, status: write ? 'published' : 'passed', headline: draft.story.headline };
  } catch (error) {
    return { gameId, status: 'failed', reason: (error as Error).message };
  }
}
