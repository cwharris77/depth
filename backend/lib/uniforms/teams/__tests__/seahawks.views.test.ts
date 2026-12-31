import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import manifest from '../../../../public/uniforms/views/manifest.json';
import { SEAHAWKS_CATALOG } from '../seahawks/catalog';
import { seahawksViews } from '../seahawks/views/art';

describe('Seattle three-view archive', () => {
  it('has a distinct left, front and right WebP for every catalog pairing', () => {
    const entries = manifest.entries.filter((row) => row.catalogId.startsWith('seahawks-'));
    const expected = SEAHAWKS_CATALOG.designs.flatMap((design) =>
      design.combinations.map((combo) => design.id + '--' + combo.key)
    );
    expect(entries.map((row) => row.catalogId + '--' + row.key).sort()).toEqual(expected.sort());
    const hashes = new Set<string>();
    for (const { catalogId, key, views } of entries) {
      for (const angle of ['left', 'front', 'right'] as const) {
        const name = `${catalogId}--${key}-${angle}.webp`;
        expect(views[angle].path.endsWith('/' + name)).toBe(true);
        const bytes = readFileSync(
          new URL('../../../../public/uniforms/views/' + name, import.meta.url)
        );
        expect(createHash('sha256').update(bytes).digest('hex')).toEqual(views[angle].sha256);
        hashes.add(views[angle].sha256);
      }
    }
    expect(hashes.size).toBe(expected.length * 3);
  });
  it('rejects missing geometry instead of publishing partial figures', () => {
    const art = seahawksViews('home');
    expect(() => art.front('')).toThrow('Missing front jersey geometry');
    expect(() => art.side('right', SEAHAWKS_CATALOG.designs[0].combinations[0], '<svg/>')).toThrow(
      'Missing Seahawks profile geometry'
    );
  });
});
