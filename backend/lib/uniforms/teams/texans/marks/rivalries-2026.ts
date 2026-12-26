import { placeMark, placed } from '../../core/marks';
import type { PartLayer } from '../../core/parts';
import { seatedCrownStripe } from '../../core/shared';
import { TEXANS_H_PATH, TEXANS_H_STAR_PATH } from './construction';
import { TEXANS_BULL_KEYLINE_WIDTH } from './decal';
import { TEXANS_LOGO } from './logo';
import { TEXANS_COLLAR_PATHS } from './wordmark';

// The white bull over the heart: a red silhouette behind the white head and horn, a blue line just
// inside the red edge, and a red star.
const [BULL_EDGE, BULL_HEAD, BULL_HORN] = placeMark(
  'texans-rivalries-chest-bull',
  TEXANS_LOGO,
  'chest-left',
  { keyline: 'red', head: 'white', horn: 'white' }
);
// The head path's first subpath is its star cut-out, filled on its own so the line skips it.
const headSplit = BULL_HEAD.d.indexOf('Z') + 1;
const bullLine = (id: string, d: string): PartLayer => ({
  id,
  surface: BULL_HEAD.surface,
  d,
  clip: true,
  kind: 'stroke',
  stroke: 'hTownBlue',
  strokeWidth: 1.8,
});
export const TEXANS_RIVALRIES_CHEST_BULL = placed([
  {
    id: `${BULL_EDGE.id}-rim`,
    surface: BULL_EDGE.surface,
    d: BULL_EDGE.d,
    clip: true,
    kind: 'stroke',
    stroke: 'red',
    strokeWidth: 3,
  },
  BULL_EDGE,
  BULL_HEAD,
  BULL_HORN,
  bullLine('texans-rivalries-chest-bull-head-line', BULL_HEAD.d.slice(headSplit)),
  bullLine('texans-rivalries-chest-bull-horn-line', BULL_HORN.d),
  {
    id: 'texans-rivalries-chest-bull-star',
    surface: BULL_HEAD.surface,
    d: BULL_HEAD.d.slice(0, headSplit),
    clip: true,
    kind: 'fill',
    fill: 'red',
  },
]);

// The collar stripe: a red crescent edged in blue tiles on each side of the V, running from the
// shoulder line to a point part of the way down the white band.
const collarSide = (side: 'left' | 'right'): PartLayer[] => {
  const mirrorX = (d: string) =>
    side === 'left' ? d : d.replace(/([\d.]+),/g, (_, x) => `${588 - Number(x)},`);
  const shape = (part: string, color: string, d: string): PartLayer => ({
    id: `texans-rivalries-collar-${part}-${side}`,
    surface: 'collar',
    kind: 'fill',
    fill: color,
    clip: true,
    d: mirrorX(d),
  });
  return [
    shape('blue', 'hTownBlue', 'M205,383 C200,410 214,431 262,454 C240,434 226,412 228,383 Z'),
    shape('red', 'red', 'M210,383 C207,409 219,428 250,446 C233,429 221,410 222,383 Z'),
    {
      id: `texans-rivalries-collar-joints-${side}`,
      surface: 'collar',
      kind: 'stroke',
      stroke: 'white',
      strokeWidth: 1.2,
      clip: true,
      d: mirrorX(
        'M204,396 L211,396 M205,409 L212,408 M210,420 L216,416 M220,431 L224,426 ' +
          'M222,396 L228,396 M222,408 L228,407 M226,419 L232,416 M233,429 L238,425'
      ),
    },
  ];
};
export const TEXANS_RIVALRIES_COLLAR_STRIPES = placed([
  ...collarSide('left'),
  ...collarSide('right'),
]);

// The inside-neck word with its third and fourth letters (U, S) in blue. The source path's
// subpaths run H, O (outer, counter), U, S, T, O (outer, counter), N.
const HOUSTON_SUBPATHS = TEXANS_COLLAR_PATHS.houston
  .split('Z')
  .filter((d) => d.trim().length > 0)
  .map((d) => `${d.trim()} Z`);
const collarLetters = (id: string, fill: string, indices: number[]): PartLayer => ({
  id,
  surface: 'collar',
  kind: 'fill',
  fill,
  clip: true,
  d: indices.map((i) => HOUSTON_SUBPATHS[i]).join(' '),
});
export const TEXANS_RIVALRIES_COLLAR_LABEL = placed([
  collarLetters('texans-rivalries-collar-label-red', 'red', [0, 1, 2, 5, 6, 7, 8]),
  collarLetters('texans-rivalries-collar-label-blue', 'hTownBlue', [3, 4]),
]);

