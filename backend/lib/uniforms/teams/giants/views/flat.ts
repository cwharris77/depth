import type { CatalogDesign, Combination } from '../../core/catalog';
import { flatProfileReadable, type FlatKit } from '../../core/flat-figure';
import {
  GIANTS_BUMPER,
  GIANTS_COLLAR,
  GIANTS_PANTS_STRIPE,
  giantsBackBandTrim,
  giantsChest,
  giantsCollar,
  giantsFrontBands,
  giantsFrontHelmet,
  giantsShoulderNumeral,
  giantsShoulderSide,
  giantsSideHelmet,
  giantsSleeve,
  giantsSleeveFront,
  type GiantsHelmet,
  type GiantsJersey,
  type GiantsPants,
} from '../marks/flat';
import { GIANTS_PALETTE } from '../parts';

const { royal, red, white, cageGrey } = GIANTS_PALETTE;
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const ROYAL_CLOTH = { fill: royal, edge: '#061640' };
const RED_CLOTH = { fill: red, edge: '#741022' };

const ON_ROYAL = { ...ROYAL_CLOTH, seam: '#33498A', inside: '#071844' };
const ON_WHITE = { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' };
const JERSEYS = {
  royal: ON_ROYAL,
  white: ON_WHITE,
  throwback: ON_ROYAL,
  'vintage-white': ON_WHITE,
};
const SOCKS = { royal: ROYAL_CLOTH, red: RED_CLOTH, white: WHITE_CLOTH };
const HELMETS = {
  'blue-monogram': { shell: royal, facemask: cageGrey, outline: '#061640' },
  'navy-wordmark': { shell: royal, facemask: white, outline: '#061640' },
};

const NIKE: Readonly<Record<string, string>> = { royal, red, white };

const nike = (key: string | undefined): string => {
  if (!key || !NIKE[key]) throw new Error(`No flat Giants swoosh colour ${key}`);
  return NIKE[key];
};

const isJersey = (name: string): name is GiantsJersey => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is GiantsHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is GiantsPants => Object.hasOwn(GIANTS_PANTS_STRIPE, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function giantsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'royal' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Giants art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const collar = GIANTS_COLLAR[jersey];
  const sleeveNike = nike(design.sleeveNike);
  const sleeve = (view: 'left' | 'right') => {
    const digits = (art: string) => flatProfileReadable(view, 278, art);
    return {
      sleeveArt: giantsSleeve(jersey, sleeveNike, digits),
    };
  };
  return {
    // Head on, the swoosh wraps from the side; an upright numeral faces away.
    sleeveFront: giantsSleeveFront(jersey, sleeveNike),
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: WHITE_CLOTH.fill,
    pantsEdge: WHITE_CLOTH.edge,
    pantsNike: nike(combination.pantsNike),
    pantsStripe: GIANTS_PANTS_STRIPE[pants],
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    jerseyFront: giantsFrontBands(jersey),
    chest: giantsChest(jersey),
    shoulderNumeral: giantsShoulderNumeral(jersey),
    shoulderSide: giantsShoulderSide(jersey),
    ...sleeve('right'),
    profiles: { left: sleeve('left'), right: sleeve('right') },
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: collar?.band ?? body.fill,
    ...(collar
      ? {
          collar: giantsCollar(collar.band, collar.trim),
          collarLettering: giantsBackBandTrim(collar.trim),
        }
      : {}),
    helmet: {
      ...HELMETS[helmet],
      bumper: GIANTS_BUMPER,
      rearBumper: '#F4F6FA',
      frontArt: giantsFrontHelmet(helmet),
      sideArt: {
        left: giantsSideHelmet('left', helmet),
        right: giantsSideHelmet('right', helmet),
      },
    },
  };
}
