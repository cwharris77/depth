import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  BEARS_AWAY_COLLAR,
  BEARS_STAR_BUMPER_DEFS,
  bearsBumper,
  bearsChest,
  bearsCollarLettering,
  bearsFrontBands,
  bearsFrontHelmet,
  bearsPantsStripe,
  bearsShoulderNumeral,
  bearsShoulderSide,
  bearsSideHelmet,
  bearsSleeve,
  bearsSwoosh,
  bearsSockFront,
  bearsSockSide,
  type BearsHelmet,
  type BearsJersey,
  type BearsPants,
  type BearsSocks,
} from '../marks/flat';
import { BEARS_PALETTE } from '../parts';

const { navy, orange, white } = BEARS_PALETTE;
const NAVY_CLOTH = { fill: navy, edge: '#030812' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const ORANGE_CLOTH = { fill: orange, edge: '#7A2202' };
const ON_NAVY = { ...NAVY_CLOTH, seam: '#2C3B58', inside: '#050B17' };
const JERSEYS = {
  navy: ON_NAVY,
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' },
  orange: { ...ORANGE_CLOTH, seam: '#E0602F', inside: '#8A2602' },
  rivalries: ON_NAVY,
};
const PANTS = { navy: NAVY_CLOTH, white: WHITE_CLOTH, orange: ORANGE_CLOTH };
const SOCKS = { white: WHITE_CLOTH, navy: NAVY_CLOTH, orange: ORANGE_CLOTH, rivalries: NAVY_CLOTH };
const HELMETS = {
  'navy-c': { shell: navy, facemask: '#101B33', outline: '#3B4A68' },
  'orange-c': { shell: orange, facemask: navy, outline: '#8A2902' },
};
const NIKE: Readonly<Record<string, string>> = { navy, orange, white };

const nike = (key: string | undefined): string => {
  if (!key || !NIKE[key]) throw new Error(`No flat Bears swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is BearsJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is BearsHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is BearsPants => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is BearsSocks => Object.hasOwn(SOCKS, name);

export function bearsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'navy' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Bears art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const sleeveNike = nike(design.sleeveNike);
  const rivalry = jersey === 'rivalries';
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
    pantsStripe: bearsPantsStripe(pants),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: bearsSockFront(socks),
    sockSide: bearsSockSide(socks),
    defs: rivalry ? BEARS_STAR_BUMPER_DEFS : undefined,
    jerseyFront: bearsFrontBands(jersey),
    chest: bearsChest(jersey),
    shoulderNumeral: bearsShoulderNumeral(jersey),
    shoulderSide: bearsShoulderSide(jersey),
    // The stripes head on are drawn by jerseyFront; the initials sit on the outer face.
    sleeveFront: bearsSwoosh(jersey, sleeveNike),
    sleeveArt: bearsSleeve(jersey, 'right', sleeveNike),
    profiles: {
      left: {
        sleeveArt: bearsSleeve(jersey, 'left', sleeveNike),
      },
    },
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: jersey === 'white' ? navy : body.fill,
    collar: jersey === 'white' ? BEARS_AWAY_COLLAR : undefined,
    collarLettering: bearsCollarLettering(jersey),
    helmet: {
      ...HELMETS[helmet],
      // The rivalry bumper is lettered navy, the others orange.
      bumper: bearsBumper(rivalry ? navy : orange),
      rearBumper: rivalry ? 'url(#bears-stars)' : undefined,
      frontArt: bearsFrontHelmet(helmet),
      sideArt: { left: bearsSideHelmet(helmet), right: bearsSideHelmet(helmet) },
    },
  };
}
