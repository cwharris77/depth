// The flat uniform figure: one shared body drawn from the left, front and right, plus the empty
// jersey. A team supplies paints and its own marks as a FlatKit.
import { HELMET_ART, HELMET_ART_CUT, HELMET_ART_TRANSFORM } from '../../helmet-art';
import { packersRivalriesFrontHelmet } from '../packers/views/rivalries';
import * as body from './flat-body';
import { both, MIRROR } from './flat-body';
import { frontSleeveWrap, type ProfileView } from './front-wrap';
import { NFL_SHIELD_PAINTS, nflShield } from './nfl-shield';
import { NIKE_MARK } from './pants-logos';

export interface FlatKit {
  // Paints for the jersey seen from the front, and for its body and sleeve seen from the side.
  jersey: string;
  jerseySide: string;
  sleeveSide: string;
  pants: string;
  socks: string;
  pantsNike?: string;
  pantsShield?: boolean;
  // False when the hip marks sit too far forward to show from the side.
  sideHipMarks?: false;
  jerseyShield?: boolean;
  // The shoe upper, when the kit's cleats are not the shared white.
  cleats?: string;
  // Seam and edge lines, one shade off the cloth they sit on.
  seam: string;
  // The front armhole seam in template space, when the jersey's cut moves it.
  armholeSeam?: string;
  jerseyEdge: string;
  sleeveHem: string;
  pantsEdge: string;
  socksEdge: string;
  // Gradients the paints above refer to.
  defs?: string;
  // Front-space jersey art under the seams and collar, then chest art over them.
  jerseyFront?: string;
  chest: string;
  // The shoulder numeral in chest-numeral space, and its placed side view.
  shoulderNumeral: string;
  shoulderSide: string;
  // Sleeve art in side space: as it wraps onto the front, and as the side shows it.
  sleeveFront: string;
  sleeveArt: string;
  // Side-space art clipped to the jersey body and to the pants.
  jerseyPanel: string;
  pantsStripe: string;
  // A logo on the side stripe, kept in proportion where the stripe itself is stretched to the leg.
  pantsBadge?: string;
  // Front-space art on both legs, and on one sock before it is mirrored.
  pantsFront?: string;
  sockFront?: string;
  sockSide?: string;
  profiles?: Partial<Record<ProfileView, FlatProfile>>;
  // The inside of the empty collar and any lettering on its back band.
  collarInside: string;
  collarBand: string;
  collarLettering?: string;
  collar?: {
    innerPath?: string;
    outerPath?: string;
    sidePath?: string;
    frontArt?: string;
    sideArt?: string;
  };
  helmet: FlatHelmet;
}

type FlatProfile = Partial<
  Pick<
    FlatKit,
    | 'shoulderNumeral'
    | 'shoulderSide'
    | 'sleeveFront'
    | 'sleeveArt'
    | 'sleeveSide'
    | 'jerseyPanel'
    | 'pantsStripe'
  >
> & { sockArt?: string };

export interface FlatHelmet {
  shell: string;
  facemask: string;
  outline: string;
  // Lettering on the front bumper, in front-helmet space.
  bumper: string;
  // The bumper around the lower back edge, seen from the side, when it differs from the shell.
  rearBumper?: string;
  // Shell art behind the cage and bumper, in front-helmet space.
  frontArt?: string;
  // Replacement decals in mannequin helmet space. An empty string clears the inherited decals.
  sideArt?: Partial<Record<ProfileView, string>>;
  // Side decal paints that differ from the mannequin's, old hex to new.
  repaint?: Readonly<Record<string, string>>;
}

const UNDERSHIRT = '#26272A';
const SHOE_NIKE = '#15171B';

// Team art is authored on this flat garment template. The empty jersey is drawn straight from it, and
// the figure's placements below carry each part of it onto the body.
const JERSEY =
  'M208,383H380C404,389 446,389 482,397C526,407 553,434 558,470C561,498 556,520 547,537C522,547 492,549 466,545C455,555 450,572 447,596C442,640 441,690 439,740C438,768 435,790 428,806Q294,818 160,806C153,790 150,768 149,740C147,690 146,640 141,596C138,572 133,555 122,545C96,549 66,547 41,537C32,520 27,498 30,470C35,434 62,407 106,397C142,389 184,389 208,383Z';
