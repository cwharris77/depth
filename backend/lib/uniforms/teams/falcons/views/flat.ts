import type { CatalogDesign, Combination } from '../../core/catalog';
import { flatSwoosh, type FlatKit } from '../../core/flat-figure';
import {
  FLAT_2020_PANEL,
  FLAT_2020_STRIPE,
  FLAT_2020_THREE,
  FLAT_2026_THREE,
  FLAT_ATL,
  FLAT_ATL_WING,
  flat2026Stripe,
  flatChestWord,
  flatCollarLettering,
  flatSleeveFalcon,
} from '../marks/flat';
import { FALCONS_PALETTE } from '../parts';

// The flat figure's cloth paints. Black is lifted off pure black so seams and edges stay visible.
const PAINT = {
  black: '#19191C',
  white: '#F6F7FA',
  red: '#C90025',
  silver: '#A5ACAF',
  ink: '#0B0B0D',
  print: '#FAFAFA',
  shell: '#000000',
};
type Cloth = 'black' | 'white' | 'red';

const LINES: Record<Cloth, { seam: string; edge: string; hem: string; legEdge: string }> = {
  black: { seam: '#4B4C54', edge: '#3C3D44', hem: '#4B4C54', legEdge: '#08080A' },
  white: { seam: '#B4BECC', edge: '#A3ACB9', hem: '#A3ACB9', legEdge: '#A3ACB9' },
  red: { seam: '#8E0A1E', edge: '#6E0819', hem: '#5E0815', legEdge: '#6E0819' },
};
const PANTS_LINES = {
  black: { seam: '#3A3A41', fly: '#000000' },
  white: { seam: '#B4BECC', fly: '#55627C' },
};
// The inside of an empty collar sits in shade behind its back band.
const COLLAR_INSIDE: Record<Cloth, string> = { black: '#0E0E10', white: '#DDE1E8', red: '#8E0A1E' };

const cloth = (key: string): Cloth => {
  const name = key.replace('-2026', '');
  if (name === 'black' || name === 'white' || name === 'red') return name;
  throw new Error(`No flat Falcons cloth for ${key}`);
};
// Swooshes are printed marks, so white is the print white rather than the cloth's.
const nike = (key: string | undefined): string => {
  if (!key) throw new Error('The flat Falcons figure needs its swoosh colors');
  return cloth(key) === 'white' ? PAINT.print : PAINT[cloth(key)];
};

// The 2020 numerals carry a solid drop shadow to the right instead of an outline.
const shadowed = (d: string, face: string, shadow: string) =>
  Array.from(
    { length: 18 },
    (_, i) => `<path d="${d}" transform="translate(${(i + 1) / 2} 0)" fill="${shadow}"/>`
  ).join('') + `<path d="${d}" fill="${face}"/>`;
