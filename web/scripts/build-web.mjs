import { execFileSync, spawnSync } from 'node:child_process';
import console from 'node:console';
import process from 'node:process';
import { fileURLToPath, pathToFileURL, URL } from 'node:url';

const webRoot = fileURLToPath(new URL('../', import.meta.url));
const startHint = 'Run scripts/start-local-supabase.sh from this worktree.';

export async function localBuildEnvironment(env, stack, fetchTable = globalThis.fetch) {
  const { API_URL: apiUrl, PUBLISHABLE_KEY: key } = stack.env ?? {};
  if (!apiUrl || !key) throw new Error(`Missing worktree Supabase connection. ${startHint}`);

  const origin = new URL(apiUrl);
  await Promise.all(
    ['teams', 'uniforms'].map(async (table) => {
      const url = new URL(`/rest/v1/${table}?select=id&limit=1`, origin);
      const response = await fetchTable(url, {
        headers: { apikey: key },
        redirect: 'error',
        signal: globalThis.AbortSignal.timeout(5000),
      }).catch(() => {
        throw new Error(`Cannot reach Supabase ${table} at ${origin.host}. ${startHint}`);
      });
      if (!response.ok) {
        throw new Error(
          `Supabase ${table} is unreadable at ${origin.host} (HTTP ${response.status}).`
        );
      }

      const rows = await response.json().catch(() => null);
      if (!Array.isArray(rows) || rows.length === 0) {
        throw new Error(`Supabase ${table} returned no rows at ${origin.host}.`);
      }
    })
  );

  return {
    ...env,
    SUPABASE_URL: apiUrl,
    SUPABASE_PUBLISHABLE_KEY: key,
    NEXT_PUBLIC_SUPABASE_URL: apiUrl,
    NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: key,
  };
}

async function build() {
  let env = process.env;
  if (env.VERCEL !== '1' && env.CI !== 'true') {
    let stack;
    try {
      const status = execFileSync(
        'supabase',
        ['--workdir', webRoot, 'status', '--output-format', 'json'],
        { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 10000 }
      );
      stack = JSON.parse(status);
    } catch {
      throw new Error(`Could not locate this worktree's Supabase stack. ${startHint}`);
    }
    env = await localBuildEnvironment(env, stack);
    console.log(`Worktree Supabase ${new URL(env.SUPABASE_URL).host}: teams and uniforms readable`);
  }

  const result = spawnSync('next', ['build', ...process.argv.slice(2)], {
    cwd: webRoot,
    env,
    stdio: 'inherit',
  });
  if (result.error) throw result.error;
  process.exitCode = result.status ?? 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    await build();
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
