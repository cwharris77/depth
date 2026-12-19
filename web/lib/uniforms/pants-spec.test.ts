import { describe, expect, it } from 'vitest';
import { expandPants, expandSocks } from '@/lib/uniforms/teams/core/pants-spec';
import { compileParts, type PartLayer } from '@/lib/uniforms/teams/core/parts';
import { placed } from '@/lib/uniforms/teams/core/marks';
import {
  SEAHAWKS_PANTS_EDGE_BAND_LEFT,
  SEAHAWKS_PANTS_EDGE_BAND_RIGHT,
} from '@/lib/uniforms/teams/seahawks/marks/paths';

describe('expandPants', () => {
  it('is a plain body with no stripes', () => {
    expect(expandPants('t', { body: 'navy' })).toEqual({ base: 'navy', layers: [] });
  });

  it('follows the leg edge exactly like the hand-drawn edge band', () => {
    const part = expandPants('t', {
      body: 'green',
      stripes: { position: 'leg-edge', bands: [{ color: 'navy', size: 'l' }], gap: 'none' },
    });
    expect(part.layers.map((l) => [l.id, l.surface, l.d])).toEqual([
      ['t-stripe-0-left', 'leg-left', SEAHAWKS_PANTS_EDGE_BAND_LEFT],
      ['t-stripe-0-right', 'leg-right', SEAHAWKS_PANTS_EDGE_BAND_RIGHT],
    ]);
  });

  it('paints under-marks before the stripes and over-marks after them, copied as written', () => {
    const art = (id: string): PartLayer => ({
      id,
      surface: 'leg-left',
      d: 'M100,1197 H240 V1460 H100 Z',
      clip: true,
      kind: 'fill',
      fill: 'white',
    });
    const stripes = {
      position: 'leg-edge' as const,
      bands: [{ color: 'navy', size: 'l' as const }],
      gap: 'none' as const,
    };
    const under = art('under');
    const part = expandPants('t', {
      body: 'green',
      stripes,
      marks: [
        { paint: 'over', mark: placed([art('over')]) },
        { paint: 'under', mark: placed([under]) },
      ],
    });
    const plain = expandPants('t', { body: 'green', stripes }).layers.map((l) => l.id);
    expect(part.layers.map((l) => l.id)).toEqual(['under', ...plain, 'over']);
    expect(part.layers[0]).toEqual(under);
    expect(part.layers[0]).not.toBe(under);
  });

  it('spaces a stack a hairline apart', () => {
    const part = expandPants('t', {
      body: 'gold',
      stripes: {
        position: 'center',
        bands: [
          { color: 'green', size: 's' },
          { color: 'white', size: 's' },
        ],
        gap: 'hairline',
      },
    });
    // M x0,WAIST H x1 ...: the second band starts 2 units past the first band's far edge.
    const xs = (i: number) => (part.layers[i].d.match(/-?\d+(\.\d+)?/g) ?? []).map(Number);
    expect(xs(2)[0] - xs(0)[2]).toBe(2);
  });

  it('centres a straight stack on the seam line and stops it at the hem', () => {
    const part = expandPants('t', {
      body: 'navy',
      stripes: { position: 'center', bands: [{ color: 'white', size: 'm' }], gap: 'none' },
    });
    expect(part.layers.map((l) => l.d)).toEqual([
      'M118,807 H134 V1196 H118 Z',
      'M454,807 H470 V1196 H454 Z',
    ]);
  });

  it('stacks bands from the outer edge inward with gaps and edge piping', () => {
    const part = expandPants('t', {
      body: 'navy',
      stripes: {
        position: 'center',
        bands: [
          { color: 'orange', size: 's' },
          { color: 'white', size: 's' },
        ],
        gap: 'narrow',
        edge: 'black',
      },
    });
    // widths: 2 + 8 + 2 = 12 per band, 4 gap → 28 total, starting at 126 - 14 = 112.
    expect(part.layers.filter((l) => l.surface === 'leg-left').map((l) => [l.id, l.d])).toEqual([
      ['t-stripe-0-edge-left', 'M112,807 H124 V1196 H112 Z'],
      ['t-stripe-0-left', 'M114,807 H122 V1196 H114 Z'],
      ['t-stripe-1-edge-left', 'M128,807 H140 V1196 H128 Z'],
      ['t-stripe-1-left', 'M130,807 H138 V1196 H130 Z'],
    ]);
    expect(part.layers.filter((l) => l.surface === 'leg-right').map((l) => [l.id, l.d])).toEqual([
      ['t-stripe-0-edge-right', 'M464,807 H476 V1196 H464 Z'],
      ['t-stripe-0-right', 'M466,807 H474 V1196 H466 Z'],
      ['t-stripe-1-edge-right', 'M448,807 H460 V1196 H448 Z'],
      ['t-stripe-1-right', 'M450,807 H458 V1196 H450 Z'],
    ]);
  });

  it('pipes only the band that names its own edge', () => {
    const part = expandPants('t', {
      body: 'white',
      stripes: {
        position: 'center',
        bands: [
          { color: 'black', size: 's' },
          { color: 'teal', size: 'm', edge: 'gold' },
          { color: 'black', size: 's' },
        ],
        gap: 'none',
      },
    });
    // widths: 8 + (2 + 16 + 2) + 8 = 36 total, starting at 126 - 18 = 108.
    expect(
      part.layers
        .filter((l) => l.surface === 'leg-left')
        .map((l) => [l.id, l.kind === 'fill' ? l.fill : l.stroke, l.d])
    ).toEqual([
      ['t-stripe-0-left', 'black', 'M108,807 H116 V1196 H108 Z'],
      ['t-stripe-1-edge-left', 'gold', 'M116,807 H136 V1196 H116 Z'],
      ['t-stripe-1-left', 'teal', 'M118,807 H134 V1196 H118 Z'],
      ['t-stripe-2-left', 'black', 'M136,807 H144 V1196 H136 Z'],
    ]);
  });

  it('never draws a leg-edge stripe below the hem', () => {
    const part = expandPants('t', {
      body: 'navy',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'white', size: 'm' },
          { color: 'orange', size: 'l' },
        ],
        gap: 'broad',
        edge: 'black',
      },
    });
    for (const layer of part.layers) {
      const pairs = [...layer.d.matchAll(/(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g)];
      expect(Math.max(...pairs.map((m) => Number(m[2])))).toBeLessThanOrEqual(1196);
    }
  });
});

