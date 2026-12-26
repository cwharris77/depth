import { describe, expect, it } from 'vitest';
import type { TeamColors } from '@/lib/types';
import { resolveUniformModel } from '@/lib/uniforms/model';
import type {
  ColorRef,
  TeamUniformDefinition,
  UniformStyleOverride,
} from '@/lib/uniforms/teams/core/types';
import { getAllTeamUniformDefinitions, getTeamUniformDefinition } from '@/lib/uniforms/teams';

// Definition integrity protects the renderer from malformed team-authored SVG data while keeping
// semantic colors resolved from each selected kit at runtime.

const SEMANTIC_COLORS = new Set<ColorRef>(['primary', 'secondary', 'accent', 'readable-on-body']);
const HEX_COLOR = /^#[0-9A-Fa-f]{6}$/;
const PATTERN_REF = /^pattern:[A-Za-z0-9_-]+$/;
// This mirrors the current curated Seahawks home palette. Keeping wolf grey as the third token
// protects the shoulder band from accidentally resolving to action green.
const SEAHAWKS_COLORS: TeamColors = {
  primary: '#002244',
  secondary: '#69BE28',
  accent: '#A5ACAF',
  uiAccent: '#69BE28',
  onAccent: '#0a0e1a',
};

const EAGLES_KELLY_COLORS: TeamColors = {
  primary: '#046A38',
  secondary: '#A5ACAF',
  accent: '#FFFFFF',
  uiAccent: '#046A38',
  onAccent: '#0a0e1a',
};

function expectValidColor(color: ColorRef) {
  expect(SEMANTIC_COLORS.has(color) || HEX_COLOR.test(color) || PATTERN_REF.test(color)).toBe(true);
}

function validateOverride(name: string, override: UniformStyleOverride) {
  it(`${name} uses valid colors, strokes, and paired layers`, () => {
    for (const color of [
      override.helmetColor,
      override.jerseyColor,
      override.pantsColor,
      override.cleatsColor,
    ]) {
      if (color) expectValidColor(color);
    }

    if (override.number) {
      if (override.number.fill) expectValidColor(override.number.fill);
      if (override.number.outline) expectValidColor(override.number.outline);
      if (override.number.outlineWidth !== undefined) {
        // 0 is an unoutlined numeral (the jersey spec's `outlineWeight: 'none'`).
        expect(override.number.outlineWidth).toBeGreaterThanOrEqual(0);
      }
    }

    const layers = override.layers ?? [];
    expect(new Set(layers.map((layer) => layer.id)).size).toBe(layers.length);

    for (const layer of layers) {
      if (layer.kind === 'fill') expectValidColor(layer.fill);
      else {
        expectValidColor(layer.stroke);
        expect(layer.strokeWidth).toBeGreaterThan(0);
      }
    }

    const rightSleeves = new Set(
      layers
        .filter((layer) => layer.surface === 'sleeve-right')
        .map((layer) => layer.id.replace(/-right$/, ''))
    );
    for (const layer of layers.filter((layer) => layer.surface === 'sleeve-left')) {
      expect(rightSleeves.has(layer.id.replace(/-left$/, ''))).toBe(true);
    }
  });
}

