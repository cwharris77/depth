import type { CatalogDesign, Combination } from '../../core/catalog';
import { flatFrontBands, type FlatKit } from '../../core/flat-figure';
import {
  CARDINALS_BANDS,
  CARDINALS_PANTS_STRIPE,
  cardinalsBumper,
  cardinalsChest,
  cardinalsFrontHelmet,
  cardinalsJerseySpeckles,
  cardinalsNeckLettering,
  cardinalsPantsFront,
  cardinalsShoulderNumeral,
  cardinalsShoulderSide,
  cardinalsSleeve,
  cardinalsSleeveMarks,
  hasSleeveBands,
  type CardinalsJersey,
  type CardinalsPants,
} from '../marks/flat';
import { CARDINALS_PALETTE as P } from '../parts';

const JERSEYS = {
  red: { fill: P.red, seam: '#791521', edge: '#6E0F19', inside: '#6E0F19' },
  white: { fill: P.white, seam: '#B8C0CA', edge: '#A3ACB9', inside: '#DDE1E8' },
  black: { fill: P.black, seam: '#33343A', edge: '#33343A', inside: '#1E2024' },
  rivalries: { fill: P.cream, seam: '#D2C4AC', edge: '#B5A78F', inside: '#E8DCC4' },
};
const PANTS = {
  red: { fill: P.red, edge: '#6E0F19' },
  white: { fill: P.white, edge: '#A3ACB9' },
  black: { fill: P.black, edge: '#33343A' },
  cream: { fill: P.cream, edge: '#B5A78F' },
};
const SOCKS = {
  red: PANTS.red,
  white: PANTS.white,
  black: PANTS.black,
  rivalries: { fill: P.rivalRed, edge: '#7F1020' },
};
const HELMETS = {
  white: { shell: P.white, facemask: '#E4E7EB', outline: '#AAB3BE' },
  black: { shell: P.black, facemask: '#0B0C0F', outline: '#4A4E57' },
  cream: { shell: P.cream, facemask: P.rivalRed, outline: '#B5A78F' },
};

const isJersey = (name: string): name is CardinalsJersey => Object.hasOwn(JERSEYS, name);
const isPants = (name: string): name is CardinalsPants => Object.hasOwn(PANTS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

const swooshColour = (key: string | undefined): string => {
  const hex = key && (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Cardinals swoosh colour ${key}`);
  return hex;
};

export function cardinalsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = combination.pants } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Cardinals art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const swoosh = swooshColour(design.sleeveNike);
  const bands = hasSleeveBands(jersey) ? flatFrontBands(CARDINALS_BANDS) : '';
  const profile = (view: 'left' | 'right') => ({
    sleeveFront: cardinalsSleeveMarks(jersey, swoosh, view),
    sleeveArt: cardinalsSleeve(jersey, swoosh, view),
  });
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: swooshColour(combination.pantsNike),
    pantsFront: cardinalsPantsFront(pants),
    pantsStripe: CARDINALS_PANTS_STRIPE[pants],
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    jerseyFront: cardinalsJerseySpeckles(jersey) + bands,
    chest: cardinalsChest(jersey),
    shoulderNumeral: cardinalsShoulderNumeral(jersey),
    shoulderSide: cardinalsShoulderSide(jersey),
    ...profile('right'),
    profiles: { left: profile('left') },
    jerseyPanel: cardinalsJerseySpeckles(jersey),
    collarInside: body.inside,
    collarBand: body.fill,
    collarLettering: cardinalsNeckLettering(jersey),
    helmet: {
      ...HELMETS[helmet],
      bumper: cardinalsBumper(helmet),
      // The black shell carries a white bumper around its back edge.
      ...(helmet === 'black' ? { rearBumper: '#F4F6FA' } : {}),
      frontArt: cardinalsFrontHelmet(helmet),
    },
  };
}
