// @vitest-environment node
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import process from 'node:process';
import { fileURLToPath, URL } from 'node:url';
import { afterEach, expect, it } from 'vitest';

const script = fileURLToPath(new URL('./vercel-ignore-build.sh', import.meta.url));
const SKIP = 0;
const BUILD = 1;

let repoDir;

function git(...args) {
  const result = spawnSync('git', args, { cwd: repoDir, encoding: 'utf8' });
  if (result.status !== 0) {
    throw new Error(`git ${args.join(' ')} failed: ${result.stderr}`);
  }
  return result.stdout.trim();
}

function commit(file, contents, message) {
  const target = path.join(repoDir, file);
  mkdirSync(path.dirname(target), { recursive: true });
  writeFileSync(target, contents);
  git('add', file);
  git('commit', '--quiet', '-m', message);
  return git('rev-parse', 'HEAD');
}

// A repo shaped like the real one: the web app under web/, everything else
// outside it. History: initial commit, a web change, then an outside-only
// tip commit.
function makeRepo() {
  repoDir = mkdtempSync(path.join(tmpdir(), 'vercel-ignore-build-'));
  git('init', '--quiet', '-b', 'main');
  git('config', 'user.email', 'test@example.com');
  git('config', 'user.name', 'Test');
  const initial = commit('web/app.txt', 'one\n', 'initial web');
  commit('ios/App.swift', 'one\n', 'initial ios');
  const webChange = commit('web/app.txt', 'two\n', 'web change');
  const tip = commit('ios/App.swift', 'two\n', 'ios only');
  return { initial, webChange, tip };
}

// The ignore command runs inside the Root Directory (web/), so the test does
// too — that is what makes the script's `-- .` pathspec mean the web app.
function runIgnore(previousSha) {
  const env = { ...process.env };
  if (previousSha === undefined) {
    delete env.VERCEL_GIT_PREVIOUS_SHA;
  } else {
    env.VERCEL_GIT_PREVIOUS_SHA = previousSha;
  }
  return spawnSync('bash', [script], {
    cwd: path.join(repoDir, 'web'),
    env,
    encoding: 'utf8',
  });
}

afterEach(() => {
  if (repoDir) rmSync(repoDir, { recursive: true, force: true });
  repoDir = undefined;
});

it('skips when the tip commit touches nothing under web/ and there is no previous deployment', () => {
  makeRepo();
  const result = runIgnore('');
  expect(result.status).toBe(SKIP);
  expect(result.stdout).toContain('skipping build');
});

it('builds when the tip commit changes web/', () => {
  makeRepo();
  commit('web/app.txt', 'three\n', 'web tip');
  const result = runIgnore('');
  expect(result.status).toBe(BUILD);
  expect(result.stdout).toContain('web changed');
});

it('builds when web/ changed in an earlier commit since the previous deployment', () => {
  const { initial } = makeRepo();
  const result = runIgnore(initial);
  expect(result.status).toBe(BUILD);
  expect(result.stdout).toContain('VERCEL_GIT_PREVIOUS_SHA');
});

it('skips when nothing under web/ changed since the previous deployment', () => {
  const { webChange } = makeRepo();
  const result = runIgnore(webChange);
  expect(result.status).toBe(SKIP);
});

it('builds when the previous deployment commit is absent from the clone', () => {
  makeRepo();
  const result = runIgnore('1234567890abcdef1234567890abcdef12345678');
  expect(result.status).toBe(BUILD);
  expect(result.stdout).toContain('not in this clone');
});

it('builds on a redeploy of the same commit', () => {
  const { tip } = makeRepo();
  const result = runIgnore(tip);
  expect(result.status).toBe(BUILD);
  expect(result.stdout).toContain('previous deployment is this commit');
});

it('builds when there is no previous deployment and no parent commit', () => {
  repoDir = mkdtempSync(path.join(tmpdir(), 'vercel-ignore-build-'));
  git('init', '--quiet', '-b', 'main');
  git('config', 'user.email', 'test@example.com');
  git('config', 'user.name', 'Test');
  commit('web/app.txt', 'one\n', 'only commit');
  const result = runIgnore(undefined);
  expect(result.status).toBe(BUILD);
  expect(result.stdout).toContain('no parent commit');
});
