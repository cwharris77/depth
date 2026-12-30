// Removes published stories by game. Lists the matching rows unless `--write` is passed.
//
//   npm run story:unpublish -- [--write] <game_id>...
//
// Needs SUPABASE_URL and SUPABASE_SECRET_KEY, read from .env.local if present.

import { createClient } from '@supabase/supabase-js';
import dotenv from 'dotenv';

import type { Database } from '@/lib/database.types';
import { getSupabaseSecretKey, getSupabaseUrl } from '@/lib/utils/env';

dotenv.config({ path: '.env.local' });

const args = process.argv.slice(2);
const write = args.includes('--write');
const gameIds = args.filter((arg) => arg !== '--write');
if (gameIds.length === 0) throw new Error('pass at least one game_id');

const client = createClient<Database>(getSupabaseUrl(), getSupabaseSecretKey());
const table = () => client.from('postgame_stories');
const { data, error } = write
  ? await table().delete().in('game_id', gameIds).select('game_id, headline')
  : await table().select('game_id, headline').in('game_id', gameIds);
if (error) throw new Error(error.message);

for (const row of data) console.log(`${row.game_id}  ${row.headline}`);
console.log(
  write ? `removed ${data.length}` : `${data.length} to remove; nothing removed without --write`
);
