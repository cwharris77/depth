// Philadelphia marks for the flat figure. Numerals are in chest-numeral space; sleeve and pants art
// are in the flat garment template's space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import type { Mark } from '../../core/marks';
import { EAGLES_PALETTE as P } from '../parts';
import { EAGLES_CLASSIC_MARK } from './classic';
import { EAGLES_HEAD_MARK } from './head';
import { EAGLES_BLOCK_NUMBER_THREE, EAGLES_NUMBER_THREE } from './numbers';
import { EAGLES_CHEST_WORDMARK } from './wordmark';

const FRONT_WING =
  'M314 116L317 78L346 47L364 28L388 40L410 82L394 88L406 96L390 101L400 110L386 116Z';

export type EaglesStyle = 'green' | 'white' | 'black' | 'kelly-original' | 'kelly-modern';
export type EaglesPants = 'white' | 'green' | 'black' | 'silver' | 'kelly';
export type EaglesHelmet = 'green' | 'black' | 'kelly';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
const stroke = (d: string, color: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
const keylined = (d: string, fill: string, edge: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${edge}" stroke-width="${width}" stroke-linejoin="round" paint-order="stroke"/>`;

const isKelly = (style: EaglesStyle) => style === 'kelly-original' || style === 'kelly-modern';

const glyph = (style: EaglesStyle) => {
  if (isKelly(style)) return keylined(EAGLES_BLOCK_NUMBER_THREE, P.white, P.black, 10);
  if (style === 'black') return keylined(EAGLES_NUMBER_THREE, P.white, P.green, 11);
  // Home and away ring the numeral in silver and then black.
  const fill = style === 'green' ? P.white : P.green;
  return (
    keylined(EAGLES_NUMBER_THREE, fill, P.black, 14) +
    keylined(EAGLES_NUMBER_THREE, fill, P.silver, 7)
  );
};

const WORD = EAGLES_CHEST_WORDMARK.layers[1].d;

function chestWord(style: EaglesStyle): string {
  if (isKelly(style)) return '';
  const fill = style === 'white' ? P.black : P.white;
  const edge = style === 'white' ? P.silver : P.black;
  return group('translate(0 4)', keylined(WORD, fill, edge, 3));
}

export const eaglesChest = (style: EaglesStyle) =>
  chestWord(style) + group('translate(294 630) scale(1.12) translate(-294 -616.5)', glyph(style));

export const eaglesShoulderNumeral = (style: EaglesStyle) => glyph(style);

export const eaglesShoulderSide = (style: EaglesStyle) =>
  group('translate(278 363) scale(.4 .125) translate(-294 -616.5)', glyph(style));

/** A sleeve mark centred at a width, optionally turned to face the other way. */
function sleeveMark(mark: Mark, y: number, width: number, facing: 1 | -1): string {
  const [x0, y0, x1, y1] = mark.box;
  const scale = width / (x1 - x0);
  const art = mark.paths.map(({ d, slot }) => path(d, P[slot as keyof typeof P])).join('');
  return group(
    `translate(290 ${y}) scale(${facing * scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`,
    art
  );
}

const cuffColor = (style: EaglesStyle) =>
  style === 'black' ? P.green : isKelly(style) ? undefined : P.black;

/** The marks that wrap from the side of the sleeve onto the front. */
export function eaglesSleeveFront(style: EaglesStyle): string {
  if (style === 'kelly-original') return sleeveMark(EAGLES_CLASSIC_MARK, 472, 70, -1);
  const swoosh = flatSleeveSwoosh(420, 44, style === 'white' ? P.black : P.white);
  return (
    swoosh +
    (style === 'kelly-modern'
      ? sleeveMark(EAGLES_CLASSIC_MARK, 466, 82, -1)
      : sleeveMark(EAGLES_HEAD_MARK, 456, 78, -1))
  );
}

export function eaglesSleeve(style: EaglesStyle): string {
  const cuff = cuffColor(style);
  return (cuff ? rect(184, 488, 192, 20, cuff) : '') + eaglesSleeveFront(style);
}

export function eaglesFrontBands(style: EaglesStyle): string {
  const cuff = cuffColor(style);
  return cuff ? flatFrontBands([[488, 18, cuff]]) : '';
}

const V = 'M229,383C230,397 237,407 245,414L294,459L343,414C351,407 358,397 359,383';
const SIDE_V = 'M221,338C246,344 268,346 286,349C310,353 334,360 352,373';
const CREW = 'M236,383C238,420 262,436 294,436C326,436 350,420 352,383';

// A contrasting V on the current kits, and a white crew neck on the 1987 jersey.
export function eaglesCollar(style: EaglesStyle) {
  if (style === 'kelly-modern') return undefined;
  if (style === 'kelly-original') {
    return {
      innerPath: CREW,
      outerPath: 'M208,383C210,432 250,460 294,460C338,460 378,432 380,383',
      frontArt: stroke(CREW, P.white, 16),
      sideArt: stroke(SIDE_V, P.white, 10),
    };
  }
  const color = style === 'black' ? P.green : P.black;
  return { frontArt: stroke(V, color, 16), sideArt: stroke(SIDE_V, color, 10) };
}

// Side stripes run waist to knee; the wearer's back is toward smaller x.
const STRIPES: Record<EaglesPants, ReadonlyArray<readonly [number, string]>> = {
  white: [
    [10, P.black],
    [32, P.green],
  ],
  black: [
    [12, P.green],
    [30, P.white],
  ],
  silver: [
    [3, P.black],
    [11, P.kelly],
    [3, P.black],
    [12, P.white],
    [3, P.black],
    [11, P.kelly],
    [3, P.black],
  ],
  green: [],
  kelly: [],
};

export function eaglesPantsStripe(pants: EaglesPants): string {
  let x = 278 - STRIPES[pants].reduce((sum, [width]) => sum + width, 0) / 2;
  return STRIPES[pants]
    .map(([width, color]) => {
      const art = rect(x, 755, width, 400, color);
      x += width;
      return art;
    })
    .join('');
}

// Two kelly hoops piped black.
export const eaglesHoops = (top: number) =>
  [top, top + 34]
    .map((y) => rect(60, y, 420, 22, P.black) + rect(60, y + 4, 420, 14, P.kelly))
    .join('');

export function eaglesFrontHelmet(): string {
  const wing = `<path d="${FRONT_WING}" fill="${P.silver}" stroke="${P.white}" stroke-width="5"/>`;
  return wing + group('translate(560 0) scale(-1 1)', wing);
}
