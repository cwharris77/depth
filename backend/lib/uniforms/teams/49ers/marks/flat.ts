// San Francisco marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import { seatedCrownStripe } from '../../core/shared';
import { NINERS_PALETTE } from '../parts';
import { FAITHFUL_WORDMARK, SALOON_WORDMARK } from './jersey-art';
import { NINERS_NUMBER_THREE, NINERS_RIVAL_NUMBER_THREE } from './numbers';
import {
  NINERS_DECAL_FIELD_PATH,
  NINERS_DECAL_GOLD_RING_PATH,
  NINERS_DECAL_LETTERS_PATH,
  NINERS_DECAL_OUTER_RING_PATH,
  NINERS_DECAL_WHITE_EDGE_PATH,
} from './paths';

const { red, gold, white, black, decalBlack } = NINERS_PALETTE;

export type NinersJersey = 'red' | 'white' | 'black' | 'throwback-red' | 'throwback-white';
export type NinersHelmet = 'gold' | 'throwback-gold' | 'black';
export type NinersPants = 'gold' | 'white' | 'black';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const edged = (d: string, fill: string, stroke: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

const STYLE: Record<
  NinersJersey,
  { number: string; stripe: string; word: string; shadow?: string; edge?: string }
> = {
  red: { number: white, stripe: white, word: white },
  white: { number: red, stripe: red, word: red },
  black: { number: red, stripe: red, word: gold, shadow: gold, edge: gold },
  'throwback-red': { number: white, stripe: white, word: '', shadow: black },
  'throwback-white': { number: red, stripe: red, word: '', shadow: black },
};

// The rival numeral's lower-right face is a darker gold than its outline.
const RIVAL_DEPTH = '#715E33';

const isThrowback = (jersey: NinersJersey) => jersey.startsWith('throwback');

// The drop shadow is the glyph extruded down and to the right.
const SHADOW =
  'M264,547H340L350,558.94V632.34L345,639.5L350,646.66V720.06L340,732H264L254,720.06V674.71H289V692.61H315V655.02H290V623.98H315V586.39H289V604.3H254V558.94Z';

const glyph = (jersey: NinersJersey) => {
  const { number, edge } = STYLE[jersey];
  const d = jersey === 'black' ? NINERS_RIVAL_NUMBER_THREE : NINERS_NUMBER_THREE;
  return edge ? edged(d, number, edge, 12) : path(d, number);
};

// The chest numeral is taller than the shoulder glyph, extending down from the same top.
const tall = (art: string) => group('translate(0 539) scale(1 1.1935) translate(0 -539)', art);

const wordmark = (jersey: NinersJersey) => {
  const { word } = STYLE[jersey];
  if (!word) return '';
  return jersey === 'black'
    ? group('translate(294 501) scale(1.02) translate(-295 -512.5)', path(FAITHFUL_WORDMARK, word))
    : group(
        'translate(294 501) scale(.86) translate(-294 -503)',
        edged(SALOON_WORDMARK, word, gold, 3)
      );
};

export function ninersChest(jersey: NinersJersey): string {
  const { shadow } = STYLE[jersey];
  // The rival numeral's shadow follows its own glyph; the throwback block uses the extrusion.
  const cast = !shadow
    ? ''
    : jersey === 'black'
      ? group('translate(6 7)', tall(path(NINERS_RIVAL_NUMBER_THREE, RIVAL_DEPTH)))
      : path(SHADOW, shadow);
  return (
    wordmark(jersey) +
    group('translate(294 611) scale(.99) translate(-294 -631.5)', cast + tall(glyph(jersey)))
  );
}

// Only the current sets carry a numeral on the shoulder.
export const ninersShoulderNumeral = (jersey: NinersJersey) =>
  isThrowback(jersey) ? '' : glyph(jersey);

export const ninersShoulderSide = (jersey: NinersJersey) =>
  isThrowback(jersey)
    ? ''
    : group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', glyph(jersey));

// Three even stripes around the lower sleeve, listed from the top down in profile heights.
const bands = (jersey: NinersJersey) =>
  [430, 457, 484].map((y) => [y, 15, STYLE[jersey].stripe] as const);

export const ninersFrontBands = (jersey: NinersJersey) => flatFrontBands(bands(jersey));

export const ninersSwoosh = (nike: string) => flatSleeveSwoosh(408, 42, nike);

export const ninersSleeve = (jersey: NinersJersey, nike: string) =>
  bands(jersey)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('') + ninersSwoosh(nike);

/** Side-seam stripes, in the flat leg's space. */
export const NINERS_PANTS_STRIPE: Record<NinersPants, string> = {
  gold:
    rect(255, 755, 13, 400, red) + rect(268, 755, 16, 400, white) + rect(284, 755, 13, 400, red),
  white:
    rect(255, 755, 10, 400, black) + rect(265, 755, 22, 400, red) + rect(287, 755, 10, 400, black),
  black: rect(258, 755, 13, 400, red) + rect(281, 755, 13, 400, red),
};

const OVAL_CENTRE = 423.5;

const oval = (helmet: NinersHelmet) =>
  (helmet === 'black' ? path(NINERS_DECAL_WHITE_EDGE_PATH, white) : '') +
  path(NINERS_DECAL_OUTER_RING_PATH, decalBlack) +
  (helmet === 'throwback-gold' ? '' : path(NINERS_DECAL_GOLD_RING_PATH, gold)) +
  path(NINERS_DECAL_FIELD_PATH, red) +
  (helmet === 'throwback-gold'
    ? edged(NINERS_DECAL_LETTERS_PATH, white, decalBlack, 8)
    : path(NINERS_DECAL_LETTERS_PATH, white));

const stripeCentre = (helmet: NinersHelmet) => (helmet === 'black' ? black : white);

export function ninersSideHelmet(view: 'left' | 'right', helmet: NinersHelmet): string {
  const stripe = seatedCrownStripe([
    { id: 'niners-flat-crown-red-top', fill: 'red', weight: 6 },
    { id: 'niners-flat-crown-centre', fill: 'white', weight: 8 },
    { id: 'niners-flat-crown-red-bottom', fill: 'red', weight: 6 },
  ])
    .map(({ d }, i) => path(d, i === 1 ? stripeCentre(helmet) : red))
    .join('');
  // The whole left view is reflected, so its oval is turned back to keep the letters readable.
  const decal =
    view === 'left'
      ? group(`translate(${2 * OVAL_CENTRE} 0) scale(-1 1)`, oval(helmet))
      : oval(helmet);
  return stripe + decal;
}

const frontBand = (from: number, to: number, color: string) =>
  path(`M${280 + from} -1H${280 + to}L${280 + to * 1.15} 92H${280 + from * 1.15}Z`, color);

/** Crown stripe and the leading edge of each side's oval, in front-helmet space. */
export function ninersFrontHelmet(helmet: NinersHelmet): string {
  const slice = [
    [176, 14],
    [384, -14],
  ]
    .map(([x, turn]) =>
      group(
        `translate(${x} 66) rotate(${turn}) scale(.12 .26) translate(-${OVAL_CENTRE} -230)`,
        oval(helmet)
      )
    )
    .join('');
  return (
    frontBand(-12, -4, red) + frontBand(-4, 4, stripeCentre(helmet)) + frontBand(4, 12, red) + slice
  );
}

export function ninersBumper(helmet: NinersHelmet): string {
  if (helmet === 'black') {
    return (
      rect(262, 88, 36, 11, white) +
      group('translate(280 93.5) scale(.34) translate(-294 -503)', path(SALOON_WORDMARK, red))
    );
  }
  return group(`translate(280 93.5) scale(.1) translate(-${OVAL_CENTRE} -230)`, oval(helmet));
}
