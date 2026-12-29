// The flat uniform figure: one shared body drawn from the left, front and right, plus the empty
// jersey. A team supplies paints and its own marks as a FlatKit.
import { HELMET_ART, HELMET_ART_CUT, HELMET_ART_TRANSFORM } from '../../helmet-art';
import { packersRivalriesFrontHelmet } from '../packers/views/rivalries';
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
  // Seam and edge lines, one shade off the cloth they sit on.
  seam: string;
  jerseyEdge: string;
  sleeveHem: string;
  pantsEdge: string;
  pantsSeam: string;
  pantsFly: string;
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

const MIRROR = 'transform="translate(588 0) scale(-1 1)"';
// Front paths. The side view sits 45 units higher.
const JERSEY =
  'M208,383H380C404,389 446,389 482,397C526,407 553,434 558,470C561,498 556,520 547,537C522,547 492,549 466,545C455,555 450,572 447,596C442,640 441,690 439,740C438,768 435,790 428,806Q294,818 160,806C153,790 150,768 149,740C147,690 146,640 141,596C138,572 133,555 122,545C96,549 66,547 41,537C32,520 27,498 30,470C35,434 62,407 106,397C142,389 184,389 208,383Z';
const JERSEY_SEAM = 'M88,401C80,440 92,500 121,546';
export const FRONT_SLEEVE = `M88,370L${JERSEY_SEAM.slice(1)}V560H0V370Z`;
const PANTS =
  'M172,806H416C428,834 438,872 446,916C458,962 473,1008 473,1052C473,1088 463,1108 466,1140L468,1194Q414,1204 361,1194C354,1140 328,1076 294,1022C260,1076 234,1140 227,1194Q174,1204 120,1194L122,1140C125,1108 115,1088 115,1052C115,1008 130,962 142,916C150,872 160,834 172,806Z';
const SOCK =
  'M121,1197Q174,1206 227,1197C220,1224 230,1258 227,1300C222,1354 200,1402 192,1460H118C120,1402 107,1346 108,1288C109,1246 126,1226 121,1197Z';
// Bridges the hems to the socks and tapers inside the sock edges.
const PANTS_CUFF_BACKING = 'M121,1186Q174,1200 227,1186V1197L224,1210H123L121,1197Z';
const NECK = 'M248,322H340C341,350 349,369 368,382H352V387H236V382H220C239,369 247,350 248,322Z';
const COLLAR_INNER = 'M236,383C237,395 242,402 249,408L294,451L339,408C346,402 351,395 352,383';
const COLLAR_OUTER = 'M208,383C206,406 216,424 232,438L294,495L356,438C372,424 382,406 380,383';
// The empty collar: the back neckline dips between the two shoulder points.
const EMPTY_JERSEY = JERSEY.replace('M208,383H380', 'M208,383H236Q294,411 352,383H380');
const COLLAR_BAND = 'M236,383Q294,411 352,383L350,392Q294,443 238,392Z';

// Side paths, facing right.
const SIDE_TORSO =
  'M230,331C250,335 270,337 288,340C310,344 330,350 346,360C382,372 401,408 405,448C420,508 409,546 392,589C374,634 374,692 383,734Q387,755 368,762H189Q175,755 181,726C192,675 184,629 169,586C155,536 150,501 156,452C160,400 172,374 200,356C214,347 222,338 230,331Z';
const SIDE_SLEEVE =
  'M198,490C188,446 196,377 279,376C362,377 370,446 360,490C358,497 354,501 348,502Q279,511 210,502C204,501 200,497 198,490Z';
const SIDE_SLEEVE_SEAM =
  'M210,502C204,501 200,497 198,490C188,446 196,377 279,376C362,377 370,446 360,490C358,497 354,501 348,502';
const SIDE_SLEEVE_HEM = 'M200,494C203,501 206,502 210,502Q279,511 348,502C353,501 356,498 358,494';
const SIDE_COLLAR = 'M221,338C246,344 268,346 286,349C310,353 334,360 352,373';
const SIDE_NECK =
  'M236,286H338L340,330C342,346 346,354 352,366L284,348L226,336C236,322 238,306 236,286Z';
const SIDE_PANTS =
  'M189,762H368C382,790 390,832 392,884C392,940 373,990 366,1044C366,1070 374,1092 371,1122L366,1151H223C220,1110 221,1066 209,1008C196,960 167,920 166,864C167,824 177,790 189,762Z';
const SIDE_PADS =
  'M396,888Q366,880 341,889L332,990Q350,1000 374,994M374,1062Q352,1055 334,1062M332,1120Q352,1128 372,1121';
