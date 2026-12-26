import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { BUCCANEERS_BLOCK_NUMBER_THREE, BUCCANEERS_NUMBER_THREE } from '../marks/numbers';
import {
  BUCCANEERS_PROFILE_BUMPER,
  BUCCANEERS_PROFILE_COLLAR,
  BUCCANEERS_PROFILE_LEG_STRIPE,
  BUCCANEERS_REGULAR_STRIPE_WIDTHS,
  BUCCANEERS_TWO_COLOR_STRIPE_WIDTHS,
} from '../marks/profile';
import { BUCCANEERS_SHIP, BUCCANEERS_SHIP_COLORS } from '../marks/ship';
import { BUCCANEERS_PALETTE } from '../parts';

const { red, pewter, orange, white, black, crimson, creamOrange } = BUCCANEERS_PALETTE;
type Jersey = 'red' | 'white' | 'pewter' | 'creamsicle';
type View = keyof typeof packersProfileTemplates;

function frontHelmet({ helmet }: Combination) {
  const cream = helmet === 'white';
  const shell = cream ? white : pewter;
  const shellHighlight = cream ? '#F8F8F8' : '#4C4742';
  const edge = cream ? '#B3BAC2' : '#1D1A17';
  const cage = cream ? creamOrange : black;
  const bumper = cream
    ? ''
    : `<path d="${BUCCANEERS_PROFILE_BUMPER}" transform="translate(264 88) scale(.78 .68)" fill="${red}" fill-rule="evenodd"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', shell)
      .replace('#EFDFB8', shellHighlight)
      .replace('#9F957F', edge)
      .replace('#AAA08B', edge)
      .replace('#445251', cream ? crimson : shellHighlight)
      .replace('#DAAF33', cream ? creamOrange : shellHighlight)
      .replace('#384645', edge)
      .replace('#353F3F', cage)
      .replace('#7D9492', cream ? '#E36F0C' : '#4C4742')
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

function pewterShipPaint(fill: string) {
  const channels = fill.match(/[0-9a-f]{2}/gi);
  return channels?.every((value) => Number.parseInt(value, 16) < 55) ? '#B61020' : fill;
}

function front(svg: string, jersey: Jersey) {
  return svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (/^buccaneers-pants.*-stripe-/.test(id)) return '';
      if (jersey === 'pewter' && id.includes('-sleeve-nike-')) {
        return path.replace(/fill="[^"]+"/, `fill="${red}"`);
      }
      if (id.includes('-ship-')) return '';
      if (!id.includes('-shoulder-number-')) return path;
      const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
      return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
    }
  );
}

function side(view: View, { pants, socks }: Combination, svg: string, jersey: Jersey) {
  const template = packersProfileTemplates[view];
  const mannequin = template.match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Buccaneers profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const cream = jersey === 'creamsicle';
  const rush = jersey === 'pewter';
  const body = cream ? creamOrange : BUCCANEERS_PALETTE[jersey];
  const pantsBody = pants === 'pewter' ? pewter : white;
  const sockColor = cream ? creamOrange : socks === 'pewter' ? pewter : black;
  const seam = cream ? '#D77416' : rush ? '#635D55' : body === white ? '#B4BEC9' : '#9E131B';
  const cuff = rush ? red : black;
  const number = jersey === 'white' ? red : white;
  const outline = cream ? crimson : rush ? red : black;
  const numberGlyph = cream ? BUCCANEERS_BLOCK_NUMBER_THREE : BUCCANEERS_NUMBER_THREE;
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const stripeColors = cream ? [crimson, creamOrange] : rush ? [red, white] : [black, orange, red];
  const widths =
    cream || rush ? BUCCANEERS_TWO_COLOR_STRIPE_WIDTHS : BUCCANEERS_REGULAR_STRIPE_WIDTHS;
  const pantsArt = stripeColors
    .map(
      (paint, i) =>
        `<path d="${BUCCANEERS_PROFILE_LEG_STRIPE}" stroke="${paint}" stroke-width="${widths[i]}"/>`
    )
    .join('');
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(338 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${cream ? crimson : red}"/>`;
  const socksArt = cream
    ? `<g clip-path="url(#sock-boundary)"><rect x="196" y="1355" width="190" height="29" fill="${crimson}"/><rect x="196" y="1362" width="190" height="15" fill="${white}"/><rect x="196" y="1421" width="190" height="20" fill="${white}"/></g>`
    : rush
      ? ''
      : `<rect x="196" y="1324" width="190" height="114" fill="${white}" clip-path="url(#sock-boundary)"/>`;
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockColor}"`)
    .replace('</g>\n    <g id="cleat"', `${socksArt}</g>\n    <g id="cleat"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('#B1A489', pants === 'pewter' ? '#635D55' : '#B4BEC9');
  const ship = BUCCANEERS_SHIP.paths
    .map(({ d, slot }) => {
      const fill = BUCCANEERS_SHIP_COLORS[slot as keyof typeof BUCCANEERS_SHIP_COLORS];
      return `<path d="${d}" fill="${rush ? pewterShipPaint(fill) : fill}"/>`;
    })
    .join('');
  const armArt = cream
    ? `<rect x="193" y="488" width="181" height="55" fill="${crimson}"/><rect x="193" y="500" width="181" height="30" fill="${white}"/>`
    : `<g transform="translate(239 461) scale(.111 .072)">${ship}</g><rect x="193" y="530" width="181" height="16" fill="${cuff}"/>`;
  // The throwback wears its numbers on the sleeve, so only the modern ones lie flat on the shoulder.
  const numberPlacement = cream
    ? 'translate(190 272) scale(.30 .22)'
    : shoulderNumberTransform(boundsOf(numberGlyph));
  const glyph = `<path d="${numberGlyph}" transform="${numberPlacement}"`;
  const inner = cream || rush ? '' : `${glyph} stroke="${outline}" stroke-width="18"/>`;
  const numeral = readableInProfile(
    view,
    `${inner}${glyph} fill="${number}" stroke="${cream || rush ? outline : orange}" stroke-width="8" paint-order="stroke"/>`
  );
  const sideHelmet = helmet[1].replace(
    /<path[^>]*data-layer-id="buccaneers-[^"]*crown-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${sideHelmet}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)"><g fill="none">${pantsArt}</g>${pantsNike}</g></g>` +
    colored(torso) +
    `<path d="${BUCCANEERS_PROFILE_COLLAR}" fill="none" stroke="${cream ? seam : cuff}" stroke-width="7"/></g>` +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${armArt}</g>` +
    numeral +
    packersProfileNike(jersey === 'white' || rush ? red : white, 441) +
    '</g></g></svg>'
  );
}

export function buccaneersViews(jersey: Jersey) {
  return {
    front: (svg: string) => front(svg, jersey),
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
