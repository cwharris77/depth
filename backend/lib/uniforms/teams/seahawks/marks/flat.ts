// Seattle marks for the flat figure. Sleeve and pants art are in the flat garment template's space.
import { JERSEY_NUMBER_THREE } from '../../../jersey-art';
import {
  FIGURE_TO_SIDE_BODY,
  FIGURE_TO_SIDE_SLEEVE,
  frontArmholeX,
  SIDE_SLEEVE,
  flatSleeveSwoosh,
  flatSwoosh,
} from '../../core/flat-figure';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { seatedCrownStripe } from '../../core/shared';
import type { PartLayer } from '../../core/parts';
import { SEAHAWKS_PALETTE as P } from '../parts';
import { SEAHAWKS_NUMBER_PATTERNS } from './numbers';
import {
  SEAHAWKS_HELMET_HAWK_EYE_PATH,
  SEAHAWKS_HELMET_HAWK_GREY_PATH,
  SEAHAWKS_HELMET_HAWK_PATH,
  SEAHAWKS_NECK_TWELVE,
  SEAHAWKS_THROWBACK_BUMPER,
} from './paths';
import { SEAHAWKS_RIVALRIES_PRINT } from './rivalries';
import { SEAHAWKS_SHOULDER_WORDMARK } from './shoulder';
import { SOUNDWAVE_BODY, SOUNDWAVE_FRONT, SOUNDWAVE_SLEEVE } from './soundwave';
import { SEAHAWKS_THROWBACK_HAWK } from './throwback-hawk';

export type SeahawksJersey = 'navy' | 'white' | 'action-green' | 'throwback' | 'rivalries-silver';
export type SeahawksPants =
  'navy' | 'grey' | 'white-plain' | 'action-green' | 'throwback' | 'rivalries-silver';
export type SeahawksHelmet = 'navy-hawk' | 'teal-hawk' | 'throwback-silver';

