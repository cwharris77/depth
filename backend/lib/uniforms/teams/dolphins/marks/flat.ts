// Miami marks for the flat figure. Numerals are in chest-numeral space; sleeve and pants art are in
// the flat garment template's space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { seatedCrownStripe } from '../../core/shared';
import { DOLPHINS_PALETTE as P } from '../parts';
import { DOLPHINS_MIAMI_COLLAR_LETTERING } from './collar';
import {
  DOLPHINS_BLOCK_NUMBER_THREE,
  DOLPHINS_NUMBER_THREE,
  DOLPHINS_RIVALRIES_NUMBER_THREE,
} from './numbers';
import {
  DOLPHINS_DECAL_DOLPHIN_PATH,
  DOLPHINS_DECAL_NAVY_PATH,
  DOLPHINS_DECAL_SUNBURST_PATH,
} from './paths';
import { DOLPHINS_RIVALRIES_NECK, DOLPHINS_RIVALRIES_WORDMARK } from './rivalries-lettering';
import { DOLPHINS_SLEEVE_DOLPHIN } from './sleeves';
import { DOLPHINS_CHEST_WORDMARK } from './wordmark';

export type DolphinsStyle = 'teal' | 'white' | 'navy' | '1972';
export type DolphinsPants = 'white' | 'teal' | 'navy' | 'white1972';
export type DolphinsHelmet = 'white' | 'navy' | 'white1972';
export type DolphinsSocks = 'teal' | 'white' | 'navy' | 'teal1972';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
const stroke = (d: string, color: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
const keylined = (d: string, fill: string, edge: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${edge}" stroke-width="${width}" stroke-linejoin="round" paint-order="stroke"/>`;

// Bounds over every coordinate of an absolute-command path, control points included. The traced
// lettering leaves subpaths open, which `boundsOf` rejects.
function extent(d: string) {
  const xs: number[] = [];
  const ys: number[] = [];
  for (const [, command, args] of d.matchAll(/([A-Z])([^A-Z]*)/g)) {
    const values = (args.match(/-?\d*\.?\d+/g) ?? []).map(Number);
    if (command === 'H') xs.push(...values);
    else if (command === 'V') ys.push(...values);
    else values.forEach((value, i) => (i % 2 ? ys : xs).push(value));
  }
  return [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)];
}

/** Centres a path on a point at a given width. */
function fitted(d: string, x: number, y: number, width: number, art: string): string {
  const [x0, y0, x1, y1] = extent(d);
  return group(
    `translate(${x} ${y}) scale(${width / (x1 - x0)}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`,
    art
  );
}

const glyph = (style: DolphinsStyle) => {
  if (style === 'teal') return keylined(DOLPHINS_NUMBER_THREE, P.white, P.orange, 10);
  if (style === 'white') return keylined(DOLPHINS_NUMBER_THREE, P.teal, P.orange, 10);
  if (style === 'navy') return keylined(DOLPHINS_RIVALRIES_NUMBER_THREE, P.teal, P.logoNavy, 5);
  return keylined(DOLPHINS_BLOCK_NUMBER_THREE, P.white, P.orange, 10);
};

// The script's own outline is the last of its three layers.
const SCRIPT = DOLPHINS_CHEST_WORDMARK.layers[DOLPHINS_CHEST_WORDMARK.layers.length - 1].d;

function chestWord(style: DolphinsStyle): string {
  if (style === '1972') return '';
  if (style === 'navy') {
    const { d } = DOLPHINS_RIVALRIES_WORDMARK.layers[1];
    return fitted(d, 294, 526, 66, path(d, P.orange));
  }
  const fill = style === 'teal' ? P.white : P.teal;
  return fitted(SCRIPT, 294, 524, 112, keylined(SCRIPT, fill, P.orange, 3));
}

export const dolphinsChest = (style: DolphinsStyle) =>
  chestWord(style) + group('translate(294 630) scale(1.12) translate(-294 -616.5)', glyph(style));

export const dolphinsShoulderNumeral = (style: DolphinsStyle) => glyph(style);

export const dolphinsShoulderSide = (style: DolphinsStyle) =>
  group('translate(278 363) scale(.4 .125) translate(-294 -616.5)', glyph(style));

// The orange-rayed dolphin on the current sleeves.
const SLEEVE_LOGO = group(
  'translate(286 456) scale(.46) translate(-91.7 -99)',
  DOLPHINS_SLEEVE_DOLPHIN.paths.map(({ d, slot }) => path(d, P[slot as keyof typeof P])).join('')
);

const THROWBACK_BANDS: ReadonlyArray<readonly [number, number, string]> = [
  [442, 10, P.white],
  [452, 10, P.orange],
  [462, 18, P.white],
  [480, 10, P.orange],
  [490, 11, P.white],
];
const AWAY_CUFF: ReadonlyArray<readonly [number, number, string]> = [[490, 14, P.teal]];

// Larger on the current jerseys, above the cap-spanning dolphin.
const swoosh = (style: DolphinsStyle) =>
  style === 'teal' || style === 'white'
    ? flatSleeveSwoosh(404, 60, P.orange)
    : flatSleeveSwoosh(style === 'navy' ? 400 : 420, 44, P.orange);

/** The marks that wrap from the side of the sleeve onto the front. */
export const dolphinsSleeveFront = (style: DolphinsStyle) =>
  swoosh(style) + (style === 'teal' || style === 'white' ? SLEEVE_LOGO : '');

export function dolphinsSleeve(style: DolphinsStyle): string {
  if (style === 'navy') {
    return (
      path('M184 396Q268 420 376 486V534Q268 484 184 452Z', P.teal) +
      path('M184 420Q268 448 376 506V516Q268 458 184 430Z', P.orange) +
      swoosh(style)
    );
  }
  const bands = style === '1972' ? THROWBACK_BANDS : style === 'white' ? AWAY_CUFF : [];
  return (
    bands.map(([y, height, color]) => rect(184, y, 192, height, color)).join('') +
    dolphinsSleeveFront(style)
  );
}

// The Rivalries fin as it shows head on, on the wearer's right sleeve.
const FRONT_FIN =
  path('M0 462Q48 488 90 532V566Q48 526 0 508Z', P.teal) +
  path('M0 481Q48 506 90 547V553Q48 514 0 490Z', P.orange);

export function dolphinsFrontBands(style: DolphinsStyle): string {
  if (style === 'navy') return FRONT_FIN + group('translate(588 0) scale(-1 1)', FRONT_FIN);
  if (style === '1972') return flatFrontBands(THROWBACK_BANDS);
  return style === 'white' ? flatFrontBands(AWAY_CUFF) : '';
}

const V = 'M229,383C230,397 237,407 245,414L294,459L343,414C351,407 358,397 359,383';
const SIDE_V = 'M221,338C246,344 268,346 286,349C310,353 334,360 352,373';

// Rivalries trims the V in a thin orange line; the 1972 trim is white piped in orange.
export function dolphinsCollar(style: DolphinsStyle) {
  if (style === 'navy') {
    return { frontArt: stroke(V, P.orange, 4.5), sideArt: stroke(SIDE_V, P.orange, 3) };
  }
  if (style === '1972') {
    return {
      frontArt: stroke(V, P.white, 9) + stroke(V, P.orange, 3),
      sideArt: stroke(SIDE_V, P.white, 6) + stroke(SIDE_V, P.orange, 2),
    };
  }
  return undefined;
}

export function dolphinsCollarLettering(style: DolphinsStyle): string | undefined {
  if (style === '1972') return undefined;
  // The lettering is lowered clear of the dipped back neckline.
  if (style === 'navy') {
    return group('translate(0 10)', path(DOLPHINS_RIVALRIES_NECK.layers[1].d, P.white));
  }
  return group('translate(0 13)', path(DOLPHINS_MIAMI_COLLAR_LETTERING.layers[0].d, P.orange));
}

const stripe = (bands: ReadonlyArray<readonly [number, string]>) => {
  let x = 278 - bands.reduce((sum, [width]) => sum + width, 0) / 2;
  return bands
    .map(([width, color]) => {
      const art = rect(x, 755, width, 400, color);
      x += width;
      return art;
    })
    .join('');
};

export function dolphinsPantsStripe(pants: DolphinsPants): string {
  // The Rivalries fin runs down and forward from the hip to the knee, lined along its front edge.
  if (pants === 'navy') {
    return (
      path('M236 755H292Q296 960 326 1155H300Q288 960 236 840Z', P.teal) +
      path('M281 755H287Q291 960 319 1155H313Q285 960 281 755Z', P.orange)
    );
  }
  if (pants === 'white1972') {
    return stripe([
      [9, P.teal],
      [9, P.orange],
      [9, P.teal],
    ]);
  }
  return stripe([
    [6, P.orange],
    [34, pants === 'white' ? P.teal : P.white],
    [6, P.orange],
  ]);
}

// The throwback sock: an aqua top carrying two orange hoops piped in white, over a white foot.
export const dolphinsHoops = (top: number) =>
  rect(60, 900, 420, top + 80 - 900, P.teal) +
  [top, top + 38]
    .map((y) => rect(60, y, 420, 28, P.white) + rect(60, y + 5, 420, 18, P.orange))
    .join('');

// The leading end of each side logo, where the shell curves into the front view.
function frontLogo(helmet: DolphinsHelmet): string {
  const navy = helmet === 'navy';
  const art =
    path(DOLPHINS_DECAL_SUNBURST_PATH, navy ? P.teal : P.orange) +
    path(DOLPHINS_DECAL_DOLPHIN_PATH, navy ? P.navy : P.teal);
  const [x0, y0, x1, y1] = extent(DOLPHINS_DECAL_SUNBURST_PATH);
  const slice = group(
    `translate(178 70) rotate(20) scale(${(30 / (x1 - x0)).toFixed(4)} ${(44 / (y1 - y0)).toFixed(4)}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`,
    art
  );
  return slice + group('translate(560 0) scale(-1 1)', slice);
}

export function dolphinsFrontHelmet(helmet: DolphinsHelmet): string {
  if (helmet === 'white1972') {
    return (
      rect(267, 0, 7, 130, P.teal) +
      rect(276.5, 0, 7, 130, P.orange) +
      rect(286, 0, 7, 130, P.teal) +
      frontLogo(helmet)
    );
  }
  const edge = helmet === 'navy' ? 3 : 5;
  return (
    rect(264, 0, 32, 130, P.orange) +
    rect(264 + edge, 0, 32 - edge * 2, 130, P.teal) +
    frontLogo(helmet)
  );
}

// MIAMI across the white shell's bumper and 305 across the navy one's.
export function dolphinsBumper(helmet: DolphinsHelmet): string {
  const plate = rect(260, 87, 40, 13, P.white);
  if (helmet === 'white1972') return plate;
  if (helmet === 'navy') {
    return (
      plate +
      stroke(
        'M268 90H274L271 93Q275 93 274 96Q272 98 268 96M277 90H283V97H277ZM292 90H286V93H290Q293 95 290 97H286',
        P.teal,
        1.8
      )
    );
  }
  const { d } = DOLPHINS_MIAMI_COLLAR_LETTERING.layers[0];
  return (
    plate + fitted(d, 280, 93.5, 32, `<path d="${d}" fill="${P.orange}" fill-rule="evenodd"/>`)
  );
}

// The Rivalries decal inverts the home one: a navy dolphin over a teal sun with orange rays.
export function dolphinsRivalriesDecal(view: ProfileView): string {
  const crown = seatedCrownStripe(
    [2, 5, 2].map((weight, i) => ({
      id: `dolphins-flat-crown-${view}-${i}`,
      fill: i === 1 ? 'teal' : 'orange',
      weight,
    }))
  )
    .map(({ d }, i) => path(d, i === 1 ? P.teal : P.orange))
    .join('');
  return (
    crown +
    keylined(DOLPHINS_DECAL_SUNBURST_PATH, P.teal, P.orange, 7) +
    keylined(DOLPHINS_DECAL_DOLPHIN_PATH, P.navy, P.teal, 5) +
    path(DOLPHINS_DECAL_NAVY_PATH, P.teal)
  );
}
