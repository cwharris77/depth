import { describe, expect, it } from 'vitest';
import {
  bumperLetteringTransform,
  frontSleeveInset,
  shoulderNumberTransform,
  sleeveMarkTransform,
  wrapSleevesOntoFront,
} from './front-wrap';

const front = '<svg><defs><clipPath id="x-jersey"></clipPath></defs></svg>';

describe('wrapSleevesOntoFront', () => {
  it('compresses art near the sleeve centreline and opens it toward the chest', () => {
    expect(frontSleeveInset(0)).toBe(0);
    // A mark 48 wide shows as a sliver; a band reaching the panel edge shows about 50 units.
    expect(frontSleeveInset(24)).toBeLessThan(4);
    expect(frontSleeveInset(73)).toBeGreaterThan(45);
    expect(frontSleeveInset(73)).toBeLessThan(52);
  });

  it('mirrors the sleeves on the silhouette edges inside the jersey', () => {
    const svg = wrapSleevesOntoFront(front, (view) => `<path id="${view}"/>`);
    expect(svg).toContain('<g transform="translate(30 0)"><g id="front-sleeve-right">');
    expect(svg).toContain('<g transform="translate(558 0) scale(-1 1)"><g id="front-sleeve-left">');
    expect(svg).toContain('clip-path="url(#x-jersey)"');
  });

  it('rejects a figure without jersey geometry', () => {
    expect(() => wrapSleevesOntoFront('<svg></svg>', () => '')).toThrow('front jersey geometry');
  });
});

describe('mark placement', () => {
  it('scales a sleeve mark uniformly and only mirrors it when flipped', () => {
    expect(sleeveMarkTransform([0, 0, 40, 20], 490, 80)).toContain('scale(4 4)');
    expect(sleeveMarkTransform([0, 0, 40, 20], 490, 80, 'flipped')).toContain('scale(-4 4)');
  });

  it('flattens shoulder numbers without narrowing them', () => {
    expect(shoulderNumberTransform([0, 0, 96, 210])).toContain('scale(0.5 0.1)');
  });

  it('keeps bumper lettering within the visible strip', () => {
    expect(bumperLetteringTransform([0, 0, 20, 18])).toContain('scale(0.5)');
    expect(bumperLetteringTransform([0, 0, 88, 9])).toContain('scale(0.5)');
  });
});
