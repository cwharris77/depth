// Publishes story files that passed their checks to `postgame_stories`. Each argument is one file, so
// nothing is published that was not named. Prints the rows unless `--write` is passed.
//
//   npm run story:publish -- [--write] <draft.json>...
//
// Writing needs SUPABASE_URL and SUPABASE_SECRET_KEY, read from .env.local if present.

import { readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { createClient } from '@supabase/supabase-js';
import dotenv from 'dotenv';

import type { Database } from '@/lib/database.types';
import type { Packet } from '@/lib/story-pilot/packet';
import { storyRow, type StoryDraft } from '@/lib/story-pilot/publish';
import { getSupabaseSecretKey, getSupabaseUrl } from '@/lib/utils/env';

dotenv.config({ path: '.env.local' });

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const json = async <T,>(file: string) => JSON.parse(await readFile(file, 'utf8')) as T;

const args = process.argv.slice(2);
const write = args.includes('--write');
const files = args.filter((arg) => arg !== '--write');
if (files.length === 0) throw new Error('pass at least one draft file');

const rows = [];
for (const file of files) {
  const draft = await json<StoryDraft>(file);
  // Drafts are saved under a folder named for their game, packets under the digest inside it.
  const gameId = path.basename(path.dirname(path.resolve(file)));
  const packet = await json<Packet>(path.join(root, gameId, draft.digest, 'packet.json'));
  rows.push(storyRow(draft, packet));
}

if (write) {
  const client = createClient<Database>(getSupabaseUrl(), getSupabaseSecretKey());
  const { error } = await client.from('postgame_stories').upsert(rows, { onConflict: 'game_id' });
  if (error) throw new Error(error.message);
  const { data, error: readError } = await client
    .from('postgame_stories')
    .select('game_id, headline, body')
    .in(
      'game_id',
      rows.map((row) => row.game_id)
    );
  if (readError) throw new Error(readError.message);
  for (const row of rows) {
    const found = data.find((entry) => entry.game_id === row.game_id);
    if (found?.headline !== row.headline || found.body !== row.body) {
      throw new Error(`${row.game_id} was not saved`);
    }
  }
  console.log(`published ${rows.length}`);
} else {
  console.log(JSON.stringify(rows, null, 2));
  console.log(`${rows.length} to publish; nothing written without --write`);
}
