import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { TABLE_OWNERS } from './table-ownership';

const ROOT = join(__dirname, '../../..');

// Database functions the scripts call, by the tables each writes.
const RPC_TABLES: Record<string, string[]> = {
  commit_team_event_snapshot: ['team_events', 'team_starter_state', 'team_event_snapshot_state'],
  replace_depth_chart: ['depth_chart_entries'],
};

// A write is a `.from('table')` chain ending in a mutation, the chunked upsert helper, or a
// database function. An unlisted function is reported by its own name.
const WRITES = [
  /\.from\('([a-z_]+)'\)\s*\.(?:upsert|insert|update|delete)\(/g,
  /upsertChunked\('([a-z_]+)'/g,
  /\.rpc\('([a-z_]+)'/g,
];

function sources(directory: string): string[] {
  return readdirSync(join(ROOT, directory), { recursive: true, encoding: 'utf8' })
    .filter((file) => /\.m?ts$/.test(file) && !/\.test\.ts$/.test(file))
    .map((file) => `${directory}/${file}`);
}

function writes(): { file: string; table: string }[] {
  return [...sources('scripts'), ...sources('lib')].flatMap((file) => {
    const code = readFileSync(join(ROOT, file), 'utf8').replace(/^\s*\/\/.*$/gm, '');
    return WRITES.flatMap((pattern) =>
      [...code.matchAll(pattern)].flatMap(([, name]) =>
        (RPC_TABLES[name] ?? [name]).map((table) => ({ file, table }))
      )
    );
  });
}

describe('table ownership', () => {
  it('lets only a listed writer write each table', () => {
    const unowned = writes()
      .filter(({ file, table }) => !TABLE_OWNERS[table]?.writers.includes(file))
      .map(({ file, table }) => `${file} writes ${table}`);
    expect([...new Set(unowned)]).toEqual([]);
  });

  it('lists no writer that does not write', () => {
    const found = new Set(writes().map(({ file, table }) => `${file} writes ${table}`));
    const stale = Object.entries(TABLE_OWNERS).flatMap(([table, { writers }]) =>
      writers.map((file) => `${file} writes ${table}`).filter((entry) => !found.has(entry))
    );
    expect(stale).toEqual([]);
  });
});
