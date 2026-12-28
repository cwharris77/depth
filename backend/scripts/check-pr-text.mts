import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { findPersonalInfo } from '../lib/public-comments';

// Checks PR_TITLE, PR_BODY and the messages of commits in BASE_REF..HEAD_SHA. Squash merges
// copy commit messages onto main, so they are as public as the description.
const { PR_TITLE = '', PR_BODY = '', BASE_REF, HEAD_SHA, OWNER_NAME = '' } = process.env;

if (!OWNER_NAME) console.warn('::warning::OWNER_NAME is empty; checking home folder paths only.');

const commits =
  BASE_REF && HEAD_SHA
    ? execFileSync('git', ['log', '--format=%B', `${BASE_REF}..${HEAD_SHA}`], { encoding: 'utf8' })
    : '';
const commitText = commits
  .split('\n')
  .map((line) => (/^(co-authored-by|signed-off-by):/i.test(line) ? '' : line))
  .join('\n');

// The seeded rosters supply the player names that may share the owner's first name.
const playerNames = ['seed.sql', 'seed-roster-history.sql'].flatMap((file) => {
  const sql = fs.readFileSync(
    fileURLToPath(new URL(`../supabase/${file}`, import.meta.url)),
    'utf8'
  );
  return [...sql.matchAll(/'((?:[^'\n]|''){3,40})'/g)]
    .map((match) => match[1].replaceAll("''", "'"))
    .filter((name) => /^\S+( \S+)+$/.test(name));
});

const findings = Object.entries({
  title: PR_TITLE,
  description: PR_BODY,
  'commit messages': commitText,
}).flatMap(([source, text]) =>
  findPersonalInfo(text, OWNER_NAME, playerNames).map(
    ({ line, pattern }) => `${source}, line ${line}: ${pattern}`
  )
);

if (findings.length > 0) {
  console.error('Personal information found in public pull request text:');
  for (const finding of findings) console.error(`- ${finding}`);
  console.error('Say "the maintainer" for a person and use repo-relative paths.');
  process.exit(1);
}

console.log('Pull request text check passed.');
