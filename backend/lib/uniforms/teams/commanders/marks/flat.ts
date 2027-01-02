// Washington marks for the flat figure. Numerals are in chest-numeral space; sleeve and pants art
// are in the flat garment template's space.
import { JERSEY_NUMBER_THREE } from '../../../jersey-art';
import { flatFrontBands, flatSleeveSwoosh } from '../../core/flat-figure';
import type { ProfileView } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { seatedCrownStripe } from '../../core/shared';
import { COMMANDERS_PALETTE as P } from '../parts';
import { COMMANDERS_W_DECAL } from './construction';
import { COMMANDERS_NUMBER_PATTERNS, COMMANDERS_NUMBER_THREE } from './numbers';
import {
  COMMANDERS_CHEST_COMMANDERS,
  COMMANDERS_CHEST_FRAME,
  COMMANDERS_CHEST_WASHINGTON,
} from './profile';

export type CommandersJersey = 'burgundy' | 'white' | 'burgundy-2026' | 'white-2026';
export type CommandersPants = 'burgundy' | 'white' | 'burgundy-2026' | 'white-2026';
export type CommandersHelmet = 'burgundy' | 'burgundy-2022' | 'burgundy-2026';
/** The 1972 throwback shares the home jersey's colours but wears no chest word. */
export type CommandersStyle = CommandersJersey | 'throwback';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;
const keylined = (d: string, fill: string, edge: string, width: number) =>
  `<path d="${d}" fill="${fill}" stroke="${edge}" stroke-width="${width}" stroke-linejoin="round" paint-order="stroke"/>`;

const is2026 = (style: CommandersStyle) => style === 'burgundy-2026' || style === 'white-2026';

// The white numeral's printed fade, clipped to the digit.
const STIPPLED =
  keylined(COMMANDERS_NUMBER_THREE, P.burgundy, P.black, 10) +
  `<clipPath id="commanders-flat-number"><path d="${COMMANDERS_NUMBER_THREE}"/></clipPath><g clip-path="url(#commanders-flat-number)">${path(
    COMMANDERS_NUMBER_PATTERNS['commanders-number-stipple'].shapes[1].d,
    P.white
  )}</g>`;

const glyph = (style: CommandersStyle) => {
  if (style === 'white') return STIPPLED;
  if (style === 'white-2026') return keylined(JERSEY_NUMBER_THREE, P.burgundy, P.gold, 9);
  if (style === 'burgundy-2026') return keylined(JERSEY_NUMBER_THREE, P.white, P.gold, 9);
  return keylined(COMMANDERS_NUMBER_THREE, P.gold, P.white, 10);
};

export function commandersChest(style: CommandersStyle): string {
  const word =
    style === 'burgundy'
      ? group(
          'translate(0 49)',
          path(COMMANDERS_CHEST_FRAME, P.gold) + path(COMMANDERS_CHEST_COMMANDERS, P.gold)
        )
      : style === 'white'
        ? group('translate(0 46)', path(COMMANDERS_CHEST_WASHINGTON, P.burgundy))
        : '';
  const chest = word + group('translate(294 630) scale(1.12) translate(-294 -616.5)', glyph(style));
  return is2026(style) ? `<g id="commanders-2026-chest">${chest}</g>` : chest;
}

export const commandersShoulderNumeral = (style: CommandersStyle) =>
  is2026(style) ? glyph(style) : '';

export const commandersShoulderSide = (style: CommandersStyle) =>
  is2026(style)
    ? group('translate(278 386) scale(.4 .125) translate(-294 -616.5)', glyph(style))
    : '';

function bands(style: CommandersStyle): [number, number, string][] {
  if (style === 'white') {
    return [
      [320, 120, P.burgundy],
      [479, 13, P.black],
    ];
  }
  // The 2026 jerseys finish each sleeve in two hem stripes.
  if (is2026(style)) {
    return [
      [474, 13, style === 'white-2026' ? P.burgundy : P.white],
      [487, 16, P.gold],
    ];
  }
  return [
    [448, 19, P.gold],
    [467, 15, P.white],
    [482, 19, P.gold],
  ];
}

// The away sleeve's burgundy dots, fading as they fall from the cap.
const STIPPLE = Array.from({ length: 7 }, (_, row) => {
  const size = 5.6 - row * 0.7;
  return Array.from({ length: 24 }, (_, col) =>
    rect(
      184 + col * 8 + (row % 2) * 4,
      441 + row * 5.5,
      Number(size.toFixed(1)),
      Number(size.toFixed(1)),
      P.burgundy
    )
  ).join('');
}).join('');

export function commandersFrontBands(style: CommandersStyle): string {
  const front = flatFrontBands(bands(style));
  if (style !== 'white') return front;
  const dots = group('translate(-166 45)', STIPPLE);
  return (
    `<clipPath id="commanders-flat-stipple"><path d="M0 486H86V526H0Z"/></clipPath>` +
    `<g clip-path="url(#commanders-flat-stipple)">${dots}</g><g transform="translate(588 0) scale(-1 1)"><g clip-path="url(#commanders-flat-stipple)">${dots}</g></g>` +
    front
  );
}

