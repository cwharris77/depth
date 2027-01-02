// Tampa Bay marks for the flat figure. Numerals are in chest-numeral space; sleeve and pants art are
// in the flat garment template's space.
import { flatFrontBands, flatProfileReadable, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { BUCCANEERS_PALETTE as P } from '../parts';
import { BUCCANEERS_BLOCK_NUMBER_THREE, BUCCANEERS_NUMBER_THREE } from './numbers';
import { BUCCANEERS_SHIP, BUCCANEERS_SHIP_COLORS } from './ship';
import { buccaneersChestWordmark } from './wordmark';

export type BuccaneersJersey = 'red' | 'white' | 'creamsicle' | 'pewter';
export type BuccaneersPants = 'white' | 'pewter' | 'creamsicle';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

// Each numeral is its fill inside one or two keylines, widest first.
const NUMBERS: Record<BuccaneersJersey, { fill: string; keylines: [string, number][] }> = {
  red: {
    fill: P.white,
    keylines: [
      [P.black, 17],
      [P.orange, 8],
    ],
  },
  white: {
    fill: P.red,
    keylines: [
      [P.black, 17],
      [P.orange, 8],
    ],
  },
  creamsicle: { fill: P.white, keylines: [[P.crimson, 13]] },
  pewter: { fill: P.white, keylines: [[P.red, 13]] },
};

const glyph = (jersey: BuccaneersJersey) => {
  const d = jersey === 'creamsicle' ? BUCCANEERS_BLOCK_NUMBER_THREE : BUCCANEERS_NUMBER_THREE;
  const { fill, keylines } = NUMBERS[jersey];
  return (
    keylines
      .map(
        ([color, width]) =>
          `<path d="${d}" fill="${color}" stroke="${color}" stroke-width="${width}" stroke-linejoin="round"/>`
      )
      .join('') + path(d, fill)
  );
};

// The creamsicle wears no wordmark.
const WORDMARKS: Partial<Record<BuccaneersJersey, string>> = {
  red: P.black,
  white: P.black,
  pewter: P.red,
};

export function buccaneersChest(jersey: BuccaneersJersey): string {
  const color = WORDMARKS[jersey];
  const wordmark = color
    ? buccaneersChestWordmark(color)
        .layers.map((layer) => path(layer.d, color))
        .join('')
    : '';
  return wordmark + group('translate(294 628) scale(1.14) translate(-294 -616.5)', glyph(jersey));
}

// The creamsicle's number is upright on the sleeve, not on top of the shoulder.
export const buccaneersShoulderNumeral = (jersey: BuccaneersJersey) =>
  jersey === 'creamsicle' ? '' : glyph(jersey);

export const buccaneersShoulderSide = (jersey: BuccaneersJersey) =>
  jersey === 'creamsicle'
    ? ''
    : group('translate(278 363) scale(.4 .125) translate(-294 -616.5)', glyph(jersey));

const sleeveNumber = group(
  'translate(298 437) scale(.24) translate(-294 -616.5)',
  glyph('creamsicle')
);

// The ship rides the outside of the sleeve, far enough back that its front edge shows head on. On
// pewter cloth its dark sails and hull are red.
const ship = (jersey: BuccaneersJersey) => {
  const [x0, y0, x1, y1] = BUCCANEERS_SHIP.box;
  const scale = 70 / (y1 - y0);
  return group(
    `translate(296 452) scale(${scale.toFixed(4)}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`,
    BUCCANEERS_SHIP.paths
      .map(({ d, slot }) => {
        const color = BUCCANEERS_SHIP_COLORS[slot as keyof typeof BUCCANEERS_SHIP_COLORS];
        const dark = jersey === 'pewter' && parseInt(color.slice(1, 3), 16) < 0x50;
        return path(d, dark ? P.red : color);
      })
      .join('')
  );
};

// One band at the hem, or the creamsicle's crimson, white and crimson.
function bands(jersey: BuccaneersJersey): [number, number, string][] {
  if (jersey === 'creamsicle') {
    return [
      [458, 13, P.crimson],
      [471, 16, P.white],
      [487, 13, P.crimson],
    ];
  }
  return [[486, 30, jersey === 'pewter' ? P.red : P.black]];
}

export const buccaneersFrontBands = (jersey: BuccaneersJersey) => flatFrontBands(bands(jersey));

const sleeveBands = (jersey: BuccaneersJersey) =>
  bands(jersey)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('');

/** The marks on the outside of the sleeve, which also wrap onto the front. */
export const buccaneersSleeveMarks = (
  jersey: BuccaneersJersey,
  swoosh: string,
  view: ProfileView
) =>
  jersey === 'creamsicle'
    ? flatSleeveSwoosh(404, 44, swoosh) + flatProfileReadable(view, 298, sleeveNumber)
    : flatSleeveSwoosh(413, 42, swoosh) + ship(jersey);

export const buccaneersSleeve = (jersey: BuccaneersJersey, swoosh: string, view: ProfileView) =>
  sleeveBands(jersey) + buccaneersSleeveMarks(jersey, swoosh, view);

const COLLARS: Record<BuccaneersJersey, string> = {
  red: P.black,
  white: P.black,
  creamsicle: P.creamOrange,
  pewter: P.red,
};
const stroke = (d: string, color: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="butt" stroke-linejoin="miter"/>`;

/** The narrow V trim around the neck, head on and from the side. */
export const buccaneersCollar = (jersey: BuccaneersJersey) => ({
  frontArt: stroke(
    'M229,383C230,397 237,407 245,414L294,459L343,414C351,407 358,397 359,383',
    COLLARS[jersey],
    10
  ),
  sideArt: stroke('M221,338C246,344 268,346 286,349C310,353 334,360 352,373', COLLARS[jersey], 10),
});
export const buccaneersCollarColor = (jersey: BuccaneersJersey) => COLLARS[jersey];

// The side stripe, outer rail to centre. The all-pewter uniform's pants carry a broad white centre.
export function buccaneersPantsStripe(pants: BuccaneersPants, jersey: BuccaneersJersey): string {
  const bands: [string, number][] =
    pants === 'creamsicle'
      ? [
          [P.crimson, 40],
          [P.creamOrange, 24],
        ]
      : jersey === 'pewter'
        ? [
            [P.red, 44],
            [P.white, 14],
          ]
        : [
            [P.black, 42],
            [P.orange, 28],
            [P.red, 20],
          ];
  return bands.map(([color, width]) => rect(278 - width / 2, 755, width, 400, color)).join('');
}

// The leading end of each side logo, where the shell curves into the front view: the red flag on
// pewter, Bucco Bruce's hat and face on white.
// The shell's edge is near x = 395 at this height; the slices sit just inside it.
const bothSides = (art: string) => {
  const right = group('translate(-20 0)', art);
  return right + group('translate(560 0) scale(-1 1)', right);
};
const FLAG_SLICE =
  path('M418,50L392,56Q398,68 388,76Q396,88 386,100L418,112Z', P.red) +
  path('M418,70L401,73L404,84L418,88Z', P.white);
const BRUCE_SLICE =
  path('M418,50Q394,52 386,66L398,70L390,84L400,104L418,114Z', P.crimson) +
  path('M418,74L398,80L402,96L418,100Z', P.creamOrange);

export function buccaneersFrontHelmet(jersey: BuccaneersJersey): string {
  if (jersey !== 'creamsicle') return bothSides(FLAG_SLICE);
  return (
    rect(262, 0, 36, 130, P.crimson) + rect(271, 0, 18, 130, P.creamOrange) + bothSides(BRUCE_SLICE)
  );
}

// BUCS in plain strokes on the white front bumper.
export const BUCCANEERS_BUMPER =
  rect(262, 87, 36, 13, P.white) +
  `<path d="M267,90V97M267,90H271V93.5H267H271.5V97H267M275,90V97H280V90M288,90H283V97H288M295,90H291V93.5H295V97H291" fill="none" stroke="${P.red}" stroke-width="1.6" stroke-linejoin="round"/>`;

// Red and white hoops above the ankle of the creamsicle's orange socks.
export const buccaneersHoops = (top: number) =>
  [P.red, P.white, P.red].map((color, i) => rect(60, top + i * 14, 420, 14, color)).join('');
