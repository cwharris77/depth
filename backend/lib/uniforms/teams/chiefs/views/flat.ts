import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  CHIEFS_BUMPER,
  CHIEFS_FRONT_HELMET,
  CHIEFS_LEFT_DECAL,
  chiefsChest,
  chiefsCollar,
  chiefsFrontBands,
  chiefsHoops,
  chiefsPantsStripe,
  chiefsShoulderNumeral,
  chiefsShoulderSide,
  chiefsSleeve,
  chiefsSwoosh,
  type ChiefsJersey,
} from '../marks/flat';
import { CHIEFS_PALETTE as P } from '../parts';

const RED_CLOTH = { fill: P.red, edge: '#8F0D22' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const JERSEYS = {
  red: { ...RED_CLOTH, seam: '#B51E33', inside: '#9C0F26' },
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' },
};
const CLOTH = { red: RED_CLOTH, white: WHITE_CLOTH };

const color = (key: string | undefined): string => {
  const hex = key && (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Chiefs swoosh colour ${key}`);
  return hex;
};

const isJersey = (name: string): name is ChiefsJersey => Object.hasOwn(JERSEYS, name);
const isCloth = (name: string): name is keyof typeof CLOTH => Object.hasOwn(CLOTH, name);

export function chiefsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = '' } = combination;
  if (!isJersey(jersey) || !isCloth(pants) || !isCloth(socks) || helmet !== 'red-arrowhead') {
    throw new Error(`No flat Chiefs art for ${helmet}/${jersey}/${pants}/${socks}`);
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
    pants: CLOTH[pants].fill,
    pantsEdge: CLOTH[pants].edge,
    pantsNike: color(combination.pantsNike),
    pantsStripe: chiefsPantsStripe(pants),
    socks: CLOTH[socks].fill,
    socksEdge: CLOTH[socks].edge,
    sockFront: chiefsHoops(socks === 'red' ? 1370 : 1350, socks),
    sockSide: chiefsHoops(socks === 'red' ? 1330 : 1310, socks),
    jerseyFront: chiefsFrontBands(jersey),
    chest: chiefsChest(jersey),
    shoulderNumeral: chiefsShoulderNumeral(jersey),
    shoulderSide: chiefsShoulderSide(jersey),
    sleeveFront: chiefsSwoosh(swoosh),
    sleeveArt: chiefsSleeve(jersey, swoosh),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: body.fill,
    collar: chiefsCollar(jersey),
    helmet: {
      shell: P.red,
      facemask: P.white,
      outline: '#8F0D22',
      bumper: CHIEFS_BUMPER,
      frontArt: CHIEFS_FRONT_HELMET,
      rearBumper: P.white,
      sideArt: { left: CHIEFS_LEFT_DECAL },
    },
  };
}
