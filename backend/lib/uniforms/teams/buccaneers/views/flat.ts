import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BUCCANEERS_BUMPER,
  buccaneersChest,
  buccaneersCollar,
  buccaneersCollarColor,
  buccaneersFrontBands,
  buccaneersFrontHelmet,
  buccaneersHoops,
  buccaneersPantsStripe,
  buccaneersShoulderNumeral,
  buccaneersShoulderSide,
  buccaneersSleeve,
  buccaneersSleeveMarks,
  type BuccaneersJersey,
} from '../marks/flat';
import { BUCCANEERS_PALETTE as P } from '../parts';

const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const PEWTER_CLOTH = { fill: P.pewter, edge: '#17140F' };
const BLACK_CLOTH = { fill: P.black, edge: '#000000' };
const ORANGE_CLOTH = { fill: P.creamOrange, edge: '#B35B00' };
const JERSEYS = {
  red: { fill: P.red, seam: '#A80707', edge: '#850505', inside: '#8F0707' },
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' },
  creamsicle: { ...ORANGE_CLOTH, seam: '#D96E00', inside: '#B35B00' },
  pewter: { ...PEWTER_CLOTH, seam: '#57524B', inside: '#1F1C18' },
};
const PANTS = { white: WHITE_CLOTH, pewter: PEWTER_CLOTH, creamsicle: WHITE_CLOTH };
const SOCKS = { black: BLACK_CLOTH, pewter: PEWTER_CLOTH, creamsicle: ORANGE_CLOTH };
const HELMETS = {
  'pewter-flag': { shell: P.pewter, facemask: P.black, outline: '#6A645C' },
  white: { shell: P.white, facemask: P.creamOrange, outline: '#9AA2AD' },
};

const color = (key: string | undefined): string => {
  const hex = key && (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Buccaneers swoosh colour ${key}`);
  return hex;
};

const isJersey = (name: string): name is BuccaneersJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function buccaneersFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'black' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Buccaneers art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const swoosh = color(design.sleeveNike);
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: color(combination.pantsNike),
    pantsStripe: buccaneersPantsStripe(pants, jersey),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: socks === 'creamsicle' ? buccaneersHoops(1385) : undefined,
    sockSide: socks === 'creamsicle' ? buccaneersHoops(1335) : undefined,
    jerseyFront: buccaneersFrontBands(jersey),
    chest: buccaneersChest(jersey),
    shoulderNumeral: buccaneersShoulderNumeral(jersey),
    shoulderSide: buccaneersShoulderSide(jersey),
    sleeveFront: buccaneersSleeveMarks(jersey, swoosh, 'right'),
    sleeveArt: buccaneersSleeve(jersey, swoosh, 'right'),
    profiles: {
      left: {
        sleeveFront: buccaneersSleeveMarks(jersey, swoosh, 'left'),
        sleeveArt: buccaneersSleeve(jersey, swoosh, 'left'),
      },
    },
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: buccaneersCollarColor(jersey),
    collar: buccaneersCollar(jersey),
    helmet: {
      ...HELMETS[helmet],
      bumper: jersey === 'creamsicle' ? '' : BUCCANEERS_BUMPER,
      rearBumper: P.white,
      frontArt: buccaneersFrontHelmet(jersey),
    },
  };
}
