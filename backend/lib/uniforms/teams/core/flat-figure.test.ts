import { describe, expect, it } from 'vitest';
import { renderFlatSideSVG, renderUniformThumbSVG } from '../../art';
import { UNIFORMS } from '../../data';
import { combinationKitKey } from './catalog';
import { getTeamUniformDefinition } from '../index';
import { getTeamCatalog } from '../catalogs';
import { FLAT_ROW_IDS, flatKitFor } from '../flat-kits';

const rows = UNIFORMS.filter((row) => FLAT_ROW_IDS.includes(row.id));

function constructions(row: (typeof rows)[number]) {
  const design = getTeamCatalog(row.teamId)?.designs.find((entry) => entry.id === row.id);
  if (!design) throw new Error(`Missing ${row.id}`);
  return design.combinations.map((combination, index) =>
    index === 0 ? row.constructionKey : combinationKitKey(design, combination)
  );
}

describe('flat figure', () => {
  it('covers every listed row', () => {
    expect(rows.map((row) => row.id).sort()).toEqual([...FLAT_ROW_IDS].sort());
  });

  for (const row of rows) {
    const definition = getTeamUniformDefinition(row.teamId);
    if (!definition) throw new Error(`Missing ${row.teamId}`);

    for (const key of constructions(row)) {
      it(`${row.id} ${key}: draws all views without unresolved paints`, () => {
        const views = [
          renderUniformThumbSVG(row.colors, row.id, definition, 'full', key),
          renderFlatSideSVG('left', row.colors, row.id, definition, key),
          renderFlatSideSVG('right', row.colors, row.id, definition, key),
        ];
        for (const svg of views) {
          expect(svg).not.toMatch(/undefined|NaN/);
          for (const [, id] of svg.matchAll(/url\(#([^)]+)\)/g))
            expect(svg).toContain(`id="${id}"`);
        }
      });
    }

    it(`${row.id}: puts the swoosh on the left hip and the shield on the right`, () => {
      const key = row.constructionKey;
      const legs = (view: 'left' | 'right') =>
        renderFlatSideSVG(view, row.colors, row.id, definition, key).split('id="flat-leg"')[1];
      const nike = flatKitFor(row.id, key)?.pantsNike;
      const hip = (svg: string) => svg.split('id="flat-torso"')[0];
      expect(hip(legs('left'))).toContain(`fill="${nike}"`);
      expect(hip(legs('left'))).not.toContain('translate(-294 -474)');
      expect(hip(legs('right'))).toContain('translate(-294 -474)');
    });
  }

  it('shows collar lettering only on the empty jersey', () => {
    const lettered = rows.filter((row) => flatKitFor(row.id)?.collarLettering);
    expect(lettered.map((row) => row.slug).sort()).toEqual(['away-2026', 'home-2026']);
    for (const row of lettered) {
      const lettering = flatKitFor(row.id)?.collarLettering ?? '';
      expect(renderUniformThumbSVG(row.colors, row.id)).toContain(lettering);
      expect(renderUniformThumbSVG(row.colors, row.id, undefined, 'full')).not.toContain(lettering);
    }
  });

  it('rejects a combination the catalog does not list', () => {
    expect(() => flatKitFor(rows[0].id, 'home--missing')).toThrow('No flat');
  });

  it('leaves other teams on the mannequin', () => {
    expect(flatKitFor('bills-home-2011', 'home')).toBeUndefined();
  });
});
