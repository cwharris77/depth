// Takes one finished game from packet to published story by running the story scripts in turn.
// Only a draft with no problems is published.

export interface SavedDraft {
  file: string;
  model: string;
  digest: string;
  output: { headline: string; sentences: { text: string }[] } | null;
  problems: string[];
}

export interface Deps {
  env: Record<string, string | undefined>;
  run(script: string, args: string[], env: Record<string, string | undefined>): Promise<void>;
  /** Digest of the game's newest packet. */
  packetDigest(gameId: string): Promise<string>;
  drafts(gameId: string): Promise<SavedDraft[]>;
}

export interface Options {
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
    await deps.run('story:drafts', [`${writer}=${checker}`, gameId], env);
    const digest = await deps.packetDigest(gameId);
    const draft = (await deps.drafts(gameId)).find(
      (saved) => saved.model === writer && saved.digest === digest
    );
    // The drafting script writes nothing for a game with no rare fact.
    if (!draft) return { gameId, status: 'no-story' };
    if (draft.problems.length || !draft.output) {
      return { gameId, status: 'rejected', reason: draft.problems.join('; ') };
    }
    await deps.run('story:publish', write ? ['--write', draft.file] : [draft.file], deps.env);
    return { gameId, status: write ? 'published' : 'passed', headline: draft.output.headline };
  } catch (error) {
    return { gameId, status: 'failed', reason: (error as Error).message };
  }
}
