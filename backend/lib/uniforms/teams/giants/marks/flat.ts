// Giants marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import { seatedCrownStripe } from '../../core/shared';
import { GIANTS_PALETTE } from '../parts';
import { GIANTS_DECAL_MODERN_PATHS } from './decal';
import { GIANTS_NUMBER_THREE } from './numbers';
import { GIANTS_WORDMARK_LETTERS_PATH, GIANTS_WORDMARK_UNDERLINE_PATH } from './wordmark';

const ROYAL = '#0B2265';
const RED = '#A71930';
const WHITE = '#FFFFFF';
const SILVER = GIANTS_PALETTE.cageGrey;

export type GiantsJersey = 'royal' | 'white' | 'throwback' | 'vintage-white';
export type GiantsHelmet = 'blue-monogram' | 'navy-wordmark';
export type GiantsPants = 'home' | 'away' | 'throwback';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const line = (d: string, stroke: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

const NUMERAL = {
  royal: { fill: WHITE, edge: '' },
  white: { fill: RED, edge: '' },
  throwback: { fill: WHITE, edge: RED },
  'vintage-white': { fill: ROYAL, edge: RED },
};

const numeral = (jersey: GiantsJersey) => {
  const { fill, edge } = NUMERAL[jersey];
  const outline = edge
    ? ` stroke="${edge}" stroke-width="14" paint-order="stroke" stroke-linejoin="miter"`
    : '';
  return `<path d="${GIANTS_NUMBER_THREE}" fill="${fill}"${outline}/>`;
};

const monogram = (color: string) =>
  path(GIANTS_DECAL_MODERN_PATHS.map(({ d }) => d).join(' '), color);

/** The numeral, under the small monogram that sits below the shield on all but the throwback. */
export function giantsChest(jersey: GiantsJersey): string {
  const logo =
    jersey === 'throwback'
      ? ''
      : group(
          'translate(294 502) scale(.13) translate(-414.3 -233.4)',
          monogram(NUMERAL[jersey].fill)
        );
  return logo + group('translate(294 610) scale(1.1) translate(-294 -616.5)', numeral(jersey));
}

/** Home and away lay the numeral on top of the shoulder; the others stand it on the sleeve. */
export const giantsLiesOnShoulder = (jersey: GiantsJersey) =>
  jersey === 'royal' || jersey === 'white';

export const giantsShoulderNumeral = (jersey: GiantsJersey) =>
  giantsLiesOnShoulder(jersey) ? numeral(jersey) : '';

export const giantsShoulderSide = (jersey: GiantsJersey) =>
  giantsLiesOnShoulder(jersey)
    ? group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', numeral(jersey))
    : '';

type Band = readonly [y: number, height: number, color: string];

// Listed from the top down, in profile heights.
const SLEEVE_BANDS: Record<GiantsJersey, readonly Band[]> = {
  royal: [],
  white: [
    [424, 9, RED],
    [442, 30, RED],
    [481, 9, RED],
  ],
  throwback: [
    [465, 13, RED],
    [478, 13, WHITE],
    [491, 16, RED],
  ],
  'vintage-white': [
    [472, 15, ROYAL],
    [487, 9, RED],
    [496, 14, ROYAL],
  ],
};

export const giantsFrontBands = (jersey: GiantsJersey) => flatFrontBands(SLEEVE_BANDS[jersey]);

/** An upright numeral takes the middle of the sleeve, so the swoosh then moves above it. */
export const giantsSleeveFront = (jersey: GiantsJersey, nike: string) =>
  flatSleeveSwoosh(giantsLiesOnShoulder(jersey) ? 401 : 366, 40, nike);

/** The swoosh and any upright numeral. `digits` keeps the numeral readable in the left view. */
export function giantsSleeveMarks(
  jersey: GiantsJersey,
  nike: string,
  digits: (art: string) => string
): string {
  const onShoulder = giantsLiesOnShoulder(jersey);
  const swoosh = giantsSleeveFront(jersey, nike);
  if (onShoulder) return swoosh;
  return (
    swoosh + digits(group('translate(278 421) scale(.5) translate(-294 -616.5)', numeral(jersey)))
  );
}

// Seen from the side, the bands run from one sleeve seam to the other.
export const giantsSleeve = (jersey: GiantsJersey, nike: string, digits: (art: string) => string) =>
  SLEEVE_BANDS[jersey].map(([y, height, color]) => rect(184, y, 192, height, color)).join('') +
  giantsSleeveMarks(jersey, nike, digits);

/** Side-seam stripes, in the flat leg's space. */
export const GIANTS_PANTS_STRIPE: Record<GiantsPants, string> = {
  // Three fine lines divided by silver ones.
  home: [ROYAL, SILVER, RED, SILVER, ROYAL]
    .map((color, index) => rect(259 + index * 8, 755, 8, 400, color))
    .join(''),
  // A wide red band between two fine ones.
  away: rect(252, 755, 7, 400, RED) + rect(265, 755, 28, 400, RED) + rect(299, 755, 7, 400, RED),
  throwback:
    rect(255, 755, 16, 400, ROYAL) + rect(271, 755, 16, 400, RED) + rect(287, 755, 16, 400, ROYAL),
};

// Two fine lines following the V, just outside the neck opening.
const COLLAR_BAND = 'M229 383C230 398 236 407 243 414L294 462L345 414C352 407 358 398 359 383';
const COLLAR_TRIM = 'M233 383C234 396 240 404 247 411L294 455.5L341 411C348 404 354 396 355 383';
const COLLAR_OUTER = 'M225 383C226 399 233 410 240 417L294 468L348 417C355 410 362 399 363 383';
const SIDE_COLLAR = 'M221 338C246 344 268 346 286 349C310 353 334 360 352 373';
const SIDE_TRIM = 'M224 333C248 338 269 340 287 343C311 347 335 354 353 366';

export const GIANTS_COLLAR: Partial<Record<GiantsJersey, { band: string; trim: string }>> = {
  throwback: { band: RED, trim: WHITE },
  'vintage-white': { band: ROYAL, trim: RED },
};

export function giantsCollar(band: string, trim: string) {
  return {
    outerPath: COLLAR_OUTER,
    frontArt: line(COLLAR_BAND, band, 7) + line(COLLAR_TRIM, trim, 5),
    sideArt: line(SIDE_COLLAR, band, 6) + line(SIDE_TRIM, trim, 3),
  };
}

export const giantsBackBandTrim = (trim: string) => line('M236 387Q294 418 352 387', trim, 4);

const WORDMARK =
  path(GIANTS_WORDMARK_UNDERLINE_PATH, WHITE) +
  `<path d="${GIANTS_WORDMARK_LETTERS_PATH}" fill="${WHITE}" fill-rule="evenodd"/>`;

// Each side of the shell turns away head on, leaving a narrow slice of its logo. Neither is
// mirrored, so the lettering reads the right way on both.
const frontLogo = (art: string, centre: string) =>
  [
    [176, 14],
    [384, -14],
  ]
    .map(([x, turn]) => group(`translate(${x} 66) rotate(${turn}) scale(.12 .3) ${centre}`, art))
    .join('');

const frontStripe = (width: number, color: string) =>
  path(`M${280 - width} -1H${280 + width}L${280 + width + 2} 92H${278 - width}Z`, color);

const FRONT_NUMBER = group(
  'translate(280 68) scale(.2) translate(-294 -616.5)',
  path(GIANTS_NUMBER_THREE, WHITE)
);

/** The small monogram on the front bumper, above the cage's top rail. */
export const GIANTS_BUMPER = group(
  'translate(280 93.5) scale(.115) translate(-414.3 -233.4)',
  monogram(ROYAL)
);

export function giantsFrontHelmet(helmet: GiantsHelmet): string {
  if (helmet === 'blue-monogram') {
    return (
      frontStripe(12, WHITE) +
      frontStripe(9, RED) +
      frontLogo(monogram(WHITE), 'translate(-414.3 -233.4)') +
      FRONT_NUMBER
    );
  }
  return frontStripe(9, RED) + frontLogo(WORDMARK, 'translate(-385 -237)') + FRONT_NUMBER;
}

const CROWN_STRIPE = seatedCrownStripe([
  { id: 'giants-flat-crown-stripe', fill: 'red', weight: 1 },
]);

// Both views supply the decals, so the two are lit alike. The royal shell's stripe is edged white.
export function giantsSideHelmet(view: 'left' | 'right', helmet: GiantsHelmet): string {
  const stripe = CROWN_STRIPE.map(
    ({ d }) => (helmet === 'blue-monogram' ? line(d, WHITE, 5) : '') + path(d, RED)
  ).join('');
  const [centre, logo] = helmet === 'blue-monogram' ? [414.3, monogram(WHITE)] : [385, WORDMARK];
  // The whole left view is reflected, so its logo is turned back about its own centre. Both sit
  // forward of the rear vent.
  const transform =
    view === 'left' ? `translate(${2 * centre + 10} 0) scale(-1 1)` : 'translate(10 0)';
  return stripe + group(transform, logo);
}
