// Live fetches of nflverse source files.

import { gunzipSync } from 'node:zlib';

export async function getText(url: string, attempts = 3): Promise<string> {
  let lastError: unknown;
  for (let i = 0; i < attempts; i++) {
    try {
      const res = await fetch(url);
      if (!res.ok) throw new Error(`${res.status} ${url}`);
      const buffer = Buffer.from(await res.arrayBuffer());
      return url.endsWith('.gz') ? gunzipSync(buffer).toString('utf8') : buffer.toString('utf8');
    } catch (error) {
      lastError = error;
      const message = (error as Error).message;
      // Only a 404 is a source-coverage decision; anything else is a genuine blip worth
      // retrying (a 404 will not become a 200 on retry).
      if (/^404\b/.test(message)) throw error;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 500 * (i + 1)));
    }
  }
  throw lastError;
}

const releaseUpdatedAtByTag = new Map<string, string | undefined>();

/** The release's `updated_at`, for the archive meta. Best effort: a miss omits it. */
export async function releaseUpdatedAt(url: string): Promise<string | undefined> {
  const tag = /\/releases\/download\/([^/]+)\//.exec(url)?.[1];
  if (!tag) return undefined;
  if (releaseUpdatedAtByTag.has(tag)) return releaseUpdatedAtByTag.get(tag);
  let updated: string | undefined;
  try {
    const token = process.env.GITHUB_TOKEN;
    const res = await fetch(
      `https://api.github.com/repos/nflverse/nflverse-data/releases/tags/${tag}`,
      { headers: token ? { authorization: `Bearer ${token}` } : {} }
    );
    if (res.ok) updated = ((await res.json()) as { updated_at?: string }).updated_at;
  } catch {
    // The archive is still valid without the release timestamp.
  }
  releaseUpdatedAtByTag.set(tag, updated);
  return updated;
}
