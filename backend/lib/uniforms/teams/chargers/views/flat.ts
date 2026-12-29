import type { CatalogDesign, Combination } from '../../core/catalog';
import { flatSwoosh, type FlatKit } from '../../core/flat-figure';
import {
  chargersBumper,
  chargersChest,
  chargersCollarLettering,
  chargersFrontBolts,
  chargersHelmetFront,
  chargersHelmetSide,
  chargersPantsBolt,
  chargersSideBolt,
  type BoltPaint,
  type NumeralPaint,
} from '../marks/flat';
import {
  boltUpNeckInscription,
  CHARGERS_POWER_NECK_INSCRIPTION,
  SUPER_CHARGERS_NECK_INSCRIPTION,
} from '../marks/neck-inscriptions';
import { CHARGERS_PALETTE } from '../parts';

const { powderBlue: POWDER, gold: GOLD, white: WHITE, navy: NAVY } = CHARGERS_PALETTE;

type Cloth = 'powder' | 'white' | 'gold' | 'navy';

const CLOTH: Record<Cloth, { fill: string; seam: string; edge: string; inside: string }> = {
  powder: { fill: POWDER, seam: '#0A6BA6', edge: '#00598C', inside: '#005A8C' },
  white: { fill: WHITE, seam: '#B4BFCA', edge: '#A3ACB9', inside: '#DDE1E8' },
  gold: { fill: GOLD, seam: '#DA9F15', edge: '#C08A00', inside: '#C99300' },
  navy: { fill: NAVY, seam: '#344F70', edge: '#000F24', inside: '#001730' },
};

const JERSEYS: Record<
  Cloth,
  { bolt: BoltPaint; numeral: NumeralPaint; swoosh: string; lettering: [string, string, number?] }
> = {
  powder: {
    bolt: { body: GOLD, keyline: WHITE },
    numeral: { face: WHITE, outline: GOLD },
    swoosh: WHITE,
    lettering: [boltUpNeckInscription('white').layers[0].d, WHITE],
  },
  white: {
    bolt: { body: GOLD, keyline: POWDER },
    numeral: { face: POWDER, outline: GOLD },
    swoosh: POWDER,
    lettering: [boltUpNeckInscription('powderBlue').layers[0].d, POWDER],
  },
  gold: {
    bolt: { body: WHITE, keyline: POWDER },
    numeral: { face: WHITE, outline: POWDER },
    swoosh: POWDER,
    lettering: [CHARGERS_POWER_NECK_INSCRIPTION.layers[0].d, POWDER, 0.6],
  },
  navy: {
    bolt: { body: WHITE, keyline: GOLD, gap: NAVY },
    numeral: { face: WHITE, outline: NAVY, outer: GOLD },
    swoosh: WHITE,
    lettering: [SUPER_CHARGERS_NECK_INSCRIPTION.layers[0].d, WHITE, 0.6],
  },
};

const PANTS_BOLT: Record<Cloth, BoltPaint> = {
  gold: { body: WHITE, keyline: POWDER },
  white: { body: GOLD, keyline: POWDER },
  powder: { body: GOLD, keyline: WHITE },
  navy: { body: WHITE, keyline: GOLD, gap: NAVY },
};

const HELMETS = {
  white: {
    shell: WHITE,
    facemask: GOLD,
    outline: '#A3ACB9',
    bolt: { body: GOLD, keyline: POWDER },
    ink: POWDER,
    numeral: POWDER,
  },
  navy: {
    shell: NAVY,
    facemask: NAVY,
    outline: '#30465F',
    bolt: { body: WHITE, keyline: GOLD, gap: NAVY },
    ink: NAVY,
    numeral: WHITE,
  },
};

const isCloth = (name: string): name is Cloth => Object.hasOwn(CLOTH, name);
const isHelmet = (name: string): name is keyof typeof HELMETS => Object.hasOwn(HELMETS, name);

export function chargersFlatKit(design: CatalogDesign, combination: Combination): FlatKit {
  const { jersey } = design;
  const { helmet, pants, socks = combination.pants } = combination;
  if (!isCloth(jersey) || !isCloth(pants) || !isCloth(socks) || !isHelmet(helmet)) {
    throw new Error(`No flat Chargers art for ${helmet}/${jersey}/${pants}/${socks}`);
  }
  const body = CLOTH[jersey];
  const leg = CLOTH[pants];
  const sock = CLOTH[socks];
  const { bolt, numeral, swoosh, lettering } = JERSEYS[jersey];
  const head = HELMETS[helmet];
  const sleeveNike = flatSwoosh(270, 458, 50, swoosh);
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
    pantsNike: combination.pantsNike === 'white' ? WHITE : POWDER,
    sideHipMarks: false,
    pantsStripe: chargersPantsBolt(PANTS_BOLT[pants]),
    socks: sock.fill,
    socksEdge: sock.edge,
    jerseyFront: chargersFrontBolts(bolt),
    chest: chargersChest(numeral),
    shoulderNumeral: '',
    shoulderSide: '',
    // The front draws its own bolts, so only the swoosh wraps round from the sleeve.
    sleeveFront: flatSwoosh(304, 458, 50, swoosh),
    sleeveArt: chargersSideBolt(bolt) + sleeveNike,
    jerseyPanel: '',
    collarInside: body.inside,
    collarBand: body.fill,
    collarLettering: chargersCollarLettering(...lettering),
    helmet: {
      shell: head.shell,
      facemask: head.facemask,
      outline: head.outline,
      bumper: chargersBumper(head.ink),
      rearBumper: '#F4F6FA',
      frontArt: chargersHelmetFront(head.bolt),
      sideArt: {
        left: chargersHelmetSide(head.bolt, head.numeral, 'left'),
        right: chargersHelmetSide(head.bolt, head.numeral, 'right'),
      },
    },
  };
}
