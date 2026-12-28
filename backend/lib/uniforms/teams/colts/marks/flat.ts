// Colts marks for the flat figure. Numerals are in chest-numeral space.
import { flatSwoosh } from '../../core/flat-figure';
import { COLTS_INDY_BUMPER } from './lettering';
import {
  COLTS_C_LOGO_GROMMETS_PATH,
  COLTS_C_LOGO_PATH,
  COLTS_DECAL_HORSESHOE_NAVY_PATH,
  COLTS_DECAL_HORSESHOE_WHITE_PATH,
} from './paths';

// Estimates from official game photos; they read brighter than the team's published navy.
export const COLTS_BLUE = '#003A9B';
export const COLTS_NIGHTS_BLUE = '#0D49C0';
export const COLTS_RIVALRIES_BLUE = '#0B45AE';
export const COLTS_ANTHRACITE = '#424147';
const WHITE = '#FFFFFF';
const BLACK = '#0E0F12';
const SILVER = '#C9CDD3';

export type ColtsJersey = 'navy' | 'white' | 'indiana-nights' | 'rivalries';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const line = (d: string, stroke: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const dot = (x: number, y: number, r: number, fill: string) =>
  `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}"/>`;
const mirrored = (art: string) => art + group('translate(588 0) scale(-1 1)', art);

// A block 3 whose top and bottom bars start in slabs, with a small spur where each slab meets its
// bar, cut right corners and a sharp notch at the waist.
const THREE = group(
  'translate(250 539)',
  '<path d="M0 0H26.500L27.500 6L32 2H68L88 25V64L85 74L78 83L85 90L87 98V133L68 155H32L28 150L26.500 155H0V114H30V121L35 125H60L64 120V99L60 94H43V65H61L64 60V34L59 28.500H34L28 33V43H0Z"/>'
);
const three = (fill: string, stroke?: string, width = 0) =>
  `<g fill="${fill}"${stroke ? ` stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"` : ''}>${THREE}</g>`;

const NUMERAL = {
  navy: () => three(WHITE),
  white: () => three(COLTS_BLUE),
  'indiana-nights': () => three(WHITE, BLACK, 7),
  // Royal twill, a white outline and a thin black outer edge.
  rivalries: () => three(BLACK, BLACK, 13) + three(COLTS_RIVALRIES_BLUE, WHITE, 9),
};

export const coltsChest = (jersey: ColtsJersey) =>
  group('translate(294 517) scale(1.24) translate(-294 -539)', NUMERAL[jersey]());

// The upright number on the outside of each sleeve, under the swoosh.
const sleeveNumber = (jersey: ColtsJersey) =>
  group('translate(278 473) scale(.42 .31) translate(-294 -616.5)', NUMERAL[jersey]());

// The angled seam that the shoulder stripes stop on.
export const coltsYokeSeam = (color: string) =>
  line('M100 481C140 492 220 492 294 500C368 492 448 492 488 481', color, 1.6);
export const coltsRivalriesSeam = (color: string) =>
  line('M94 476C150 482 230 489 294 512C358 489 438 482 494 476', color, 1.8);

// Two stripes cross each shoulder from front to back and slant in toward the yoke seam.
const FRONT_STRIPES = ['M43 378H70L100 489H73Z', 'M97 370H124L154 491H127Z'] as const;
export function coltsFrontStripes(jersey: ColtsJersey): string {
  if (jersey === 'indiana-nights') {
    // Short bars lie along the top of the shoulder, ending at the sleeve seam.
    // The black cuff runs along the whole sleeve hem.
    return mirrored(
      line('M36 535C64 547 96 550 124 545', BLACK, 17) +
        line('M44 431C62 414 102 405 160 395', WHITE, 8) +
        line('M54 448C74 431 108 422 166 411', WHITE, 8)
    );
  }
  if (jersey === 'rivalries') {
    const stripes = FRONT_STRIPES.map(
      (d) => `<path d="${d}" fill="${COLTS_RIVALRIES_BLUE}" stroke="${BLACK}" stroke-width="5"/>`
    ).join('');
    return mirrored(stripes + dot(98, 427, 4.5, BLACK) + dot(109, 468, 4.5, BLACK));
  }
  const color = jersey === 'white' ? COLTS_BLUE : WHITE;
  return mirrored(FRONT_STRIPES.map((d) => path(d, color)).join(''));
}

// Seen from the side, the stripes are two nested arches over the cap of the shoulder.
const SIDE_ARCHES = [
  'M186 488C192 440 215 381 272 380C326 381 350 440 368 484L357 488C338 446 318 393 272 392C226 393 204 444 197 490Z',
  'M202 494C208 456 232 403 275 402C316 403 336 440 350 473L336 478C322 448 306 418 275 417C242 418 224 458 217 496Z',
] as const;

// Indiana Nights ends its two bars above the swoosh.
const SIDE_BARS = ['M249 370H267L264 404H247Z', 'M290 370H308L311 404H294Z'] as const;

const HORSESHOE_CENTER = 'translate(-427.500 -248.800)';
const horseshoe = (band: string, rivets: string, edge?: string, width = 0) =>
  (edge ? line(COLTS_DECAL_HORSESHOE_NAVY_PATH, edge, width) : '') +
  path(COLTS_DECAL_HORSESHOE_NAVY_PATH, band) +
  path(COLTS_DECAL_HORSESHOE_WHITE_PATH, rivets);

const SLEEVE_HORSESHOE = group(
  `translate(278 476) scale(.28) ${HORSESHOE_CENTER}`,
  horseshoe(SILVER, BLACK, BLACK, 22)
);

/** Sleeve art in side space. `digits` keeps the number readable in the mirrored left view. */
export function coltsSleeve(
  jersey: ColtsJersey,
  digits: (art: string) => string,
  stripes = true
): string {
  if (jersey === 'rivalries') {
    const arches =
      SIDE_ARCHES.map(
        (d) => `<path d="${d}" fill="${COLTS_RIVALRIES_BLUE}" stroke="${BLACK}" stroke-width="4"/>`
      ).join('') +
      dot(256, 397.5, 3.5, BLACK) +
      dot(292, 397.5, 3.5, BLACK);
    return (stripes ? arches : '') + flatSwoosh(278, 440, 40, WHITE) + SLEEVE_HORSESHOE;
  }
  const swoosh = jersey === 'white' ? BLACK : WHITE;
  if (jersey === 'indiana-nights') {
    return (
      (stripes ? SIDE_BARS.map((d) => path(d, WHITE)).join('') : '') +
      flatSwoosh(280, 420, 46, swoosh) +
      digits(sleeveNumber(jersey)) +
      line('M194 496Q200 505 210 505Q279 514 348 505Q358 505 364 496', BLACK, 13)
    );
  }
  const color = jersey === 'white' ? COLTS_BLUE : WHITE;
  return (
    (stripes ? SIDE_ARCHES.map((d) => path(d, color)).join('') : '') +
    flatSwoosh(278, 441, 38, swoosh) +
    digits(sleeveNumber(jersey))
  );
}

/** Two equal stripes down the side seam, with a gap in the pants color. */
export const coltsPantsStripes = (color: string) =>
  path('M254 755H270V1156H254Z', color) + path('M284 755H300V1156H284Z', color);

// One royal stripe edged in black, cut on a slant to a point above the knee. Each side has its own row of
// black dots.
const RIVALRIES_DOTS = { right: [848, 915, 982], left: [875, 952] } as const;
export const coltsRivalriesStripe = (side: 'left' | 'right') =>
  `<path d="M254 750H302V1052L254 1000Z" fill="${COLTS_RIVALRIES_BLUE}" stroke="${BLACK}" stroke-width="7"/>` +
  RIVALRIES_DOTS[side].map((y) => dot(278, y, 5.5, BLACK)).join('');

/** The white Indiana C over the wearer's heart, its grommets showing the body color. */
export const coltsChestLogo = (body: string) =>
  group(
    'translate(393 450) scale(.36)',
    path(COLTS_C_LOGO_PATH, WHITE) + path(COLTS_C_LOGO_GROMMETS_PATH, body)
  );

// A collar wide enough to read as its own band, between the outer and inner neck paths.
const COLLAR_BAND_SHAPE =
  'M208 383C206 406 216 424 232 438L294 495L356 438C372 424 382 406 380 383H352C351 395 346 402 339 408L294 451L249 408C242 402 237 395 236 383Z';
export const coltsCollar = (color: string) => ({
  frontArt: path(COLLAR_BAND_SHAPE, color),
  sideArt: line('M221 338C246 344 268 346 286 349C310 353 334 360 352 373', color, 5),
});

// Helmet art in side-shell space, facing right. The stripe follows the shell's edge from the front
// bumper to the rear one.
const SIDE_STRIPE =
  'M162 452C162 442 161 415 159 395 158 374 156 352 155 330 155 308 155 280 155 264 156 248 160 244 163 233 167 223 171 212 176 201 182 190 190 181 201 169 211 157 223 141 237 131 250 120 267 113 282 106 298 98 313 92 328 87 344 82 360 78 375 75 391 73 406 71 421 70 436 70 452 72 467 73 483 75 498 76 513 80 528 84 543 91 559 99 574 106 592 115 606 124 619 133 628 141 639 154 651 167 664 182 673 199 682 217 690 247 693 256';
const SIDE_HORSESHOE = `translate(438 224) scale(1.08 1.0) ${HORSESHOE_CENTER}`;

// The front helmet's centre line is at x 280, not the jersey's 294.
const mirroredHelmet = (art: string) => art + group('translate(560 0) scale(-1 1)', art);

// The front shows only a narrow slice of each horseshoe as it turns away around the shell.
const frontHorseshoe = (art: string) =>
  mirroredHelmet(group(`translate(179 62) rotate(14) scale(.13 .3) ${HORSESHOE_CENTER}`, art));
const frontStripe = (width: number, color: string) =>
  path(`M${280 - width} -1H${280 + width}L${280 + width + 2} 92H${278 - width}Z`, color);

export function coltsHelmetArt(helmet: 'white-horseshoe' | 'indiana-nights' | 'rivalries') {
  if (helmet === 'indiana-nights') {
    const shoe = horseshoe(COLTS_NIGHTS_BLUE, WHITE, WHITE, 16);
    return {
      side:
        line(SIDE_STRIPE, WHITE, 18) +
        line(SIDE_STRIPE, COLTS_NIGHTS_BLUE, 11) +
        group(SIDE_HORSESHOE, shoe),
      front: frontStripe(11, WHITE) + frontStripe(7, COLTS_NIGHTS_BLUE) + frontHorseshoe(shoe),
    };
  }
  if (helmet === 'rivalries') {
    const shoe = horseshoe(WHITE, COLTS_RIVALRIES_BLUE);
    return {
      side: line(SIDE_STRIPE, BLACK, 15) + group(SIDE_HORSESHOE, shoe),
      front: frontStripe(9, BLACK) + frontHorseshoe(shoe),
    };
  }
  const shoe = horseshoe(COLTS_BLUE, WHITE);
  return {
    side: line(SIDE_STRIPE, COLTS_BLUE, 15) + group(SIDE_HORSESHOE, shoe),
    front: frontStripe(9, COLTS_BLUE) + frontHorseshoe(shoe),
  };
}

// Block capitals for the white front bumper, 9 units tall.
const COLTS_WORD =
  'M0 0H5V2H2V7H5V9H0Z M6 0H11V9H6Z M8 2V7H9V2Z M12 0H14V7H17V9H12Z M18 0H23V2H21.500V9H19.500V2H18Z M24 0H29V2H26V3.500H29V9H24V7H27V5.500H24Z';
export function coltsBumper(word: 'COLTS' | 'INDY'): string {
  const [d, width] = word === 'COLTS' ? [COLTS_WORD, 29] : [COLTS_INDY_BUMPER, 29];
  const scale = word === 'INDY' ? 1.45 : 1.15;
  return `<path aria-label="${word}" transform="translate(${280 - (width * scale) / 2} 91) scale(${scale} 1)" d="${d}" fill="${COLTS_BLUE}" fill-rule="evenodd"/>`;
}

// The inside-neck line on the Rivalries back band.
export const coltsCollarLettering = (d: string) =>
  group('translate(294 407) scale(.74) translate(-294 -396)', path(d, WHITE));
