// Seattle marks for the flat figure. Sleeve and pants art are in the flat garment template's space.
import { JERSEY_NUMBER_THREE } from '../../../jersey-art';
import { flatFrontBands, flatSleeveSwoosh, flatSwoosh } from '../../core/flat-figure';
import { boundsOf } from '../../core/marks';
import { seatedCrownStripe } from '../../core/shared';
import type { PartLayer } from '../../core/parts';
import { SEAHAWKS_PALETTE as P } from '../parts';
import { SEAHAWKS_NUMBER_PATTERNS } from './numbers';
import {
  SEAHAWKS_HELMET_HAWK_EYE_PATH,
  SEAHAWKS_HELMET_HAWK_GREY_PATH,
  SEAHAWKS_HELMET_HAWK_PATH,
  SEAHAWKS_NECK_TWELVE,
} from './paths';
import { SEAHAWKS_RIVALRIES_PRINT } from './rivalries';
import { SEAHAWKS_SHOULDER, SEAHAWKS_SHOULDER_WORDMARK } from './shoulder';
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
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}"/>`;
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
  'action-green': { number: P.navy, band: P.navy, cap: P.navy, word: WHITE, nike: P.actionGreen },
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

// Listed in profile heights.
const BANDS: Partial<Record<SeahawksJersey, readonly Band[]>> = {
  throwback: [
    [438, 4, WHITE],
    [456, 6, WHITE],
    [462, 24, P.throwbackGreen],
    [486, 6, WHITE],
  ],
  'rivalries-silver': [[497, 18, P.rivalriesJerseyNavy]],
};

const PRINT_PLACE = 'translate(0 383) scale(1 .8) translate(0 -383)';
const SHOULDER_PLACE = 'translate(0 383) scale(1 .95) translate(0 -383)';

