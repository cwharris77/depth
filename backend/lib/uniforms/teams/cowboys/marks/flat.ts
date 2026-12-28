// Cowboys marks for the flat figure. Numerals are in chest-numeral space.
import { FRONT_SLEEVE, flatSwoosh } from '../../core/flat-figure';
import { COWBOYS_CHEST_WORDMARK } from './construction';
import { COWBOYS_DECAL_PATHS } from './decal';

export const COWBOYS_ROYAL = '#003594';
export const COWBOYS_NAVY = '#041E42';
const WHITE = '#FFFFFF';
const TRIM_SILVER = '#B9BEC4';
const BAND_EDGE = '#1E2022';

export type CowboysJersey = 'navy' | 'white';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const line = (d: string, stroke: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

// A wide-stemmed block 3: every outer corner is cut, the inner corners are square, and the right
// side pinches at the waist.
const THREE =
  'M260 539H328L344 555V609L337 617L344 625V678L328 694H260L244 678V642H283V662H310V634H289V603H310V571H283V587H244V555Z';

const threeStroke = (color: string, width: number) =>
  `<path d="${THREE}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linejoin="miter"/>`;
export const COWBOYS_FLAT_DEFS = `<clipPath id="cowboys-three"><path d="${THREE}"/></clipPath><clipPath id="cowboys-front-sleeve"><path d="${FRONT_SLEEVE}"/></clipPath>`;

/** Solid royal on white. On navy, a navy line is inset between a white edge and a white center. */
export function cowboysNumeral(jersey: CowboysJersey): string {
  if (jersey === 'white') return path(THREE, COWBOYS_ROYAL);
  return (
    threeStroke(WHITE, 6) +
    path(THREE, WHITE) +
    `<g clip-path="url(#cowboys-three)">${threeStroke(COWBOYS_NAVY, 12)}</g>` +
    threeStroke(WHITE, 3)
  );
}

export const cowboysProfileNumeral = (numeral: string) =>
  group('translate(278 365.500) scale(.47 .118) translate(-294 -616.5)', numeral);

const wordmark = COWBOYS_CHEST_WORDMARK.layers.find(({ id }) => id === 'cowboys-chest-wordmark')!.d;

export function cowboysChest(jersey: CowboysJersey): string {
  if (jersey === 'white') {
    return group(
      'translate(294 596) scale(1.09 1.16) translate(-294 -616.5)',
      cowboysNumeral(jersey)
    );
  }
  const word = `<path d="${wordmark}" fill="${COWBOYS_NAVY}" stroke="${WHITE}" stroke-width="2.6" paint-order="stroke"/>`;
  return (
    group('translate(294 507.5) scale(.76 1) translate(-294 -502.9)', word) +
    group('translate(294 609) scale(1.12) translate(-294 -616.5)', cowboysNumeral(jersey))
  );
}

// The seam that drops from each armhole to a point under the shield.
export const cowboysYokeSeam = (color: string) =>
  line('M103 447C155 458 225 475 271 487Q294 495 317 487C363 475 433 458 485 447', color, 1.6);

// The navy collar's trim follows the neck opening and is cut off before the V.
const TRIM_FRONT = 'M231.5 383C233 398 238.500 406 246 412L267 432.500';
const TRIM_BACK = 'M231.5 383Q294 415 356.5 383';
const TRIM_SIDE = 'M221 334.500C246 341 268 343 286 346C304 349 320 353 334 359';
const trim = (d: string) => line(d, WHITE, 8) + line(d, TRIM_SILVER, 5.4);

export function cowboysCollar(jersey: CowboysJersey) {
  if (jersey === 'white') return {};
  const side = `<g stroke-linecap="butt">${trim(TRIM_FRONT)}</g>`;
  return {
    frontArt: side + group('translate(588 0) scale(-1 1)', side),
    sideArt: `<g stroke-linecap="butt">${trim(TRIM_SIDE)}</g>`,
  };
}
export const COWBOYS_COLLAR_BACK_TRIM = `<g stroke-linecap="butt">${trim(TRIM_BACK)}</g>`;

function star(centerX: number, centerY: number, radius: number, color: string): string {
  const points = Array.from({ length: 10 }, (_, i) => {
    const angle = (Math.PI * i) / 5;
    const r = i % 2 ? radius * 0.382 : radius;
    return `${(centerX + r * Math.sin(angle)).toFixed(1)} ${(centerY - r * Math.cos(angle)).toFixed(1)}`;
  });
  return path(`M${points.join('L')}Z`, color);
}

const WHITE_SLEEVE_BANDS = [421, 460]
  .map((y) => rect(184, y, 192, 28, BAND_EDGE) + rect(184, y + 2.8, 192, 22.4, COWBOYS_ROYAL))
  .join('');

// The wrapped sleeve art stops short of the armpit, so the bands also sit underneath it. The front
// view is 45 units lower than the side.
const FRONT_BANDS = `<g clip-path="url(#cowboys-front-sleeve)">${group('translate(-140 45)', WHITE_SLEEVE_BANDS)}</g>`;
export const COWBOYS_WHITE_FRONT_BANDS =
  FRONT_BANDS + group('translate(588 0) scale(-1 1)', FRONT_BANDS);

// Seen from the side, the bands run from one sleeve seam to the other.
export function cowboysSleeve(jersey: CowboysJersey): string {
  if (jersey === 'white') return flatSwoosh(278, 402, 42, COWBOYS_ROYAL) + WHITE_SLEEVE_BANDS;
  return (
    flatSwoosh(278, 394, 42, WHITE) +
    rect(184, 449, 192, 32, WHITE) +
    rect(184, 456.5, 192, 17, TRIM_SILVER) +
    star(278, 453, 44, WHITE) +
    star(278, 453, 39.5, COWBOYS_NAVY) +
    star(278, 453, 35, WHITE) +
    star(278, 453, 28.5, COWBOYS_NAVY)
  );
}

/** Two dark bands around a slightly wider white one. */
export function cowboysPantsStripe(color: string): string {
  return rect(246, 755, 66, 400, color) + rect(266.25, 755, 25.5, 400, '#F6F7FA');
}

export const COWBOYS_SOCK_ANKLE_FRONT = rect(106, 1419, 124, 41, WHITE);
export const COWBOYS_SOCK_ANKLE_SIDE = rect(212, 1374, 170, 63, WHITE);

const HELMET_STAR = COWBOYS_DECAL_PATHS.map(({ d, fill }) =>
  path(d, fill === 'sourceNavy' ? COWBOYS_NAVY : WHITE)
).join('');

// The crown stripe lies across the top of the shell, so a true profile shows only its near edge,
// following the outline from the front bumper to the rear one.
export const COWBOYS_SIDE_HELMET =
  line(
    'M162 452C162 442 161 415 159 395 158 374 156 352 155 330 155 308 155 280 155 264 156 248 160 244 163 233 167 223 171 212 176 201 182 190 190 181 201 169 211 157 223 141 237 131 250 120 267 113 282 106 298 98 313 92 328 87 344 82 360 78 375 75 391 73 406 71 421 70 436 70 452 72 467 73 483 75 498 76 513 80 528 84 543 91 559 99 574 106 592 115 606 124 619 133 628 141 639 154 651 167 664 182 673 199 682 217 690 247 693 256',
    COWBOYS_NAVY,
    15
  ) + group('translate(449 229) scale(1.03) translate(-419 -250)', HELMET_STAR);

// The stars turn away around the shell, leaving a narrow slice of each.
const FRONT_STAR = group(
  'translate(178 62) rotate(14) scale(.15 .3) translate(-419 -250)',
  HELMET_STAR
);
export const COWBOYS_FRONT_HELMET =
  path('M249 -1H311Q310 40 307 90H253Q250 40 249 -1Z', COWBOYS_NAVY) +
  path('M267 -1H293Q292.500 40 291.300 90H268.700Q267.500 40 267 -1Z', WHITE) +
  FRONT_STAR +
  group('translate(560 0) scale(-1 1)', FRONT_STAR);

export const COWBOYS_BUMPER = group(
  'translate(280 94.5) scale(.44 .5) translate(-294 -502.9)',
  path(wordmark, COWBOYS_NAVY)
);
