import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BRONCOS_BUMPER,
  BRONCOS_COLLAR_BAND,
  BRONCOS_SIDE_COLLAR_BAND,
  BRONCOS_CRUSH_FRONT_HELMET,
  BRONCOS_DEFS,
  BRONCOS_HORSE_FRONT_HELMET,
  BRONCOS_WHITE_COLLAR,
  broncosChest,
  broncosCollarLettering,
  broncosFrontSleeves,
  broncosPantsStripe,
  broncosShoulderNumeral,
  broncosShoulderSide,
  broncosSideHelmet,
  broncosSidePanel,
  broncosSleeve,
  broncosSwoosh,
  type BroncosJersey,
} from '../marks/flat';
import { BRONCOS_PALETTE } from '../parts';

const { navy, orange, white, royal, crushOrange } = BRONCOS_PALETTE;
const NAVY_CLOTH = { fill: navy, edge: '#000E22' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const ORANGE_CLOTH = { fill: orange, edge: '#93290A' };
const JERSEYS = {
  orange: { ...ORANGE_CLOTH, seam: '#FF7F4D', inside: BRONCOS_PALETTE.orangeNeck, collar: navy },
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8', collar: '#F6F7FA' },
  crush: {
    fill: crushOrange,
    edge: '#93290A',
    seam: '#FF7F4D',
    inside: '#B53008',
    collar: crushOrange,
  },
};
const PANTS = { orange: ORANGE_CLOTH, white: WHITE_CLOTH, navy: NAVY_CLOTH };
const SOCKS = {
  white: WHITE_CLOTH,
  navy: NAVY_CLOTH,
  orange: ORANGE_CLOTH,
  crush: { fill: royal, edge: '#000B4D' },
};
const HELMETS = {
  'navy-horse': { shell: navy, facemask: navy, outline: '#43546C' },
  'royal-d': { shell: royal, facemask: white, outline: '#3347A8' },
};
const NIKE: Readonly<Record<string, string>> = { navy, white, royal };

// Three thin white-edged orange hoops over royal, then white to the shoe.
const hoops = (top: number) =>
  [0, 21, 42]
    .map(
      (offset) =>
        `<rect x="60" y="${top + offset}" width="420" height="15" fill="${white}"/>` +
        `<rect x="60" y="${top + offset + 3}" width="420" height="9" fill="${crushOrange}"/>`
    )
    .join('') + `<rect x="60" y="${top + 65}" width="420" height="260" fill="${white}"/>`;

const nike = (key: string | undefined): string => {
  if (!key || !NIKE[key]) throw new Error(`No flat Broncos swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is BroncosJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function broncosFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'white' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Broncos art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const crush = jersey === 'crush';
  const stripes = crush ? 'crush-white' : pants;
  // Orange Crush wears a white swoosh on the sleeve.
  const sleeveNike = crush ? white : nike(design.sleeveNike);
  return {
    defs: BRONCOS_DEFS,
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: nike(combination.pantsNike),
    pantsStripe: broncosPantsStripe(stripes, 'right'),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: socks === 'crush' ? hoops(1283) : undefined,
    sockSide: socks === 'crush' ? hoops(1218) : undefined,
    jerseyFront: broncosFrontSleeves(jersey),
    chest: broncosChest(jersey),
    shoulderNumeral: broncosShoulderNumeral(jersey),
    shoulderSide: broncosShoulderSide(jersey),
    // Head on, the swoosh faces away from the viewer.
    sleeveFront: broncosSwoosh(jersey, sleeveNike),
    sleeveArt: broncosSleeve(jersey, sleeveNike),
    profiles: { left: { pantsStripe: broncosPantsStripe(stripes, 'left') } },
    jerseyPanel: broncosSidePanel(jersey),
    collarInside: body.inside,
    collarBand: body.collar,
    collar: {
      orange: { frontArt: BRONCOS_COLLAR_BAND, sideArt: BRONCOS_SIDE_COLLAR_BAND },
      white: { frontArt: BRONCOS_WHITE_COLLAR },
      crush: undefined,
    }[jersey],
    collarLettering: broncosCollarLettering(jersey),
    helmet: {
      ...HELMETS[helmet],
      bumper: helmet === 'navy-horse' ? BRONCOS_BUMPER : '',
      rearBumper: white,
      frontArt: helmet === 'royal-d' ? BRONCOS_CRUSH_FRONT_HELMET : BRONCOS_HORSE_FRONT_HELMET,
      sideArt: {
        left: broncosSideHelmet('left', helmet === 'royal-d'),
        right: broncosSideHelmet('right', helmet === 'royal-d'),
      },
    },
  };
}
