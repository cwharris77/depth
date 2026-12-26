// Guards the Vikings helmet decal's two-color paint order and shell-specific color mapping. The
// same path geometry is shared across every helmet, so a mapping regression affects every kit.
import { describe, expect, it } from 'vitest';
import { VIKINGS_PARTS } from '../vikings';

describe('Vikings helmet parts', () => {
  it('paints the horn before the crescent on every shell', () => {
    for (const helmet of Object.values(VIKINGS_PARTS.helmets)) {
      const decal = helmet.layers.filter((layer) => layer.id.startsWith('vikings-decal-'));
      expect(decal.map((layer) => layer.id)).toEqual([
        'vikings-decal-horn',
        'vikings-decal-horn-fill',
        'vikings-decal-crescent',
      ]);
      for (const layer of helmet.layers) expect(layer).not.toHaveProperty('fillRule');
    }
  });

  it('keeps gold on the purple shell and uses the white horn with a purple edge on Winter Warrior', () => {
    expect(
      VIKINGS_PARTS.helmets.purple.layers.map((layer) =>
        layer.kind === 'fill' ? layer.fill : undefined
      )
    ).toEqual(['white', 'white', 'gold']);
    expect(
      VIKINGS_PARTS.helmets.white.layers.map((layer) =>
        layer.kind === 'fill' ? layer.fill : undefined
      )
    ).toEqual(['purple', 'white', 'metallicGray']);
  });

  it('uses a helmet-specific purple for Rivalries while retaining the cloth color', () => {
    const helmet = VIKINGS_PARTS.helmets['rivalries-2026'];
    expect(helmet.base).toBe('rivalriesHelmetPurple');
    expect(VIKINGS_PARTS.jerseys['rivalries-2026'].base).toBe('purpleDynasty');
    expect(VIKINGS_PARTS.pants['rivalries-2026'].base).toBe('purpleDynasty');
  });

  it('paints the Rivalries horn in ivory edged in gold over its centre stripe', () => {
    const layers = VIKINGS_PARTS.helmets['rivalries-2026'].layers;
    const firstDecal = layers.findIndex((layer) => layer.id.startsWith('vikings-decal-'));
    expect(
      layers.slice(0, firstDecal).every((l) => l.id.startsWith('vikings-rivalries-crown-'))
    ).toBe(true);
    expect(
      layers.slice(firstDecal).map((layer) => (layer.kind === 'fill' ? layer.fill : undefined))
    ).toEqual(['metallicGold', 'ivory', 'metallicGold']);
  });
});