const SIDE_SOCK =
  'M223 1152 H366 C355 1183 353 1215 349 1253C344 1300 323 1370 319 1433H235C237 1397 232 1367 219 1330C202 1284 190 1254 208 1207Q221 1176 223 1152Z';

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
function band(x: number, y: number, width: number, height: number, opacity = 1) {
  return `<rect x="${x}" y="${y}" width="${width}" height="${height}" opacity="${opacity}" fill="url(#flat-round)"/>`;
}
const LIGHT_DEFS = `<radialGradient id="flat-sun"><stop stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><radialGradient id="flat-dim"><stop stop-color="#041328"/><stop offset="1" stop-color="#041328" stop-opacity="0"/></radialGradient><linearGradient id="flat-round"><stop offset="0" stop-color="#041328" stop-opacity="0.32"/><stop offset="0.1" stop-color="#041328" stop-opacity="0.09"/><stop offset="0.27" stop-color="#fff" stop-opacity="0.15"/><stop offset="0.54" stop-color="#fff" stop-opacity="0"/><stop offset="0.76" stop-color="#041328" stop-opacity="0.05"/><stop offset="1" stop-color="#041328" stop-opacity="0.33"/></linearGradient>`;
const both = (s: string) => s + `<g ${MIRROR}>${s}</g>`;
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
const FRONT_PANTS_LIGHT =
  both(
    glow(118, 1000, 58, 245, 0.24, shade) +
      glow(192, 961, 82, 195, 0.075) +
      glow(293, 1002, 60, 172, 0.22, shade) +
      glow(183, 982, 74, 143, 0.045) +
      glow(173, 1089, 70, 22, 0.13, shade) +
      patch('M131 1093Q161 1102 193 1090Q162 1108 131 1099Z', 0.115) +
      patch('M277 876Q253 854 217 850Q251 860 277 876Z', 0.095) +
      patch('M269 881Q244 865 216 865Q245 871 269 881Z', 0.12, white) +
      glow(174, 1128, 60, 40, 0.1)
  ) +
  glow(294, 804, 196, 30, 0.4, shade) +
  glow(294, 1023, 57, 101, 0.13, shade);
const SIDE_LEG_LIGHT =
  band(157, 762, 243, 390) +
  glow(357, 913, 77, 147, 0.09) +
  glow(228, 1041, 76, 44, 0.27, shade) +
  glow(354, 1094, 52, 61, 0.08) +
  glow(280, 761, 153, 30, 0.45, shade) +
  patch('M210 1016Q236 1035 261 1033L212 1029Z', 0.16) +
  patch('M215 1054L255 1040L217 1061Z', 0.23, white) +
  patch('M398 812L335 848Q371 821 398 802Z', 0.14);
const SIDE_SOCK_LIGHT =
  band(194, 1152, 174, 284, 0.52) +
  glow(226, 1254, 61, 87, 0.055) +
  glow(283, 1150, 120, 33, 0.38, shade);
const SIDE_BODY_LIGHT =
  band(148, 330, 273, 440) +
  glow(389, 482, 56, 115, 0.24) +
  glow(289, 497, 105, 52, 0.14, shade) +
  glow(295, 503, 86, 15, 0.17, shade) +
  glow(365, 589, 60, 43, 0.15, shade) +
  patch('M386 558Q356 578 314 576Q366 584 386 568Z', 0.115) +
  patch('M167 523Q194 567 247 604L161 551Z', 0.125) +
  patch('M180 705Q210 722 261 730L179 720Z', 0.145) +
  patch('M182 743Q236 723 279 746Q228 733 179 754Z', 0.13) +
  patch('M388 706L326 733Q360 726 388 719Z', 0.13) +
  patch('M386 737L310 747L386 746Z', 0.2, white) +
  glow(283, 763, 157, 24, 0.27, shade);
const SIDE_CAP_LIGHT =
  band(192, 374, 174, 137) + glow(270, 406, 97, 42, 0.28) + glow(282, 508, 107, 24, 0.29, shade);
const FRONT_SOCK_LIGHT = band(108, 1198, 120, 262, 0.52) + glow(174, 1194, 88, 26, 0.45, shade);
const SHELL_LIGHT =
  glow(195, 326, 196, 351, 0.25, shade) +
  glow(439, 475, 357, 215, 0.27, shade) +
  glow(496, 156, 242, 133, 0.57) +
  glow(522, 139, 106, 38, 0.38) +
  glow(332, 102, 185, 45, 0.24) +
  glow(675, 257, 65, 166, 0.24, shade);

