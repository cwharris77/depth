import { describe, expect, it } from 'vitest';
import { createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import sharp from 'sharp';
import UniformFigure from '@/components/UniformFigure';
import { renderFlatSideSVG, renderUniformThumbSVG } from '../../art';
import { UNIFORMS } from '../../data';
import { combinationKitKey } from './catalog';
import {
  flatFront,
  flatJersey,
  flatProfileReadable,
  flatSide,
  flatSwoosh,
  FRONT_SLEEVE,
  frontArmholeX,
  type FlatKit,
} from './flat-figure';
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

async function pixels(svg: string, originX = 20, originY = 45) {
  const { data, info } = await sharp(Buffer.from(svg)).ensureAlpha().raw().toBuffer({
    resolveWithObject: true,
  });
  return (x: number, y: number) => {
    const offset = ((y - originY) * info.width + x - originX) * 4;
    return Array.from(data.subarray(offset, offset + 4));
  };
}

function billsMannequin() {
  const row = UNIFORMS.find(({ id }) => id === 'bills-home-2011');
  if (!row) throw new Error('Missing Bills test row');
  return renderToStaticMarkup(
    createElement(UniformFigure, {
      colors: row.colors,
      kitId: row.id,
      definition: getTeamUniformDefinition(row.teamId),
      variant: 'full',
      size: 560,
      constructionKey: row.constructionKey,
    })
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
      const { pantsNike: nike, sideHipMarks } = flatKitFor(row.id, key)!;
      const hip = (svg: string) => svg.split('id="flat-torso"')[0];
      if (sideHipMarks === false) {
        expect(hip(legs('left'))).not.toContain(flatSwoosh(342, 777, 34, nike!));
        expect(hip(legs('right'))).not.toContain('translate(-294 -474)');
        return;
      }
      // Only the kits listed here wear no hip swoosh, so a forgotten swoosh colour still fails.
      if (!nike) expect(['bengals-color-rush-2016', 'eagles-kelly-green-1987']).toContain(row.id);
      if (nike) expect(hip(legs('left'))).toContain(flatSwoosh(342, 777, 34, nike));
      expect(hip(legs('left'))).not.toContain('translate(-294 -474)');
      // A uniform older than the league shield wears none.
      if (flatKitFor(row.id, key)!.pantsShield === false)
        expect(hip(legs('right'))).not.toContain('translate(-294 -474)');
      else expect(hip(legs('right'))).toContain('translate(-294 -474)');
    });
  }

  it('shows collar lettering only on the empty jersey', () => {
    const lettered = rows.filter((row) => flatKitFor(row.id)?.collarLettering);
    expect(lettered.map((row) => row.slug)).toEqual(
      expect.arrayContaining(['away-2026', 'home-2026'])
    );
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
    expect(flatKitFor('jets-home-2024', 'home')).toBeUndefined();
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
    expect(
      front.match(/clip-path="url\(#flat-sock\)"><g transform="[^"]+"><g id="sock-bands"/g)
    ).toHaveLength(2);
    expect(front.match(/id="flat-sock"/g)).toHaveLength(1);
    expect(front).not.toContain('translate(390 822)');
    expect(front).not.toContain('translate(-294 -474)');
    for (const svg of [front, jersey]) {
      expect(svg).toContain('M236 383Q294 455 352 383');
      expect(svg).toContain('id="collar-trim"');
    }
    expect(front).not.toContain('id="inside-lettering"');
    expect(jersey).toContain('id="inside-lettering"');
  });

  it('keeps chest art out of both profiles', () => {
    const kit: FlatKit = { ...falconsKit(), chest: '<g id="chest-number"/>' };
    expect(flatFront(kit)).toContain('id="chest-number"');
    for (const view of ['left', 'right'] as const)
      expect(flatSide(kit, view, billsMannequin())).not.toContain('id="chest-number"');
  });

  it('chooses sleeve art and helmet decals by wearer side and permits empty overrides', () => {
    const base = falconsKit();
    const mannequin = billsMannequin();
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
    expect(left).toMatch(
      /mask="url\(#flat-side-decal\)">(?:<ellipse [^>]+\/>)+<g id="left-decal"\/>/
    );
    expect(left.indexOf('id="left-decal"')).toBeGreaterThan(left.indexOf('M159,50C140,72'));
    expect(left).not.toContain('id="right-patch"');
    expect(left).not.toContain(base.shoulderSide);
    expect(right).toContain('id="right-patch"');
    expect(right).not.toContain('id="left-decal"');
    expect(right).toContain('mask="url(#flat-side-decal)"><ellipse');
    for (const svg of [left, right]) {
      expect(svg).toContain('data-helmet-art="base"');
      expect(svg).not.toContain(inherited);
    }
  });

  it('faces both shoulder numerals toward the collar without reflecting either glyph', async () => {
    // Three points identify the top and the two sides of a glyph before it is placed.
    const numeral =
      '<circle cx="259" cy="616.5" r="14" fill="#FF1900"/>' +
      '<circle cx="329" cy="616.5" r="14" fill="#00ED39"/>' +
      '<circle cx="294" cy="550" r="14" fill="#09D7FF"/>';
    const kit = {
      ...falconsKit(),
      shoulderNumeral: numeral,
      jerseyEdge: 'none',
      profiles: { left: { shoulderNumeral: numeral.replace('#FF1900', '#FE5800') } },
    };
    // The shoulder line hides part of each numeral, so orientation is read with the clip and the edge line lifted.
    const unclipped = (svg: string) => svg.replaceAll('clip-path="url(#flat-jersey)"', '');
    const figure = await pixels(unclipped(flatFront(kit)));
    const dot = (from: number, matches: (rgba: number[]) => boolean) => {
      const hits: [number, number][] = [];
      for (let y = 322; y < 348; y++)
        for (let x = from; x < from + 60; x++) if (matches(figure(x, y))) hits.push([x, y]);
      expect(hits.length).toBeGreaterThan(0);
      return [0, 1].map((axis) => hits.reduce((sum, hit) => sum + hit[axis], 0) / hits.length);
    };
    const red = ([r, g, b]: number[]) => r > 200 && g < 130 && b < 90;
    const green = ([r, g, b]: number[]) => g > 190 && r < 90 && b < 130;
    const cyan = ([r, g, b]: number[]) => b > 220 && g > 180 && r < 90;
    // Tops point at the collar, so a printed glyph's sides swap ends from one shoulder to the other.
    expect(dot(120, red)[1]).toBeLessThan(dot(120, green)[1]);
    expect(dot(120, cyan)[0]).toBeGreaterThan(dot(120, red)[0] + 15);
    expect(dot(408, red)[1]).toBeGreaterThan(dot(408, green)[1]);
    expect(dot(408, cyan)[0]).toBeLessThan(dot(408, red)[0] - 15);
    // The empty jersey is lit over its numerals, which tints the same paints.
    const empty = await pixels(unclipped(flatJersey(kit)), 20, 372);
    expect(empty(141, 387)).toEqual([255, 25, 0, 255]);
    expect(empty(142, 394)).toEqual([6, 237, 62, 255]);
    expect(empty(166, 388)).toEqual([9, 215, 255, 255]);
    expect(empty(446, 394)).toEqual([254, 93, 7, 255]);
    expect(empty(447, 387)).toEqual([0, 237, 57, 255]);
    expect(empty(422, 388)).toEqual([9, 215, 255, 255]);
  });

  it('cuts off part of each shoulder numeral at the shoulder line', async () => {
    const kit = {
      ...falconsKit(),
      shoulderNumeral: '<path d="M224 520H364V713H224Z" fill="#FF00FF"/>',
    };
    const magenta = async (svg: string) => {
      const data = await sharp(Buffer.from(svg)).ensureAlpha().raw().toBuffer();
      let count = 0;
      for (let i = 0; i < data.length; i += 4)
        if (data[i] > 200 && data[i + 1] < 80 && data[i + 2] > 200) count++;
      return count;
    };
    for (const draw of [flatFront, flatJersey]) {
      const svg = draw(kit);
      const whole = await magenta(svg.replaceAll('clip-path="url(#flat-jersey)"', ''));
      const shown = await magenta(svg);
      expect(shown).toBeGreaterThan(whole * 0.1);
      expect(shown).toBeLessThan(whole * 0.7);
    }
  });

  it('moves the front armhole seam only when a kit supplies one', () => {
    const kit = falconsKit();
    const seam = FRONT_SLEEVE.match(/L(88,401C[^V]+)V/)?.[1];
    const moved = 'M104 380C109 398 111 412 111 426';
    for (const draw of [flatFront, flatJersey]) {
      expect(draw(kit)).toContain(`d="M${seam}" fill="none"`);
      const changed = draw({ ...kit, armholeSeam: moved });
      expect(changed).toContain(`d="${moved}" fill="none"`);
      expect(changed).not.toContain(`d="M${seam}" fill="none"`);
    }
  });

  it('finds the default armhole seam at a height', () => {
    expect(frontArmholeX(401)).toBeCloseTo(88, 0);
    expect(frontArmholeX(546)).toBeCloseTo(121, 0);
    // Halfway along the curve.
    expect(frontArmholeX(470.9)).toBeCloseTo(90.6, 0);
  });

  it('stops full-width sleeve bands at both curved seams at three heights', async () => {
    const base = falconsKit();
    const kit = {
      ...base,
      sleeveFront: [432, 475, 519]
        .map((y) => `<rect x="275" y="${y - 47}" width="90" height="5" fill="#00ED39"/>`)
        .join(''),
    };
    const read = await pixels(flatFront(kit));
    const unstriped = await pixels(flatFront({ ...base, sleeveFront: '' }));
    for (const [y, sleeveX, chestX] of [
      [376, 75, 92],
      [412, 82, 98],
      [450, 96, 108],
    ]) {
      for (const x of [sleeveX, 587 - sleeveX]) {
        const [r, g, b] = read(x, y);
        expect(g - Math.max(r, b)).toBeGreaterThan(80);
      }
      for (const x of [chestX, 587 - chestX]) expect(read(x, y)).toEqual(unstriped(x, y));
    }
  });

  it('puts asymmetric front yokes below the collar and numbers at the profile height', async () => {
    const kit: FlatKit = {
      ...falconsKit(),
      jerseyShield: false,
      jerseyFront:
        '<path d="M100 380H294V520H100Z" fill="#FF6000"/><path d="M294 380H488V520H294Z" fill="#2299FF"/>',
      jerseyPanel: '<path d="M120 330H420V475H120Z" fill="#FF6000"/>',
      profiles: { left: { jerseyPanel: '<path d="M120 330H420V475H120Z" fill="#2299FF"/>' } },
      collar: { frontArt: '<rect x="280" y="451" width="28" height="8" fill="#00ED39"/>' },
      chest: '<rect x="280" y="510" width="28" height="30" fill="#FEFEFE"/>',
    };
    const mannequin = billsMannequin();
    const left = await pixels(flatSide(kit, 'left', mannequin), 0, 0);
    const right = await pixels(flatSide(kit, 'right', mannequin), 0, 0);
    const orange = [225, 91, 12, 255];
    const blue = [33, 138, 230, 255];
    const empty = await pixels(flatJersey(kit), 20, 372);
    expect(empty(156, 518)).toEqual(orange);
    expect(empty(430, 518)).toEqual(blue);
    expect(empty(294, 455)).toEqual([13, 235, 67, 255]);
    expect(empty(294, 515)).toEqual([254, 254, 254, 255]);
    expect(empty(156, 522)[0]).toBeLessThan(100);
    expect(empty(430, 522)[2]).toBeLessThan(100);
    const isOrange = ([r, , b]: number[]) => r > 180 && b < 120;
    const isBlue = ([r, , b]: number[]) => b > 180 && r < 120;
    const front = await pixels(flatFront(kit));
    expect(isOrange(front(156, 446))).toBe(true);
    expect(isBlue(front(430, 446))).toBe(true);
    expect(front(156, 455)[0]).toBeLessThan(100);
    expect(front(430, 455)[2]).toBeLessThan(100);
    expect(front(294, 395)[1]).toBeGreaterThan(200);
    expect(Math.min(...front(294, 485))).toBeGreaterThan(240);
    expect(isOrange(right(375, 411))).toBe(true);
    expect(right(375, 424)[0]).toBeLessThan(100);
    expect(isBlue(left(183, 411))).toBe(true);
    expect(left(183, 424)[2]).toBeLessThan(100);
  });

  it.each([
    ['white shell and gold cage', '#F7F6F3', '#D9AB37', '#C2C2BB'],
    ['gold shell and green cage', '#D9AB37', '#18382B', '#B98C29'],
    ['dark shell and white cage', '#191C22', '#F7F6F3', '#474A52'],
  ])('has an independent outline for a %s', (_name, shell, facemask, outline) => {
    const base = falconsKit();
    const kit: FlatKit = { ...base, helmet: { ...base.helmet, shell, facemask, outline } };
    const front = flatFront(kit);
    expect(front).toContain(`fill="none" stroke="${outline}" stroke-width="4"`);
    expect(front).toContain(`<g fill="none" stroke="${facemask}">`);
    const mannequin = billsMannequin();
    for (const view of ['left', 'right'] as const) {
      expect(flatSide(kit, view, mannequin)).toContain(`<feFlood flood-color="${outline}"/>`);
    }
  });

  it('aligns the helmet crowns and puts the calf behind the shin in both profiles', async () => {
    const kit = falconsKit();
    const front = await pixels(flatFront(kit), 0, 0);
    const crown = (read: typeof front) =>
      Array.from({ length: 100 }, (_, y) => y).find((y) =>
        Array.from({ length: 560 }, (_, x) => read(x, y)[3]).some((alpha) => alpha >= 128)
      );
    expect(crown(front)).toBe(56);
    for (const view of ['left', 'right'] as const) {
      const side = await pixels(flatSide(kit, view, billsMannequin()), 0, 0);
      expect(crown(side)).toBe(crown(front));
      const x = view === 'left' ? 346 : 212;
      expect(side(x, 1250)[3]).toBe(255);
      expect(side(x, 1360)[3]).toBe(0);
    }
  });

  it('keeps shell art from interrupting the crown outline', async () => {
    const base = falconsKit();
    const read = await pixels(
      flatFront({
        ...base,
        helmet: {
          ...base.helmet,
          shell: '#FFFFFF',
          outline: '#929DA8',
          frontArt: '<path d="M240 0H320V60H240Z" fill="#C60C30"/>',
        },
      })
    );
    expect(read(294, 102)).toEqual([146, 157, 168, 255]);
    expect(read(294, 108)).toEqual([198, 12, 48, 255]);
  });

  it.each([
    ['white pants and dark socks', '#FFFFFF', '#25252A'],
    ['dark pants and white socks', '#25252A', '#FFFFFF'],
  ])('closes the cuff without pants-colored protrusions with %s', async (_name, pants, socks) => {
    const read = await pixels(flatFront({ ...falconsKit(), pants, socks }));
    const opaque = (x: number, y: number) => read(x, y)[3] === 255;
    const spans = (y: number) => {
      const xs = Array.from({ length: 200 }, (_, i) => 60 + i).filter((x) => opaque(x, y));
      expect(xs).toHaveLength(xs[xs.length - 1] - xs[0] + 1);
      return [xs[0], xs[xs.length - 1]];
    };
    // Both edges of the leg run smoothly from the pants onto the sock.
    for (let y = 1135; y < 1185; y++)
      for (const [side, x] of spans(y + 1).entries())
        expect(Math.abs(x - spans(y)[side])).toBeLessThanOrEqual(2);
    // Below the hem the whole leg is sock.
    const light = ([r, g, b]: number[]) => r + g + b > 384;
    for (let y = 1262; y < 1310; y++) {
      const [outer, inner] = spans(y);
      for (let x = outer + 4; x <= inner - 4; x++)
        expect(light(read(x, y))).toBe(socks === '#FFFFFF');
    }
  });

  it('paints both shoes in the kit cleat colour and leaves them white otherwise', () => {
    const shoes = (svg: string) =>
      [...svg.matchAll(/<path d="M(?:118,1460|233 1415)[^"]*" fill="([^"]+)"/g)].map((m) => m[1]);
    const dark = { ...falconsKit(), cleats: '#101820' };
    expect(shoes(flatFront(falconsKit()))).toEqual(['url(#shoe)', 'url(#shoe)']);
    expect(shoes(flatFront(dark))).toEqual(['#101820', '#101820']);
  });
});
