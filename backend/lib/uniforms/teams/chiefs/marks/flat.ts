// Kansas City marks for the flat figure. Numerals are in chest-numeral space; sleeve and pants art
// are in the flat garment template's space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import { CHIEFS_PALETTE as P } from '../parts';
import { CHIEFS_ARROWHEAD_DECAL } from './construction';
import { CHIEFS_NUMBER_THREE } from './numbers';

export type ChiefsJersey = 'red' | 'white';
export type ChiefsPants = 'white' | 'red';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

// The contrast colour of each jersey: its numerals and the outer sleeve bands.
const CONTRAST: Record<ChiefsJersey, string> = { red: P.white, white: P.red };

const glyph = (jersey: ChiefsJersey) =>
  `<path d="${CHIEFS_NUMBER_THREE}" fill="${CONTRAST[jersey]}" stroke="${P.gold}" stroke-width="9" stroke-linejoin="round" paint-order="stroke"/>`;

// The founder's AFL patch, worn large and high over the wearer's heart: a red-ringed disc carrying a blue and
// red A above a red football.
const PATCH = group(
  'translate(381 486) scale(1.15)',
  `<circle r="24" fill="#F3F2EA" stroke="${P.red}" stroke-width="4"/><circle r="19" fill="none" stroke="#153D71" stroke-width="2" stroke-dasharray="3 3"/><path d="M-14 7L-4 -17H4L14 7H7L5 2H-5L-7 7ZM-2.5 -4H2.5L0 -10Z" fill="#153D71" stroke="${P.red}" stroke-width="2" fill-rule="evenodd" paint-order="stroke"/><ellipse cy="13" rx="11" ry="6" fill="${P.red}"/><path d="M-6 10V16H-2M1 10V16M6 10V16M1 13H6" fill="none" stroke="#F3F2EA" stroke-width="1.6"/>`
);

export const chiefsChest = (jersey: ChiefsJersey) =>
  group('translate(294 624) scale(1.17) translate(-294 -616.5)', glyph(jersey)) + PATCH;

export const chiefsShoulderNumeral = glyph;

export const chiefsShoulderSide = (jersey: ChiefsJersey) =>
  group('translate(278 363) scale(.4 .125) translate(-294 -616.5)', glyph(jersey));

// A contrast band either side of a thinner gold one.
const bands = (jersey: ChiefsJersey): [number, number, string][] => [
  [442, 19, CONTRAST[jersey]],
  [461, 13, P.gold],
  [474, 19, CONTRAST[jersey]],
];

export const chiefsFrontBands = (jersey: ChiefsJersey) => flatFrontBands(bands(jersey));

export const chiefsSwoosh = (swoosh: string) => flatSleeveSwoosh(421, 46, swoosh);

export const chiefsSleeve = (jersey: ChiefsJersey, swoosh: string) =>
  bands(jersey)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('') + chiefsSwoosh(swoosh);

const stroke = (d: string, color: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}"/>`;

// The white jersey has a thin red line inset in its white V; the red jersey's collar is plain.
export const chiefsCollar = (jersey: ChiefsJersey) =>
  jersey === 'white'
    ? {
        frontArt: stroke(
          'M231,383C232,396 238,405 246,412L294,456L342,412C350,405 356,396 357,383',
          P.red,
          3.5
        ),
        sideArt: stroke('M221,338C246,344 268,346 286,349C310,353 334,360 352,373', P.red, 2.5),
      }
    : undefined;

// The side stripe, widest band first.
export function chiefsPantsStripe(pants: ChiefsPants): string {
  const stripes: [string, number][] =
    pants === 'red'
      ? [
          [P.white, 52],
          [P.red, 28],
          [P.gold, 16],
        ]
      : [
          [P.red, 40],
          [P.gold, 14],
        ];
  return stripes.map(([color, width]) => rect(278 - width / 2, 755, width, 400, color)).join('');
}

/** Hoops near the ankle. A red sock finishes in a white foot. */
export function chiefsHoops(top: number, sock: 'red' | 'white'): string {
  const colors = sock === 'red' ? [P.white, P.gold, P.red] : [P.red, P.gold, P.red];
  const hoops = colors.map((color, i) => rect(60, top + i * 15, 420, 15, color)).join('');
  return hoops + (sock === 'red' ? rect(60, top + 45, 420, 200, P.white) : '');
}

// The point of each side's arrowhead, where the shell curves into the front view.
const ARROWHEAD_SLICE = path('M402,44L372,62L384,70L370,84L384,90L378,100L402,112Z', P.white);
export const CHIEFS_FRONT_HELMET =
  ARROWHEAD_SLICE + group('translate(560 0) scale(-1 1)', ARROWHEAD_SLICE);

export const CHIEFS_BUMPER = rect(260, 87, 40, 13, P.white);

// The left view is a mirrored template, so the letters are turned back to read KC there.
export const CHIEFS_LEFT_DECAL = CHIEFS_ARROWHEAD_DECAL.layers
  .map((layer) => {
    if (layer.kind !== 'fill') return '';
    const art = path(layer.d, P[layer.fill as keyof typeof P]);
    return layer.id.includes('-letter-') ? group('translate(809 0) scale(-1 1)', art) : art;
  })
  .join('');