// On the 2026 jerseys the swoosh rides the top of the shoulder, above the number; the white 2022
// jersey wears it large on the cap.
export function commandersSwoosh(style: CommandersStyle, swoosh: string): string {
  if (is2026(style)) return flatSleeveSwoosh(358, 38, swoosh);
  return flatSleeveSwoosh(style === 'white' ? 418 : 425, style === 'white' ? 62 : 46, swoosh);
}

export function commandersSleeve(style: CommandersStyle, swoosh: string): string {
  const art = bands(style)
    .map(([y, height, color]) => rect(184, y, 192, height, color))
    .join('');
  if (style !== 'white') return art + commandersSwoosh(style, swoosh);
  const [cap, stripe] = bands(style);
  return (
    rect(184, cap[0], 192, cap[1], cap[2]) +
    STIPPLE +
    rect(184, stripe[0], 192, stripe[1], stripe[2]) +
    commandersSwoosh(style, swoosh)
  );
}

const stroke = (d: string, color: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
const V = 'M229,383C230,397 237,407 245,414L294,459L343,414C351,407 358,397 359,383';
const SIDE_V = 'M221,338C246,344 268,346 286,349C310,353 334,360 352,373';

// Both white jerseys band the V in burgundy; the 2026 one edges it in gold.
export function commandersCollar(style: CommandersStyle) {
  if (style === 'white') {
    return { frontArt: stroke(V, P.burgundy, 16), sideArt: stroke(SIDE_V, P.burgundy, 10) };
  }
  if (style === 'white-2026') {
    return {
      // Gold runs along the inner edge only.
      frontArt: stroke(V, P.burgundy, 15) + group('translate(0 -7)', stroke(V, P.gold, 4)),
      sideArt:
        stroke(SIDE_V, P.burgundy, 9) + group('translate(0 -4.5)', stroke(SIDE_V, P.gold, 3)),
    };
  }
  return undefined;
}

// Three gold stars inside the back of the 2022 home collar.
export const commandersCollarStars = (style: CommandersStyle) =>
  style === 'burgundy'
    ? [274, 294, 314]
        .map((x) =>
          path(`M${x} 398l1.8 4 4.4.4-3.3 3 1 4.3-3.9-2.3-3.9 2.3 1-4.3-3.3-3 4.4-.4Z`, P.gold)
        )
        .join('')
    : undefined;

// Adjacent front and rear stripes on the 2026 pants; the older pants are plain.
export function commandersPantsStripe(pants: CommandersPants): string {
  if (pants !== 'white-2026' && pants !== 'burgundy-2026') return '';
  const white = pants === 'white-2026';
  return (
    rect(254, 755, 24, 400, white ? P.gold : P.white) +
    rect(278, 755, 24, 400, white ? P.burgundy : P.gold)
  );
}

// A burgundy hoop over a gold one.
export const commandersHoops = (top: number) =>
  rect(60, top, 420, 22, P.burgundy) + rect(60, top + 22, 420, 22, P.gold);

const [X0, Y0, X1, Y1] = boundsOf(COMMANDERS_W_DECAL.layers[0].d);

// The leading end of each W, where the shell curves into the front view. Neither is mirrored, so
// the letter reads the right way on both sides.
const frontW = (x: number, turn: number, width: number, height: number) =>
  group(
    `translate(${x} 70) rotate(${turn}) scale(${(width / (X1 - X0)).toFixed(4)} ${(height / (Y1 - Y0)).toFixed(4)}) translate(${-(X0 + X1) / 2} ${-(Y0 + Y1) / 2})`,
    path(COMMANDERS_W_DECAL.layers[0].d, P.gold)
  );

export function commandersFrontHelmet(helmet: CommandersHelmet): string {
  if (helmet === 'burgundy') return '';
  const large = helmet === 'burgundy-2026';
  const [width, height] = large ? [30, 42] : [22, 30];
  const slices = frontW(184, 20, width, height) + frontW(376, -20, width, height);
  if (!large) return rect(272, 0, 16, 130, P.gold) + slices;
  return rect(260, 0, 40, 130, P.white) + rect(269, 0, 22, 130, P.gold) + slices;
}

/** The shell's W and crown stripes; the left view is mirrored, so its W is turned back. */
export function commandersSideHelmet(view: ProfileView, helmet: CommandersHelmet): string {
  const w = path(COMMANDERS_W_DECAL.layers[0].d, P.gold);
  const decal = view === 'left' ? group(`translate(${X0 + X1} 0) scale(-1 1)`, w) : w;
  if (helmet === 'burgundy') return decal;
  const stripe = seatedCrownStripe(
    (helmet === 'burgundy-2022' ? ['gold'] : ['white', 'gold', 'white']).map((fill, i) => ({
      id: `commanders-flat-crown-${i}`,
      fill,
      weight: 1,
    }))
  )
    .map(({ d }, i) => path(d, helmet === 'burgundy-2022' || i === 1 ? P.gold : P.white))
    .join('');
  return stripe + decal;
}

// The 2022 shell spells the team name on its white bumper.
export const commandersBumper = (helmet: CommandersHelmet) =>
  rect(250, 85, 60, 17, P.white) +
  (helmet === 'burgundy-2022'
    ? group(
        'translate(280 93.5) scale(.33 .68) translate(-294 -466)',
        path(COMMANDERS_CHEST_COMMANDERS, P.burgundy)
      )
    : '');
