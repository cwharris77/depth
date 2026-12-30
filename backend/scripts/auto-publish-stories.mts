// Drafts and publishes the story for each named game, printing one JSON result per line. The other
// scripts' output goes to stderr, so stdout holds results only.
//
//   npm run story:auto -- [--write] <game_id>...
//
// STORY_WRITER and STORY_CHECKER pick the models. Without `--write` nothing is published. Writing
// needs SUPABASE_URL and SUPABASE_SECRET_KEY.

import { spawn } from 'node:child_process';
import { readdir, readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { publishGame, type Deps, type SavedDraft } from '@/lib/story-pilot/auto';
import { latestPacket, type Packet } from '@/lib/story-pilot/packet';

const root = process.env.STORY_PILOT_DIR ?? path.join(homedir(), '.local/share/depth/story-pilot');
const backend = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const json = async <T,>(file: string) => JSON.parse(await readFile(file, 'utf8')) as T;

const deps: Deps = {
  env: process.env,
  run: (script, args, env) =>
    new Promise((resolve, reject) => {
      const child = spawn('npm', ['run', '--silent', script, '--', ...args], {
        cwd: backend,
        env: env as NodeJS.ProcessEnv,
        stdio: ['ignore', process.stderr, process.stderr],
      });
      child.on('error', reject);
      child.on('close', (code) =>
        code === 0 ? resolve() : reject(new Error(`${script} exited with ${code}`))
      );
    }),
  packetDigest: async (gameId) => {
    const folder = path.join(root, gameId);
    const packets = await Promise.all(
      (await readdir(folder)).map((digest) =>
        json<Packet>(path.join(folder, digest, 'packet.json'))
      )
    );
    const latest = latestPacket(packets);
    if (!latest) throw new Error(`no packet for ${gameId}`);
    return latest.digest;
  },
  drafts: async (gameId) => {
    const folder = path.join(root, 'drafts', gameId);
    const names = await readdir(folder).catch((error: NodeJS.ErrnoException) => {
      if (error.code === 'ENOENT') return [];
      throw error;
    });
    return Promise.all(
      names.map(async (name) => {
        const file = path.join(folder, name);
        return { ...(await json<Omit<SavedDraft, 'file'>>(file)), file };
      })
    );
  },
};

const args = process.argv.slice(2);
const write = args.includes('--write');
const gameIds = args.filter((arg) => arg !== '--write');
if (gameIds.length === 0) throw new Error('pass at least one game_id');

const options = {
  writer: process.env.STORY_WRITER ?? 'claude:claude-opus-5-5',
  checker: process.env.STORY_CHECKER ?? 'codex:gpt-6.1-sol',
  write,
};
for (const gameId of gameIds) {
  console.log(JSON.stringify(await publishGame(gameId, options, deps)));
}
