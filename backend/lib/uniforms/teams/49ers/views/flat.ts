import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  NINERS_PANTS_STRIPE,
  ninersBumper,
  ninersChest,
  ninersFrontBands,
  ninersFrontHelmet,
  ninersShoulderNumeral,
  ninersShoulderSide,
  ninersSideHelmet,
  ninersSleeve,
  type NinersHelmet,
  type NinersJersey,
  type NinersPants,
} from '../marks/flat';
import { NINERS_PALETTE } from '../parts';

const { red, gold, white, black } = NINERS_PALETTE;
const RED_CLOTH = { fill: red, edge: '#660000' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const BLACK_CLOTH = { fill: black, edge: '#05080C' };
const GOLD_CLOTH = { fill: gold, edge: '#7C683C' };

const ON_RED = { ...RED_CLOTH, seam: '#C43D3D', inside: '#6E0000' };
const ON_WHITE = { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' };
const ON_BLACK = { ...BLACK_CLOTH, seam: '#36404C', inside: '#07090D' };
const JERSEYS = {
  red: ON_RED,
  white: ON_WHITE,
  black: ON_BLACK,
  'throwback-red': ON_RED,
  'throwback-white': ON_WHITE,
};
const PANTS = { gold: GOLD_CLOTH, white: WHITE_CLOTH, black: BLACK_CLOTH };
const SOCKS = { red: RED_CLOTH, white: WHITE_CLOTH };
const GOLD_SHELL = { shell: gold, facemask: '#A7ADB5', outline: '#6F5C33' };
const HELMETS = {
  gold: GOLD_SHELL,
  'throwback-gold': GOLD_SHELL,
  black: { shell: black, facemask: gold, outline: '#3A434F' },
};
const NIKE: Readonly<Record<string, string>> = { red, gold, white };

const nike = (key: string | undefined): string => {
  if (!key || !NIKE[key]) throw new Error(`No flat 49ers swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is NinersJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is NinersHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is NinersPants => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function ninersFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'red' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat 49ers art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: nike(combination.pantsNike),
    cleats: combination.cleats === 'black' ? black : undefined,
    pantsStripe: NINERS_PANTS_STRIPE[pants],
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    jerseyFront: ninersFrontBands(jersey),
    chest: ninersChest(jersey),
    shoulderNumeral: ninersShoulderNumeral(jersey),
    shoulderSide: ninersShoulderSide(jersey),
    // No swoosh sliver head on; the mark is placed for the profile only.
    sleeveFront: '',
    sleeveArt: ninersSleeve(jersey, nike(design.sleeveNike)),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: body.fill,
    helmet: {
      ...HELMETS[helmet],
      bumper: ninersBumper(helmet),
      rearBumper: white,
      frontArt: ninersFrontHelmet(helmet),
      sideArt: {
        left: ninersSideHelmet('left', helmet),
        right: ninersSideHelmet('right', helmet),
      },
    },
  };
}
