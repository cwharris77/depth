import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BILLS_COLD_SIDE_YOKE,
  BILLS_FLAT_DEFS,
  BILLS_ROYAL,
  BILLS_SOCK_ANKLE_FRONT,
  BILLS_SOCK_ANKLE_SIDE,
  billsBumper,
  billsChest,
  billsChestSeam,
  billsCollar,
  billsCollarLettering,
  billsFrontBands,
  billsFrontHelmetArt,
  billsNumeral,
  billsPantsBadge,
  billsPantsStripe,
  billsProfileNumeral,
  billsSideHelmetArt,
  billsSleeve,
  billsSleeveCloth,
  billsSleeveMarks,
  type BillsJersey,
} from '../marks/flat';
import { BILLS_PALETTE } from '../parts';

const WHITE = '#F6F7FA';
const WHITE_LINES = { seam: '#B9C5D5', edge: '#A1ABBA', hem: '#A9B5C5' };
const ROYAL_LINES = { seam: '#234C9A', edge: '#09265D', hem: '#112F6A' };
const NICKEL_LINES = { seam: '#797780', edge: '#686670', hem: '#76747E' };
const CLOTH = {
  blue: { fill: BILLS_ROYAL, inside: '#10284F', band: BILLS_ROYAL, ...ROYAL_LINES },
  white: { fill: WHITE, inside: '#DDE4EE', band: '#E7EDF4', ...WHITE_LINES },
  rivalries: { fill: WHITE, inside: '#D6E0EC', band: '#E8EEF5', ...WHITE_LINES },
  'nickel-city': {
    fill: BILLS_PALETTE.nickel,
    inside: '#132642',
    band: BILLS_ROYAL,
    ...NICKEL_LINES,
  },
};

const isBillsCloth = (name: string): name is BillsJersey => Object.hasOwn(CLOTH, name);

export function billsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  if (!isBillsCloth(design.jersey) || !isBillsCloth(combination.pants)) {
    throw new Error(`No flat Bills cloth for ${design.jersey}/${combination.pants}`);
  }
  const jersey = design.jersey;
  const pants = combination.pants;
  const body = CLOTH[jersey];
  const leg = CLOTH[pants];
  const ankleBreak =
    jersey === 'blue' || jersey === 'nickel-city' || (jersey === 'white' && pants === 'blue');
  const solidWhite = jersey === 'rivalries' || (jersey === 'white' && pants === 'white');
  const shoulderNumeral = billsNumeral(jersey, true);
  const swoosh = design.sleeveNike === 'white' ? '#FFFFFF' : BILLS_ROYAL;
  const cold = combination.helmet === 'ice';
  const charge = combination.helmet === 'charge';
  const shell = charge ? BILLS_ROYAL : '#FFFFFF';
  const sideHelmetArt = billsSideHelmetArt(combination.helmet);

  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    jerseyEdge: body.edge,
    pants: leg.fill,
    socks: solidWhite ? WHITE : BILLS_ROYAL,
    pantsNike: combination.pantsNike === 'white' ? '#FFFFFF' : BILLS_ROYAL,
    seam: body.seam,
    sleeveHem: body.hem,
    pantsEdge: leg.edge,
    socksEdge: solidWhite ? WHITE_LINES.edge : ROYAL_LINES.edge,
    defs: BILLS_FLAT_DEFS,
    jerseyFront: billsFrontBands(jersey) + billsChestSeam(jersey, body.seam),
    chest: billsChest(jersey),
    shoulderNumeral,
    shoulderSide: billsProfileNumeral(shoulderNumeral),
    sleeveFront: billsSleeveMarks(jersey, swoosh),
    sleeveArt: billsSleeveCloth(jersey) + billsSleeve(jersey, swoosh),
    jerseyPanel: jersey === 'rivalries' ? BILLS_COLD_SIDE_YOKE : '',
    pantsStripe: billsPantsStripe(pants),
    pantsBadge: billsPantsBadge(pants),
    ...(ankleBreak ? { sockFront: BILLS_SOCK_ANKLE_FRONT, sockSide: BILLS_SOCK_ANKLE_SIDE } : {}),
    collarInside: body.inside,
    collarBand: body.band,
    collarLettering: billsCollarLettering(jersey),
    collar: billsCollar(jersey),
    helmet: {
      shell,
      facemask: charge ? BILLS_ROYAL : '#F3F5F8',
      outline: charge ? '#23456E' : '#BBC5D0',
      bumper: billsBumper(cold),
      rearBumper: '#F4F6FA',
      frontArt: billsFrontHelmetArt(combination.helmet),
      sideArt: { left: sideHelmetArt, right: sideHelmetArt },
    },
  };
}
