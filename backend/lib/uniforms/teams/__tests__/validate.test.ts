import { describe, expect, it } from 'vitest';
import { findUnresolvedConstructions } from '../core/validate';

describe('findUnresolvedConstructions', () => {
  const rows = [
    { id: 'eagles-kelly-green-1987', teamId: 'eagles', constructionKey: 'kelly-green-original' },
    {
      id: 'eagles-kelly-green-modern-2023',
      teamId: 'eagles',
      constructionKey: 'kelly-green-modern',
    },
  ];

  it('passes when every key resolves to a registered kit', () => {
    const kits = { 'kelly-green-original': {}, 'kelly-green-modern': {} };
    expect(findUnresolvedConstructions(rows, () => kits)).toEqual([]);
  });

  it('flags a key with no registered kit, and a team with no definition', () => {
    const unresolved = findUnresolvedConstructions(rows, (teamId) =>
      teamId === 'eagles' ? { 'kelly-green-original': {} } : undefined
    );
    expect(unresolved.map((row) => row.id)).toEqual(['eagles-kelly-green-modern-2023']);
  });
});