// Tile joints across the blue rows of the upper-sleeve stack (blue s / red l / red s / blue s):
// blue at y 476-487 and 526-537. Joints repeat every 11 units, one tile per band height.
const tileJoints = (x0: number, x1: number) => {
  const xs: number[] = [];
  for (let x = x0 + 11; x < x1; x += 11) xs.push(x);
  return xs.map((x) => `M${x},476 L${x},487 M${x},526 L${x},537`).join(' ');
};
const sleeveJoints = (side: 'left' | 'right', x0: number, x1: number): PartLayer => ({
  id: `texans-rivalries-sleeve-tiles-${side}`,
  surface: `sleeve-${side}`,
  kind: 'stroke',
  stroke: 'white',
  strokeWidth: 1.4,
  clip: true,
  d: tileJoints(x0, x1),
});
export const TEXANS_RIVALRIES_SLEEVE_TILES = placed([
  sleeveJoints('left', 24, 104),
  sleeveJoints('right', 484, 564),
]);

// The blackletter H and star on the hip of each pant stripe, scaled down from the helmet art.
const HIP_H_SCALE = 0.19;
const onHip = (d: string, cx: number, cy: number) =>
  d.replace(/([\d.]+),([\d.]+)/g, (_, x, y) => {
    const px = cx + (Number(x) - 393.6) * HIP_H_SCALE;
    const py = cy + (Number(y) - 203) * HIP_H_SCALE;
    return `${Math.round(px * 10) / 10},${Math.round(py * 10) / 10}`;
  });
const hipH = (side: 'left' | 'right', cx: number): PartLayer[] => {
  const layer = (part: string, d: string) => ({
    id: `texans-rivalries-hip-${part}-${side}`,
    surface: 'pants' as const,
    d: onHip(d, cx, 884),
    clip: true,
  });
  return [
    { ...layer('h-red', TEXANS_H_PATH), kind: 'stroke', stroke: 'red', strokeWidth: 6 },
    { ...layer('h-blue', TEXANS_H_PATH), kind: 'stroke', stroke: 'hTownBlue', strokeWidth: 3.6 },
    { ...layer('h', TEXANS_H_PATH), kind: 'fill', fill: 'white' },
    { ...layer('h-star', TEXANS_H_STAR_PATH), kind: 'fill', fill: 'red' },
  ];
};

// Each pant stripe ends in a slant above the hem: white triangles trim the lower inner corner.
const stripeTip = (side: 'left' | 'right'): PartLayer => ({
  id: `texans-rivalries-pant-tip-${side}`,
  surface: 'pants',
  kind: 'fill',
  fill: 'white',
  clip: true,
  d: side === 'left' ? 'M152,1140 L152,1197 L120,1197 Z' : 'M436,1140 L436,1197 L468,1197 Z',
});
export const TEXANS_RIVALRIES_PANT_DETAILS = placed([
  stripeTip('left'),
  stripeTip('right'),
  ...hipH('left', 167),
  ...hipH('right', 421),
]);

// The white shell's crown stripe as the side view shows it, red above the near row of blue tiles,
// and the blackletter H in white with a blue keyline inside a red one, beside a red star.
export const TEXANS_RIVALRIES_HELMET = placed([
  ...seatedCrownStripe([
    { id: 'texans-rivalries-crown-red', fill: 'red', weight: 2 },
    { id: 'texans-rivalries-crown-blue', fill: 'hTownBlue', weight: 1 },
  ]),
  {
    id: 'texans-rivalries-h-keyline-red',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'stroke',
    stroke: 'red',
    strokeWidth: TEXANS_BULL_KEYLINE_WIDTH + 8,
  },
  {
    id: 'texans-rivalries-h-keyline-blue',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'stroke',
    stroke: 'hTownBlue',
    strokeWidth: TEXANS_BULL_KEYLINE_WIDTH,
  },
  {
    id: 'texans-rivalries-h-letter',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'fill',
    fill: 'white',
  },
  {
    id: 'texans-rivalries-h-star',
    surface: 'helmet',
    d: TEXANS_H_STAR_PATH,
    clip: true,
    kind: 'fill',
    fill: 'red',
  },
]);
