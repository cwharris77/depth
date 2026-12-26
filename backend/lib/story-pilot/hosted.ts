// Runs hosted models through their signed-in CLIs. Each call starts in an empty directory. API
// credentials are removed from its environment, so it can only use the subscription login. One CLI
// can turn its tools off; the other cannot, so a reply that used one is refused.

import { spawn } from 'node:child_process';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';

export type Run = (
  command: string,
  args: string[],
  options: { input: string; cwd: string; env: NodeJS.ProcessEnv }
) => Promise<{ code: number | null; stdout: string; stderr: string }>;

const TIMEOUT_MS = 5 * 60 * 1000;
const API_VARIABLE = /^(ANTHROPIC_|OPENAI_|CODEX_API_KEY$|CLAUDE_CODE_USE_)/;

const spawnRun: Run = (command, args, { input, cwd, env }) =>
  new Promise((resolve, reject) => {
    const child = spawn(command, args, { cwd, env, timeout: TIMEOUT_MS });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8').on('data', (chunk: string) => (stdout += chunk));
    child.stderr.setEncoding('utf8').on('data', (chunk: string) => (stderr += chunk));
    child.on('error', reject);
    child.on('close', (code) => resolve({ code, stdout, stderr }));
    // A CLI that exits early closes its input; its exit code reports the failure.
    child.stdin.on('error', () => undefined);
    child.stdin.end(input);
  });

const withoutApiKeys = (env: NodeJS.ProcessEnv) =>
  Object.fromEntries(
    Object.entries(env).filter(([name]) => !API_VARIABLE.test(name))
  ) as NodeJS.ProcessEnv;

export const isHosted = (model: string): boolean => /^(claude|codex):/.test(model);

function split(model: string): { cli: 'claude' | 'codex'; id: string } {
  const [cli, id] = model.split(/:(.*)/);
  if ((cli !== 'claude' && cli !== 'codex') || !id) throw new Error(`not a hosted model: ${model}`);
  return { cli, id };
}

/** Throws unless the model's CLI is signed in with a subscription. */
export async function checkSubscription(
  model: string,
  run: Run = spawnRun,
  env: NodeJS.ProcessEnv = process.env
): Promise<void> {
  const { cli } = split(model);
  const args = cli === 'claude' ? ['auth', 'status'] : ['login', 'status'];
  const options = { input: '', cwd: tmpdir(), env: withoutApiKeys(env) };
  const { stdout, stderr } = await run(cli, args, options);
  const signedIn =
    cli === 'claude'
      ? /"authMethod":\s*"claude\.ai"/.test(stdout)
      : /using ChatGPT/.test(stdout + stderr);
  if (!signedIn) throw new Error(`${cli} is not signed in with a subscription`);
}

export async function cliVersion(model: string, run: Run = spawnRun): Promise<string> {
  const options = { input: '', cwd: tmpdir(), env: withoutApiKeys(process.env) };
  return (await run(split(model).cli, ['--version'], options)).stdout.trim();
}

function readClaude(stdout: string): string {
  const reply = JSON.parse(stdout) as {
    is_error?: boolean;
    result?: string;
    structured_output?: unknown;
  };
  if (reply.is_error || !reply.structured_output) {
    throw new Error(`claude gave no structured reply: ${reply.result ?? ''}`);
  }
  return JSON.stringify(reply.structured_output);
}

function readCodex(stdout: string): string {
  let last: string | undefined;
  for (const line of stdout.split('\n').filter(Boolean)) {
    const event = JSON.parse(line) as { type: string; item?: { type: string; text?: string } };
    if (event.type !== 'item.completed' || !event.item) continue;
    const { type, text } = event.item;
    if (type === 'agent_message') last = text;
    // An `error` item is a warning; a failed turn exits with a non-zero code instead.
    else if (type !== 'reasoning' && type !== 'error')
      throw new Error(`codex used a tool: ${type}`);
  }
  if (last === undefined) throw new Error('codex gave no reply');
  JSON.parse(last);
  return last;
}

/** Sends one prompt to `claude:<id>` or `codex:<id>` and returns JSON text matching the schema. */
export async function hostedChat(
  model: string,
  system: string,
  user: string,
  schema: object,
  run: Run = spawnRun,
  env: NodeJS.ProcessEnv = process.env
): Promise<{ content: string; seconds: number }> {
  const { cli, id } = split(model);
  const started = Date.now();
  const cwd = await mkdtemp(path.join(tmpdir(), 'story-'));
  try {
    let args: string[];
    let input = user;
    if (cli === 'claude') {
      args = ['-p', '--safe-mode', '--tools', '', '--strict-mcp-config'];
      args.push('--no-session-persistence', '--output-format', 'json', '--model', id);
      args.push('--system-prompt', system, '--json-schema', JSON.stringify(schema));
    } else {
      const schemaFile = path.join(cwd, 'schema.json');
      await writeFile(schemaFile, JSON.stringify(schema));
      args = ['exec', '--ephemeral', '--ignore-user-config', '--ignore-rules'];
      args.push('--skip-git-repo-check', '-s', 'read-only', '-m', id, '--json');
      // Without the user's config this CLI may default to no reasoning.
      args.push('-c', 'model_reasoning_effort="high"', '--output-schema', schemaFile, '-');
      // This CLI has no system prompt option.
      input = `${system}\n\n${user}`;
    }
    const options = { input, cwd, env: withoutApiKeys(env) };
    const { code, stdout, stderr } = await run(cli, args, options);
    if (code !== 0) throw new Error(`${cli} exited with ${code}: ${stderr || stdout}`);
    const content = cli === 'claude' ? readClaude(stdout) : readCodex(stdout);
    return { content, seconds: (Date.now() - started) / 1000 };
  } finally {
    await rm(cwd, { recursive: true, force: true });
  }
}