const JERSEY_SEAM = 'M88,401C80,440 92,500 121,546';
/** Where the front armhole seam sits at a height in template space. */
export function frontArmholeX(y: number): number {
  let [low, high] = [0, 1];
  for (let i = 0; i < 24; i++) {
    const t = (low + high) / 2;
    const seamY =
      401 * (1 - t) ** 3 + 1320 * t * (1 - t) ** 2 + 1500 * t ** 2 * (1 - t) + 546 * t ** 3;
    if (seamY < y) low = t;
    else high = t;
  }
  const t = low;
  const x = 88 * (1 - t) ** 3 + 240 * t * (1 - t) ** 2 + 276 * t ** 2 * (1 - t) + 121 * t ** 3;
  return Math.round(x * 10) / 10;
}
export const FRONT_SLEEVE = `M88,370L${JERSEY_SEAM.slice(1)}V560H0V370Z`;
const COLLAR_INNER = 'M236,383C237,395 242,402 249,408L294,451L339,408C346,402 351,395 352,383';
const COLLAR_OUTER = 'M208,383C206,406 216,424 232,438L294,495L356,438C372,424 382,406 380,383';
// The empty collar: the back neckline dips between the two shoulder points.
const EMPTY_JERSEY = JERSEY.replace('M208,383H380', 'M208,383H236Q294,411 352,383H380');
const COLLAR_BAND = 'M236,383Q294,411 352,383L350,392Q294,443 238,392Z';

const SIDE_COLLAR = 'M221,338C246,344 268,346 286,349C310,353 334,360 352,373';

const REAR_BUMPER =
  'M133 194C156 208 184 222 222 235L220 251L202 247L172 244L148 234L141 225L136 206Z';

const fill = (d: string, color: string) => `<path d="${d}" fill="${color}"/>`;
const line = (d: string, color: string, width: number, opacity = 1) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" opacity="${opacity}"/>`;
const clip = (id: string, d: string) => `<clipPath id="${id}"><path d="${d}"/></clipPath>`;
const clipped = (id: string, d: string, body: string) =>
  clip(id, d) + `<g clip-path="url(#${id})">${body}</g>`;

/** Keeps a placed mark readable about its own center when the left profile is mirrored. */
export function flatProfileReadable(view: ProfileView, centerX: number, art: string): string {
  return view === 'left'
    ? `<g transform="translate(${2 * centerX} 0) scale(-1 1)">${art}</g>`
    : art;
}

const shade = '#041328',
  white = '#fff';
function patch(d: string, opacity: number, color = shade) {
  return `<path d="${d}" fill="${color}" opacity="${opacity}"/>`;
}
function glow(x: number, y: number, rx: number, ry: number, opacity: number, color = white) {
  return `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" opacity="${opacity}" fill="url(#flat-${color === white ? 'sun' : 'dim'})"/>`;
}
const LIGHT_DEFS = `<radialGradient id="flat-sun"><stop stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><radialGradient id="flat-dim"><stop stop-color="#041328"/><stop offset="1" stop-color="#041328" stop-opacity="0"/></radialGradient><linearGradient id="flat-round"><stop offset="0" stop-color="#041328" stop-opacity="0.32"/><stop offset="0.1" stop-color="#041328" stop-opacity="0.09"/><stop offset="0.27" stop-color="#fff" stop-opacity="0.15"/><stop offset="0.54" stop-color="#fff" stop-opacity="0"/><stop offset="0.76" stop-color="#041328" stop-opacity="0.05"/><stop offset="1" stop-color="#041328" stop-opacity="0.33"/></linearGradient>`;
const FRONT_JERSEY_LIGHT =
  both(glow(134, 642, 79, 233, 0.22, shade) + glow(67, 438, 54, 66, 0.13, shade)) +
  both(
    glow(111, 432, 105, 43, 0.32) +
      glow(111, 533, 97, 26, 0.15, shade) +
      patch('M120 540Q145 571 221 573Q162 579 149 618L131 596Z', 0.11) +
      patch('M141 583L206 614Q163 603 141 594Z', 0.095) +
      patch('M140 756Q168 769 223 774L151 775Z', 0.14) +
      patch('M153 790Q200 777 245 795Q198 785 153 801Z', 0.16) +
      patch('M150 772L221 777L151 781Z', 0.21, white)
  ) +
  glow(283, 503, 166, 88, 0.11) +
  glow(294, 397, 101, 61, 0.28, shade) +
  glow(297, 815, 200, 23, 0.27, shade);
const SHELL_LIGHT =
  glow(195, 326, 196, 351, 0.25, shade) +
  glow(439, 475, 357, 215, 0.27, shade) +
  glow(496, 156, 242, 133, 0.57) +
  glow(522, 139, 106, 38, 0.38) +
  glow(332, 102, 185, 45, 0.24) +
  glow(675, 257, 65, 166, 0.24, shade);

