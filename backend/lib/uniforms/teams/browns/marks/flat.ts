// Cleveland marks for the flat figure. Numerals are in chest-numeral space.
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { seatedCrownStripe } from '../../core/shared';
import { BROWNS_PALETTE } from '../parts';
import { BROWNS_NUMBER_THREE } from './numbers';

const { brown, orange, white } = BROWNS_PALETTE;

export type BrownsJersey = 'brown' | 'white' | 'throwback';
export type BrownsPants = 'white' | 'orange' | 'brown';
export type BrownsHelmet = 'orange' | 'orange-1946' | 'white';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

const NUMBER: Record<BrownsJersey, string> = { brown: white, white: brown, throwback: brown };

// The throwback numeral is outlined in orange, heavier below and to one side.
const edged = (d: string) =>
  `<path d="${d}" fill="${orange}" stroke="${orange}" stroke-width="9" stroke-linejoin="round"/>`;
const glyph = (jersey: BrownsJersey) =>
  (jersey === 'throwback'
    ? edged(BROWNS_NUMBER_THREE) + group('translate(5 5)', edged(BROWNS_NUMBER_THREE))
    : '') + path(BROWNS_NUMBER_THREE, NUMBER[jersey]);

// The year of the franchise's first season, as its own small outline.
const YEAR =
  'M0 2L3 0H5V10H3V3L0 4Z M7 0H13V10H11V6H7Z M9 2V4H11V2Z M15 0H17V4H19V0H21V10H19V6H15Z M23 0H29V2H25V4H29V10H23Z M25 6V8H27V6Z';

// The football-shaped patch over the wearer's heart on the throwback, striped at both ends and
// laced along the top.
const BALL = 'M347,497C357,480 387,480 397,497C387,514 357,514 347,497Z';
const PATCH =
  `<clipPath id="browns-patch"><path d="${BALL}"/></clipPath>` +
  path(BALL, white) +
  `<g clip-path="url(#browns-patch)">${[352, 389].map((x) => rect(x, 480, 3, 34, orange)).join('')}${[356, 385].map((x) => rect(x, 480, 3, 34, brown)).join('')}</g>` +
  `<path d="${BALL}" fill="none" stroke="${brown}" stroke-width="2"/>` +
  `<path d="M364,487H380M367,484.5V489.5M372,484.5V489.5M377,484.5V489.5" fill="none" stroke="${brown}" stroke-width="1.4"/>` +
  `<path d="${YEAR}" transform="translate(360 492) scale(.83 1)" fill="${brown}" fill-rule="evenodd"/>`;

export const brownsChest = (jersey: BrownsJersey) =>
  group(
    'translate(294 616) scale(1) translate(-294 -616.5)',
    group('translate(0 539) scale(1 1.16) translate(0 -539)', glyph(jersey))
  ) + (jersey === 'throwback' ? PATCH : '');

// The throwback carries no shoulder numeral.
export const brownsShoulderNumeral = (jersey: BrownsJersey) =>
  jersey === 'throwback' ? '' : glyph(jersey);

export const brownsShoulderSide = (jersey: BrownsJersey) =>
  jersey === 'throwback'
    ? ''
    : group('translate(278 365.5) scale(.47 .118) translate(-294 -616.5)', glyph(jersey));

// Five sleeve bands, from the top. The throwback's inner bands are thinner.
function bands(jersey: BrownsJersey): [number, number, string][] {
  const outer = jersey === 'brown' ? white : brown;
  const heights = jersey === 'throwback' ? [17, 9, 17, 9, 17] : [14, 14, 14, 14, 14];
  let y = 430;
  return heights.map((height, i) => {
    const band: [number, number, string] = [y, height, i % 2 === 0 ? outer : orange];
    y += height;
    return band;
  });
}

/** The sleeve bands seen head on. */
export const brownsFrontBands = (jersey: BrownsJersey) => flatFrontBands(bands(jersey));

export const brownsSwoosh = (nike: string) => flatSleeveSwoosh(408, 40, nike);

export const brownsSleeve = (jersey: BrownsJersey, nike: string) =>
  bands(jersey)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('') + brownsSwoosh(nike);

/** The year on the inside back of the brown jersey's neck. */
export const brownsCollarLettering = (jersey: BrownsJersey) =>
  jersey === 'brown'
    ? rect(262, 398, 64, 2, orange) +
      rect(262, 411, 64, 2, orange) +
      `<path d="${YEAR}" transform="translate(283 402) scale(.75 .7)" fill="${orange}" fill-rule="evenodd"/>`
    : undefined;

// Orange-brown-orange on white pants, brown-white-brown on orange.
export function brownsPantsStripe(pants: BrownsPants, jersey: BrownsJersey): string {
  if (pants === 'brown') return '';
  const [rail, centre] = pants === 'orange' ? [brown, white] : [orange, brown];
  // The throwback's centre is its widest band.
  const inner = jersey === 'throwback' ? 22 : 14;
  return rect(254, 755, 48, 400, rail) + rect(278 - inner / 2, 755, inner, 400, centre);
}

export function brownsSideHelmet(view: ProfileView, helmet: BrownsHelmet): string {
  const [outer, centre] =
    helmet === 'orange' ? [brown, white] : helmet === 'white' ? [brown, orange] : [orange, white];
  const stripe = seatedCrownStripe([
    { id: 'browns-flat-crown-top', fill: 'brown', weight: 1 },
    { id: 'browns-flat-crown-centre', fill: 'white', weight: 1 },
    { id: 'browns-flat-crown-bottom', fill: 'brown', weight: 1 },
  ])
    .map(({ d }, i) => path(d, i === 1 ? centre : outer))
    .join('');
  if (helmet !== 'orange-1946') return stripe;
  // The 2021 shell wears its player numeral on the side.
  const numeral = group(
    'translate(414 300) scale(.62) translate(-294 -616.5)',
    path(BROWNS_NUMBER_THREE, brown)
  );
  return stripe + (view === 'left' ? group('translate(828.8 0) scale(-1 1)', numeral) : numeral);
}

export function brownsFrontHelmet(helmet: BrownsHelmet): string {
  if (helmet === 'orange-1946') return rect(274, 0, 12, 130, white);
  const [outer, centre] = helmet === 'orange' ? [brown, white] : [brown, orange];
  return rect(262, 0, 36, 130, outer) + rect(274, 0, 12, 130, centre);
}

// BROWNS in plain strokes on the white front bumper.
export const BROWNS_BUMPER =
  rect(260, 87, 40, 13, white) +
  `<path d="M263,90V97M263,90H266V93.5H263H266V97H263M269,97V90H272V93.5H269L272,97M275,90H278V97H275ZM281,90L282,97L283,93L284,97L285,90M288,97V90L291,97V90M297,90H294V93.5H297V97H294" fill="none" stroke="${brown}" stroke-width="1.2" stroke-linejoin="round"/>`;
