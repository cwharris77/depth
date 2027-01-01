import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BENGALS_BUMPER,
  BENGALS_COLLAR_BAND,
  BENGALS_FRONT_HELMET,
  BENGALS_SIDE_COLLAR_BAND,
  bengalsChest,
  bengalsCollarLettering,
  bengalsFrontSleeves,
  bengalsPantsStripe,
  bengalsShoulderNumeral,
  bengalsShoulderSide,
  bengalsSideHelmet,
  bengalsSleeve,
  type BengalsJersey,
  type BengalsPants,
} from '../marks/flat';
import { BENGALS_PALETTE } from '../parts';

const { black, orange, white } = BENGALS_PALETTE;
const BLACK_CLOTH = { fill: black, edge: '#000000' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const ORANGE_CLOTH = { fill: orange, edge: '#93290A' };
const ON_WHITE = { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' };
const JERSEYS = {
  black: { ...BLACK_CLOTH, seam: '#34383F', inside: '#08090B' },
  white: ON_WHITE,
  orange: { ...ORANGE_CLOTH, seam: '#FF7F4D', inside: '#A93008' },
  'color-rush': ON_WHITE,
};
const PANTS = {
  black: BLACK_CLOTH,
  white: WHITE_CLOTH,
  'white-orange': WHITE_CLOTH,
  orange: ORANGE_CLOTH,
  'white-claws': WHITE_CLOTH,
};
const SOCKS = { black: BLACK_CLOTH, white: WHITE_CLOTH, orange: ORANGE_CLOTH };
const HELMETS = {
  orange: { shell: orange, outline: '#93290A' },
  white: { shell: white, outline: '#9AA2AD' },
};
const NIKE: Readonly<Record<string, string>> = { black, orange, white };

const nike = (key: string): string => {
  if (!NIKE[key]) throw new Error(`No flat Bengals swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is BengalsJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is BengalsPants => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function bengalsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'black' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Bengals art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const sleeveNike = nike(design.sleeveNike ?? '');
  const legacy = jersey === 'color-rush';
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: legacy ? black : body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: combination.pantsNike ? nike(combination.pantsNike) : undefined,
    pantsStripe: bengalsPantsStripe(pants),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    jerseyFront: bengalsFrontSleeves(jersey),
    chest: bengalsChest(jersey),
    shoulderNumeral: bengalsShoulderNumeral(jersey),
    shoulderSide: bengalsShoulderSide(jersey),
    // Head on, the swoosh faces away from the viewer.
    sleeveFront: '',
    sleeveArt: bengalsSleeve(jersey, 'right', sleeveNike),
    profiles: { left: { sleeveArt: bengalsSleeve(jersey, 'left', sleeveNike) } },
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: legacy ? black : body.fill,
    collar: legacy
      ? { frontArt: BENGALS_COLLAR_BAND, sideArt: BENGALS_SIDE_COLLAR_BAND }
      : undefined,
    collarLettering: bengalsCollarLettering(jersey),
    helmet: {
      ...HELMETS[helmet],
      facemask: black,
      bumper: BENGALS_BUMPER,
      rearBumper: white,
      frontArt: BENGALS_FRONT_HELMET,
      sideArt: { left: bengalsSideHelmet(), right: bengalsSideHelmet() },
    },
  };
}
