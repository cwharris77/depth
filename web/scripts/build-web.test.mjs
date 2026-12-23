// @vitest-environment node
import { expect, it, vi } from 'vitest';
import { localBuildEnvironment } from './build-web.mjs';

const stack = {
  env: { API_URL: 'http://127.0.0.1:21640', PUBLISHABLE_KEY: 'sb_publishable_test' },
};
const inherited = {
  SUPABASE_URL: 'http://127.0.0.1:54321',
  SUPABASE_PUBLISHABLE_KEY: 'legacy-key',
  NEXT_PUBLIC_SUPABASE_URL: 'http://127.0.0.1:54321',
  NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: 'legacy-key',
};

function restApi(overrides = {}) {
  return vi.fn(async (url, init) => {
    expect(url.origin).toBe('http://127.0.0.1:21640');
    expect(init.headers.apikey).toBe('sb_publishable_test');
    expect(url.searchParams.get('limit')).toBe('1');
    const table = url.pathname.split('/').at(-1);
    return overrides[table] ?? globalThis.Response.json([{ id: 'row' }]);
  });
}

it('uses the running worktree endpoint and key in every build setting', async () => {
  const fetch = restApi();

  await expect(localBuildEnvironment(inherited, stack, fetch)).resolves.toEqual({
    SUPABASE_URL: 'http://127.0.0.1:21640',
    SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_test',
    NEXT_PUBLIC_SUPABASE_URL: 'http://127.0.0.1:21640',
    NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_test',
  });
  expect(fetch.mock.calls.map(([url]) => url.pathname)).toEqual([
    '/rest/v1/teams',
    '/rest/v1/uniforms',
  ]);
});

it('reports the table and HTTP status if the publishable key cannot read it', async () => {
  const fetch = restApi({ teams: new globalThis.Response(null, { status: 403 }) });
  await expect(localBuildEnvironment(inherited, stack, fetch)).rejects.toThrow(/teams.*HTTP 403/);
});

it('rejects an empty uniforms result before building', async () => {
  const fetch = restApi({ uniforms: globalThis.Response.json([]) });
  await expect(localBuildEnvironment(inherited, stack, fetch)).rejects.toThrow(/uniforms.*no rows/);
});

it('rejects missing worktree credentials instead of using inherited settings', async () => {
  const fetch = restApi();
  await expect(localBuildEnvironment(inherited, { env: {} }, fetch)).rejects.toThrow(
    /start-local-supabase/
  );
  expect(fetch).not.toHaveBeenCalled();
});