// Placements from the garment template onto the front figure.
const at = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const FRONT_CHEST = 'translate(294 552) scale(.98 .92) translate(-294 -596)';
const FRONT_COLLAR = 'translate(294 334) scale(1.22 .84) translate(-294 -383)';
// The shoulders and sleeves keep the template's width, so their art stays in proportion.
const FRONT_SHOULDERS = 'translate(0 334) scale(1 .85) translate(0 -383)';
const FRONT_PANTS_PLACE = 'translate(294 745) scale(1 1.2) translate(-294 -806)';
const FRONT_SOCK_PLACE = 'translate(12 -4)';
const FRONT_HELMET = 'translate(294 101) scale(.8) translate(-294 -101)';

// Placements onto the side figure.
const SIDE_BODY = 'translate(274 275.600) scale(.93 .985) translate(-279.500 -331)';
const SIDE_COLLAR_PLACE = 'translate(269.300 273.500) scale(.946 .718) translate(-286 -338)';
const SIDE_SLEEVE_PLACE = 'translate(257 433) rotate(-5) scale(.86 .92) translate(-278 -508)';

/**
 * Undo the sleeve and body placements, for art drawn once in side figure space that has to run
 * unbroken from the chest across the sleeve.
 */
export const FIGURE_TO_SIDE_SLEEVE =
  'translate(278 508) scale(1.16279 1.08696) rotate(5) translate(-257 -433)';
export const FIGURE_TO_SIDE_BODY =
  'translate(279.5 331) scale(1.07527 1.01523) translate(-274 -275.6)';
const SIDE_LEG = 'translate(274 682) scale(.9 1.33) translate(-279 -755)';
const SIDE_BADGE = 'translate(274 682) scale(.9) translate(-279 -755)';
export const SIDE_SLEEVE =
  'M196,433C189,399 187,358 198,323C208,292 232,274 258,274C288,275 306,302 313,337C319,368 321,395 319,419Q258,439 196,433Z';
const SIDE_SHOE_PLACE = 'translate(-13 1521) scale(1 1.1) translate(0 -1521)';

