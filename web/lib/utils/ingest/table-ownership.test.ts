import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { TABLE_OWNERS } from './table-ownership';

const ROOT = join(__dirname, '../../..');

// A write is a `.from('table')` chain ending in a mutation, or the chunked upsert helper.
const WRITES = [
  /\.from\('([a-z_]+)'\)\s*\.(?:upsert|insert|update|delete)\(/g,
  /upsertChunked\('([a-z_]+)'/g,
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
      [...code.matchAll(pattern)].map((match) => ({ file, table: match[1] }))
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
