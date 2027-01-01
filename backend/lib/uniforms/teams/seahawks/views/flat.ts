import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  SEAHAWKS_FLAT_DEFS,
  SEAHAWKS_NECK_TAB,
  SEAHAWKS_PANTS_STRIPE,
  seahawksArmholeSeam,
  seahawksBumper,
  seahawksChest,
  seahawksCollar,
  seahawksFrontArt,
  seahawksFrontHelmet,
  seahawksShoulderNumeral,
  seahawksShoulderSide,
  seahawksSleeve,
  seahawksSideHelmet,
  seahawksSidePanel,
  seahawksSleeveMarks,
  type SeahawksHelmet,
  type SeahawksJersey,
  type SeahawksPants,
} from '../marks/flat';
import { SEAHAWKS_PALETTE as P } from '../parts';

const JERSEYS = {
  navy: { fill: P.jerseyNavy, seam: '#3D4460', edge: '#12152A', inside: '#151828' },
  white: { fill: '#F6F7FA', seam: '#B4BECC', edge: '#A3ACB9', inside: '#DDE1E8' },
  'action-green': {
    fill: P.actionGreen,
    seam: '#8ECB2F',
    edge: '#6FA81F',
    inside: P.actionGreenNeck,
  },
  throwback: { fill: P.throwbackRoyal, seam: '#3372C8', edge: '#013276', inside: P.throwbackNeck },
  'rivalries-silver': {
    fill: P.pantsRivalries,
    seam: '#98A9B6',
    edge: '#7F919E',
    inside: P.rivalriesJerseyNeck,
  },
};
const PANTS = {
  navy: { fill: P.pantsNavy, edge: '#12152A' },
  grey: { fill: P.pantsGrey, edge: '#A9A4A1' },
  'white-plain': { fill: '#F6F7FA', edge: '#A3ACB9' },
  'action-green': { fill: P.actionGreen, edge: '#6FA81F' },
  throwback: { fill: P.throwbackPantsSilver, edge: '#979DA4' },
  'rivalries-silver': { fill: P.pantsRivalries, edge: '#7F919E' },
};
const SOCKS = {
  navy: { fill: P.pantsNavy, edge: '#12152A' },
  white: { fill: '#F6F7FA', edge: '#A3ACB9' },
  green: { fill: P.actionGreen, edge: '#6FA81F' },
  // The throwback names no socks; it wears royal ones.
  throwback: { fill: P.throwbackRoyal, edge: '#013276' },
};
const HELMETS = {
  'navy-hawk': { shell: P.navy, facemask: '#0B0F17', outline: '#4A5B78' },
  'teal-hawk': { shell: P.rivalriesTeal, facemask: P.rivalriesTeal, outline: '#3D7488' },
  'throwback-silver': { shell: P.throwbackSilver, facemask: P.throwbackRoyal, outline: '#6F7882' },
};

const isJersey = (name: string): name is SeahawksJersey => Object.hasOwn(JERSEYS, name);
const isPants = (name: string): name is SeahawksPants => Object.hasOwn(PANTS, name);
const isHelmet = (name: string): name is SeahawksHelmet => Object.hasOwn(HELMETS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

const nike = (key: string | undefined): string => {
  const hex = key && (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Seahawks swoosh colour ${key}`);
  return hex;
};

export function seahawksFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = combination.pants } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Seahawks art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    armholeSeam: seahawksArmholeSeam(jersey),
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: nike(combination.pantsNike),
    pantsStripe: SEAHAWKS_PANTS_STRIPE[pants],
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    defs: SEAHAWKS_FLAT_DEFS,
    jerseyFront: seahawksFrontArt(jersey),
    chest: seahawksChest(jersey),
    shoulderNumeral: seahawksShoulderNumeral(jersey),
    shoulderSide: seahawksShoulderSide(jersey),
    sleeveFront: seahawksSleeveMarks(jersey),
    sleeveArt: seahawksSleeve(jersey),
    jerseyPanel: seahawksSidePanel(jersey, body.seam),
    collarInside: body.inside,
    collarBand: body.fill,
    ...(jersey !== 'throwback' ? { collarLettering: SEAHAWKS_NECK_TAB } : {}),
    collar: seahawksCollar(jersey),
    helmet: {
      ...HELMETS[helmet],
      bumper: seahawksBumper(helmet),
      rearBumper: '#F4F6FA',
      frontArt: seahawksFrontHelmet(helmet),
      sideArt: { left: seahawksSideHelmet(helmet), right: seahawksSideHelmet(helmet) },
    },
  };
}
