import { describe, expect, it } from 'vitest';
import { renderFlatSideSVG, renderUniformThumbSVG } from '../../art';
import { UNIFORMS } from '../../data';
import { combinationKitKey } from './catalog';
import { flatFront, flatJersey, flatProfileReadable, flatSide, type FlatKit } from './flat-figure';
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

function falconsKit() {
  const kit = flatKitFor('falcons-home-2020');
  if (!kit) throw new Error('Missing flat Falcons test kit');
  return kit;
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

  it('places front layers and keeps inside lettering on the empty jersey', () => {
    const base = falconsKit();
    const kit: FlatKit = {
      ...base,
      collar: {
        innerPath: 'M236 383Q294 455 352 383',
        frontArt: '<g id="collar-trim"/>',
      },
      collarLettering: '<g id="inside-lettering"/>',
      pantsFront: '<g id="hip-art"/>',
      sockFront: '<g id="sock-bands"/>',
      helmet: {
        ...base.helmet,
        shell: '#08111F',
        frontArt: '<g id="helmet-stripe"/>',
      },
      jerseyShield: false,
      pantsShield: false,
      pantsNike: undefined,
    };
    const front = flatFront(kit);
    const jersey = flatJersey(kit);
    expect(front).toContain('clip-path="url(#flat-front-shell)"><g id="helmet-stripe"/>');
    expect(front.indexOf('id="helmet-stripe"')).toBeLessThan(front.indexOf('fill="#F6F7F8"'));
    expect(front).toContain('id="hip-art"');
    expect(front.match(/clip-path="url\(#flat-sock\)"><g id="sock-bands"/g)).toHaveLength(2);
    expect(front.match(/id="flat-sock"/g)).toHaveLength(1);
    expect(front).not.toContain('translate(384 868)');
    expect(front).not.toContain('translate(-294 -474)');
    for (const svg of [front, jersey]) {
      expect(svg).toContain('M236 383Q294 455 352 383');
      expect(svg).toContain('id="collar-trim"');
    }
    expect(front).not.toContain('id="inside-lettering"');
    expect(jersey).toContain('id="inside-lettering"');
  });

  it('chooses sleeve art and helmet decals by wearer side and permits empty overrides', () => {
    const base = falconsKit();
    const row = UNIFORMS.find(({ id }) => id === 'bills-home-2011');
    if (!row) throw new Error('Missing Bills test row');
    const mannequin = renderUniformThumbSVG(
      row.colors,
      row.id,
      getTeamUniformDefinition(row.teamId),
      'full',
      row.constructionKey
    );
    const inherited = 'data-layer-id="bills-helmet-buffalo"';
    expect(mannequin).toContain(inherited);
    expect(flatSide(base, 'right', mannequin)).toContain(inherited);
    const kit: FlatKit = {
      ...base,
      profiles: {
        left: {
          sleeveFront: '<g id="left-wrap"/>',
          sleeveArt: flatProfileReadable('left', 260, '<g id="left-number"/>'),
          shoulderSide: '',
        },
        right: { sleeveFront: '<g id="right-wrap"/>', sleeveArt: '<g id="right-patch"/>' },
      },
      helmet: { ...base.helmet, sideArt: { left: '<g id="left-decal"/>', right: '' } },
    };
    const front = flatFront(kit);
    const left = flatSide(kit, 'left', mannequin);
    const right = flatSide(kit, 'right', mannequin);
    expect(front.split('id="front-sleeve-right"')[1].split('id="front-sleeve-left"')[0]).toContain(
      'id="right-wrap"'
    );
    expect(front.split('id="front-sleeve-left"')[1]).toContain('id="left-wrap"');
    expect(left).toContain('translate(520 0) scale(-1 1)"><g id="left-number"/>');
    expect(left).toContain('id="left-decal"');
    expect(left).toContain('mask="url(#flat-side-decal)"><g id="left-decal"/>');
    expect(left).not.toContain('id="right-patch"');
    expect(left).not.toContain(base.shoulderSide);
    expect(right).toContain('id="right-patch"');
    expect(right).not.toContain('id="left-decal"');
    expect(right).not.toContain('id="flat-side-decal"');
    for (const svg of [left, right]) {
      expect(svg).toContain('data-helmet-art="base"');
      expect(svg).not.toContain(inherited);
    }
  });
});
