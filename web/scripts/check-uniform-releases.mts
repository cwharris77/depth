// Monitors SportsLogos.net News' NFL category for new uniform unveilings so the
// append-only archive (lib/uniforms/data.ts) doesn't miss one. Run monthly from a machine
// outside CI (SportsLogos.net's Cloudflare WAF blocks GitHub-hosted runners). Never part of
// `next build`.
//
// Fetches the NFL RSS feed, skips any item whose URL is already in the state file, and
// remembers every new item there. Dedupe covers EVERY new item; notification covers only
// the ones lib/sportslogos/classify.ts judges to be actual unveilings — the feed is a
// general NFL-news category, so recording everything keeps the dedupe complete while the
// filter keeps listicles, Madden coverage, headwear drops and leaks out of the
// notification.
//
// Notification appends a dated one-liner per unveiling to an external notes inbox.
//
// Usage: npm run check:uniform-releases
// OBSIDIAN_VAULT_PATH points at the notes working copy; when it is unset the script prints
// what it would have filed and remembers nothing.
// UNIFORM_WATCH_STATE overrides where the seen URLs are kept.

import { mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { parseSportsLogosFeed } from '@/lib/sportslogos/parse';
import { classifyNewsItem } from '@/lib/sportslogos/classify';
import { formatInboxLine, insertUnsortedLines } from '@/lib/sportslogos/inbox';

const NFL_FEED_URL = 'https://news.sportslogos.net/category/nfl/feed/';

// SportsLogos.net is a third-party site -- a fetch can blip like any other network call.
// Retry a few times with backoff rather than failing the whole run (same shape as
// ingest-espn.mts's getJson).
async function getText(url: string, attempts = 3): Promise<string> {
  let lastError: unknown;
  for (let i = 0; i < attempts; i++) {
    try {
      const res = await fetch(url, { signal: AbortSignal.timeout(30_000) });
      if (!res.ok) throw new Error(`${res.status} ${url}`);
      return await res.text();
    } catch (e) {
      lastError = e;
      if (i < attempts - 1) await new Promise((r) => setTimeout(r, 500 * (i + 1)));
    }
  }
  throw lastError;
}

const STATE_PATH =
  process.env.UNIFORM_WATCH_STATE ??
  join(homedir(), '.local/share/depth/uniform-release-watches.json');

// A missing file is a first run. Any other failure must stop the run: treating an
// unreadable file as empty would file every item again.
function readSeen(): string[] {
  try {
    const seen: unknown = JSON.parse(readFileSync(STATE_PATH, 'utf8'));
    if (Array.isArray(seen) && seen.every((url) => typeof url === 'string')) return seen;
    throw new Error(`${STATE_PATH} is not a list of URLs`);
  } catch (e) {
    if ((e as NodeJS.ErrnoException).code === 'ENOENT') return [];
    throw e;
  }
}

async function main() {
  const feedXml = await getText(NFL_FEED_URL);
  const items = parseSportsLogosFeed(feedXml);
  console.log(`Fetched ${items.length} item(s) from ${NFL_FEED_URL}`);

  // A block page served with status 200 parses as no items.
  if (items.length === 0) throw new Error(`no items in ${NFL_FEED_URL}`);

  const seen = readSeen();
  const alreadySeen = new Set(seen);
  const newItems = items.filter((item) => !alreadySeen.has(item.url));

  console.log(`${newItems.length} new item(s) not previously seen`);

  const unveilings: typeof newItems = [];
  for (const item of newItems) {
    const verdict = classifyNewsItem(item.title);
    if (verdict.isUnveiling) {
      unveilings.push(item);
      console.log(`  [unveiling] ${item.title}`);
    } else {
      console.log(`  [skip: ${verdict.reason}] ${item.title}`);
    }
  }
  console.log(`${unveilings.length} of them are uniform unveilings worth filing`);

  // The new state is written beside the old one before anything is filed, so an
  // unwritable state directory fails the run with the inbox untouched. It replaces the old
  // one only after filing, so a failed run finds the same items next time.
  const pendingPath = `${STATE_PATH}.tmp`;
  if (process.env.OBSIDIAN_VAULT_PATH) {
    mkdirSync(dirname(STATE_PATH), { recursive: true });
    const urls = [...seen, ...newItems.map((item) => item.url)];
    writeFileSync(pendingPath, `${JSON.stringify(urls, null, 2)}\n`);
  }

  if (unveilings.length > 0) fileToVaultInbox(unveilings);

  if (process.env.OBSIDIAN_VAULT_PATH) renameSync(pendingPath, STATE_PATH);
}

// Appends one line per unveiling under System/Inbox.md's `## Unsorted` heading. Read →
// insert → write rather than a blind append: the heading is the anchor, and a note whose
// shape has changed underneath us fails the run so the monitor can never corrupt the inbox.
function fileToVaultInbox(unveilings: readonly { title: string; url: string }[]) {
  const lines = unveilings.map((item) => formatInboxLine(item, new Date()));

  const vaultPath = process.env.OBSIDIAN_VAULT_PATH;
  if (!vaultPath) {
    console.log('OBSIDIAN_VAULT_PATH unset — would have filed:');
    for (const line of lines) console.log(`  ${line}`);
    return;
  }

  const inboxPath = join(vaultPath, 'System', 'Inbox.md');
  const updated = insertUnsortedLines(readFileSync(inboxPath, 'utf8'), lines);
  if (updated === null) {
    throw new Error(
      `No "## Unsorted" heading in ${inboxPath}; would have filed:\n${lines.join('\n')}`
    );
  }

  writeFileSync(inboxPath, updated);
  console.log(`Filed ${lines.length} item(s) into ${inboxPath}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
