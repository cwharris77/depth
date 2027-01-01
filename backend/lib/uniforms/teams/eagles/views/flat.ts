import type { CatalogDesign, Combination } from '../../core/catalog';
import type { FlatKit } from '../../core/flat-figure';
import {
  eaglesChest,
  eaglesCollar,
  eaglesFrontBands,
  eaglesFrontHelmet,
  eaglesHoops,
  eaglesPantsStripe,
  eaglesShoulderNumeral,
  eaglesShoulderSide,
  eaglesSleeve,
  eaglesSleeveFront,
  type EaglesHelmet,
  type EaglesPants,
  type EaglesStyle,
} from '../marks/flat';
import { EAGLES_PALETTE as P } from '../parts';

const GREEN_CLOTH = { fill: P.green, edge: '#002A30' };
const KELLY_CLOTH = { fill: P.kelly, edge: '#023A1E' };
const BLACK_CLOTH = { fill: '#0E0F11', edge: '#000000' };
const WHITE_CLOTH = { fill: '#F6F7FA', edge: '#A3ACB9' };
const GREEN_BODY = { ...GREEN_CLOTH, seam: '#2E7077', inside: '#00282D' };
const KELLY_BODY = { ...KELLY_CLOTH, seam: '#36915F', inside: '#03391F' };
const JERSEYS = {
  green: GREEN_BODY,
  white: { ...WHITE_CLOTH, seam: '#B4BECC', inside: '#DDE1E8' },
  black: { ...BLACK_CLOTH, seam: '#3A3D43', inside: '#000000' },
  'kelly-original': KELLY_BODY,
  'kelly-modern': KELLY_BODY,
};
const PANTS = {
  white: WHITE_CLOTH,
  green: GREEN_CLOTH,
  black: BLACK_CLOTH,
  silver: { fill: P.silver, edge: '#6F767A' },
  kelly: KELLY_CLOTH,
};
const SOCKS = { white: WHITE_CLOTH, black: BLACK_CLOTH, 'kelly-hoops': WHITE_CLOTH };
const HELMETS = {
  green: { shell: P.green, facemask: '#0E0F11', outline: '#2E7077' },
  black: { shell: '#0E0F11', facemask: '#0E0F11', outline: '#3A3D43' },
  kelly: { shell: P.kelly, facemask: '#A5ACAF', outline: '#36915F' },
};
// A combination that names no socks wears its jersey's own pair.
const DEFAULT_SOCKS: Partial<Record<EaglesStyle, keyof typeof SOCKS>> = {
  black: 'black',
  'kelly-original': 'kelly-hoops',
};

const color = (key: string | undefined): string | undefined => {
  if (key === undefined) return undefined;
  const hex = (P as Record<string, string>)[key];
  if (!hex) throw new Error(`No flat Eagles swoosh colour ${key}`);
  return hex;
};

const isStyle = (name: string): name is EaglesStyle => Object.hasOwn(JERSEYS, name);
const isHelmet = (name: string): name is EaglesHelmet => Object.hasOwn(HELMETS, name);
const isPants = (name: string): name is EaglesPants => Object.hasOwn(PANTS, name);
const isSocks = (name: string): name is keyof typeof SOCKS => Object.hasOwn(SOCKS, name);

export function eaglesFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const style = design.jersey;
  const { helmet, pants } = combination;
  const socks = combination.socks ?? (isStyle(style) ? DEFAULT_SOCKS[style] : undefined) ?? '';
  if (!isStyle(style) || !isPants(pants) || !isHelmet(helmet) || !isSocks(socks)) {
    throw new Error(`No flat Eagles art for ${helmet}/${style}/${pants}/${socks}`);
  }
  const body = JERSEYS[style];
  const hooped = socks === 'kelly-hoops';
  // The 1987 uniform predates the league shield on the jersey and pants.
  const shield = style !== 'kelly-original';
  return {
    jersey: body.fill,
    jerseySide: body.fill,
    sleeveSide: body.fill,
    seam: body.seam,
    jerseyEdge: body.edge,
    sleeveHem: body.seam,
    jerseyShield: shield,
    pants: PANTS[pants].fill,
    pantsEdge: PANTS[pants].edge,
    pantsNike: color(combination.pantsNike),
    pantsShield: shield,
    pantsStripe: eaglesPantsStripe(pants),
    socks: SOCKS[socks].fill,
    socksEdge: SOCKS[socks].edge,
    sockFront: hooped ? eaglesHoops(1300) : undefined,
    sockSide: hooped ? eaglesHoops(1240) : undefined,
    jerseyFront: eaglesFrontBands(style),
    chest: eaglesChest(style),
    shoulderNumeral: eaglesShoulderNumeral(style),
    shoulderSide: eaglesShoulderSide(style),
    sleeveFront: eaglesSleeveFront(style),
    sleeveArt: eaglesSleeve(style),
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: style === 'kelly-original' ? P.white : body.fill,
    collar: eaglesCollar(style),
    helmet: {
      ...HELMETS[helmet],
      bumper: '',
      rearBumper: helmet === 'green' ? undefined : P.white,
      frontArt: eaglesFrontHelmet(),
    },
  };
}
