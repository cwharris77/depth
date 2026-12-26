// Publishes the committed uniform art, artifact manifest and email logo to the bucket that
// serves them. Keys mirror the paths under `backend/public/`, so an art URL keeps its path on
// whichever host serves it.

import { readdir, readFile } from 'node:fs/promises';
import { extname, join, relative, sep } from 'node:path';
import { sha256Hex, type StatFileTarget } from '../stat-files/publish';

/** Directories under `backend/public/` that are served from the bucket. */
export const ART_DIRS = ['uniforms', 'email'];

/** key → sha256 of the last uploaded body. It only holds hashes of public files. */
export const ART_INDEX_KEY = '_build/art-publish-index.json';

const CONTENT_TYPES: Record<string, string> = {
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

// The same file name is rewritten when art is corrected, so it can't be immutable.
const CACHE_CONTROL = 'public, max-age=3600';

const isManifest = (key: string) => key.endsWith('/manifest.json');

/** Every key to publish, with manifests last so none names art not yet uploaded. */
export async function listArtKeys(publicDir: string): Promise<string[]> {
  const keys: string[] = [];
  for (const dir of ART_DIRS) {
    const entries = await readdir(join(publicDir, dir), { recursive: true, withFileTypes: true });
    for (const entry of entries) {
      if (!entry.isFile() || entry.name.startsWith('.')) continue;
      const path = relative(publicDir, join(entry.parentPath, entry.name));
      keys.push(path.split(sep).join('/'));
    }
  }
  return keys.sort((a, b) => Number(isManifest(a)) - Number(isManifest(b)) || a.localeCompare(b));
}

async function loadIndex(target: StatFileTarget): Promise<Record<string, string>> {
  const raw = await target.get(ART_INDEX_KEY);
  if (!raw) return {};
  try {
    return JSON.parse(Buffer.from(raw).toString('utf8')) as Record<string, string>;
  } catch {
    // An unreadable index only costs a full re-upload.
    return {};
  }
}

/**
 * Uploads the files that changed since the last publish. Nothing is ever deleted: installed
 * app builds and sent emails can still ask for an older file.
 */
export async function publishArt(
  target: StatFileTarget,
  publicDir: string
): Promise<{ uploaded: number; skipped: number }> {
  const keys = await listArtKeys(publicDir);
  const unknown = keys.filter((key) => !CONTENT_TYPES[extname(key)]);
  if (unknown.length > 0) throw new Error(`no content type for: ${unknown.join(', ')}`);

  const index = await loadIndex(target);
  const changed: { key: string; body: Uint8Array; hash: string }[] = [];
  for (const key of keys) {
    const body = await readFile(join(publicDir, key));
    const hash = sha256Hex(body);
    if (index[key] !== hash) changed.push({ key, body, hash });
  }

  const saveIndex = () =>
    target.put(ART_INDEX_KEY, Buffer.from(`${JSON.stringify(index, null, 2)}\n`), {
      contentType: CONTENT_TYPES['.json'],
      cacheControl: 'no-store',
    });

  // Forget the old hashes before overwriting anything. A run that dies partway would otherwise
  // leave them in place, and reverting the file would then look already published.
  if (changed.some(({ key }) => key in index)) {
    for (const { key } of changed) delete index[key];
    await saveIndex();
  }
  for (const { key, body, hash } of changed) {
    await target.put(key, body, {
      contentType: CONTENT_TYPES[extname(key)],
      cacheControl: CACHE_CONTROL,
    });
    index[key] = hash;
  }
  await saveIndex();
  return { uploaded: changed.length, skipped: keys.length - changed.length };
}
