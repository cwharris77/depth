import type { CatalogDesign, Combination } from '../../core/catalog';
import { flatProfileReadable, type FlatKit } from '../../core/flat-figure';
import {
  COLTS_ANTHRACITE,
  COLTS_BLUE,
  COLTS_NIGHTS_BLUE,
  COLTS_RIVALRIES_BLUE,
  coltsBumper,
  coltsChest,
  coltsChestLogo,
  coltsCollar,
  coltsCollarLettering,
  coltsFrontStripes,
  coltsHelmetArt,
  coltsPantsStripes,
  coltsRivalriesSeam,
  coltsRivalriesStripe,
  coltsSleeve,
  coltsYokeSeam,
  type ColtsJersey,
} from '../marks/flat';
import { COLTS_RIVALRIES_COLLAR_LABEL } from '../marks/rivalries-2026';
import { COLTS_PALETTE } from '../parts';

const WHITE = '#F6F7FA';
const BLACK = '#141518';
const JERSEYS = {
  navy: { fill: COLTS_BLUE, seam: '#2F5CAD', edge: '#00205C', inside: '#001F57' },
  white: { fill: WHITE, seam: '#B4BECC', edge: '#A3ACB9', inside: '#DDE1E8' },
  'indiana-nights': {
    fill: COLTS_NIGHTS_BLUE,
    seam: '#3D6BD0',
    edge: '#062A7A',
    inside: '#062767',
  },
  rivalries: { fill: COLTS_ANTHRACITE, seam: '#66656D', edge: '#27262A', inside: '#232226' },
};
const PANTS = {
  white: { fill: WHITE, edge: '#A3ACB9', seam: '#C3CBD6', stripe: COLTS_BLUE },
  navy: { fill: COLTS_NIGHTS_BLUE, edge: '#062A7A', seam: '#2F5FC8', stripe: WHITE },
  anthracite: { fill: COLTS_ANTHRACITE, edge: '#27262A', seam: '#57565D', stripe: '' },
};
const SOCKS = {
  navy: { fill: COLTS_BLUE, edge: '#00205C' },
  white: { fill: WHITE, edge: '#A3ACB9' },
  black: { fill: BLACK, edge: '#000000' },
};
const HELMETS = {
  'white-horseshoe': { shell: '#FFFFFF', facemask: '#A2AAAD', outline: '#A3ACB9' },
  'indiana-nights': { shell: '#000000', facemask: '#202227', outline: '#4A4D55' },
  rivalries: { shell: COLTS_RIVALRIES_BLUE, facemask: '#202227', outline: '#062C75' },
};
const COLLARS = { 'indiana-nights': BLACK, rivalries: '#2B2A2F' };

const isJersey = (name: string): name is ColtsJersey => Object.hasOwn(JERSEYS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);

export function coltsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = 'navy' } = combination;
  if (!isJersey(jersey) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Colts art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = JERSEYS[jersey];
  const leg = PANTS[pants];
  const nights = jersey === 'indiana-nights';
  const rivalries = jersey === 'rivalries';
  const art = coltsHelmetArt(helmet);
  // The front draws its own shoulder stripes, so the wrapped sleeve art leaves them out.
  const sleeve = (view: 'left' | 'right', stripes = true) =>
    coltsSleeve(jersey, (digits) => flatProfileReadable(view, 278, digits), stripes);
  const profile = (view: 'left' | 'right') => ({
    sleeveFront: sleeve(view, false),
    sleeveArt: sleeve(view),
    ...(rivalries ? { pantsStripe: coltsRivalriesStripe(view) } : {}),
  });
  const collar = nights || rivalries ? COLLARS[jersey] : undefined;
  // Indiana Nights socks match the brighter heather blue of its jersey and pants.
  const sock = nights ? { fill: COLTS_NIGHTS_BLUE, edge: '#062A7A' } : SOCKS[socks];
  const nike = combination.pantsNike === 'white' ? WHITE : COLTS_BLUE;
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: nights ? BLACK : body.seam,
    pants: leg.fill,
    pantsEdge: leg.edge,
    pantsSeam: leg.seam,
    pantsFly: leg.edge,
    pantsNike: nike,
    sideHipMarks: false,
    pantsStripe: rivalries ? coltsRivalriesStripe('right') : coltsPantsStripes(leg.stripe),
    socks: sock.fill,
    socksEdge: sock.edge,
    jerseyFront:
      coltsFrontStripes(jersey) +
      (rivalries ? coltsRivalriesSeam(body.seam) : coltsYokeSeam(body.seam)),
    chest: coltsChest(jersey) + (nights ? coltsChestLogo(body.fill) : ''),
    shoulderNumeral: '',
    shoulderSide: '',
    sleeveFront: sleeve('right', false),
    sleeveArt: sleeve('right'),
    jerseyPanel: '',
    profiles: { left: profile('left'), right: profile('right') },
    collarInside: body.inside,
    collarBand: rivalries ? COLTS_RIVALRIES_BLUE : (collar ?? body.fill),
    ...(rivalries
      ? { collarLettering: coltsCollarLettering(COLTS_RIVALRIES_COLLAR_LABEL.layers[0].d) }
      : {}),
    ...(collar ? { collar: coltsCollar(collar) } : {}),
    helmet: {
      ...HELMETS[helmet],
      bumper: coltsBumper(rivalries ? 'INDY' : 'COLTS'),
      rearBumper: '#F4F6FA',
      frontArt: art.front,
      sideArt: { left: art.side, right: art.side },
      repaint: { [COLTS_PALETTE.rivalriesRoyal]: COLTS_RIVALRIES_BLUE },
    },
  };
}
