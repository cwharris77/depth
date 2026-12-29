// Chargers marks for the flat figure.
import { HELMET_NUMBER_PATH } from '../../core/shared';
import { CHARGERS_DECAL_BOLT_PATH, CHARGERS_DECAL_KEYLINE_PATH } from './paths';
import { CHARGERS_NUMBER_THREE } from './numbers';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const mirrored = (art: string) => art + group('translate(588 0) scale(-1 1)', art);

export interface BoltPaint {
  body: string;
  keyline: string;
  // A band of jersey color between the body and the keyline.
  gap?: string;
}

const bolt = (outer: string, body: string, paint: BoltPaint, gapWidth: number) =>
  path(outer, paint.keyline) +
  (paint.gap
    ? `<path d="${body}" fill="${paint.body}" stroke="${paint.gap}" stroke-width="${gapWidth}" paint-order="stroke"/>`
    : path(body, paint.body));

// The sleeve bolt seen side on, facing front toward +x in close-up photo coordinates mirrored below:
// a long point low at the front, arching over the shoulder cap and down the back.
const SIDE_OUTER =
  'M266 1036C250 975 232 935 232 875C232 780 258 680 305 590C370 470 480 370 610 280C730 200 880 138 1010 137L1168 160L1150 198C1210 215 1262 245 1300 280C1380 360 1430 470 1450 560L1470 660L1400 615L1270 555L1302 480C1240 455 1180 445 1130 450C1040 460 950 490 858 541L888 355C800 365 700 395 590 465C470 540 390 620 335 705C290 780 270 850 260 890C252 930 258 980 266 1036Z';
const SIDE_BODY =
  'M410 522C500 420 620 310 760 240C860 195 960 170 1087 170L1060 220C1160 235 1260 275 1320 300C1380 360 1410 430 1440 560L1326 515L1352 450C1290 420 1230 405 1170 400C1090 398 1000 420 938 440L968 288C880 295 770 325 680 370C580 420 490 470 410 522Z';

/** The bolt on the outside of a sleeve. Its height is foreshortened where it rolls over the cap. */
export const chargersSideBolt = (paint: BoltPaint) =>
  group(
    'translate(351 378) scale(-.118 .088) translate(-232 -137)',
    bolt(SIDE_OUTER, SIDE_BODY, paint, 46)
  );

// Head on, only the front end of the bolt shows: a short zigzag on the outer shoulder, its point down.
const FRONT_OUTER =
  'M230 12L220 135L242 372C215 310 185 250 172 196L122 172L150 108L118 138C130 90 175 45 230 12Z';
const FRONT_BODY =
  'M212 46L205 138L222 298C206 262 192 228 184 184L146 165L170 108L138 128C152 94 178 68 212 46Z';

/** Both shoulders in front coordinates. */
export const chargersFrontBolts = (paint: BoltPaint) =>
  mirrored(
    group(
      'translate(82 408) scale(.33 .3) translate(-230 -12)',
      bolt(FRONT_OUTER, FRONT_BODY, paint, 14)
    )
  );

export interface NumeralPaint {
  face: string;
  outline: string;
  outer?: string;
}

/** The chest numeral, scaled about its top center. */
export function chargersChest({ face, outline, outer }: NumeralPaint): string {
  const layer = (stroke: string, width: number, fill: string) =>
    `<path d="${CHARGERS_NUMBER_THREE}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="round"/>`;
  return group(
    'translate(294 517) scale(1.24) translate(-294 -539)',
    outer ? layer(outer, 22, face) + layer(outline, 10, face) : layer(outline, 11, face)
  );
}

// The helmet number's horizontal center in mannequin helmet space.
const NUMBER_CENTER = 397.65;

/** Shell bolt and side number. The left view is mirrored, so its number is turned back over. */
export function chargersHelmetSide(paint: BoltPaint, numeral: string, view: 'left' | 'right') {
  const number = path(HELMET_NUMBER_PATH, numeral);
  return (
    path(CHARGERS_DECAL_KEYLINE_PATH, paint.keyline) +
    path(CHARGERS_DECAL_BOLT_PATH, paint.body) +
    (view === 'left' ? group(`translate(${NUMBER_CENTER * 2} 0) scale(-1 1)`, number) : number)
  );
}

// The two bolt tips that reach the front of the crown, in front-helmet space.
const HELMET_BOLT =
  'M215 12L233 17L221 41L231 40Q212 60 200 92Q198 70 190 50L205 44L194 37Q203 22 215 12Z';

export const chargersHelmetFront = (paint: BoltPaint) => {
  const tip = `<path d="${HELMET_BOLT}" fill="${paint.body}" stroke="${paint.keyline}" stroke-width="7" paint-order="stroke"/>`;
  return tip + group('translate(560 0) scale(-1 1)', tip);
};

// "LA" with a bolt cut through the A.
const LA = 'M0 0H3V8H9V11H0Z M10 11L13 0H17L20 11H17L16.5 8H13L12.5 11Z M13.6 6H16L14.8 2Z';

export const chargersBumper = (fill: string) =>
  `<path aria-label="LA" transform="translate(270 88) scale(1 .75)" d="${LA}" fill="${fill}" fill-rule="evenodd"/>`;

// One narrow bolt down the side seam from the hip to above the knee.
const LEG_BOLT =
  'M300 795L282 903L271 887L267 957L261 945L253 1117L273 998L284 1014L291 949L295 959Z';

export const chargersPantsBolt = (paint: BoltPaint) =>
  `<path d="${LEG_BOLT}" fill="${paint.body}" stroke="${paint.keyline}" stroke-width="12" paint-order="stroke"/>` +
  (paint.gap ? `<path d="${LEG_BOLT}" fill="none" stroke="${paint.gap}" stroke-width="5"/>` : '');

/** Inside-neck lettering, shrunk onto the empty collar's back band. */
export const chargersCollarLettering = (d: string, fill: string) =>
  group('translate(294 407) scale(.74) translate(-294 -396)', path(d, fill));
