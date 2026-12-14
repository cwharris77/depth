import { placed } from '../../core/marks';
import type { PartLayer } from '../../core/parts';

// Rivalries sleeve band: a fine lattice over the gold stripe and fine black sawteeth along both
// of its edges. Paths assume the hem-placed alabaster l / gold m / alabaster l / green s stack
// (gold at y 536-552). The clip covers the entire jersey, so repeats must fit the 66-unit band.
const GOLD_TOP = 536;
const GOLD_BOTTOM = 552;
const TOOTH = 3;
const TOOTH_HEIGHT = 2;
const LATTICE_STEP = 11;
const LATTICE_WIDTH = 0.65;

const SLEEVES = [
  { side: 'left', x0: 30, x1: 96 },
  { side: 'right', x0: 492, x1: 558 },
] as const;

function sawtooth(x0: number, x1: number, edge: number, dir: -1 | 1): string {
  const base = edge + dir;
  const tip = base + dir * TOOTH_HEIGHT;
  const points = [`M${x0},${edge}`, `L${x0},${base}`];
  for (let x = x0; x < x1; x += TOOTH) {
    points.push(`L${x + TOOTH / 2},${tip}`, `L${x + TOOTH},${base}`);
  }
  points.push(`L${x1},${edge}`, 'Z');
  return points.join(' ');
}

function lattice(x0: number, x1: number): string {
  const shapes: string[] = [];
  for (let x = x0; x < x1; x += LATTICE_STEP) {
    const r = x + LATTICE_STEP - LATTICE_WIDTH;
    shapes.push(
      `M${x},${GOLD_TOP} L${x + LATTICE_WIDTH},${GOLD_TOP} L${r + LATTICE_WIDTH},${GOLD_BOTTOM} L${r},${GOLD_BOTTOM} Z`,
      `M${r},${GOLD_TOP} L${r + LATTICE_WIDTH},${GOLD_TOP} L${x + LATTICE_WIDTH},${GOLD_BOTTOM} L${x},${GOLD_BOTTOM} Z`
    );
  }
  return shapes.join(' ');
}

export const PACKERS_RIVALRIES_SLEEVE_BAND = placed(
  SLEEVES.flatMap(({ side, x0, x1 }): PartLayer[] => [
    {
      id: `packers-rivalries-sleeve-sawtooth-${side}`,
      surface: `sleeve-${side}`,
      kind: 'fill',
      fill: 'black',
      clip: true,
      d: `${sawtooth(x0, x1, GOLD_TOP, -1)} ${sawtooth(x0, x1, GOLD_BOTTOM, 1)}`,
    },
    {
      id: `packers-rivalries-sleeve-lattice-${side}`,
      surface: `sleeve-${side}`,
      kind: 'fill',
      fill: 'rivalriesLattice',
      clip: true,
      d: lattice(x0, x1),
    },
  ])
);