const outlined = (d: string, face: string, width: number) =>
  `<path d="${d}" fill="${face}" stroke="${PAINT.ink}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;

// The digit on top of the shoulder, flattened by the eye-level side view.
const shoulderSide = (numeral: string, width: number, height: number, x = 278, y = 363) =>
  `<g transform="translate(${x} ${y}) scale(${width / 88} ${height / 155}) translate(-294 -616.5)">${numeral}</g>`;

const FALCON_PAINTS = { black: '#000000', white: '#FFFFFF', red: PAINT.red, silver: PAINT.silver };

const fade = (id: string, from: number, to: number) =>
  `<linearGradient id="${id}" x1="0" y1="${from}" x2="0" y2="${to}" gradientUnits="userSpaceOnUse"><stop stop-color="${PAINT.red}"/><stop offset="1" stop-color="#19171A"/></linearGradient>`;
const GRADIENT = {
  jersey: 'url(#falcons-front)',
  jerseySide: 'url(#falcons-side)',
  jerseyEdge: 'url(#falcons-edge)',
  defs:
    fade('falcons-front', 520, 760) +
    fade('falcons-side', 475, 715) +
    '<linearGradient id="falcons-edge" x1="0" y1="560" x2="0" y2="780" gradientUnits="userSpaceOnUse"><stop stop-color="#5E0815"/><stop offset="1" stop-color="#0B0A0C"/></linearGradient>',
};

const bumper = (modern: boolean) =>
  `<g transform="translate(${modern ? 259 : 257} 88.5) scale(${modern ? 0.107 : 0.112} .088)">${
    modern
      ? `<path d="${FLAT_ATL_WING.body}" fill="${PAINT.ink}" stroke="${PAINT.silver}" stroke-width="10"/><path d="${FLAT_ATL_WING.streaks}" fill="none" stroke="${PAINT.red}" stroke-width="8"/>`
      : ''
  }<path aria-label="ATL" d="${FLAT_ATL}" fill="${PAINT.ink}"/></g>`;

export function falconsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const modern = design.jersey.endsWith('-2026');
  const gradient = design.jersey === 'red';
  const body = cloth(design.jersey);
  const pants = cloth(combination.pants);
  const socks = cloth(combination.socks ?? combination.pants);
  if (pants === 'red') throw new Error('The Falcons have no red pants');
  const lines = LINES[body];
  const sleeveNike = nike(design.sleeveNike);

  const face = { black: PAINT.print, white: modern ? PAINT.red : PAINT.black, red: PAINT.print }[
    body
  ];
  const numeral = (outline: number) =>
    modern
      ? outlined(FLAT_2026_THREE, face, outline)
      : shadowed(FLAT_2020_THREE, face, gradient ? PAINT.ink : PAINT.red);
  // Small digits need a heavier outline to survive the reduction.
  const shoulderNumeral = numeral(13);

  const chest = modern
    ? flatChestWord(
        body === 'red' ? 'FALCONS' : 'ATLANTA',
        body === 'red' ? PAINT.print : PAINT.ink
      ) + numeral(9)
    : `<g transform="translate(0 11)"><path transform="translate(221.7 491.5) scale(.35 .385)" d="${FLAT_ATL}" fill="${gradient ? PAINT.print : PAINT.red}"/>${numeral(9)}</g>`;

  return {
    jersey: PAINT[body],
    jerseySide: PAINT[body],
    sleeveSide: PAINT[body],
    jerseyEdge: lines.edge,
    ...(gradient ? GRADIENT : {}),
    pants: PAINT[pants],
    socks: PAINT[socks],
    pantsNike: nike(combination.pantsNike),
    seam: lines.seam,
    sleeveHem: lines.hem,
    pantsEdge: LINES[pants].legEdge,
    pantsSeam: PANTS_LINES[pants].seam,
    pantsFly: PANTS_LINES[pants].fly,
    socksEdge: LINES[socks].legEdge,
    chest: `<g data-layer-id="falcons-${modern ? '2026' : '2020'}-chest">${chest}</g>`,
    shoulderNumeral,
    shoulderSide: modern
      ? shoulderSide(shoulderNumeral, 52, 19, 275, 363.5)
      : shoulderSide(shoulderNumeral, 56, 20),
    sleeveFront:
      flatSwoosh(279, 397, 46, sleeveNike) + flatSleeveFalcon(278, 446, 0.24, FALCON_PAINTS),
    sleeveArt:
      flatSwoosh(279, 397, 56, sleeveNike) + flatSleeveFalcon(279, 449, 0.245, FALCON_PAINTS),
    jerseyPanel: modern ? '' : `<path d="${FLAT_2020_PANEL}" fill="${PAINT.red}"/>`,
    pantsStripe: modern
      ? flat2026Stripe(PAINT)
      : `<path d="${FLAT_2020_STRIPE}" fill="${PAINT.red}"/>`,
    collarInside: COLLAR_INSIDE[body],
    collarBand: PAINT[body],
    ...(modern
      ? {
          collarLettering: flatCollarLettering(
            'DIRTY BIRDS',
            body === 'red' ? PAINT.print : PAINT.red
          ),
        }
      : {}),
    helmet: {
      shell: PAINT.shell,
      facemask: PAINT.silver,
      outline: PAINT.silver,
      bumper: bumper(modern),
      repaint: { [FALCONS_PALETTE.red]: PAINT.red },
    },
  };
}
