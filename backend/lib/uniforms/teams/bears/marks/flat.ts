// Chicago marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatProfileReadable, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { JERSEY_NUMBER_THREE } from '../../../jersey-art';
import { BEARS_PALETTE } from '../parts';
import { BEARS_GSH_WHITE } from './labels';
import { BEARS_NUMBER_THREE } from './numbers';
import { BEARS_DECAL_KEYLINE_PATH, BEARS_DECAL_LETTER_PATH } from './paths';
import { BEARS_RIVALRIES_CHEST_PATCH, BEARS_RIVALRIES_COLLAR_LABEL } from './rivalries-2026';
import { BEARS_BUMPER_WORDMARK } from './wordmark';

const { navy, orange, white } = BEARS_PALETTE;
// The flag red of the stars on the rivalry helmet's rear bumper.
const STAR_RED = '#C8102E';

export type BearsJersey = 'navy' | 'white' | 'orange' | 'rivalries';
export type BearsHelmet = 'navy-c' | 'orange-c';
export type BearsPants = 'navy' | 'white' | 'orange';
export type BearsSocks = 'white' | 'navy' | 'orange' | 'rivalries';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const edged = (d: string, fill: string, stroke: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

const NUMBER: Record<BearsJersey, { fill: string; edge: string; width: number }> = {
  navy: { fill: white, edge: orange, width: 10 },
  white: { fill: navy, edge: orange, width: 10 },
  orange: { fill: white, edge: navy, width: 14 },
  rivalries: { fill: orange, edge: white, width: 9 },
};

// The rivalry set wears the plain block numeral.
const glyph = (jersey: BearsJersey) => {
  const { fill, edge, width } = NUMBER[jersey];
  const d = jersey === 'rivalries' ? JERSEY_NUMBER_THREE : BEARS_NUMBER_THREE;
  return edged(d, fill, edge, width);
};

// The chest numeral is taller than the shoulder glyph, extending down from the same top.
const tall = (art: string) => group('translate(0 539) scale(1 1.129) translate(0 -539)', art);

const layers = (mark: { layers: ReadonlyArray<{ id: string; d: string; kind: string }> }) =>
  mark.layers.map((layer) => ({ d: layer.d, fill: (layer as { fill?: string }).fill ?? '' }));
const paint = (mark: Parameters<typeof layers>[0]) =>
  layers(mark)
    .map(({ d, fill }) => path(d, BEARS_PALETTE[fill as keyof typeof BEARS_PALETTE]))
    .join('');

export const bearsChest = (jersey: BearsJersey) =>
  (jersey === 'rivalries' ? paint(BEARS_RIVALRIES_CHEST_PATCH) : '') +
  group('translate(294 611) scale(.99) translate(-294 -631.5)', tall(glyph(jersey)));

export const bearsCollarLettering = (jersey: BearsJersey) =>
  jersey === 'rivalries'
    ? group(
        'translate(294 411) scale(.78) translate(-294 -398)',
        paint(BEARS_RIVALRIES_COLLAR_LABEL)
      )
    : undefined;

// The navy band around the white jersey's V, and its line around the side of the neck.
export const BEARS_AWAY_COLLAR = {
  frontArt: path(
    'M224,383C225,399 231,410 241,419L294,470L347,419C357,410 363,399 364,383H352C351,395 346,402 339,408L294,451L249,408C242,402 237,395 236,383Z',
    navy
  ),
  sideArt: `<path d="M221,338C246,344 268,346 286,349C310,353 334,360 352,373" fill="none" stroke="${navy}" stroke-width="7"/>`,
};

// The rivalry set has no numeral on the shoulder.
export const bearsShoulderNumeral = (jersey: BearsJersey) =>
  jersey === 'rivalries' ? '' : glyph(jersey);

export const bearsShoulderSide = (jersey: BearsJersey) =>
  jersey === 'rivalries'
    ? ''
    : group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', glyph(jersey));

// Three sleeve stripes, top down. The navy and orange jerseys pipe each stripe in white.
const STRIPES: Record<Exclude<BearsJersey, 'rivalries'>, readonly [string, string, string]> = {
  navy: [orange, orange, orange],
  white: [navy, orange, navy],
  orange: [navy, navy, navy],
};
const STRIPE_TOPS = [430, 455, 480] as const;

const bands = (jersey: Exclude<BearsJersey, 'rivalries'>) =>
  STRIPE_TOPS.flatMap((y, i): [number, number, string][] =>
    jersey === 'white'
      ? [[y + 1, 16, STRIPES[jersey][i]]]
      : [
          [y, 19, white],
          [y + 3, 13, STRIPES[jersey][i]],
        ]
  );

// The rivalry sleeve: three upright bars, each edged in white, standing on an orange cuff.
const CUFF_TOP = 486;
const bars = [212, 252, 292]
  .map(
    (x) => rect(x, 424, 18, CUFF_TOP - 424, white) + rect(x + 3, 424, 12, CUFF_TOP - 424, orange)
  )
  .join('');

// Head on, the rivalry bars stand across the outer sleeve of the front template.
const FRONT_BARS = [30, 48, 66]
  .map((x) => rect(x, 440, 12, 97, white) + rect(x + 2, 440, 8, 97, orange))
  .join('');

export const bearsFrontBands = (jersey: BearsJersey) =>
  jersey === 'rivalries'
    ? flatFrontBands([[CUFF_TOP, 40, orange]]) +
      FRONT_BARS +
      group('translate(588 0) scale(-1 1)', FRONT_BARS)
    : flatFrontBands(bands(jersey));

const GSH_CENTRE = { x: 532.85, y: 500 };
const GSH: Record<Exclude<BearsJersey, 'rivalries'>, { fill: string; edge: string }> = {
  navy: { fill: white, edge: orange },
  white: { fill: navy, edge: orange },
  orange: { fill: white, edge: navy },
};

// The founder's initials interrupt the stripes on the wearer's left sleeve.
const initials = (jersey: Exclude<BearsJersey, 'rivalries'>) => {
  const { fill, edge } = GSH[jersey];
  const [{ d }] = BEARS_GSH_WHITE.layers;
  return flatProfileReadable(
    'left',
    284,
    group(
      `translate(284 464.5) scale(3.1 3.4) translate(${-GSH_CENTRE.x} ${-GSH_CENTRE.y})`,
      edged(d, fill, edge, 1.6)
    )
  );
};

export const bearsSwoosh = (jersey: BearsJersey, nike: string) =>
  flatSleeveSwoosh(jersey === 'rivalries' ? 405 : 408, 40, nike);

export function bearsSleeve(jersey: BearsJersey, view: ProfileView, nike: string): string {
  if (jersey === 'rivalries') {
    return bars + rect(184, CUFF_TOP, 192, 16, orange) + bearsSwoosh(jersey, nike);
  }
  const stripes = bands(jersey)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('');
  return stripes + (view === 'left' ? initials(jersey) : '') + bearsSwoosh(jersey, nike);
}

/** Three even side-seam stripes, in the flat leg's space. */
const STRIPE_PAINT: Record<BearsPants, readonly [string, string]> = {
  navy: [orange, white],
  white: [navy, orange],
  orange: [navy, white],
};
export function bearsPantsStripe(pants: BearsPants): string {
  const [outer, middle] = STRIPE_PAINT[pants];
  return (
    rect(258, 755, 12, 400, outer) +
    rect(270, 755, 12, 400, middle) +
    rect(282, 755, 12, 400, outer)
  );
}

// Three hoops close to the ankle, listed from the top down.
const HOOPS: Record<BearsSocks, { colors: readonly [string, string, string]; edge?: string }> = {
  white: { colors: [navy, orange, navy] },
  navy: { colors: [orange, orange, orange], edge: white },
  orange: { colors: [navy, navy, navy], edge: white },
  rivalries: { colors: [orange, orange, orange] },
};
const hoops = (socks: BearsSocks, top: number) => {
  const { colors, edge } = HOOPS[socks];
  return colors
    .map((color, i) => {
      const y = top + 22 * i;
      return (edge ? rect(60, y - 2, 420, 17, edge) : '') + rect(60, y, 420, 13, color);
    })
    .join('');
};
export const bearsSockFront = (socks: BearsSocks) => hoops(socks, 1368);
export const bearsSockSide = (socks: BearsSocks) => hoops(socks, 1322);

const DECAL_CENTRE = { x: 400.5, y: 258 };
const decal = (helmet: BearsHelmet) =>
  `<path d="${BEARS_DECAL_KEYLINE_PATH}" fill="${white}" fill-rule="evenodd"/>` +
  `<path d="${BEARS_DECAL_LETTER_PATH}" fill="${helmet === 'navy-c' ? orange : navy}" fill-rule="evenodd"/>`;

// The C opens toward the face on both sides, so neither side view turns it back over.
export const bearsSideHelmet = (helmet: BearsHelmet) => decal(helmet);

/** The leading edge of each side's C, in front-helmet space. */
export function bearsFrontHelmet(helmet: BearsHelmet): string {
  const slice = (x: number, turn: number, flip: 1 | -1) =>
    group(
      `translate(${x} 66) rotate(${turn}) scale(${0.12 * flip} .24) translate(${-DECAL_CENTRE.x} ${-DECAL_CENTRE.y})`,
      decal(helmet)
    );
  return slice(176, 14, 1) + slice(384, -14, -1);
}

export const bearsBumper = (letters: string) =>
  rect(260, 87, 40, 13, white) +
  group(
    'translate(280 93.5) scale(.46 .48) translate(-38 -10.5)',
    path(BEARS_BUMPER_WORDMARK, letters)
  );

const star = (x: number, y: number, r: number) =>
  path(
    `M${Array.from({ length: 12 }, (_, i) => {
      const angle = (Math.PI * i) / 6;
      const reach = i % 2 ? r * 0.45 : r;
      return `${(x + reach * Math.sin(angle)).toFixed(1)},${(y - reach * Math.cos(angle)).toFixed(1)}`;
    }).join('L')}Z`,
    STAR_RED
  );

/** A white bumper carrying four six-pointed stars along the lower back of the shell. */
export const BEARS_STAR_BUMPER_DEFS = `<pattern id="bears-stars" patternUnits="userSpaceOnUse" x="0" y="0" width="860" height="720">${rect(0, 0, 860, 720, white)}${star(148, 214, 9)}${star(168, 226, 9)}${star(190, 233, 9)}${star(212, 238, 9)}</pattern>`;
