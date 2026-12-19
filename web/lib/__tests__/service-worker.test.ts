import { readFileSync } from 'node:fs';
import vm from 'node:vm';
import { describe, expect, it } from 'vitest';

const ORIGIN = 'https://depth.test';
const source = readFileSync('public/sw.js', 'utf8');

type Listener = (event: unknown) => void;
type Req = { method: string; url: string; mode: string; destination: string };

function nav(path: string): Req {
  return { method: 'GET', url: ORIGIN + path, mode: 'navigate', destination: 'document' };
}

// Evaluates the real worker script with stubbed worker globals and returns a driver for its
// registered fetch handler.
function loadWorker(opts: { online: boolean; cache?: Record<string, Record<string, Response>> }) {
  const listeners: Record<string, Listener> = {};
  const store = opts.cache ?? {};
  const caches = {
    match: async (request: Req | string, o?: { cacheName?: string }) => {
      const key = typeof request === 'string' ? request : request.url;
      const names = o?.cacheName ? [o.cacheName] : Object.keys(store);
      for (const name of names) if (store[name]?.[key]) return store[name][key];
      return undefined;
    },
    open: async (name: string) => ({
      put: async (req: Req | string, res: Response) => {
        store[name] ??= {};
        store[name][typeof req === 'string' ? req : req.url] = res;
      },
    }),
    keys: async () => Object.keys(store),
    delete: async () => true,
  };
  const fetchStub = async () => {
    if (!opts.online) throw new TypeError('Failed to fetch');
    return new Response('<html>live</html>', { status: 200 });
  };
  const self = {
    location: { origin: ORIGIN },
    registration: { active: null },
    addEventListener: (type: string, fn: Listener) => {
      listeners[type] = fn;
    },
    skipWaiting: () => {},
    clients: { claim: async () => {} },
  };
  vm.runInNewContext(source, { self, caches, fetch: fetchStub, URL, Response, Promise });

  return async (request: Req): Promise<Response | 'passthrough'> => {
    let responded: Promise<Response> | undefined;
    listeners.fetch({
      request,
      respondWith: (p: Promise<Response>) => {
        responded = p;
      },
    });
    return responded ? await responded : 'passthrough';
  };
}

const PRECACHE = 'depth-precache-v5';

describe('service worker offline navigation', () => {
  it('prefers a precached document over the offline fallback', async () => {
    const run = loadWorker({
      online: false,
      cache: { [PRECACHE]: { [`${ORIGIN}/team/sea`]: new Response('<html>cached</html>') } },
    });
    const res = (await run(nav('/team/sea'))) as Response;
    expect(await res.text()).toBe('<html>cached</html>');
  });

  it('finds the precached document ignoring the query string', async () => {
    const run = loadWorker({
      online: false,
      cache: { [PRECACHE]: { [`${ORIGIN}/team/sea`]: new Response('<html>cached</html>') } },
    });
    const res = (await run(nav('/team/sea?tab=stats'))) as Response;
    expect(await res.text()).toBe('<html>cached</html>');
  });

  it('serves an inline offline page when every cache lookup misses', async () => {
    const run = loadWorker({ online: false });
    for (const path of ['/', '/team/sea']) {
      const res = (await run(nav(path))) as Response;
      expect(res.status).toBe(503);
      expect(res.headers.get('Content-Type')).toBe('text/html; charset=utf-8');
      const html = await res.text();
      expect(html).toContain('name="viewport"');
      expect(html).toMatch(/<h1[^>]*>You&#39;re offline<\/h1>|<h1[^>]*>You're offline<\/h1>/);
      expect(html).toContain('Reconnect to load the depth chart, then reload this page.');
      expect(html).not.toMatch(/<script|<link|src=|http-equiv="refresh"/i);
    }
  });

  it('still rejects a non-navigation cache miss while offline', async () => {
    const run = loadWorker({ online: false });
    await expect(
      run({
        method: 'GET',
        url: `${ORIGIN}/_next/static/a.js`,
        mode: 'no-cors',
        destination: 'script',
      })
    ).rejects.toThrow('Failed to fetch');
  });

  it('serves the live response for an online navigation', async () => {
    const run = loadWorker({ online: true });
    const res = (await run(nav('/team/sea'))) as Response;
    expect(res.status).toBe(200);
    expect(await res.text()).toBe('<html>live</html>');
  });
});