const WHITE = '#FFFFFF';
const colour = (key: string): string => {
  const hex = (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No Seahawks colour ${key}`);
  return hex;
};

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const line = (d: string, stroke: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}" stroke-linecap="butt"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
const bothSides = (art: string) => art + group('translate(588 0) scale(-1 1)', art);

/** Fits a box's centre to a point at a given width. */
const fit = (
  [x0, y0, x1, y1]: readonly number[],
  x: number,
  y: number,
  width: number,
  art: string
) =>
  group(
    `translate(${x} ${y}) scale(${(width / (x1 - x0)).toFixed(4)}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`,
    art
  );

const HAWK_FRONT = `<clipPath id="seahawks-hawk-front"><rect x="${SEAHAWKS_THROWBACK_HAWK.box[0] + 16}" y="0" width="1300" height="1200"/></clipPath>`;

export const SEAHAWKS_FLAT_DEFS =
  HAWK_FRONT +
  Object.entries(SEAHAWKS_NUMBER_PATTERNS)
    .map(
      ([id, pattern]) =>
        `<pattern id="${id}" patternUnits="userSpaceOnUse" width="${pattern.width}" height="${pattern.height}">${pattern.shapes
          .map(({ d, fill }) => path(d, colour(fill as string)))
          .join('')}</pattern>`
    )
    .join('');

const NUMERAL: Record<SeahawksJersey, { fill: string; edge: string; width: number }> = {
  navy: { fill: 'url(#seahawks-feathers-grey)', edge: P.green, width: 7 },
  white: { fill: 'url(#seahawks-feathers-navy)', edge: P.green, width: 7 },
  'action-green': { fill: P.navy, edge: WHITE, width: 12 },
  throwback: { fill: WHITE, edge: '', width: 0 },
  'rivalries-silver': { fill: 'url(#seahawks-twelves)', edge: P.rivalriesJerseyNavy, width: 7 },
};

const numeral = (jersey: SeahawksJersey) => {
  const { fill, edge, width } = NUMERAL[jersey];
  const outline = edge
    ? ` stroke="${edge}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"`
    : '';
  return `<path d="${JERSEY_NUMBER_THREE}" fill="${fill}"${outline}/>`;
};

const rivalriesLayer = (layer: PartLayer) =>
  layer.kind === 'fill' ? path(layer.d, colour(layer.fill)) : '';
const rivalries = (name: string) =>
  SEAHAWKS_RIVALRIES_PRINT.layers.filter(({ id }) => id.endsWith(name));

export function seahawksChest(jersey: SeahawksJersey): string {
  const number = group('translate(294 612) scale(1.14) translate(-294 -616.5)', numeral(jersey));
  if (jersey !== 'rivalries-silver') return number;
  const word = rivalries('wordmark')[0];
  return fit(boundsOf(word.d), 294, 508, 126, rivalriesLayer(word)) + number;
}

const MODERN = {
  navy: { number: P.wolfGrey, band: P.wolfGrey, cap: P.green, word: P.jerseyNavy, nike: P.navy },
  white: { number: P.navy, band: P.navy, cap: P.navy, word: WHITE, nike: P.green },
  'action-green': { number: P.navy, band: P.navy, cap: P.navy, word: WHITE, nike: WHITE },
};
const isModern = (jersey: SeahawksJersey): jersey is keyof typeof MODERN => jersey in MODERN;

export const seahawksShoulderNumeral = (jersey: SeahawksJersey): string => {
  if (jersey === 'rivalries-silver') return '';
  const fill = isModern(jersey) ? MODERN[jersey].number : WHITE;
  return path(JERSEY_NUMBER_THREE, fill);
};

export const seahawksShoulderSide = (jersey: SeahawksJersey): string => {
  const art = seahawksShoulderNumeral(jersey);
  return art && group('translate(278 362) scale(.42 .11) translate(-294 -616.5)', art);
};

type Band = readonly [y: number, height: number, color: string];

// Listed in profile heights, 45 units above the front's. Head on they run to the armhole seam. The green band meets the hawk's rear block.
const THROWBACK_BANDS: readonly Band[] = [
  [421, 4, WHITE],
  [450, 5, WHITE],
  [455, 29, P.throwbackGreen],
  [484, 5, WHITE],
];

// The modern armhole seam runs down the inner edge of the shoulder wedge and through the band.
const WEDGE_SEAM = 'M104 380C109 398 111 412 111 426';
export const seahawksArmholeSeam = (jersey: SeahawksJersey): string | undefined =>
  isModern(jersey) ? `${WEDGE_SEAM}C111 470 114 510 122 546` : undefined;

/**
 * The modern shoulder head on: a wedge over the cap and, one keyline of body colour below it, a band
 * that starts on the collar and turns down the outside of the sleeve.
 */
const MODERN_FRONT = {
  wedge: `${WEDGE_SEAM}C80 428 56 446 38 486L20 486V380Z`,
  band: 'M212 421L118 433C88 437 64 458 48 512L46 528L96 535C100 500 112 484 134 479L188 471Z',
};

/** The shoulder art head on. */
export function seahawksFrontArt(jersey: SeahawksJersey): string {
  if (jersey === 'throwback') {
    return bothSides(
      THROWBACK_BANDS.map(([y, height, fill]) => {
        const [top, bottom] = [y + 45, y + 45 + height];
        return path(`M0 ${top}H${frontArmholeX(top)}L${frontArmholeX(bottom)} ${bottom}H0Z`, fill);
      }).join('')
    );
  }
  if (!isModern(jersey)) {
    return bothSides(SOUNDWAVE_FRONT + path('M20 528L126 541V570H20Z', P.rivalriesJerseyNavy));
  }
  const paint = MODERN[jersey];
  return (
    bothSides(path(MODERN_FRONT.band, paint.band) + path(MODERN_FRONT.wedge, paint.cap)) +
    group(
      'translate(436 450) rotate(-7) translate(-437 -446)',
      path(SEAHAWKS_SHOULDER_WORDMARK.paths[0].d, paint.word)
    ) +
    bothSides(group('rotate(16 80 420)', flatSwoosh(80, 420, 38, paint.nike)))
  );
}

const hawkPaint = {
  royal: P.throwbackRoyal,
  white: WHITE,
  block: P.throwbackGreen,
  eye: P.throwbackGreen,
};
const THROWBACK_HAWK = SEAHAWKS_THROWBACK_HAWK.paths
  .map(({ slot, d }) =>
    slot === 'royal'
      ? `<g clip-path="url(#seahawks-hawk-front)">${line(d, WHITE, 26)}</g>` +
        path(d, hawkPaint[slot])
      : path(d, hawkPaint[slot as keyof typeof hawkPaint])
  )
  .join('');

// Scaled so the head fills the sleeve and its tail runs off the back edge with the band.
const sleeveHawk = group('translate(175 379) scale(.138)', THROWBACK_HAWK);

// Swoosh paths are drawn at their own scale, so the keyline is given there too.
const KEYLINE = (4 * (NIKE_MARK.box[2] - NIKE_MARK.box[0])) / 56;

/** The marks on the outside of the sleeve that wrap onto the front. */
export const seahawksSleeveMarks = (jersey: SeahawksJersey): string => {
  if (jersey === 'throwback') return flatSleeveSwoosh(400, 50, WHITE) + sleeveHawk;
  // A keyline of body colour keeps the swoosh apart from slashes of the same navy.
  if (jersey === 'rivalries-silver') {
    return `<g stroke="${P.pantsRivalries}" stroke-width="${KEYLINE}" paint-order="stroke">${flatSleeveSwoosh(410, 56, P.rivalriesJerseyNavy)}</g>`;
  }
  return '';
};

// The same wedge and band from the side, in side figure space. The band's two arms fall from the
// chest and the back toward the hem, parted by the keyline under the wedge's tail.
const MODERN_SIDE = {
  wedge:
    'M228 338C236 319 254 312 272 312C292 312 308 322 317 340C297 343 277 356 263 392C257 364 246 348 228 338Z',
  band:
    'M360 335C346 341 334 345 319 347C296 351 279 365 270 398L265 419L300 420C303 400 310 388 324 383C334 379 342 376 349 373Z' +
    'M172 335C179 340 186 343 194 345C218 350 238 364 248 398L253 420L220 427C217 405 209 391 195 382C190 379 186 376 182 373Z',
};

export function seahawksSleeve(jersey: SeahawksJersey): string {
  if (jersey === 'throwback') {
    return (
      THROWBACK_BANDS.map(([y, height, fill]) => rect(184, y, 192, height, fill)).join('') +
      seahawksSleeveMarks(jersey)
    );
  }
  if (jersey === 'rivalries-silver') {
    return (
      group(FIGURE_TO_SIDE_SLEEVE, SOUNDWAVE_SLEEVE) +
      rect(184, 497, 192, 24, P.rivalriesJerseyNavy) +
      seahawksSleeveMarks(jersey)
    );
  }
  const paint = MODERN[jersey];
  return (
    group(
      FIGURE_TO_SIDE_SLEEVE,
      path(MODERN_SIDE.band, paint.band) + path(MODERN_SIDE.wedge, paint.cap)
    ) + group('rotate(18 298 401)', flatSleeveSwoosh(401, 52, paint.nike))
  );
}

/**
 * What the body shows around the sleeve: the shoulder art carrying onto the chest and the back, and
 * the armhole seam, where the throwback's stripes stop.
 */
export function seahawksSidePanel(jersey: SeahawksJersey, seam: string): string {
  const armhole = line(SIDE_SLEEVE, seam, 3);
  return group(
    FIGURE_TO_SIDE_BODY,
    (isModern(jersey)
      ? path(MODERN_SIDE.band, MODERN[jersey].band)
      : jersey === 'throwback'
        ? ''
        : SOUNDWAVE_BODY) + armhole
  );
}

// Arrowheads pointing down the stripe, spaced for the leg's vertical stretch.
const arrows = (fill: string) =>
  Array.from({ length: 13 }, (_, i) =>
    path(`M266 ${764 + i * 28}l13 8l13 -8v10l-13 9l-13 -9Z`, fill)
  ).join('');
const feathered = (fill: string) => rect(262, 755, 34, 400, P.navy) + arrows(fill);

export const SEAHAWKS_PANTS_STRIPE: Record<SeahawksPants, string> = {
  navy: rect(262, 755, 34, 400, P.pantsNavy) + arrows(P.green),
  grey: feathered(P.pantsGrey),
  'white-plain': feathered(WHITE),
  'action-green': feathered(P.actionGreen),
  throwback:
    rect(253, 755, 52, 400, WHITE) +
    rect(256, 755, 46, 400, P.throwbackGreen) +
    rect(267, 755, 24, 400, WHITE) +
    rect(270, 755, 18, 400, P.throwbackRoyal),
  'rivalries-silver':
    rect(273, 755, 12, 400, P.rivalriesJerseyNavy) +
    Array.from({ length: 80 }, (_, i) => {
      const [row, column] = [Math.floor(i / 4), i % 4];
      const [x, y] = [262 - column * 9, 760 + row * 19 - column * 2];
      return path(
        `M${x - 2} ${y}q4 7 4 15q-5 -7 -4 -15Z`,
        row % 3 ? P.rivalriesPine : P.rivalriesJerseyOlive
      );
    }).join(''),
};

// Collar trim follows the knit from the shoulder and is cut square before the V's point.
const COLLAR_TRIM = 'M222 383C221 401 229 418 241 430';
const THROWBACK_STRIPE = `${COLLAR_TRIM}L272 458`;

// Feathers down the middle of the trim, as [x, y, degrees] along it.
const COLLAR_FEATHERS = [
  [222, 389, 0],
  [223, 397, -10],
  [225.5, 405, -20],
  [229, 413, -28],
  [233.5, 420, -36],
  [238.5, 426.5, -43],
];
const collarFeathers = (fill: string) =>
  COLLAR_FEATHERS.map(([x, y, degrees]) =>
    group(
      `translate(${x} ${y}) rotate(${degrees})`,
      path('M-4.5 -3.5L0 -1L4.5 -3.5V1L0 3.5L-4.5 1Z', fill)
    )
  ).join('');

const COLLAR = {
  navy: { trim: P.green, feather: P.jerseyNavy },
  white: { trim: P.navy, feather: WHITE },
  'action-green': { trim: P.navy, feather: P.actionGreen },
};

export function seahawksCollar(jersey: SeahawksJersey): { frontArt?: string } {
  if (jersey === 'throwback') {
    return {
      frontArt: bothSides(
        line(THROWBACK_STRIPE, WHITE, 15) + line(THROWBACK_STRIPE, P.throwbackGreen, 5)
      ),
    };
  }
  if (jersey === 'rivalries-silver') {
    return { frontArt: bothSides(line(`${COLLAR_TRIM}L266 453`, P.rivalriesJerseyNavy, 8)) };
  }
  const { trim, feather } = COLLAR[jersey];
  return { frontArt: bothSides(line(COLLAR_TRIM, trim, 14) + collarFeathers(feather)) };
}

export const SEAHAWKS_NECK_TAB =
  rect(280, 399, 28, 18, P.green) +
  rect(282, 401, 24, 14, P.navy) +
  group(
    'translate(294 408) scale(.7) translate(-294 -403)',
    path(SEAHAWKS_NECK_TWELVE, P.wolfGrey)
  );

// Each side of the shell turns away head on. Only the beak end of its hawk comes round the edge, so
// the mark hangs from its beak and the shell clips the rest.
const frontSides = (beakX: number, beakY: number, scale: number, art: string) => {
  const slice = group(
    `translate(191 74) rotate(12) scale(${0.2 * scale} ${0.42 * scale}) translate(${-beakX} ${-beakY})`,
    art
  );
  return slice + group('translate(560 0) scale(-1 1)', slice);
};

// Staggered feathers across the crown panel, which widens toward the brow.
const crownArrows = Array.from({ length: 14 }, (_, row) => {
  const reach = 42 + row * 1.3;
  return Array.from({ length: 13 }, (_, i) => (i - 6) * 10 + (row % 2) * 5)
    .filter((offset) => Math.abs(offset) <= reach)
    .map((offset) =>
      path(`M${276 + offset} ${2 + row * 8}l4 2.5l4 -2.5v4l-4 2.5l-4 -2.5Z`, P.crownWedge)
    )
    .join('');
}).join('');

// The side decal follows the shell: near level at the beak, then sweeping down and back into the
// rear wing. Points are read as a distance back from the beak and an offset across the mark, then
// laid along a line that turns downward.
const SWEEP = { x: 526, y: 262, scale: 1.16, from: 7, to: 40, start: 150, end: 420 };
const sweepAngle = (distance: number) => {
  const t = Math.min(1, Math.max(0, (distance - SWEEP.start) / (SWEEP.end - SWEEP.start)));
  return ((SWEEP.from + (SWEEP.to - SWEEP.from) * t * t * (3 - 2 * t)) * Math.PI) / 180;
};
const sweepPoint = (x: number, y: number): string => {
  const tilt = (6 * Math.PI) / 180;
  const [back, down] = [478 - x, y - 330];
  const distance = (back * Math.cos(tilt) + down * Math.sin(tilt)) * SWEEP.scale;
  const across = (down * Math.cos(tilt) - back * Math.sin(tilt)) * SWEEP.scale;
  let [px, py] = [SWEEP.x, SWEEP.y];
  const steps = 60;
  for (let i = 0; i < steps; i++) {
    const angle = sweepAngle((distance * (i + 0.5)) / steps);
    px -= (Math.cos(angle) * distance) / steps;
    py += (Math.sin(angle) * distance) / steps;
  }
  const angle = sweepAngle(distance);
  return `${(px + Math.sin(angle) * across).toFixed(1)},${(py + Math.cos(angle) * across).toFixed(1)}`;
};
const swept = (d: string) =>
  d.replace(/(-?[\d.]+),(-?[\d.]+)/g, (_, x, y) => sweepPoint(Number(x), Number(y)));

const modernHawk = (helmet: SeahawksHelmet, place = (d: string) => d) =>
  path(place(SEAHAWKS_HELMET_HAWK_GREY_PATH), helmet === 'navy-hawk' ? P.wolfGrey : P.chrome) +
  path(place(SEAHAWKS_HELMET_HAWK_PATH), helmet === 'navy-hawk' ? WHITE : P.chrome) +
  path(place(SEAHAWKS_HELMET_HAWK_EYE_PATH), helmet === 'navy-hawk' ? P.green : P.rivalriesTeal);

export function seahawksFrontHelmet(helmet: SeahawksHelmet): string {
  if (helmet === 'throwback-silver') return frontSides(1151, 600, 0.42, THROWBACK_HAWK);
  const crown = helmet === 'navy-hawk' ? crownArrows : '';
  return crown + frontSides(478, 330, 1, modernHawk(helmet));
}

/** Both profiles take the same decal; the mirrored view turns the left hawk to face forward. */
export function seahawksSideHelmet(helmet: SeahawksHelmet): string {
  if (helmet === 'throwback-silver') {
    return fit(SEAHAWKS_THROWBACK_HAWK.box, 290, 290, 440, THROWBACK_HAWK);
  }
  const crown =
    helmet === 'navy-hawk'
      ? seatedCrownStripe([{ id: 'seahawks-flat-crown', fill: 'crownWedge', weight: 1 }])
          .map(({ d }) => path(d, P.crownWedge))
          .join('')
      : '';
  return crown + modernHawk(helmet, swept);
}

export function seahawksBumper(helmet: SeahawksHelmet): string {
  const [word, fill] =
    helmet === 'throwback-silver'
      ? [SEAHAWKS_THROWBACK_BUMPER, P.throwbackRoyal]
      : [(rivalries('wordmark')[0] as { d: string }).d, P.navy];
  return fit(boundsOf(word), 280, 94.5, 52, path(word, fill));
}
