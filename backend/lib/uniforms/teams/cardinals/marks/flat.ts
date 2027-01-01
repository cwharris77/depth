// Arizona marks for the flat figure. Sleeve and pants art are in the flat garment template's space.
import { flatProfileReadable, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import type { PartLayer } from '../../core/parts';
import { CARDINALS_PALETTE as P } from '../parts';
import { CARDINALS_EGGSHELL_HELMET_DECAL, CARDINALS_HELMET_DECAL } from './helmet';
import {
  CARDINALS_CHEST,
  CARDINALS_NECKAWAY,
  CARDINALS_NECKHOME,
  CARDINALS_RIVALCHEST,
  CARDINALS_RIVALRIES_JERSEY_ART,
} from './jersey-art';
import { CARDINALS_NUMBER_THREE, CARDINALS_RIVAL_NUMBER_SHADOW } from './numbers';
import { CARDINALS_JERSEY_SPECKLES, CARDINALS_PANTS_SPECKLES } from './speckles';

export type CardinalsJersey = 'red' | 'white' | 'black' | 'rivalries';
export type CardinalsPants = 'red' | 'white' | 'black' | 'cream';

// CARDINALS in block capitals, 89 by 10, for the sleeve band and the front bumper.
const BLOCK_WORDMARK =
  'M8 0H0V10H8V8H2V2H8Z M10 10L13 0H16L19 10H17L16.5 8H12.5L12 10Z M13 6H16L14.5 2Z M21 0H29V6H27L30 10H27L24 6H23V10H21Z M23 2V4H27V2Z M32 0H38L41 2V8L38 10H32Z M34 2V8H37L39 7V3L37 2Z M43 0H45V10H43Z M48 0H50L55 6V0H57V10H55L50 4V10H48Z M59 10L62 0H65L68 10H66L65.5 8H61.5L61 10Z M62 6H65L63.5 2Z M70 0H72V8H78V10H70Z M80 0H89V2H82V4H89V10H80V8H87V6H80Z';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

/** Centres a box on a point at a given width. */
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
const fitted = (d: string, x: number, y: number, width: number, fill: string) =>
  fit(boundsOf(d), x, y, width, path(d, fill));
const wordmark = (x: number, y: number, width: number, height: number, fill: string) =>
  group(
    `translate(${x - width / 2} ${y - height / 2}) scale(${(width / 89).toFixed(4)} ${height / 10})`,
    `<path d="${BLOCK_WORDMARK}" fill="${fill}" fill-rule="evenodd"/>`
  );

const NUMERAL: Record<CardinalsJersey, { fill: string; edge: string }> = {
  red: { fill: P.white, edge: P.silver },
  white: { fill: P.cardinal, edge: P.numberKeyline },
  black: { fill: P.cardinal, edge: P.silver },
  rivalries: { fill: P.rivalRed, edge: '' },
};

export function cardinalsChest(jersey: CardinalsJersey): string {
  const { fill, edge } = NUMERAL[jersey];
  const outline = edge ? ` stroke="${edge}" stroke-width="7" paint-order="stroke"` : '';
  // The shadow outline is 175 units tall, so it is brought down to the numeral's 155.
  const shadow =
    jersey === 'rivalries'
      ? group(
          'translate(0 547) scale(1 .8857) translate(0 -547)',
          path(CARDINALS_RIVAL_NUMBER_SHADOW, P.rivalOrange)
        )
      : '';
  const number = group(
    'translate(294 624) scale(1.22) translate(-294 -616.5)',
    `${shadow}<path d="${CARDINALS_NUMBER_THREE}" fill="${fill}"${outline}/>`
  );
  if (jersey === 'red') return fitted(CARDINALS_CHEST, 294, 509, 190, P.white) + number;
  if (jersey === 'rivalries')
    return fitted(CARDINALS_RIVALCHEST, 294, 511, 132, P.rivalRed) + number;
  return number;
}

// Only the home jersey numbers its shoulders.
export const cardinalsShoulderNumeral = (jersey: CardinalsJersey): string =>
  jersey === 'red' ? path(CARDINALS_NUMBER_THREE, P.white) : '';

export const cardinalsShoulderSide = (jersey: CardinalsJersey): string => {
  const art = cardinalsShoulderNumeral(jersey);
  return art && group('translate(278 362) scale(.4 .125) translate(-294 -616.5)', art);
};

// The away and black sleeve band in profile heights: a rail, the silver label block and a rail.
export const CARDINALS_BANDS = [
  [440, 8, P.cardinal],
  [452, 34, P.silver],
  [490, 8, P.cardinal],
] as const;
export const hasSleeveBands = (jersey: CardinalsJersey) => jersey === 'white' || jersey === 'black';

const patch = CARDINALS_RIVALRIES_JERSEY_ART.layers
  .filter((layer: PartLayer) => /patch-.+-left$/.test(layer.id))
  .map((layer) => (layer.kind === 'fill' ? path(layer.d, P[layer.fill as keyof typeof P]) : ''))
  .join('');
// The state flag patch, moved from the mannequin's sleeve to the profile sleeve.
// It fills the cap between the swoosh and the hem, set forward so its front edge wraps into view.
const PATCH_X = 306;
const sleevePatch = group('translate(244.8 -61.6) scale(1.55 1.05)', patch);

/** The marks on the outside of the sleeve, which also wrap onto the front. */
export function cardinalsSleeveMarks(
  jersey: CardinalsJersey,
  swoosh: string,
  view: ProfileView
): string {
  if (hasSleeveBands(jersey)) {
    return (
      flatSleeveSwoosh(421, 50, swoosh) +
      flatProfileReadable(view, 278, wordmark(278, 469, 122, 21, P.numberKeyline))
    );
  }
  if (jersey === 'rivalries') {
    // The patch carries the state outline, so the left profile turns it back the right way round.
    return flatSleeveSwoosh(421, 50, swoosh) + flatProfileReadable(view, PATCH_X, sleevePatch);
  }
  return flatSleeveSwoosh(421, 50, swoosh);
}

export function cardinalsSleeve(
  jersey: CardinalsJersey,
  swoosh: string,
  view: ProfileView
): string {
  const bands = hasSleeveBands(jersey)
    ? CARDINALS_BANDS.map(([y, height, fill]) => rect(184, y, 192, height, fill)).join('')
    : '';
  return cardinalsJerseySpeckles(jersey) + bands + cardinalsSleeveMarks(jersey, swoosh, view);
}

// The speckle fields are sized to the mannequin, so they are stretched to reach the shoulders and
// hems of the flat garment.
const jerseySpeckles = group(
  'translate(0 330) scale(1 1.35) translate(0 -383)',
  path(CARDINALS_JERSEY_SPECKLES, P.speckle)
);
export const cardinalsJerseySpeckles = (jersey: CardinalsJersey): string =>
  jersey === 'rivalries' ? jerseySpeckles : '';

const pantsSpeckles = CARDINALS_PANTS_SPECKLES.layers
  .map((layer) => path(layer.d, P.speckle))
  .join('');
export const cardinalsPantsFront = (pants: CardinalsPants): string =>
  pants === 'cream' ? group('translate(0 806) scale(1 1.12) translate(0 -807)', pantsSpeckles) : '';

// A silver centre between two cardinal pinstripes, set apart by the pants colour.
const linedStripe = (body: string) =>
  rect(255, 755, 48, 400, P.cardinal) +
  rect(263, 755, 32, 400, body) +
  rect(267, 755, 24, 400, P.silver);

export const CARDINALS_PANTS_STRIPE: Record<CardinalsPants, string> = {
  red: '',
  white: linedStripe(P.white),
  black: linedStripe(P.black),
  // One wide red stripe with a copper edge.
  cream:
    group('translate(0 -52)', pantsSpeckles) +
    rect(261, 755, 36, 400, P.rivalRed) +
    rect(297, 755, 8, 400, P.rivalOrange),
};

/** The lettering inside the back of the collar. */
export function cardinalsNeckLettering(jersey: CardinalsJersey): string {
  if (jersey === 'rivalries') {
    const rays = CARDINALS_RIVALRIES_JERSEY_ART.layers.find(({ id }) => id.endsWith('neck-rays'));
    if (!rays) throw new Error('Missing Cardinals collar rays');
    return group('translate(0 13)', path(rays.d, P.speckle));
  }
  const [d, fill] =
    jersey === 'red' ? [CARDINALS_NECKHOME, P.white] : [CARDINALS_NECKAWAY, P.cardinal];
  // The outlines sit centred on the mannequin's collar, 13 units above the template's back band.
  return group('translate(0 13)', path(d, fill));
}

// Each side of the shell turns away head on, so only the beak end of its bird comes round the edge.
const frontSides = (art: string) => {
  const slice = group('translate(191 74) rotate(12) scale(.2 .42) translate(-526 -310)', art);
  return slice + group('translate(560 0) scale(-1 1)', slice);
};

const decal = (layers: readonly PartLayer[]) =>
  layers
    .map((layer) =>
      layer.kind === 'fill'
        ? `<path d="${layer.d}" fill="${P[layer.fill as keyof typeof P]}" fill-rule="evenodd"/>`
        : ''
    )
    .join('');

export const cardinalsFrontHelmet = (helmet: 'white' | 'black' | 'cream'): string =>
  frontSides(
    decal((helmet === 'cream' ? CARDINALS_EGGSHELL_HELMET_DECAL : CARDINALS_HELMET_DECAL).layers)
  );

/** CARDINALS on the white shell's bumper, ARIZONA on the black and cream ones. */
export function cardinalsBumper(helmet: 'white' | 'black' | 'cream'): string {
  if (helmet === 'white') return wordmark(280, 94.5, 52, 7, P.cardinal);
  const fill = helmet === 'cream' ? P.rivalRed : P.black;
  return fitted(CARDINALS_RIVALCHEST, 280, 94.5, 44, fill);
}
