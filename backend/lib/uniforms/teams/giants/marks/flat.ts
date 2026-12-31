// Giants marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatSwoosh } from '../../core/flat-figure';
import { seatedCrownStripe } from '../../core/shared';
import { GIANTS_DECAL_MODERN_PATHS } from './decal';
import { GIANTS_NUMBER_THREE } from './numbers';
import { GIANTS_WORDMARK_LETTERS_PATH, GIANTS_WORDMARK_UNDERLINE_PATH } from './wordmark';

const ROYAL = '#0B2265';
const RED = '#A71930';
const WHITE = '#FFFFFF';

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

/** The swoosh and any upright numeral. `digits` keeps the numeral readable in the left view. */
export function giantsSleeveMarks(
  jersey: GiantsJersey,
  nike: string,
  digits: (art: string) => string
): string {
  const swoosh = flatSwoosh(278, 401, 40, nike);
  if (giantsLiesOnShoulder(jersey)) return swoosh;
  return (
    swoosh +
    digits(group('translate(278 436) scale(.42 .31) translate(-294 -616.5)', numeral(jersey)))
  );
}

// Seen from the side, the bands run from one sleeve seam to the other.
export const giantsSleeve = (jersey: GiantsJersey, nike: string, digits: (art: string) => string) =>
  SLEEVE_BANDS[jersey].map(([y, height, color]) => rect(184, y, 192, height, color)).join('') +
  giantsSleeveMarks(jersey, nike, digits);

/** Side-seam stripes, in the flat leg's space. */
export const GIANTS_PANTS_STRIPE: Record<GiantsPants, string> = {
  // Three fine lines with the white of the pants between them.
  home: rect(261, 755, 8, 400, ROYAL) + rect(275, 755, 8, 400, RED) + rect(289, 755, 8, 400, ROYAL),
  // A wide red band between two fine ones.
  away: rect(252, 755, 7, 400, RED) + rect(265, 755, 28, 400, RED) + rect(299, 755, 7, 400, RED),
  throwback:
    rect(255, 755, 16, 400, ROYAL) + rect(271, 755, 16, 400, RED) + rect(287, 755, 16, 400, ROYAL),
};

// A collar wide enough to read as its own band, between the outer and inner neck paths.
const COLLAR_BAND_SHAPE =
  'M208 383C206 406 216 424 232 438L294 495L356 438C372 424 382 406 380 383H352C351 395 346 402 339 408L294 451L249 408C242 402 237 395 236 383Z';
const COLLAR_TRIM = 'M230 383C231 397 237 405 245 412L294 459L343 412C351 405 357 397 358 383';
const SIDE_COLLAR = 'M221 338C246 344 268 346 286 349C310 353 334 360 352 373';
const SIDE_TRIM = 'M224 333C248 338 269 340 287 343C311 347 335 354 353 366';

export const GIANTS_COLLAR: Partial<Record<GiantsJersey, { band: string; trim: string }>> = {
  throwback: { band: RED, trim: WHITE },
  'vintage-white': { band: ROYAL, trim: RED },
};

export function giantsCollar(band: string, trim: string) {
  return {
    frontArt: path(COLLAR_BAND_SHAPE, band) + line(COLLAR_TRIM, trim, 5),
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
    .map(([x, turn]) => group(`translate(${x} 66) rotate(${turn}) scale(.12 .34) ${centre}`, art))
    .join('');

const frontStripe = (width: number, color: string) =>
  path(`M${280 - width} -1H${280 + width}L${280 + width + 2} 92H${278 - width}Z`, color);

const FRONT_NUMBER = group(
  'translate(280 72) scale(.2) translate(-294 -616.5)',
  path(GIANTS_NUMBER_THREE, WHITE)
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
