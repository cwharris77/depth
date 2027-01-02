// Denver marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatProfileReadable, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import type { PlacedMark } from '../../core/marks';
import { seatedCrownStripe } from '../../core/shared';
import { BRONCOS_PALETTE } from '../parts';
import { BRONCOS_CRUSH_DECAL, BRONCOS_HORSE_DECAL } from './construction';
import { BRONCOS_BLOCK_NUMBER_THREE, BRONCOS_NUMBER_THREE } from './numbers';
import { BRONCOS_CHEST_WORDMARK } from './paths';

const { navy, orange, white, royal, crushOrange } = BRONCOS_PALETTE;

export type BroncosJersey = 'orange' | 'white' | 'crush';
export type BroncosPants = 'orange' | 'white' | 'navy' | 'crush-white';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const edged = (d: string, fill: string, stroke: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
const mirrored = (art: string) => art + group('translate(588 0) scale(-1 1)', art);

// The modern numerals are perforated with small triangles.
const perforation = (id: string, body: string, hole: string, d: string) =>
  `<pattern id="${id}" width="8" height="8" patternUnits="userSpaceOnUse">` +
  rect(0, 0, 8, 8, body) +
  path(d, hole) +
  '</pattern>';
export const BRONCOS_DEFS =
  perforation('broncos-number-white', white, orange, 'M3,3H5L4,5Z') +
  perforation('broncos-number-navy', navy, '#C9D3E0', 'M3,5H5L4,3Z');

const NUMBER = {
  orange: { fill: 'url(#broncos-number-white)', edge: navy, word: navy },
  white: { fill: 'url(#broncos-number-navy)', edge: orange, word: orange },
  crush: { fill: white, edge: royal, word: '' },
};

const glyph = (jersey: BroncosJersey) => {
  const { fill, edge } = NUMBER[jersey];
  const d = jersey === 'crush' ? BRONCOS_BLOCK_NUMBER_THREE : BRONCOS_NUMBER_THREE;
  return edged(d, fill, edge, 9);
};

export const broncosChest = (jersey: BroncosJersey) =>
  (jersey === 'crush' ? '' : path(BRONCOS_CHEST_WORDMARK, NUMBER[jersey].word)) +
  group(
    'translate(294 624) scale(.99) translate(-294 -631.5)',
    group('translate(0 539) scale(1 1.16) translate(0 -539)', glyph(jersey))
  );

// Only Orange Crush carries a numeral on the shoulder.
export const broncosShoulderNumeral = (jersey: BroncosJersey) =>
  jersey === 'crush' ? glyph(jersey) : '';

export const broncosShoulderSide = (jersey: BroncosJersey) =>
  jersey === 'crush'
    ? group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', glyph(jersey))
    : '';

// Orange Crush's sleeve rings, from the top: royal, orange, white, orange, royal.
const CRUSH_BANDS = [
  [436, 20, royal],
  [456, 7, crushOrange],
  [463, 16, white],
  [479, 7, crushOrange],
  [486, 20, royal],
] as const;

/** The shoulder art seen head on, over both sleeves: the band falls toward the body. */
export function broncosFrontSleeves(jersey: BroncosJersey): string {
  if (jersey === 'crush') return flatFrontBands(CRUSH_BANDS);
  const cap = jersey === 'orange' ? white : orange;
  return mirrored(
    path('M112,397C74,402 40,424 31,452L112,494Z', cap) + path('M31,452L112,494V524L28,481Z', navy)
  );
}

export const broncosSwoosh = (jersey: BroncosJersey, nike: string) =>
  flatSleeveSwoosh(jersey === 'crush' ? 408 : 405, 62, nike);

export function broncosSleeve(jersey: BroncosJersey, nike: string): string {
  if (jersey === 'crush') {
    return (
      CRUSH_BANDS.map(([y, height, color]) => rect(184, y, 192, height, color)).join('') +
      broncosSwoosh(jersey, nike)
    );
  }
  // A white or orange cap over a navy band, spiked along its lower edge toward the front.
  return (
    path(
      'M184,459C200,398 248,378 292,380C343,384 374,425 376,474L290,424Z',
      jersey === 'orange' ? white : orange
    ) +
    path('M184,459L290,424L376,474L372,508L291,450L314,477L247,472L184,487Z', navy) +
    broncosSwoosh(jersey, nike)
  );
}

/** The three small triangles under the arm on the modern jerseys. */
export const broncosSidePanel = (jersey: BroncosJersey) =>
  jersey === 'crush'
    ? ''
    : path(
        'M253,578h12l-6,10z M253,601h12l-6,10z M253,624h12l-6,10z',
        jersey === 'white' ? orange : navy
      );

// The inside back of the neck: an orange band lettered with the team name.
export const broncosCollarLettering = (jersey: BroncosJersey) =>
  jersey === 'crush'
    ? undefined
    : rect(258, 401, 72, 13, orange) +
      group(
        'translate(294 407.5) scale(.7) translate(-294 -517.5)',
        path(BRONCOS_CHEST_WORDMARK, jersey === 'orange' ? navy : white)
      );

// The navy band around the orange jersey's V, and its line around the side of the neck.
export const BRONCOS_COLLAR_BAND = path(
  'M214,383C213,403 222,421 237,434L294,486L350,434C366,421 375,403 374,383H352C351,395 346,402 339,408L294,451L249,408C242,402 237,395 236,383Z',
  navy
);
export const BRONCOS_SIDE_COLLAR_BAND = `<path d="M221,338C246,344 268,346 286,349C310,353 334,360 352,373" fill="none" stroke="${navy}" stroke-width="8"/>`;

/** The orange edge inside the white jersey's neck opening. */
export const BRONCOS_WHITE_COLLAR = `<path d="M236,383C237,395 242,402 249,408L294,451L339,408C346,402 351,395 352,383" fill="none" stroke="${orange}" stroke-width="5"/>`;

// The 5280 down the back band of the side stripe, in its own small space.
const ALTITUDE =
  'M0 0H9V2H2V5H9V12H0V10H7V7H0Z M12 0H21V7H14V10H21V12H12V5H19V2H12Z M24 0H33V12H24Z M26 2V5H31V2Z M26 7V10H31V7Z M36 0H45V12H36Z M38 2V10H43V2Z';

// The long band with the lettering runs down the front; the short pointed one sits behind it.
const stripe = (long: string, short: string, ink: string, opacity: number, view: ProfileView) =>
  path('M302,755H273V1154L302,1127Z', long) +
  path('M273,755H250V909L273,951Z', short) +
  flatProfileReadable(
    view,
    287.5,
    `<path d="${ALTITUDE}" transform="translate(293.5 790) rotate(90)" fill="${ink}" fill-opacity="${opacity}" fill-rule="evenodd"/>`
  );

export function broncosPantsStripe(pants: BroncosPants, view: ProfileView): string {
  switch (pants) {
    case 'orange':
      return stripe(navy, white, white, 0.5, view);
    case 'white':
      return stripe(navy, orange, '#4C6BD6', 1, view);
    case 'navy':
      return stripe(white, orange, navy, 0.4, view);
    case 'crush-white':
      return path('M247,755H308V1158H247Z', crushOrange) + path('M267,755H288V1158H267Z', royal);
  }
}

// A mark's layers painted with the palette, in the mannequin's helmet coordinates.
const paint = (mark: PlacedMark) =>
  mark.layers
    .map((layer) =>
      layer.kind === 'fill'
        ? `<path d="${layer.d}" fill="${BRONCOS_PALETTE[layer.fill as keyof typeof BRONCOS_PALETTE]}" fill-rule="evenodd"/>`
        : ''
    )
    .join('');

export function broncosSideHelmet(view: ProfileView, crush: boolean): string {
  if (!crush) return paint(BRONCOS_HORSE_DECAL);
  const crown = seatedCrownStripe([
    { id: 'broncos-flat-crown-white-top', fill: 'white', weight: 1 },
    { id: 'broncos-flat-crown-orange', fill: 'crushOrange', weight: 2 },
    { id: 'broncos-flat-crown-white-bottom', fill: 'white', weight: 1 },
  ])
    .map(({ d }, i) => path(d, i === 1 ? crushOrange : white))
    .join('');
  const letter = paint({
    ...BRONCOS_CRUSH_DECAL,
    layers: BRONCOS_CRUSH_DECAL.layers.filter((layer) => !layer.id.includes('crown')),
  });
  // The whole left view is reflected, so its D is turned back to stay readable.
  // A white border sets the D off the royal shell.
  const edged = BRONCOS_CRUSH_DECAL.layers
    .filter((layer) => layer.id === 'broncos-decal-under' && layer.kind === 'fill')
    .map(({ d }) => `<path d="${d}" fill="${white}" stroke="${white}" stroke-width="5"/>`)
    .join('');
  const decal = edged + letter;
  return crown + (view === 'left' ? group('translate(828.8 0) scale(-1 1)', decal) : decal);
}

// The leading end of each side logo as the shell curves into the front view.
const frontSlice = (art: string, x: number, turn: number, scaleX: number, cx: number, cy: number) =>
  group(`translate(${x} 70) rotate(${turn}) scale(${scaleX} .42) translate(${-cx} ${-cy})`, art);

const HORSE_CENTRE = [388, 248] as const;
const D_CENTRE = [414, 238] as const;

// The horse faces forward on both sides, so the two slices mirror each other.
export const BRONCOS_HORSE_FRONT_HELMET =
  frontSlice(paint(BRONCOS_HORSE_DECAL), 178, 24, 0.22, ...HORSE_CENTRE) +
  frontSlice(paint(BRONCOS_HORSE_DECAL), 382, -24, -0.22, ...HORSE_CENTRE);

const FRONT_D = paint({
  ...BRONCOS_CRUSH_DECAL,
  layers: BRONCOS_CRUSH_DECAL.layers.filter((layer) => !layer.id.includes('crown')),
});

// The D is a letter, so neither slice is mirrored.
export const BRONCOS_CRUSH_FRONT_HELMET =
  rect(271, 0, 18, 130, white) +
  rect(275, 0, 10, 130, crushOrange) +
  frontSlice(FRONT_D, 180, 16, 0.24, ...D_CENTRE) +
  frontSlice(FRONT_D, 380, -16, 0.24, ...D_CENTRE);

/** The orange 5280 on the modern helmet's white front bumper. */
export const BRONCOS_BUMPER =
  rect(260, 87, 40, 13, white) +
  `<path d="${ALTITUDE}" transform="translate(264 89.2) scale(.72 .72)" fill="${orange}" fill-rule="evenodd"/>`;