describe('expandSocks', () => {
  it('is a solid colour with no stripes', () => {
    expect(expandSocks('t', { color: 'white' })).toEqual({ base: 'white', layers: [] });
  });

  it('ends the sock colour mid-calf and raises the hoops when a foot colour is set', () => {
    const stripes = { bands: [{ color: 'orange', size: 'm' as const }], gap: 'none' as const };
    const plain = expandSocks('t', { color: 'navy', stripes });
    const footed = expandSocks('t', { color: 'navy', foot: 'white', stripes });
    expect(footed.base).toBe('navy');
    expect(footed.layers.slice(0, 2)).toMatchObject([
      { id: 't-foot-left', surface: 'sock-left', fill: 'white' },
      { id: 't-foot-right', surface: 'sock-right', fill: 'white' },
    ]);
    expect(footed.layers).toHaveLength(plain.layers.length + 2);
    expect(footed.layers[2].d).not.toBe(plain.layers[0].d);
  });

  it('draws calf hoops on both socks from the top down', () => {
    const part = expandSocks('t', {
      color: 'navy',
      stripes: {
        bands: [
          { color: 'white', size: 's' },
          { color: 'orange', size: 'm' },
        ],
        gap: 'narrow',
      },
    });
    expect(part.layers.map((l) => [l.id, l.surface, l.d])).toEqual([
      ['t-hoop-0-left', 'sock-left', 'M100,1300 H240 V1308 H100 Z'],
      ['t-hoop-0-right', 'sock-right', 'M348,1300 H488 V1308 H348 Z'],
      ['t-hoop-1-left', 'sock-left', 'M100,1312 H240 V1328 H100 Z'],
      ['t-hoop-1-right', 'sock-right', 'M348,1312 H488 V1328 H348 Z'],
    ]);
  });

  it('compiles into a kit through the socks part', () => {
    const kit = compileParts({
      teamId: 'test',
      palette: { navy: '#001122', white: '#FFFFFF' },
      helmets: { h: { base: 'navy', layers: [] } },
      jerseys: {
        j: {
          base: 'white',
          layers: [],
          number: { fill: 'navy', outline: 'white', outlineWidth: 26 },
        },
      },
      pants: { p: expandPants('test-p', { body: 'white' }) },
      socks: { s: expandSocks('test-s', { color: 'navy' }) },
      kits: { home: { helmet: 'h', jersey: 'j', pants: 'p', socks: 's' } },
    }).kits.home;
    expect(kit.pantsColor).toBe('#FFFFFF');
    expect(kit.socksColor).toBe('#001122');
  });
});