// A coloured upper keeps the shared shading: its pale laces and highlights become neutral
// mid-tones, and the dark swoosh turns white.
function shoeArt(art: string, cleats: string | undefined): string {
  if (!cleats) return art;
  return art
    .replace(/#fff(?:fff)?(?![0-9a-f])/gi, '#5A626E')
    .replaceAll('#DDE1E7', '#2B3038')
    .replaceAll('url(#shoe)', cleats)
    .replaceAll(`fill="${SHOE_NIKE}"`, 'fill="#FFFFFF"');
}

function sock(silhouette: string, kit: FlatKit, light: string, placed: string): string {
  return (
    fill(silhouette, kit.socks) +
    `<g clip-path="url(#flat-sock)">${placed}${light}</g>` +
    line(silhouette, kit.socksEdge, 2)
  );
}

/**
 * Sleeve bands head on, on both sleeves. They end at the front of the sleeve, short of the armpit.
 * Each band is [y, height, color] in profile heights; the front view is 45 units lower.
 */
export function flatFrontBands(
  bands: ReadonlyArray<readonly [y: number, height: number, color: string]>
): string {
  const sleeve = bands
    .map(
      ([y, height, color]) => `<path d="M0 ${y + 45}H84L87 ${y + 45 + height}H0Z" fill="${color}"/>`
    )
    .join('');
  return `${sleeve}<g ${MIRROR}>${sleeve}</g>`;
}

/** The swoosh centred on a point at a given width, hook toward the chest in the side view. */
export function flatSwoosh(
  x: number,
  y: number,
  width: number,
  color: string,
  facing: 'side' | 'front' = 'side'
): string {
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = width / (x1 - x0);
  return `<path d="${NIKE_MARK.paths[0].d}" transform="translate(${x} ${y}) scale(${facing === 'side' ? -scale : scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${color}"/>`;
}

// Where the swoosh sits on every profile sleeve: forward of the sleeve's centreline.
const SLEEVE_SWOOSH_X = 298;

/** The sleeve swoosh at a height in side space. */
export function flatSleeveSwoosh(y: number, width: number, color: string): string {
  return flatSwoosh(SLEEVE_SWOOSH_X, y, width, color);
}

const SHIELD = nflShield('flat')
  .map((layer) =>
    layer.kind === 'stroke'
      ? `<path d="${layer.d}" fill="none" stroke="${NFL_SHIELD_PAINTS[layer.stroke]}" stroke-width="${layer.strokeWidth}"/>`
      : fill(layer.d, NFL_SHIELD_PAINTS[layer.fill])
  )
  .join('');
const shield = (x: number, y: number, scale: number) =>
  `<g transform="translate(${x} ${y}) scale(${scale}) translate(-294 -474)">${SHIELD}</g>`;

const SHOE_DEFS = `<linearGradient id="shoe" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#FFFFFF"/><stop offset=".55" stop-color="#F1F3F6"/><stop offset="1" stop-color="#C6CBD3"/></linearGradient><filter id="b4" filterUnits="userSpaceOnUse" x="50" y="1380" width="440" height="220"><feGaussianBlur stdDeviation="4"/></filter><filter id="b9" filterUnits="userSpaceOnUse" x="50" y="1380" width="440" height="220"><feGaussianBlur stdDeviation="9"/></filter>`;
const soft = (d: string, color: string, opacity: number, width: number, blur = 'b4') =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="round" opacity="${opacity}" filter="url(#${blur})"/>`;
const blob = (d: string, color: string, opacity: number) =>
  `<path d="${d}" fill="${color}" opacity="${opacity}" filter="url(#b9)"/>`;
const FRONT_SHOE = `<clipPath id="shoeL"><path d="M118,1460 192,1460 198,1476 198,1510 193,1521 193,1527 201,1542 201,1563 198,1567 99,1568 89,1563 89,1533 108,1502 117,1461Z"/></clipPath><path d="M118,1460 192,1460 198,1476 198,1510 193,1521 193,1527 201,1542 201,1563 198,1567 99,1568 89,1563 89,1533 108,1502 117,1461Z" fill="url(#shoe)" stroke="#8a9096" stroke-width="3.5"/>
<g clip-path="url(#shoeL)" stroke="none">
${blob('M112,1530C130,1518 172,1518 186,1530C190,1546 170,1552 146,1552C122,1552 106,1546 112,1530Z', '#fff', 0.95)}
${soft('M92,1540C120,1528 172,1526 200,1540', '#6B7380', 0.4, 7)}${soft('M112,1470C108,1494 100,1514 92,1530', '#6B7380', 0.5, 10)}${soft('M198,1470C196,1494 192,1514 196,1530', '#6B7380', 0.5, 9)}
<path d="M86,1556C118,1549 172,1549 204,1556V1570H86Z" fill="#2A2D33"/><path d="M88,1555C118,1548 172,1548 202,1555" fill="none" stroke="#fff" stroke-width="1.6" opacity=".8"/>
<path d="M132,1464C146,1460 166,1460 177,1464L182,1516C166,1525 140,1525 123,1518Z" fill="#DDE1E7" stroke="#A3AAB4" stroke-width="1.4"/>
${[1470, 1480, 1490, 1500, 1510].map((y, i) => `<path d="M${130 - i * 1.6},${y + 1.6}C${146 - i},${y + 6} ${164 + i},${y + 6} ${179 + i * 0.8},${y + 1.6}" stroke="#7C8490" stroke-width="5" fill="none" opacity=".45"/><path d="M${130 - i * 1.6},${y}C${146 - i},${y + 4} ${164 + i},${y + 4} ${179 + i * 0.8},${y}" stroke="#fff" stroke-width="4.2" fill="none"/><circle cx="${128 - i * 1.6}" cy="${y}" r="1.6" fill="#6B7380"/><circle cx="${181 + i * 0.8}" cy="${y}" r="1.6" fill="#6B7380"/>`).join('')}
</g>`;
const SIDE_SHOE = `<clipPath id="shoeS"><path d="M233 1415 L247 1415 Q263 1428 293 1425 L310 1415 L323 1415 L329 1433 L358 1456 Q386 1476 421 1481 Q442 1484 448 1496 L449 1505 Q442 1513 420 1513 L350 1514 L310 1508 L276 1512 H224 Q214 1512 214 1502 L215 1468 Q217 1439 223 1422 Z"/></clipPath><path d="M221 1505 L224 1521 H238 L242 1505 Z M257 1505 L260 1521 H274 L278 1505 Z M335 1505 L339 1521 H350 L353 1505 Z M372 1505 L375 1521 H387 L391 1505 Z M410 1505 L414 1521 H425 L429 1505 Z" fill="#3A3E46" stroke="#8A9096" stroke-width="2"/>
<path d="M233 1415 L247 1415 Q263 1428 293 1425 L310 1415 L323 1415 L329 1433 L358 1456 Q386 1476 421 1481 Q442 1484 448 1496 L449 1505 Q442 1513 420 1513 L350 1514 L310 1508 L276 1512 H224 Q214 1512 214 1502 L215 1468 Q217 1439 223 1422 Z" fill="url(#shoe)" stroke="#8A9096" stroke-width="3.5"/>
<g clip-path="url(#shoeS)" stroke="none">
<path d="M206 1499L264 1501Q289 1501 309 1498L355 1504L422 1503Q438 1503 456 1499V1520H206Z" fill="#2A2D33"/><path d="M208 1497L264 1499Q289 1499 309 1496L355 1502L422 1501Q438 1501 454 1497" fill="none" stroke="#fff" stroke-width="1.6" opacity=".85"/>
${soft('M222,1430C216,1454 216,1476 218,1494', '#6B7380', 0.5, 9)}${soft('M230,1490C270,1496 330,1490 440,1494', '#6B7380', 0.38, 6)}${soft('M364,1486C378,1476 398,1474 420,1480', '#6B7380', 0.4, 4)}
${soft('M330,1452C352,1470 382,1484 420,1488', '#fff', 0.95, 6)}
<path d="M240 1420Q266 1434 296 1430L312 1420" fill="none" stroke="#A3AAB4" stroke-width="2"/><path d="M222 1454Q238 1447 253 1458L262 1494" fill="none" stroke="#B4BAC4" stroke-width="1.8"/>
${[
  [318, 1449, 336, 1437],
  [327, 1457, 346, 1445],
  [337, 1465, 356, 1453],
  [348, 1472, 366, 1461],
  [360, 1479, 377, 1468],
]
  .map(
    ([a, b, c, d]) =>
      `<path d="M${a} ${b + 2}L${c} ${d + 2}" stroke="#7C8490" stroke-width="5" opacity=".45" stroke-linecap="round"/><path d="M${a} ${b}L${c} ${d}" stroke="#fff" stroke-width="4" stroke-linecap="round"/><circle cx="${a}" cy="${b}" r="1.7" fill="#6B7380"/>`
  )
  .join('')}
${flatSwoosh(288, 1474, 44, SHOE_NIKE)}</g>`;

// The numeral lies on top of the pad with its foot facing out, turned to run along the
// shoulder line. A centred single digit sits far enough back that the line cuts off much of it. The
// empty jersey's shoulder is lower and steeper than the figure's, so each has its own placement.
const FIGURE_NUMBER = { y: 382, tilt: -1 };
const JERSEY_NUMBER = { y: 391, tilt: -7 };
type NumberPlacement = typeof FIGURE_NUMBER;
const shoulderFront = (numeral: string, { y, tilt }: NumberPlacement) =>
  `<g transform="translate(142 ${y}) rotate(${tilt}) scale(1 .27) rotate(90) scale(.38 .38) translate(-294 -616.5)">${numeral}</g>`;

/** Both shoulder numerals as they lie on the right shoulder; the left one is then mirrored across. */
function shoulderNumerals(kit: FlatKit, place: NumberPlacement) {
  const numeral = (view: ProfileView) =>
    kit.profiles?.[view]?.shoulderNumeral ?? kit.shoulderNumeral;
  return {
    right: shoulderFront(numeral('right'), place),
    // Counter the left shoulder's reflection in glyph space so its top still points in.
    left: shoulderFront(`<g ${MIRROR}>${numeral('left')}</g>`, place),
  };
}

function jersey(kit: FlatKit, silhouette: string, collar: string): string {
  const shoulders = shoulderNumerals(kit, JERSEY_NUMBER);
  const sleeves = `<clipPath id="flat-front-sleeves"><path d="${FRONT_SLEEVE}"/><path d="${FRONT_SLEEVE}" ${MIRROR}/></clipPath>`;
  return (
    clipped(
      'flat-jersey',
      silhouette,
      fill(silhouette, kit.jersey) +
        (kit.jerseyFront ?? '') +
        both(line(kit.armholeSeam ?? JERSEY_SEAM, kit.seam, 1.5)) +
        collar +
        line(kit.collar?.outerPath ?? COLLAR_OUTER, kit.seam, 2.2) +
        (kit.collar?.frontArt ?? '') +
        (kit.jerseyShield === false ? '' : shield(294, 470.5, 0.9)) +
        kit.chest +
        shoulders.right +
        `<g ${MIRROR}>${shoulders.left}</g>`
    ) +
    sleeves +
    `<g clip-path="url(#flat-front-sleeves)">${frontSleeveWrap('flat-jersey', (view) => kit.profiles?.[view]?.sleeveFront ?? kit.sleeveFront)}</g>` +
    `<g clip-path="url(#flat-jersey)">${FRONT_JERSEY_LIGHT}</g>` +
    line(silhouette, kit.jerseyEdge, 2)
  );
}

function frontHelmet({ shell, facemask, outline, bumper, frontArt }: FlatHelmet): string {
  const template = packersRivalriesFrontHelmet.toString('utf8');
  const shellPath = template.match(/<path d="([^"]+)"/)?.[1];
  if (!shellPath) throw new Error('Missing front helmet shell');
  const art = template
    .replaceAll('#EBDBB2', shell)
    .replace('#EFDFB8', shell)
    .replace(' stroke="#9F957F" stroke-width="4"', '')
    .replace('#AAA08B', shell)
    .replace('#445251', shell)
    .replace('#DAAF33', shell)
    .replace('#384645', shell)
    .replace('#353F3F', facemask)
    .replace('#7D9492', '#FFFFFF')
    // The face opening stays dark behind the cage.
    .replace(/<path[^>]*fill="#(?:E9ECF1|EBEEF2)"[^>]*>(?:<\/path>)?/g, '')
    .replace(/<path d="M231 254Q254[^>]*>/, '')
    .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
    // Crown details can reach the shell boundary. Stroke it before placing the hardware.
    .replace(
      /<path d="M166 130[^>]*>/,
      (opening) =>
        (frontArt ? clipped('flat-front-shell', shellPath, frontArt) : '') +
        line(shellPath, outline, 4) +
        opening
    );
  return art
    .replace('<svg ', '<svg x="33.5" y="101" ')
    .replace('width="560" height="315"', 'width="521" height="293"');
}

/** The jersey on the body: chest, shoulders and collar each follow their own part of it. */
function wornJersey(kit: FlatKit): string {
  const shoulders = shoulderNumerals(kit, FIGURE_NUMBER);
  const inner = kit.collar?.innerPath ?? COLLAR_INNER;
  return (
    clipped(
      'flat-jersey',
      body.FRONT_JERSEY,
      // Oversized so a gradient painted down the template covers the figure at the same heights.
      at(FRONT_CHEST, `<path d="M-60 250H648V900H-60Z" fill="${kit.jersey}"/>`) +
        at(
          FRONT_SHOULDERS,
          (kit.jerseyFront ?? '') + both(line(kit.armholeSeam ?? JERSEY_SEAM, kit.seam, 1.5))
        ) +
        body.FRONT_TORSO_LIGHT +
        at(
          FRONT_COLLAR,
          fill(`${inner}Z`, UNDERSHIRT) +
            line(inner, kit.seam, 2) +
            line(kit.collar?.outerPath ?? COLLAR_OUTER, kit.seam, 2.2) +
            (kit.collar?.frontArt ?? '')
        ) +
        (kit.jerseyShield === false ? '' : shield(294, 409, 0.86)) +
        at(FRONT_CHEST, kit.chest)
    ) +
    `<clipPath id="flat-front-sleeves"><path d="${FRONT_SLEEVE}" transform="${FRONT_SHOULDERS}"/><path d="${FRONT_SLEEVE}" transform="translate(588 0) scale(-1 1) ${FRONT_SHOULDERS}"/></clipPath>` +
    `<g clip-path="url(#flat-jersey)"><g clip-path="url(#flat-front-sleeves)">${at(
      FRONT_SHOULDERS,
      frontSleeveWrap('flat-worn', (view) => kit.profiles?.[view]?.sleeveFront ?? kit.sleeveFront)
    )}</g>` +
    at(FRONT_SHOULDERS, shoulders.right + `<g ${MIRROR}>${shoulders.left}</g>`) +
    `</g><clipPath id="flat-worn"><path d="M0 0H588V900H0Z"/></clipPath>` +
    line(body.FRONT_JERSEY, kit.jerseyEdge, 2)
  );
}

export function flatFront(kit: FlatKit): string {
  // Put the clip in defs once; each mirrored sock references it in its local coordinates.
  const socks =
    clip('flat-sock', body.FRONT_SOCK) +
    both(
      sock(
        body.FRONT_SOCK,
        kit,
        body.FRONT_SOCK_LIGHT,
        kit.sockFront ? at(FRONT_SOCK_PLACE, kit.sockFront) : ''
      )
    );
  const pants =
    clipped(
      'flat-pants',
      body.FRONT_PANTS,
      fill(body.FRONT_PANTS, kit.pants) +
        (kit.pantsFront ? at(FRONT_PANTS_PLACE, kit.pantsFront) : '') +
        body.FRONT_PANTS_LIGHT +
        (kit.pantsNike ? flatSwoosh(390, 822, 36, kit.pantsNike, 'front') : '') +
        (kit.pantsShield === false ? '' : shield(196, 819, 0.86))
    ) + line(body.FRONT_PANTS, kit.pantsEdge, 2);
  const belt =
    clipped(
      'flat-belt',
      body.FRONT_BELT,
      fill(body.FRONT_BELT, kit.pants) + body.FRONT_BELT_LIGHT
    ) +
    line(body.FRONT_BELT, kit.pantsEdge, 1.8) +
    body.FRONT_BUCKLE;
  // The neck fills the collar opening without covering the band around it. Both clip shapes wind the
  // same way, since the rasterizer cancels opposite windings where they overlap.
  const inner = kit.collar?.innerPath ?? COLLAR_INNER;
  const neck = `<clipPath id="flat-neckline"><path d="M190 200V333H398V200Z"/><path d="${inner}Z" transform="${FRONT_COLLAR}"/></clipPath><g clip-path="url(#flat-neckline)">${body.FRONT_NECK}</g>`;
  // The toes turn out from the ankle.
  const shoe = at(
    'translate(163 1447) matrix(.8 0 -.15 1.12 0 0) translate(-155 -1460)',
    shoeArt(FRONT_SHOE, kit.cleats)
  );
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 45 560 1535" width="560" height="1535" stroke-linejoin="round" stroke-linecap="round"><defs>${LIGHT_DEFS}${SHOE_DEFS}${body.BODY_DEFS}${kit.defs ?? ''}</defs>${body.FRONT_NUBS}${socks}${both(shoe)}${pants}${wornJersey(kit)}${belt}${neck}${at(FRONT_HELMET, frontHelmet(kit.helmet))}</svg>`;
}

