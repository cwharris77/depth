import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BROWNS_BUMPER,
  brownsChest,
  brownsCollarLettering,
  brownsFrontBands,
  brownsFrontHelmet,
  brownsPantsStripe,
  brownsShoulderNumeral,
  brownsShoulderSide,
  brownsSideHelmet,
  brownsSleeve,
  brownsSwoosh,
  type BrownsJersey,
} from '../marks/flat';
import { BROWNS_PALETTE } from '../parts';

const { brown, orange, white } = BROWNS_PALETTE;
const BROWN_CLOTH = { fill: brown, edge: '#140B00' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const ORANGE_CLOTH = { fill: orange, edge: '#93290A' };
const ON_WHITE = { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' };
const JERSEYS = {
  brown: { ...BROWN_CLOTH, seam: '#58452E', inside: '#1B1000' },
  white: ON_WHITE,
  throwback: ON_WHITE,
};
const PANTS = { white: WHITE_CLOTH, orange: ORANGE_CLOTH, brown: BROWN_CLOTH };
const SOCKS = { brown: BROWN_CLOTH, white: WHITE_CLOTH };
const HELMETS = {
  orange: { shell: orange, facemask: white, outline: '#93290A' },
  'orange-1946': { shell: orange, facemask: '#B3BAC1', outline: '#93290A' },
  white: { shell: white, facemask: brown, outline: '#9AA2AD' },
};
const NIKE: Readonly<Record<string, string>> = { brown, orange, white };

// Five hoops alternating with orange. A brown sock's hoops are white, closed by a brown one over a
// white foot.
const hoops = (top: number, brownSock: boolean) => {
  const colors = brownSock
    ? [white, orange, white, orange, white, brown]
    : [brown, orange, brown, orange, brown];
  return (
    colors
      .map(
        (color, i) => `<rect x="60" y="${top + i * 13}" width="420" height="13" fill="${color}"/>`
      )
      .join('') +
    (brownSock
      ? `<rect x="60" y="${top + colors.length * 13}" width="420" height="200" fill="${white}"/>`
      : '')
  );
};

const nike = (key: string | undefined): string => {
  if (!key || !NIKE[key]) throw new Error(`No flat Browns swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is BrownsJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function brownsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'brown' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Browns art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const brownSock = socks === 'brown';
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
    pantsStripe: brownsPantsStripe(pants, jersey),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: hoops(1285, brownSock),
    sockSide: hoops(1220, brownSock),
    jerseyFront: brownsFrontBands(jersey),
    chest: brownsChest(jersey),
    shoulderNumeral: brownsShoulderNumeral(jersey),
    shoulderSide: brownsShoulderSide(jersey),
    // Head on, the swoosh faces away from the viewer.
    sleeveFront: brownsSwoosh(nike(design.sleeveNike)),
    sleeveArt: brownsSleeve(jersey, nike(design.sleeveNike)),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: body.fill,
    collarLettering: brownsCollarLettering(jersey),
    helmet: {
      ...HELMETS[helmet],
      bumper: BROWNS_BUMPER,
      rearBumper: white,
      frontArt: brownsFrontHelmet(helmet),
      sideArt: {
        left: brownsSideHelmet('left', helmet),
        right: brownsSideHelmet('right', helmet),
      },
    },
  };
}