function sock(silhouette: string, kit: FlatKit, art?: string): string {
  return (
    fill(silhouette, kit.socks) +
    `<g clip-path="url(#flat-sock)">${art ?? ''}${silhouette === SOCK ? FRONT_SOCK_LIGHT : SIDE_SOCK_LIGHT}</g>` +
    line(silhouette, kit.socksEdge, 2)
  );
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

const SHIELD = nflShield('flat')
  .map((layer) =>
    layer.kind === 'stroke'
      ? `<path d="${layer.d}" fill="none" stroke="${NFL_SHIELD_PAINTS[layer.stroke]}" stroke-width="${layer.strokeWidth}"/>`
      : fill(layer.d, NFL_SHIELD_PAINTS[layer.fill])
  )
  .join('');
const shield = (x: number, y: number, scale: number) =>
  `<g transform="translate(${x} ${y}) scale(${scale}) translate(-294 -474)">${SHIELD}</g>`;

const SHOE_DEFS = `<linearGradient id="shoe" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#FFFFFF"/><stop offset=".55" stop-color="#F1F3F6"/><stop offset="1" stop-color="#C6CBD3"/></linearGradient><filter id="b4" filterUnits="userSpaceOnUse" x="-80" y="200" width="760" height="1400"><feGaussianBlur stdDeviation="4"/></filter><filter id="b9" filterUnits="userSpaceOnUse" x="-80" y="200" width="760" height="1400"><feGaussianBlur stdDeviation="9"/></filter>`;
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

// The numeral lies on top of the pad: its foot faces out and only a sliver faces the viewer.
const shoulderFront = (numeral: string) =>
  `<g transform="translate(142 398) rotate(-6) scale(1 .27) rotate(90) scale(.38 .38) translate(-294 -616.5)">${numeral}</g>`;

function jersey(kit: FlatKit, silhouette: string, collar: string): string {
  const numeral = (view: ProfileView) =>
    kit.profiles?.[view]?.shoulderNumeral ?? kit.shoulderNumeral;
  // Counter the left shoulder's reflection in glyph space so its top still points in.
  const leftShoulder = shoulderFront(`<g ${MIRROR}>${numeral('left')}</g>`);
  const sleeves = `<clipPath id="flat-front-sleeves"><path d="${FRONT_SLEEVE}"/><path d="${FRONT_SLEEVE}" ${MIRROR}/></clipPath>`;
  return (
    clipped(
      'flat-jersey',
      silhouette,
      fill(silhouette, kit.jersey) +
        (kit.jerseyFront ?? '') +
        both(line(JERSEY_SEAM, kit.seam, 1.5)) +
        collar +
        line(kit.collar?.outerPath ?? COLLAR_OUTER, kit.seam, 2.2) +
        (kit.collar?.frontArt ?? '') +
        (kit.jerseyShield === false ? '' : shield(294, 470.5, 0.9)) +
        kit.chest +
        shoulderFront(numeral('right')) +
        `<g ${MIRROR}>${leftShoulder}</g>`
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

export function flatFront(kit: FlatKit): string {
  // Put the clip in defs once; each mirrored sock references it in its local coordinates.
  const socks = clip('flat-sock', SOCK) + both(sock(SOCK, kit, kit.sockFront));
  const pads =
    line(
      'M149,948Q183,937 214,948Q219,994 206,1038Q180,1049 154,1037Q144,994 149,948Z',
      kit.pantsSeam,
      1.4,
      0.6
    ) +
    line('M140,1104Q172,1094 206,1104M142,1164Q172,1174 204,1163', kit.pantsSeam, 1.4, 0.6) +
    line('M119,1185Q174,1195 228,1185', kit.pantsSeam, 1.3, 0.9);
  const pants =
    clipped(
      'flat-pants',
      PANTS,
      fill(PANTS, kit.pants) +
        (kit.pantsFront ?? '') +
        (kit.pantsNike ? flatSwoosh(384, 868, 38, kit.pantsNike, 'front') : '') +
        (kit.pantsShield === false ? '' : shield(200, 864, 0.95)) +
        both(pads) +
        line('M294,812C296,880 294,950 294,1020', kit.pantsFly, 2, 0.4) +
        FRONT_PANTS_LIGHT
    ) + line(PANTS, kit.pantsEdge, 2);
  const inner = kit.collar?.innerPath ?? COLLAR_INNER;
  const collar = fill(`${inner}Z`, UNDERSHIRT) + line(inner, kit.seam, 2);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 45 560 1535" width="560" height="1535" stroke-linejoin="round" stroke-linecap="round"><defs>${LIGHT_DEFS}${SHOE_DEFS}${kit.defs ?? ''}</defs>${both(fill(PANTS_CUFF_BACKING, kit.pants))}${socks}${pants}${both(FRONT_SHOE)}${jersey(kit, JERSEY, collar)}${fill(NECK, UNDERSHIRT)}${frontHelmet(kit.helmet)}</svg>`;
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
  const sockArt = profile?.sockArt ?? kit.sockSide;
  const socks = clip('flat-sock', SIDE_SOCK) + sock(SIDE_SOCK, kit, sockArt);
  // The swoosh is on the wearer's left hip and the shield on the right.
  const hipMark = left
    ? kit.pantsNike && flatSwoosh(350, 818, 38, kit.pantsNike)
    : kit.pantsShield !== false && shield(350, 819, 0.95);
  const pants =
    clipped(
      'flat-leg',
      SIDE_PANTS,
      fill(SIDE_PANTS, kit.pants) +
        (profile?.pantsStripe ?? kit.pantsStripe) +
        ((kit.sideHipMarks !== false && hipMark) || '') +
        line(SIDE_PADS, kit.pantsSeam, 1.4, 0.6) +
        line('M222,1141Q296,1147 370,1141', kit.pantsSeam, 1.3, 0.9) +
        SIDE_LEG_LIGHT
    ) + line(SIDE_PANTS, kit.pantsEdge, 2);
  const torso =
    clipped(
      'flat-torso',
      SIDE_TORSO,
      fill(SIDE_TORSO, kit.jerseySide) +
        (profile?.jerseyPanel ?? kit.jerseyPanel) +
        line(kit.collar?.sidePath ?? SIDE_COLLAR, kit.seam, 2.2) +
        (kit.collar?.sideArt ?? '') +
        SIDE_BODY_LIGHT
    ) + line(SIDE_TORSO, kit.jerseyEdge, 2);
  // The digit reads upright from both sides, so it is turned back over in the mirrored view.
  const digit =
    profile?.shoulderSide ??
    `<g transform="translate(276 0)${left ? ' scale(-1 1)' : ''} translate(-278 0)">${kit.shoulderSide}</g>`;
  const sleeve =
    clipped(
      'flat-sleeve',
      SIDE_SLEEVE,
      fill(SIDE_SLEEVE, profile?.sleeveSide ?? kit.sleeveSide) +
        (profile?.sleeveArt ?? kit.sleeveArt) +
        SIDE_CAP_LIGHT
    ) +
    line(SIDE_SLEEVE_SEAM, kit.seam, 1.6) +
    line(SIDE_SLEEVE_HEM, kit.sleeveHem, 2.2);
  const bumper = 'fill="#F4F6FA" stroke="#A9B2C2" stroke-width="1.5"';
  const head = `<g transform="translate(280 320) scale(1.056) translate(-280 -320)" filter="url(#flat-helmet-edge)"><g clip-path="url(#flat-helmet-clip)"><g transform="translate(40.64 73.47) scale(.8474)"><path d="M404,96Q418,102 429,119L426,124H404Z" ${bumper}/><g transform="translate(60.25 -34) scale(.5)">${helmet}</g><path d="M404,96Q418,102 429,119L407,124Z" ${bumper}/>${line('M318,10L326,11.5M274,268L302,280', shell, 4)}${fill('M159,50C140,72 129,98 129,125C129,165 136,205 146,230L170,235V50Z', shell)}${decoration}${rearBumper ? fill(REAR_BUMPER, rearBumper) + line('M133 194C156 208 184 222 222 235L220 251', '#A9B2C2', 1.5) : ''}${line('M309,132.5L322,131.5L334,135.5', facemask, 4)}</g></g></g>`;
  const headDefs = `<clipPath id="flat-helmet-clip"><path d="M0,56H560V400H0Z"/></clipPath><filter id="flat-helmet-edge" filterUnits="userSpaceOnUse" x="0" y="0" width="560" height="420"><feMorphology in="SourceAlpha" operator="dilate" radius="1.5" result="d"/><feFlood flood-color="${outline}"/><feComposite in2="d" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>`;
  const art = `${socks}${SIDE_SHOE}${pants}<g transform="translate(26.67 0) skewX(-2)">${fill(SIDE_NECK, UNDERSHIRT)}${torso}${digit}${sleeve}${head}</g>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 560 1535" width="560" height="1535" stroke-linejoin="round" stroke-linecap="round"><defs>${LIGHT_DEFS}${SHOE_DEFS}${headDefs}${helmetClip[0]}${helmetMask[0]}${kit.defs ?? ''}</defs>${left ? `<g transform="translate(558 0) scale(-1 1)">${art}</g>` : art}</svg>`;
}
