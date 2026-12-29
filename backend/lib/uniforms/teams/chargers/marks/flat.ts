// Chargers marks for the flat figure.
import { HELMET_NUMBER_PATH } from '../../core/shared';
import { CHARGERS_DECAL_BOLT_PATH, CHARGERS_DECAL_KEYLINE_PATH } from './paths';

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
  (outer && path(outer, paint.keyline)) +
  (paint.gap
    ? `<path d="${body}" fill="${paint.body}" stroke="${paint.gap}" stroke-width="${gapWidth}" paint-order="stroke"/>`
    : path(body, paint.body));

// The sleeve bolt seen side on, facing +x once mirrored: a long tail at the front and another at the
// back of one arch over the sleeve cap. Heights are those seen at eye level.
const SIDE_OUTER =
  'M135 605Q100 520 150 420Q200 300 290 200Q380 125 510 84L480 110Q640 85 778 157L730 175Q890 290 885 480L875 552Q868 470 840 390Q780 260 630 232L525 245L560 200Q480 200 425 230L340 325L332 235Q230 300 180 390Q140 480 135 605Z';
const SIDE_BODY =
  'M190 340Q270 200 400 145L440 133Q580 100 710 143L675 165Q800 235 857 338Q750 210 600 195L612 170Q500 170 415 210L372 262L372 185Q270 240 190 340Z';

/** The bolt on the outside of a sleeve. */
export const chargersSideBolt = (paint: BoltPaint) =>
  group(
    'translate(362 376) scale(-.2075 .2136) translate(-100 -60)',
    bolt(SIDE_OUTER, SIDE_BODY, paint, 22)
  );

// Head on, only the front end of the bolt shows: it runs off the outer shoulder, with a tooth, a
// deep notch and a long point. The jersey outline cuts its outer edge.
const FRONT_OUTER = 'M81 402L77 437L78 481L83 528L68 492L54 443L45 461L41 441L20 456V395Z';
const FRONT_BODY = 'M75 411L71 437L74 484L57 429L48 447L45 431L20 446V400Z';

/** Both shoulders in front coordinates. */
export const chargersFrontBolts = (paint: BoltPaint) =>
  mirrored(bolt(FRONT_OUTER, FRONT_BODY, paint, 3.5));

export interface NumeralPaint {
  face: string;
  outline: string;
  outer?: string;
}

// A block 3 with square inner corners and bar ends.
const THREE =
  'M276.4,539 L322.4,539 Q352.2,539 350.1,569 L348.7,590 Q347.4,608 331.1,614.7 Q346.4,622 345.2,640 L343.5,664 Q341.4,694 311.6,694 L265.6,694 Q235.8,694 237.9,664 L238.9,650 L267.5,650 L266.1,670 L314.1,670 L316.3,628 L281.2,628 L282.9,604 L318,604 L320.8,563 L273.5,563 L272.1,583 L243.5,583 L244.5,569 Q246.6,539 276.4,539 Z';

/** The chest numeral, scaled about its top center. */
export function chargersChest({ face, outline, outer }: NumeralPaint): string {
  const layer = (stroke: string, width: number, fill: string) =>
    `<path d="${THREE}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" paint-order="stroke" stroke-linejoin="miter"/>`;
  return group(
    'translate(294 517) scale(1.14 1.24) translate(-294 -539)',
    outer ? layer(outer, 22, face) + layer(outline, 10, face) : layer(outline, 11, face)
  );
}

// Enlarges the shared helmet number, and the horizontal center it has afterwards.
const NUMBER_SCALE = 'translate(392.5 290) scale(1.4) translate(-392.5 -290)';
const NUMBER_CENTER = 399.7;

/** Shell bolt and side number. The left view is mirrored, so its number is turned back over. */
export function chargersHelmetSide(paint: BoltPaint, numeral: string, view: 'left' | 'right') {
  const number = group(NUMBER_SCALE, path(HELMET_NUMBER_PATH, numeral));
  return (
    path(CHARGERS_DECAL_KEYLINE_PATH, paint.keyline) +
    bolt('', CHARGERS_DECAL_BOLT_PATH, paint, 12) +
    (view === 'left' ? group(`translate(${NUMBER_CENTER * 2} 0) scale(-1 1)`, number) : number)
  );
}

// The two bolt tips that reach the front of the crown, in front-helmet space.
const HELMET_BOLT = 'M237 22L222 94L212 46L204 50L217 29Z';

export const chargersHelmetFront = (paint: BoltPaint) => {
  const gap = paint.gap
    ? `<path d="${HELMET_BOLT}" fill="${paint.body}" stroke="${paint.gap}" stroke-width="4" paint-order="stroke"/>`
    : '';
  const tip =
    `<path d="${HELMET_BOLT}" fill="${paint.body}" stroke="${paint.keyline}" stroke-width="10" paint-order="stroke"/>` +
    gap;
  return tip + group('translate(560 0) scale(-1 1)', tip);
};

// "LA" with a bolt cut through the A.
const LA =
  'M0 0H3V8H9V11H0Z M10 11L13 0H17L20 11H17L16.5 8H13L12.5 11Z M13.6 6H16L14.8 2Z M14 9H17L11 18L13 12H11Z';

export const chargersBumper = (fill: string) =>
  `<path aria-label="LA" transform="translate(270 88) scale(1 .75)" d="${LA}" fill="${fill}" fill-rule="evenodd"/>`;

// One narrow bolt straight down the side seam from the hip to above the knee. Both tips and the
// middle of the zigzag sit on the same vertical line, so the bolt stands upright.
const LEG_BOLT =
  'M276 795L268 905L256 888L263 965L255 953L276 1117L284 1007L296 1024L289 947L297 959Z';

export const chargersPantsBolt = (paint: BoltPaint) =>
  `<path d="${LEG_BOLT}" fill="${paint.body}" stroke="${paint.keyline}" stroke-width="12" stroke-linejoin="miter" stroke-miterlimit="8" paint-order="stroke"/>` +
  (paint.gap
    ? `<path d="${LEG_BOLT}" fill="none" stroke="${paint.gap}" stroke-width="5" stroke-linejoin="miter" stroke-miterlimit="8"/>`
    : '');

/** Inside-neck lettering, shrunk onto the empty collar's back band. */
export const chargersCollarLettering = (d: string, fill: string, scale = 0.74) =>
  group(`translate(294 407) scale(${scale}) translate(-294 -396)`, path(d, fill));