/** The jersey on its own, with nobody in it, so the inside of the collar shows. */
export function flatJersey(kit: FlatKit): string {
  const inner = kit.collar?.innerPath ?? COLLAR_INNER;
  const collar =
    fill(`${inner}Z`, kit.collarInside) +
    fill(COLLAR_BAND, kit.collarBand) +
    line('M238,392Q294,443 350,392', kit.seam, 1.5) +
    (kit.collarLettering ?? '') +
    line(inner, kit.seam, 2);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 372 560 452" width="560" height="452" stroke-linejoin="round" stroke-linecap="round"><defs>${LIGHT_DEFS}${kit.defs ?? ''}</defs>${jersey(kit, EMPTY_JERSEY, collar)}</svg>`;
}

// The chin cup and pads inside the cage, which the open facemask leaves out.
const CAGE_INTERIOR = /<path[^>]*fill="#E(?:6E8E9|BEDEE|CEDEE)"[^>]*>(?:<\/path>)?/g;

// Replacement decals sit over the shell's paint but leave the vents, cage and hardware clear.
const SIDE_DECAL_MASK = `<mask id="flat-side-decal" maskUnits="userSpaceOnUse" x="0" y="0" width="860" height="720"><rect width="860" height="720" fill="white"/><g fill="black" transform="${HELMET_ART_TRANSFORM}">${HELMET_ART.filter(
  ({ role }) => role !== 'shell'
)
  .map(({ d, tx, ty }) => `<path d="${d}" transform="translate(${tx} ${ty})"/>`)
  .join('')}${HELMET_ART_CUT.map((d) => fill(d, 'black')).join('')}</g></mask>`;