/** The shoulder art head on. */
export function seahawksFrontArt(jersey: SeahawksJersey): string {
  const bands = flatFrontBands(
    jersey === 'rivalries-silver' ? [[476, 16, P.rivalriesJerseyNavy]] : (BANDS[jersey] ?? [])
  );
  if (jersey === 'rivalries-silver') {
    const print = SEAHAWKS_RIVALRIES_PRINT.layers
      .filter(({ id }) => id.includes('soundwave'))
      .map(rivalriesLayer)
      .join('');
    return group(PRINT_PLACE, print) + bands;
  }
  if (!isModern(jersey)) return bands;
  const paint = MODERN[jersey];
  const slot = (name: 'band') => SEAHAWKS_SHOULDER.paths.find((entry) => entry.slot === name)!.d;
  return (
    group(
      SHOULDER_PLACE,
      bothSides(
        path(slot('band'), paint.band) +
          path('M486 394C524 392 560 420 570 468C534 462 494 440 486 394Z', paint.cap)
      ) + path(SEAHAWKS_SHOULDER_WORDMARK.paths[0].d, paint.word)
    ) +
    flatSwoosh(72, 432, 34, paint.nike) +
    flatSwoosh(516, 432, 34, paint.nike, 'front')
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

const sleeveHawk = fit(SEAHAWKS_THROWBACK_HAWK.box, 274, 468, 120, THROWBACK_HAWK);

// Slanted dashes that shorten toward the cuff, standing in for the printed soundwave.
const PRINT_DASHES = Array.from({ length: 13 }, (_, row) =>
  Array.from({ length: 10 }, (_, i) => {
    const x = 182 + i * 20 + (row % 2) * 10;
    const y = 372 + row * 9.5;
    const long = 15 - row * 0.5;
    const fill = [P.rivalriesPine, P.rivalriesJerseyOlive, P.rivalriesJerseyNavy][(row + i) % 3];
    return path(`M${x} ${y + 5}l${long} -6l2 3l-${long} 6Z`, fill);
  }).join('')
).join('');

/** The marks on the outside of the sleeve that wrap onto the front. */
export const seahawksSleeveMarks = (jersey: SeahawksJersey): string => {
  if (jersey === 'throwback') return flatSleeveSwoosh(406, 40, WHITE) + sleeveHawk;
  return '';
};

export function seahawksSleeve(jersey: SeahawksJersey): string {
  const bands = (BANDS[jersey] ?? [])
    .map(([y, height, fill]) => rect(184, y, 192, height, fill))
    .join('');
  if (jersey === 'throwback') return bands + seahawksSleeveMarks(jersey);
  if (jersey === 'rivalries-silver') {
    return PRINT_DASHES + bands + flatSleeveSwoosh(410, 42, P.rivalriesJerseyNavy);
  }
  const paint = MODERN[jersey];
  return (
    path(
      'M334 392C302 382 252 392 216 418C252 424 278 446 310 450C330 440 340 414 334 392Z',
      paint.cap
    ) +
    path('M376 450C330 466 250 462 184 438V464C250 490 330 494 376 478Z', paint.band) +
    flatSleeveSwoosh(416, 38, paint.nike)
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
    rect(290, 755, 9, 400, P.rivalriesJerseyNavy) +
    Array.from({ length: 50 }, (_, i) =>
      path(`M262 ${760 + i * 8}l24 5v3l-24 -5Z`, i % 3 ? P.rivalriesPine : P.rivalriesJerseyOlive)
    ).join(''),
};

// Teeth down the inner half of each side of the V, stopping short of the point.
const FEATHER_TEETH = (fill: string) =>
  Array.from({ length: 6 }, (_, i) =>
    path(`M${224 + i * 7.4} ${405 + i * 7.1}l10 3l-4 8Z`, fill)
  ).join('');

const THROWBACK_STRIPE = 'M222 383C221 401 229 418 241 430L272 458';
const V_LINE = (inset: number) =>
  `M${236 - inset} 383C${237 - inset} 397 ${243 - inset} ${405 + inset / 2} ${250 - inset} ${412 + inset / 2}L294 ${455 + inset}L${338 + inset} ${412 + inset / 2}C${345 + inset} ${405 + inset / 2} ${351 + inset} 397 ${352 + inset} 383`;

export function seahawksCollar(jersey: SeahawksJersey): { frontArt?: string } {
  if (jersey === 'throwback') {
    return {
      frontArt: bothSides(
        line(THROWBACK_STRIPE, WHITE, 15) + line(THROWBACK_STRIPE, P.throwbackGreen, 5)
      ),
    };
  }
  if (jersey === 'rivalries-silver') {
    return { frontArt: line(V_LINE(7), P.rivalriesJerseyNavy, 9) };
  }
  return { frontArt: bothSides(FEATHER_TEETH(jersey === 'navy' ? P.green : P.navy)) };
}

export const SEAHAWKS_NECK_TAB =
  rect(280, 399, 28, 18, P.green) +
  rect(282, 401, 24, 14, P.navy) +
  group(
    'translate(294 408) scale(.7) translate(-294 -403)',
    path(SEAHAWKS_NECK_TWELVE, P.wolfGrey)
  );

// Each side of the shell turns away head on, leaving a narrow slice of its hawk.
const frontSides = (box: readonly number[], art: string) => {
  const slice = group(
    `translate(177 66) rotate(14) scale(.12 .34) translate(${-(box[0] + box[2]) / 2} ${-(box[1] + box[3]) / 2})`,
    art
  );
  return slice + group('translate(560 0) scale(-1 1)', slice);
};

const crownArrows = Array.from({ length: 8 }, (_, row) =>
  [-2, -1, 0, 1, 2]
    .filter((column) => Math.abs(column) <= (row < 4 ? 2 : 1))
    .map((column) =>
      path(`M${274 + column * 13} ${2 + row * 11}l6 4l6 -4v5l-6 4l-6 -4Z`, P.crownWedge)
    )
    .join('')
).join('');

const modernHawk = (helmet: SeahawksHelmet) =>
  path(SEAHAWKS_HELMET_HAWK_GREY_PATH, helmet === 'navy-hawk' ? P.wolfGrey : P.chrome) +
  path(SEAHAWKS_HELMET_HAWK_PATH, helmet === 'navy-hawk' ? WHITE : P.chrome) +
  path(SEAHAWKS_HELMET_HAWK_EYE_PATH, helmet === 'navy-hawk' ? P.green : P.rivalriesTeal);

export function seahawksFrontHelmet(helmet: SeahawksHelmet): string {
  if (helmet === 'throwback-silver') {
    const { box } = SEAHAWKS_THROWBACK_HAWK;
    return frontSides([-95, -48, 95, 48], fit(box, 0, 0, 190, THROWBACK_HAWK));
  }
  const hawk = modernHawk(helmet);
  const crown = helmet === 'navy-hawk' ? crownArrows : '';
  return crown + frontSides(boundsOf(SEAHAWKS_HELMET_HAWK_PATH), hawk);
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
  return crown + modernHawk(helmet);
}

export function seahawksBumper(helmet: SeahawksHelmet): string {
  const word = rivalries('wordmark')[0];
  const fill = helmet === 'throwback-silver' ? P.throwbackRoyal : P.navy;
  return fit(boundsOf(word.d), 280, 94.5, 52, path(word.d, fill));
}
