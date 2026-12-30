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

// Head on, the front end of the bolt comes over the shoulder just outside the sleeve seam: a horn at
// the inner top, one tooth on the outer side, and a long point that runs almost to the hem.
const FRONT_OUTER =
  'M77.8 392.7L74.9 461.4L75.9 494.1L80.6 537.3L66.3 490.2L56.6 433.1L45.4 457.4L41.9 432.5L24.9 424.7L45.4 372.3L66.3 372.3L67.9 402.2Z';
const FRONT_BODY =
  'M71.2 403.7L68.5 476.0L57.5 423.6L47.4 437.8L45.0 418.1L24.9 412.9L45.4 372.3L61.8 372.3L63.0 413.2Z';

/** Both shoulders in front coordinates. */
export const chargersFrontBolts = (paint: BoltPaint) =>
  mirrored(bolt(FRONT_OUTER, FRONT_BODY, paint, 2.5));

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

// Moves the shared helmet number under the front half of the bolt, and its center once there.
const NUMBER_CENTER = 460;
const NUMBER_PLACEMENT = `translate(${NUMBER_CENTER} 266) scale(1.12) translate(-392.5 -290)`;

// The end of the bumper that wraps around the shell's lower back corner.
const REAR_BUMPER = 'M140 452L184 474L198 482L190 536L172 534L156 516L146 478Z';

/** Shell bolt and side number. The left view is mirrored, so its number is turned back over. */
export function chargersHelmetSide(paint: BoltPaint, numeral: string, view: 'left' | 'right') {
  const number = group(NUMBER_PLACEMENT, path(HELMET_NUMBER_PATH, numeral));
  return (
    `<path d="${REAR_BUMPER}" fill="#F4F6FA" stroke="#A9B2C2" stroke-width="3"/>` +
    path(CHARGERS_DECAL_KEYLINE_PATH, paint.keyline) +
    bolt('', CHARGERS_DECAL_BOLT_PATH, paint, 12) +
    (view === 'left' ? group(`translate(${NUMBER_CENTER * 2} 0) scale(-1 1)`, number) : number)
  );
}

// The front ends of the side bolts, in front-helmet space: each comes over the crown's outline beside
// the center panel, with a tooth on its outer edge, and narrows to a keyline-colored point.
const HELMET_BOLT_OUTER = 'M239 0L223 74L212.5 33L204 41L208 0Z';
const HELMET_BOLT_BODY = 'M233.5 0L222.5 54L214 23L208.5 28L211 0Z';

export const chargersHelmetFront = (paint: BoltPaint) => {
  const tip = bolt(HELMET_BOLT_OUTER, HELMET_BOLT_BODY, paint, 3);
  return tip + group('translate(560 0) scale(-1 1)', tip);
};

// "LA" with a bolt cut through the A.
const LA =
  'M0 0H3V8H9V11H0Z M10 11L13 0H17L20 11H17L16.5 8H13L12.5 11Z M13.6 6H16L14.8 2Z M14 9H17L11 18L13 12H11Z';

export const chargersBumper = (fill: string) =>
  `<path aria-label="LA" transform="translate(270 88) scale(1 .75)" d="${LA}" fill="${fill}" fill-rule="evenodd"/>`;

// One upright bolt down the side seam from the waist to the knee. Its two ends sit on the same
// vertical line, and the keyline runs past the body at both ends.
const LEG_OUTER =
  'M289.8 764L281.8 764L280 874.9L256.9 863.1L271.5 938.5L260 929.6L267.8 1036.2L286 1139.6L285.7 1046.1L296.2 992L320.6 1007.4L309.5 925.7L325.7 932.3L303.1 846L291 793.5Z';
const LEG_BODY =
  'M290.2 815.8L288.9 888L270.4 878.1L280.3 953.6L268.9 945.1L273.5 1023.1L276 1055.9L289.3 977.2L308 991L300.7 910L313.6 917.2Z';

export const chargersPantsBolt = (paint: BoltPaint) => bolt(LEG_OUTER, LEG_BODY, paint, 5);

/** Inside-neck lettering, shrunk onto the empty collar's back band. */
export const chargersCollarLettering = (d: string, fill: string, scale = 0.74) =>
  group(`translate(294 407) scale(${scale}) translate(-294 -396)`, path(d, fill));