/** `mannequin` is the shared figure rendered for the same kit; its shell and decal are reused. */
export function flatSide(kit: FlatKit, view: ProfileView, mannequin: string): string {
  const mannequinHelmet = mannequin
    .match(/<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/)?.[1]
    ?.replace(CAGE_INTERIOR, '');
  const helmetClip = mannequin.match(/<clipPath id="([^"]+-helmet)">[\s\S]*?<\/clipPath>/);
  const helmetMask = mannequin.match(/<mask id="([^"]+-helmet-openings)"[\s\S]*?<\/mask>/);
  if (!mannequinHelmet || !helmetClip || !helmetMask) throw new Error('Missing helmet geometry');
  const left = view === 'left';
  const profile = kit.profiles?.[view];
  const { facemask, outline, rearBumper, shell, repaint = {}, sideArt } = kit.helmet;
  const inheritedHelmet = Object.entries(repaint).reduce(
    (art, [from, to]) => art.replaceAll(from, to),
    mannequinHelmet
  );
  const decal = sideArt?.[view];
  let helmet = inheritedHelmet;

  if (decal !== undefined) {
    const base = inheritedHelmet.match(
      /^<g[^>]*><g data-helmet-art="base"[^>]*>[\s\S]*?<\/g><\/g>/
    )?.[0];
    if (!base) throw new Error('Missing side helmet shell');
    helmet = base;
  }
  const decoration = `<g transform="translate(60.25 -34) scale(.5)">${SIDE_DECAL_MASK}<g clip-path="url(#${helmetClip[1]})" mask="url(#flat-side-decal)">${SHELL_LIGHT}${decal ?? ''}</g></g>`;
  const sockArt = profile?.sockArt ?? kit.sockSide ?? '';
  const socks =
    clip('flat-sock', body.SIDE_SOCK) + sock(body.SIDE_SOCK, kit, body.SIDE_SOCK_LIGHT, sockArt);
  // The swoosh is on the wearer's left hip and the shield on the right.
  const hipMark = left
    ? kit.pantsNike && flatSwoosh(342, 777, 34, kit.pantsNike)
    : kit.pantsShield !== false && shield(342, 774, 0.86);
  const pants =
    clipped(
      'flat-leg',
      body.SIDE_PANTS,
      fill(body.SIDE_PANTS, kit.pants) +
        at(SIDE_LEG, profile?.pantsStripe ?? kit.pantsStripe) +
        (kit.pantsBadge ? at(SIDE_BADGE, kit.pantsBadge) : '') +
        ((kit.sideHipMarks !== false && hipMark) || '') +
        body.SIDE_PANTS_LIGHT
    ) + line(body.SIDE_PANTS, kit.pantsEdge, 2);
  const belt =
    clipped('flat-belt', body.SIDE_BELT, fill(body.SIDE_BELT, kit.pants) + body.SIDE_BELT_LIGHT) +
    line(body.SIDE_BELT, kit.pantsEdge, 1.8);
  const torso =
    clipped(
      'flat-torso',
      body.SIDE_TORSO,
      at(SIDE_BODY, `<path d="M100 200H460V900H100Z" fill="${kit.jerseySide}"/>`) +
        at(SIDE_BODY, profile?.jerseyPanel ?? kit.jerseyPanel) +
        body.SIDE_TORSO_LIGHT
    ) + line(body.SIDE_TORSO, kit.jerseyEdge, 2);
  // The digit reads upright from both sides, so it is turned back over in the mirrored view.
  const digit =
    profile?.shoulderSide ??
    `<g transform="translate(278 0)${left ? ' scale(-1 1)' : ''} translate(-278 0)">${kit.shoulderSide}</g>`;
  const sleeve =
    clipped(
      'flat-sleeve',
      SIDE_SLEEVE,
      at(
        SIDE_SLEEVE_PLACE,
        `<path d="M150 300H410V560H150Z" fill="${profile?.sleeveSide ?? kit.sleeveSide}"/>` +
          (profile?.sleeveArt ?? kit.sleeveArt)
      ) +
        body.SIDE_SLEEVE_LIGHT +
        at(SIDE_SLEEVE_PLACE, digit)
    ) + line('M196,433Q258,439 319,419', kit.sleeveHem, 2.2);
  // The collar rounds the neck above the shoulder cap, so it goes over the sleeve.
  const collar = `<g clip-path="url(#flat-torso)">${at(
    SIDE_COLLAR_PLACE,
    line(kit.collar?.sidePath ?? SIDE_COLLAR, kit.seam, 2.2) + (kit.collar?.sideArt ?? '')
  )}</g>`;
  const bumper = 'fill="#F4F6FA" stroke="#A9B2C2" stroke-width="1.5"';
  const head = `<g transform="translate(280 320) scale(1.056) translate(-280 -320)" filter="url(#flat-helmet-edge)"><g clip-path="url(#flat-helmet-clip)"><g transform="translate(40.64 73.47) scale(.8474)"><path d="M404,96Q418,102 429,119L426,124H404Z" ${bumper}/><g transform="translate(60.25 -34) scale(.5)">${helmet}</g><path d="M404,96Q418,102 429,119L407,124Z" ${bumper}/>${line('M318,10L326,11.5M274,268L302,280', shell, 4)}${fill('M159,50C140,72 129,98 129,125C129,165 136,205 146,230L170,235V50Z', shell)}${decoration}${rearBumper ? fill(REAR_BUMPER, rearBumper) + line('M133 194C156 208 184 222 222 235L220 251', '#A9B2C2', 1.5) : ''}${line('M309,132.5L322,131.5L334,135.5', facemask, 4)}</g></g></g>`;
  const headDefs = `<clipPath id="flat-helmet-clip"><path d="M0,56H560V400H0Z"/></clipPath><filter id="flat-helmet-edge" filterUnits="userSpaceOnUse" x="0" y="0" width="560" height="420"><feMorphology in="SourceAlpha" operator="dilate" radius="1.5" result="d"/><feFlood flood-color="${outline}"/><feComposite in2="d" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>`;
  const art = `${socks}${at(SIDE_SHOE_PLACE, shoeArt(SIDE_SHOE, kit.cleats))}${pants}${body.SIDE_NECK}${torso}${belt}${body.SIDE_NUB_ART}${sleeve}${collar}${at('translate(254 56) scale(.8) translate(-262 -56)', head)}`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 560 1535" width="560" height="1535" stroke-linejoin="round" stroke-linecap="round"><defs>${LIGHT_DEFS}${SHOE_DEFS}${body.BODY_DEFS}${headDefs}${helmetClip[0]}${helmetMask[0]}${kit.defs ?? ''}</defs>${left ? `<g transform="translate(558 0) scale(-1 1)">${art}</g>` : art}</svg>`;
}