describe('team uniform definitions', () => {
  it('looks up registered definitions and degrades unknown teams', () => {
    expect(getTeamUniformDefinition('bengals')?.teamId).toBe('bengals');
    expect(getTeamUniformDefinition('bills')?.teamId).toBe('bills');
    expect(getTeamUniformDefinition('seahawks')?.teamId).toBe('seahawks');
    expect(getTeamUniformDefinition('unknown')).toBeUndefined();
  });

  it.each(['constructor', '__proto__', 'toString'])(
    'does not resolve the inherited %s property as a team definition',
    (teamId) => {
      expect(getTeamUniformDefinition(teamId)).toBeUndefined();
    }
  );

  it('resolves the Seahawks navy home construction with pants branding', () => {
    const definition = getTeamUniformDefinition('seahawks');
    const home = definition?.kits.home;
    const layerIds = home?.layers?.map((layer) => layer.id);

    // Team construction layers remain present; the pant stripe stops at the hem.
    expect(
      layerIds?.filter(
        (id) => id.startsWith('seahawks-') && !id.includes('-nfl-shield-') && !id.endsWith('-nike')
      )
    ).toEqual(
      expect.arrayContaining([
        'seahawks-helmet-center-stripe',
        // Grey wing paints under the keyline; it was missing from the pre-2026-09-03 decal.
        'seahawks-helmet-hawk-grey',
        'seahawks-helmet-hawk',
        'seahawks-helmet-hawk-eye',
        'seahawks-jersey-navy-shoulder-number-left',
        'seahawks-jersey-navy-shoulder-number-right',
        'seahawks-jersey-navy-shoulder-band-left',
        'seahawks-jersey-navy-shoulder-band-right',
        'seahawks-jersey-navy-shoulder-cap-left',
        'seahawks-jersey-navy-shoulder-cap-right',
        'seahawks-neck-opening',
        'seahawks-collar-band',
        'seahawks-collar-feathers-left',
        'seahawks-collar-feathers-right',
        'seahawks-neck-tab-border',
        'seahawks-neck-tab',
        'seahawks-neck-twelve',
        'seahawks-jersey-navy-shoulder-wordmark-right',
        'seahawks-pants-navy-stripe-0-left',
        'seahawks-pants-navy-stripe-0-right',
      ])
    );
    expect(layerIds?.some((id) => id.startsWith('generic-'))).toBe(false);
    expect(home?.layers?.find((layer) => layer.id === 'seahawks-pants-navy-nike')).toMatchObject({
      fill: '#69BE28',
      surface: 'pants',
    });
    expect(
      home?.layers?.find((layer) => layer.id === 'seahawks-pants-navy-nfl-shield-1')
    ).toMatchObject({ fill: '#05366B', surface: 'pants' });

    const model = resolveUniformModel(definition, 'home', SEAHAWKS_COLORS);
    expect(model).toMatchObject({
      helmetColor: '#002244',
      jerseyColor: '#24293C',
      pantsColor: '#24293C',
    });
    // Wolf grey must survive as a literal on the shoulder band and numeral.
    for (const layerId of [
      'seahawks-jersey-navy-shoulder-number-left',
      'seahawks-jersey-navy-shoulder-band-left',
      'seahawks-jersey-navy-shoulder-band-right',
    ]) {
      expect(model.layers.find((layer) => layer.id === layerId)).toMatchObject({ fill: '#A5ACAF' });
    }
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-jersey-navy-shoulder-cap-left')
    ).toMatchObject({
      fill: '#69BE28',
    });
    expect(model.number).toMatchObject({
      fill: 'pattern:seahawks-feathers-grey',
      outline: '#69BE28',
    });
    expect(model.patterns['seahawks-feathers-grey'].shapes[0].fill).toBe('#A5ACAF');
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-jersey-navy-shoulder-wordmark-right')
    ).toMatchObject({ fill: '#24293C' });
    for (const displacedLayerId of [
      'generic-helmet-stripe',
      'generic-sleeve-yoke-left',
      'generic-sleeve-yoke-right',
      'generic-sleeve-stripe-left',
      'generic-sleeve-stripe-right',
    ]) {
      expect(model.layers.some((layer) => layer.id === displacedLayerId)).toBe(false);
    }
  });

  it('keeps the Steelers crown stripe and helmet mark in source paint order', () => {
    const definition = getTeamUniformDefinition('steelers');
    const layerIds = definition?.kits.home.layers
      ?.filter((layer) => layer.surface === 'helmet')
      .map((layer) => layer.id);

    expect(layerIds).toEqual([
      'steelers-helmet-crown',
      'steelers-decal-disc',
      'steelers-decal-ring',
      'steelers-decal-gold',
      'steelers-decal-red',
      'steelers-decal-blue',
      'steelers-decal-separator',
      'steelers-decal-wordmark',
    ]);
  });

  it('mirrors the home construction on the Seahawks away kit in navy', () => {
    const definition = getTeamUniformDefinition('seahawks');
    const model = resolveUniformModel(definition, 'away', {
      ...SEAHAWKS_COLORS,
      primary: '#FFFFFF',
      secondary: '#002244',
      accent: '#69BE28',
    });

    // Away wears the same shoulder construction as home with navy in wolf grey's place: band and
    // sleeve cap are both navy, separated by a strip of the white body.
    expect(model.helmetColor).toBe('#002244');
    expect(model.number).toMatchObject({
      fill: 'pattern:seahawks-feathers-navy',
      outline: '#69BE28',
    });
    expect(model.patterns['seahawks-feathers-navy'].shapes[0].fill).toBe('#002244');
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-jersey-white-shoulder-band-left')
    ).toMatchObject({
      fill: '#002244',
    });
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-jersey-white-shoulder-cap-left')
    ).toMatchObject({
      fill: '#002244',
    });
    expect(model.layers.find((layer) => layer.id === 'seahawks-collar-band')).toMatchObject({
      fill: '#FFFFFF',
    });
    expect(model.layers.some((layer) => layer.id === 'generic-collar')).toBe(false);
    // The generic pair is replaced by Seattle's feathered seam stripe.
    for (const droppedLayerId of ['generic-pants-stripe-left', 'generic-pants-stripe-right']) {
      expect(model.layers.some((layer) => layer.id === droppedLayerId)).toBe(false);
    }
  });

  it.each([
    ['home', 'navy', '#69BE28', '#24293C'],
    ['away', 'white', '#002244', '#FFFFFF'],
  ])(
    'gives Seahawks %s twelve feathers per collar side and a contrasting wordmark',
    (kit, jersey, feathers, wordmark) => {
      const model = resolveUniformModel(getTeamUniformDefinition('seahawks'), kit, SEAHAWKS_COLORS);
      for (const side of ['left', 'right']) {
        const layer = model.layers.find((layer) => layer.id === `seahawks-collar-feathers-${side}`);
        expect(layer).toMatchObject({ kind: 'fill', fill: feathers, surface: 'collar' });
        expect(layer?.d.match(/M/g)).toHaveLength(12);
      }
      expect(
        model.layers.find(
          (layer) => layer.id === `seahawks-jersey-${jersey}-shoulder-wordmark-right`
        )
      ).toMatchObject({ kind: 'fill', fill: wordmark });
      expect(model.layers.filter((layer) => layer.id.includes('shoulder-wordmark'))).toHaveLength(
        1
      );
      expect(model.layers.find((layer) => layer.id === 'seahawks-neck-tab-border')).toMatchObject({
        fill: '#69BE28',
      });
      expect(model.layers.find((layer) => layer.id === 'seahawks-neck-tab')).toMatchObject({
        fill: '#002244',
      });
      expect(model.layers.find((layer) => layer.id === 'seahawks-neck-twelve')).toMatchObject({
        fill: '#A5ACAF',
      });
    }
  );

  it('gives the throwback a silver shell, the original hawk, and royal socks', () => {
    const definition = getTeamUniformDefinition('seahawks');
    const model = resolveUniformModel(definition, '1976-throwback', {
      ...SEAHAWKS_COLORS,
      primary: '#0248B3',
      secondary: '#0E8329',
      accent: '#A7B0BA',
    });

    expect(model).toMatchObject({
      helmetColor: '#A7B0BA',
      jerseyColor: '#0248B3',
      pantsColor: '#DBDDDF',
      facemaskColor: '#0248B3',
    });
    // That era used an entirely different mark, so the modern hawk must not leak onto it.
    expect(model.layers.some((layer) => layer.id.startsWith('seahawks-helmet-hawk'))).toBe(false);
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-throwback-hawk-royal')
    ).toMatchObject({ surface: 'helmet', fill: '#0248B3' });
    expect(model.layers.find((layer) => layer.id === 'seahawks-throwback-sock-left')).toMatchObject(
      {
        surface: 'leg-left',
        fill: '#0248B3',
      }
    );
    expect(model.layers.some((layer) => layer.id.startsWith('generic-'))).toBe(false);
  });

  it('dresses the Color Rush in lime with the navy band and a hem-length navy pant stripe', () => {
    const definition = getTeamUniformDefinition('seahawks');
    const model = resolveUniformModel(definition, 'color-rush', {
      ...SEAHAWKS_COLORS,
      primary: '#B6FF3E',
      secondary: '#002244',
      accent: '#FFFFFF',
    });

    expect(model).toMatchObject({
      helmetColor: '#002244',
      jerseyColor: '#B6FF3E',
      pantsColor: '#B6FF3E',
    });
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-jersey-action-green-shoulder-band-left')
    ).toMatchObject({
      fill: '#002244',
    });
    expect(
      model.layers.find(
        (layer) => layer.id === 'seahawks-jersey-action-green-shoulder-wordmark-right'
      )
    ).toMatchObject({
      fill: '#FFFFFF',
    });
    expect(
      model.layers.find((layer) => layer.id === 'seahawks-pants-action-green-stripe-0-left')
    ).toMatchObject({ surface: 'leg-left', fill: '#002244' });
    // The generic stripe runs into the socks, which stay lime on this kit.
    expect(model.layers.some((layer) => layer.id.startsWith('generic-pants-stripe'))).toBe(false);
  });

  it('keeps original and modern Eagles Kelly Green collars distinct', () => {
    const definition = getTeamUniformDefinition('eagles');
    const original = resolveUniformModel(definition, 'kelly-green-original', EAGLES_KELLY_COLORS);
    const modern = resolveUniformModel(definition, 'kelly-green-modern', EAGLES_KELLY_COLORS);

    const collarPaths = (model: typeof original) =>
      model.layers
        .filter((layer) => layer.surface === 'collar')
        .map((layer) => layer.d)
        .join('|');
    expect(collarPaths(original)).not.toBe('');
    expect(collarPaths(original)).not.toBe(collarPaths(modern));
  });

  const definitions = Object.values(getAllTeamUniformDefinitions()).filter(
    (definition): definition is TeamUniformDefinition => definition !== undefined
  );

  it('uses unique team IDs', () => {
    const teamIds = definitions.map((definition) => definition.teamId);
    expect(new Set(teamIds).size).toBe(teamIds.length);
  });

  for (const definition of definitions) {
    it(`${definition.teamId} uses non-empty kit keys`, () => {
      for (const kitKey of Object.keys(definition.kits)) expect(kitKey.trim()).not.toBe('');
    });

    if (definition.defaults) validateOverride(`${definition.teamId} defaults`, definition.defaults);
    for (const [kitKey, override] of Object.entries(definition.kits)) {
      validateOverride(`${definition.teamId} ${kitKey}`, override);
    }
  }
});
