import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  commandersBumper,
  commandersChest,
  commandersCollar,
  commandersCollarStars,
  commandersFrontBands,
  commandersFrontHelmet,
  commandersHoops,
  commandersPantsStripe,
  commandersShoulderNumeral,
  commandersShoulderSide,
  commandersSideHelmet,
  commandersSleeve,
  commandersSwoosh,
  type CommandersHelmet,
  type CommandersStyle,
} from '../marks/flat';
import { COMMANDERS_PALETTE as P } from '../parts';

const BURGUNDY_CLOTH = { fill: P.burgundy, edge: '#2E0808' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const BURGUNDY_BODY = { ...BURGUNDY_CLOTH, seam: '#8A4446', inside: '#330B0B' };
const WHITE_BODY = { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' };
const JERSEYS = {
  burgundy: BURGUNDY_BODY,
  throwback: BURGUNDY_BODY,
  'burgundy-2026': BURGUNDY_BODY,
  white: WHITE_BODY,
  'white-2026': WHITE_BODY,
};
const PANTS = {
  burgundy: BURGUNDY_CLOTH,
  white: WHITE_CLOTH,
  'burgundy-2026': BURGUNDY_CLOTH,
  'white-2026': WHITE_CLOTH,
};
const SOCKS = { burgundy: BURGUNDY_CLOTH, 'white-hooped': WHITE_CLOTH };
const HELMETS: Record<CommandersHelmet, string> = {
  burgundy: '#FFFFFF',
  'burgundy-2022': '#3A0D10',
  'burgundy-2026': P.gold,
};

const color = (key: string | undefined): string => {
  const hex = key && (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Commanders swoosh colour ${key}`);
  return hex;
};

const isStyle = (name: string): name is CommandersStyle => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is CommandersHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is keyof typeof PANTS => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function commandersFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const style = design.slug === '70s-burgundy' ? 'throwback' : design.jersey;
  const { helmet, pants, socks = 'burgundy' } = combination;
  if (!isStyle(style) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Commanders art for ${helmet}/${style}/${pants}/${socks}`);
  }
  const body = JERSEYS[style];
  const swoosh = color(design.sleeveNike);
  const hooped = socks === 'white-hooped';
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
    pantsStripe: commandersPantsStripe(pants),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: hooped ? commandersHoops(1320) : undefined,
    sockSide: hooped ? commandersHoops(1270) : undefined,
    jerseyFront: commandersFrontBands(style),
    chest: commandersChest(style),
    shoulderNumeral: commandersShoulderNumeral(style),
    shoulderSide: commandersShoulderSide(style),
    sleeveFront: commandersSwoosh(style, swoosh),
    sleeveArt: commandersSleeve(style, swoosh),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: style === 'white' || style === 'white-2026' ? P.burgundy : body.fill,
    collar: commandersCollar(style),
    collarLettering: commandersCollarStars(style),
    helmet: {
      shell: P.burgundy,
      facemask: HELMETS[helmet],
      outline: '#8A4446',
      bumper: commandersBumper(helmet),
      rearBumper: P.white,
      frontArt: commandersFrontHelmet(helmet),
      sideArt: {
        left: commandersSideHelmet('left', helmet),
        right: commandersSideHelmet('right', helmet),
      },
    },
  };
}
