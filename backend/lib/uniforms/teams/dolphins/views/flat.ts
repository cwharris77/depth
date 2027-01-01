import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  dolphinsBumper,
  dolphinsChest,
  dolphinsCollar,
  dolphinsCollarLettering,
  dolphinsFrontBands,
  dolphinsFrontHelmet,
  dolphinsHoops,
  dolphinsPantsStripe,
  dolphinsRivalriesDecal,
  dolphinsShoulderNumeral,
  dolphinsShoulderSide,
  dolphinsSleeve,
  dolphinsSleeveFront,
  type DolphinsHelmet,
  type DolphinsPants,
  type DolphinsSocks,
  type DolphinsStyle,
} from '../marks/flat';
import { DOLPHINS_PALETTE as P } from '../parts';

const TEAL_CLOTH = { fill: P.teal, edge: '#005A60' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const NAVY_CLOTH = { fill: P.navy, edge: '#05090D' };
const TEAL_BODY = { ...TEAL_CLOTH, seam: '#3AAAB2', inside: '#00555B' };
const JERSEYS = {
  teal: TEAL_BODY,
  '1972': TEAL_BODY,
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' },
  navy: { ...NAVY_CLOTH, seam: '#3A4756', inside: '#05090D' },
};
const PANTS = { white: WHITE_CLOTH, teal: TEAL_CLOTH, navy: NAVY_CLOTH, white1972: WHITE_CLOTH };
const SOCKS = { teal: TEAL_CLOTH, white: WHITE_CLOTH, navy: NAVY_CLOTH, teal1972: TEAL_CLOTH };
const HELMETS = {
  white: { shell: P.white, facemask: '#FFFFFF', outline: '#B4BFCA' },
  navy: { shell: P.navy, facemask: '#1B2530', outline: '#3A4756' },
  white1972: { shell: P.white, facemask: '#9AA1AB', outline: '#B4BFCA' },
};
// A combination that names no socks wears its jersey's own pair.
const DEFAULT_SOCKS: Record<DolphinsStyle, DolphinsSocks> = {
  teal: 'teal',
  white: 'white',
  navy: 'navy',
  '1972': 'teal1972',
};

const isStyle = (name: string): name is DolphinsStyle => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is DolphinsHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is DolphinsPants => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is DolphinsSocks => Object.hasOwn(SOCKS, name);

export function dolphinsFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const style = design.jersey;
  const { helmet, pants } = combination;
  const socks = combination.socks ?? (isStyle(style) ? DEFAULT_SOCKS[style] : '');
  if (!isStyle(style) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Dolphins art for ${helmet}/${style}/${pants}/${socks}`);
  }
  const body = JERSEYS[style];
  const hooped = socks === 'teal1972';
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: P.orange,
    pantsStripe: dolphinsPantsStripe(pants),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: hooped ? dolphinsHoops(1300) : undefined,
    sockSide: hooped ? dolphinsHoops(1240) : undefined,
    jerseyFront: dolphinsFrontBands(style),
    chest: dolphinsChest(style),
    shoulderNumeral: dolphinsShoulderNumeral(style),
    shoulderSide: dolphinsShoulderSide(style),
    sleeveFront: dolphinsSleeveFront(style),
    sleeveArt: dolphinsSleeve(style),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: style === 'navy' ? P.orange : body.fill,
    collar: dolphinsCollar(style),
    collarLettering: dolphinsCollarLettering(style),
    helmet: {
      ...HELMETS[helmet],
      bumper: dolphinsBumper(helmet),
      rearBumper: P.white,
      frontArt: dolphinsFrontHelmet(helmet),
      sideArt:
        helmet === 'navy'
          ? { left: dolphinsRivalriesDecal('left'), right: dolphinsRivalriesDecal('right') }
          : undefined,
    },
  };
}
