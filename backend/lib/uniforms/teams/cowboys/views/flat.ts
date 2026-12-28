import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  COWBOYS_BUMPER,
  COWBOYS_COLLAR_BACK_TRIM,
  COWBOYS_FLAT_DEFS,
  COWBOYS_FRONT_HELMET,
  COWBOYS_NAVY,
  COWBOYS_ROYAL,
  COWBOYS_SIDE_HELMET,
  COWBOYS_SOCK_ANKLE_FRONT,
  COWBOYS_SOCK_ANKLE_SIDE,
  COWBOYS_WHITE_FRONT_BANDS,
  cowboysChest,
  cowboysCollar,
  cowboysNumeral,
  cowboysPantsStripe,
  cowboysProfileNumeral,
  cowboysSleeve,
  cowboysYokeSeam,
  type CowboysJersey,
} from '../marks/flat';
import { COWBOYS_PALETTE } from '../parts';

const JERSEYS = {
  navy: {
    fill: COWBOYS_NAVY,
    seam: '#2B436A',
    edge: '#020F22',
    yoke: '#1B3459',
    inside: '#02122A',
  },
  white: { fill: '#F6F7FA', seam: '#B4BECC', edge: '#A3ACB9', yoke: '#D3DAE3', inside: '#DDE1E8' },
};
const PANTS = {
  // The pants worn with the navy jersey are a pale metallic silver.
  white: { fill: '#D3D6D8', edge: '#9299A0', seam: '#A9AFB5', accent: COWBOYS_NAVY },
  silverBlue: { fill: '#94BBC7', edge: '#5F8794', seam: '#6F98A5', accent: COWBOYS_ROYAL },
};
const SOCK_EDGE = { navy: '#020F22', white: '#00205C' };

const isJersey = (name: string): name is CowboysJersey => Object.hasOwn(JERSEYS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);

export function cowboysFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { pants } = combination;
  if (!isJersey(jersey) || !isPants(pants)) {
    throw new Error(`No flat Cowboys cloth for ${jersey}/${pants}`);
  }
  const body = JERSEYS[jersey];
  const leg = PANTS[pants];
  const numeral = cowboysNumeral(jersey);
  const sleeve = cowboysSleeve(jersey);
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: leg.fill,
    pantsEdge: leg.edge,
    pantsSeam: leg.seam,
    pantsFly: leg.edge,
    pantsNike: leg.accent,
    pantsStripe: cowboysPantsStripe(leg.accent),
    socks: jersey === 'navy' ? COWBOYS_NAVY : COWBOYS_ROYAL,
    socksEdge: SOCK_EDGE[jersey],
    sockFront: COWBOYS_SOCK_ANKLE_FRONT,
    sockSide: COWBOYS_SOCK_ANKLE_SIDE,
    defs: COWBOYS_FLAT_DEFS,
    jerseyFront: (jersey === 'white' ? COWBOYS_WHITE_FRONT_BANDS : '') + cowboysYokeSeam(body.yoke),
    chest: cowboysChest(jersey),
    shoulderNumeral: numeral,
    shoulderSide: cowboysProfileNumeral(numeral),
    sleeveFront: sleeve,
    sleeveArt: sleeve,
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: body.fill,
    ...(jersey === 'navy' ? { collarLettering: COWBOYS_COLLAR_BACK_TRIM } : {}),
    collar: cowboysCollar(jersey),
    helmet: {
      shell: COWBOYS_PALETTE.helmetSilver,
      facemask: COWBOYS_PALETTE.steelGrey,
      outline: '#7D868D',
      bumper: COWBOYS_BUMPER,
      rearBumper: '#F4F6FA',
      frontArt: COWBOYS_FRONT_HELMET,
      sideArt: { left: COWBOYS_SIDE_HELMET, right: COWBOYS_SIDE_HELMET },
    },
  };
}
