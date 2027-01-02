// Cincinnati marks for the flat figure. Numerals are in chest-numeral space.
import { flatProfileReadable, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import type { PlacedMark } from '../../core/marks';
import { BENGALS_PALETTE } from '../parts';
import { BENGALS_COLOR_RUSH_CHEST } from './chest-b';
import { BENGALS_COLOR_RUSH_SLEEVES } from './construction';
import { BENGALS_BLOCK_NUMBER_THREE, BENGALS_NUMBER_THREE } from './numbers';
import {
  BENGALS_HELMET_STRIPE_PATH,
  BENGALS_SLEEVE_STRIPE_PATH_LEFT,
  BENGALS_SLEEVE_STRIPE_PATH_RIGHT,
} from './paths';
import {
  BENGALS_BROW_STRIPES,
  BENGALS_PROFILE_COLOR_RUSH_PANTS,
  BENGALS_PROFILE_HOME_PANTS,
  BENGALS_PROFILE_LEGACY_SLEEVE,
  BENGALS_PROFILE_PANTS,
  BENGALS_PROFILE_SLEEVE_STRIPES,
} from './side';
import { BENGALS_PAUL_BROWN_SIGNATURE } from './signature';
import { BENGALS_CHEST_WORDMARK } from './wordmark';

const { black, orange, white } = BENGALS_PALETTE;

export type BengalsJersey = 'black' | 'white' | 'orange' | 'color-rush';
export type BengalsPants = 'black' | 'white' | 'white-orange' | 'orange' | 'white-claws';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const edged = (d: string, fill: string, stroke: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

// A mark's layers painted in their own colours, or all in one.
const paint = (mark: PlacedMark, color?: string) =>
  mark.layers
    .map((layer) => {
      if (layer.kind !== 'fill') return '';
      const fill = color ?? BENGALS_PALETTE[layer.fill as keyof typeof BENGALS_PALETTE];
      return `<path d="${layer.d}" fill="${fill}" fill-rule="evenodd"/>`;
    })
    .join('');

const NUMBER: Record<BengalsJersey, { fill: string; edge?: string; word: string; stripe: string }> =
  {
    black: { fill: white, edge: orange, word: orange, stripe: orange },
    white: { fill: black, edge: orange, word: orange, stripe: black },
    orange: { fill: white, edge: black, word: black, stripe: black },
    'color-rush': { fill: black, word: '', stripe: black },
  };

const glyph = (jersey: BengalsJersey) => {
  const { fill, edge } = NUMBER[jersey];
  const d = jersey === 'color-rush' ? BENGALS_BLOCK_NUMBER_THREE : BENGALS_NUMBER_THREE;
  return edge ? edged(d, fill, edge, 9) : path(d, fill);
};

// The chest numeral is taller than the shoulder glyph, extending down from the same top.
const tall = (art: string) => group('translate(0 539) scale(1 1.2) translate(0 -539)', art);

export const bengalsChest = (jersey: BengalsJersey) =>
  group(
    'translate(0 -10)',
    jersey === 'color-rush'
      ? paint(BENGALS_COLOR_RUSH_CHEST)
      : paint(BENGALS_CHEST_WORDMARK, NUMBER[jersey].word)
  ) + group('translate(294 622) scale(.99) translate(-294 -631.5)', tall(glyph(jersey)));

// Only the Color Rush set carries a numeral on the shoulder.
export const bengalsShoulderNumeral = (jersey: BengalsJersey) =>
  jersey === 'color-rush' ? glyph(jersey) : '';

export const bengalsShoulderSide = (jersey: BengalsJersey) =>
  jersey === 'color-rush'
    ? group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', glyph(jersey))
    : '';

/** The signature on the inside of the back neck. */
export const bengalsCollarLettering = (jersey: BengalsJersey) =>
  jersey === 'color-rush'
    ? undefined
    : group(
        'translate(294 408) scale(.9) translate(-294 -394)',
        paint(BENGALS_PAUL_BROWN_SIGNATURE, jersey === 'black' ? orange : black)
      );

/** The shoulder art seen head on, over both sleeves. */
export const bengalsFrontSleeves = (jersey: BengalsJersey) =>
  jersey === 'color-rush'
    ? // The caps stop at the sleeve hem.
      `<clipPath id="bengals-caps"><path d="M0 0H588V541H0Z"/></clipPath>` +
      `<g clip-path="url(#bengals-caps)">${paint(BENGALS_COLOR_RUSH_SLEEVES)}</g>`
    : path(BENGALS_SLEEVE_STRIPE_PATH_LEFT, NUMBER[jersey].stripe) +
      path(BENGALS_SLEEVE_STRIPE_PATH_RIGHT, NUMBER[jersey].stripe);

// The black band of the Color Rush V, and its line around the side of the neck.
export const BENGALS_COLLAR_BAND = path(
  'M208,383C206,406 216,424 232,438L294,495L356,438C372,424 382,406 380,383H352C351,395 346,402 339,408L294,451L249,408C242,402 237,395 236,383Z',
  black
);
export const BENGALS_SIDE_COLLAR_BAND = `<path d="M221,338C246,344 268,346 286,349C310,353 334,360 352,373" fill="none" stroke="${black}" stroke-width="9"/>`;

export const bengalsSwoosh = (jersey: BengalsJersey, nike: string) =>
  flatSleeveSwoosh(jersey === 'color-rush' ? 484 : 488, 40, nike);

export function bengalsSleeve(jersey: BengalsJersey, view: ProfileView, nike: string): string {
  const swoosh = bengalsSwoosh(jersey, nike);
  if (jersey === 'color-rush') {
    // The claws are cut out of the cap, so they stop at its edge.
    const cap = 'M184,414Q278,366 376,414V560H184Z';
    return (
      path(cap, black) +
      `<clipPath id="bengals-cap-${view}"><path d="${cap}"/></clipPath>` +
      `<g clip-path="url(#bengals-cap-${view})">${BENGALS_PROFILE_LEGACY_SLEEVE.map((d) => path(d, white)).join('')}</g>` +
      // The swoosh sits on the black cap, clear of the cuts.
      flatProfileReadable(view, 298, bengalsSwoosh(jersey, nike))
    );
  }
  return (
    BENGALS_PROFILE_SLEEVE_STRIPES.map((d) => path(d, NUMBER[jersey].stripe)).join('') + swoosh
  );
}

const PANTS_CUTS: Record<BengalsPants, { shapes: readonly string[]; color: string }> = {
  black: { shapes: BENGALS_PROFILE_HOME_PANTS, color: orange },
  white: { shapes: BENGALS_PROFILE_PANTS, color: black },
  'white-orange': { shapes: BENGALS_PROFILE_PANTS, color: orange },
  orange: { shapes: BENGALS_PROFILE_PANTS, color: black },
  'white-claws': { shapes: BENGALS_PROFILE_COLOR_RUSH_PANTS, color: black },
};

/** The tiger cuts down the side of the leg. */
export const bengalsPantsStripe = (pants: BengalsPants) => {
  const { shapes, color } = PANTS_CUTS[pants];
  return shapes.map((d) => path(d, color)).join('');
};

export const bengalsSideHelmet = () => path(BENGALS_HELMET_STRIPE_PATH, black);

export const BENGALS_FRONT_HELMET = BENGALS_BROW_STRIPES.map((d) => path(d, black)).join('');

// The striped B on the front bumper.
export const BENGALS_BUMPER =
  rect(260, 87, 40, 13, white) +
  group('translate(95 -229) scale(.63)', paint(BENGALS_COLOR_RUSH_CHEST));
