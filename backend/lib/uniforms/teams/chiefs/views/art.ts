import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { CHIEFS_NUMBER_THREE } from '../marks/numbers';
import {
  CHIEFS_HUNT_PATCH,
  CHIEFS_PROFILE_COLLAR,
  CHIEFS_PROFILE_PANTS_STRIPE,
  CHIEFS_PROFILE_SLEEVE_STRIPE,
  CHIEFS_PROFILE_SOCK_STRIPE,
} from '../marks/profile';
import { CHIEFS_PALETTE } from '../parts';

const { red, white, gold } = CHIEFS_PALETTE;
type View = keyof typeof packersProfileTemplates;

function frontHelmet() {
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', red)
      .replace('#EFDFB8', '#D71835')
      .replace('#445251', '#D71835')
      .replace('#DAAF33', '#D71835')
      .replace('#9F957F', '#A70E28')
      .replace('#AAA08B', '#A70E28')
      .replace('#384645', '#AE142D')
      .replace('#353F3F', '#ECEDF0')
      .replace('#7D9492', '#BCC3CB')
  );
}

function front(svg: string) {
  return svg
    .replace(/<path\b[^>]*data-layer-id="chiefs-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g, '')
    .replace(
      /<path\b[^>]*data-layer-id="[^"]+-shoulder-number-[^"]+"[^>]*>(?:<\/path>)?/g,
      (path) => {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .55 0 179)">${path.replace(clip, '')}</g></g>`;
      }
    )
    .replace('</svg>', `<g transform="translate(366 461)">${CHIEFS_HUNT_PATCH}</g></svg>`);
}

function stripe(d: string, outer: string, outerWidth: number, middleWidth: number) {
  return `<path d="${d}" fill="none" stroke="${outer}" stroke-width="${outerWidth}"/><path d="${d}" fill="none" stroke="${gold}" stroke-width="${middleWidth}"/>`;
}

function side(view: View, { pants, socks }: Combination, svg: string, jersey: 'red' | 'white') {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Chiefs profile geometry');

  const [, start, legs, torso, sleeve] = mannequin;
  const helmetArt =
    view === 'left'
      ? helmet[1].replace(
          /<path[^>]*data-layer-id="chiefs-decal-letter-[^"]+"[^>]*>(?:<\/path>)?/g,
          (path) => `<g transform="translate(809 0) scale(-1 1)">${path}</g>`
        )
      : helmet[1];
  const redPants = pants === 'red';
  const redSocks = socks === 'red';
  const redJersey = jersey === 'red';
  const body = redJersey ? red : white;
  const seam = redJersey ? '#B51E33' : '#B4BFCA';
  const contrast = redJersey ? white : red;
  const jerseyPaint = (part: string) =>
    part.replaceAll('#445251', body).replaceAll('#63716B', seam);

  const sockBands = stripe(CHIEFS_PROFILE_SOCK_STRIPE, redSocks ? white : red, 34, 15);
  const legShapes = legs
    .replace('fill="#445251"', `fill="${redSocks ? red : white}"`)
    .replace('</g>', `<g clip-path="url(#sock-boundary)">${sockBands}</g></g>`)
    .replace('fill="#EBDBB2"', `fill="${redPants ? red : white}"`)
    .replace('#B1A489', redPants ? '#B51E33' : '#B4BFCA');

  const pantsSide = redPants
    ? `<path d="${CHIEFS_PROFILE_PANTS_STRIPE}" stroke="${white}" stroke-width="48"/>`
    : '';
  const pantsBands = pantsSide + stripe(CHIEFS_PROFILE_PANTS_STRIPE, red, redPants ? 31 : 38, 12);
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 30 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(333 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${redPants ? white : red}"/>`;
  const sleeveBands = stripe(CHIEFS_PROFILE_SLEEVE_STRIPE, contrast, 49, 15);
  const number = `<path d="${CHIEFS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(CHIEFS_NUMBER_THREE))}" fill="${contrast}" stroke="${gold}" stroke-width="8" paint-order="stroke"/>`;
  const shoulderNumber = readableInProfile(view, number);
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsBands}${pantsNike}</g></g>` +
    jerseyPaint(torso) +
    `<path d="${CHIEFS_PROFILE_COLLAR}" fill="none" stroke="${seam}" stroke-width="5"/></g>` +
    jerseyPaint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${sleeveBands}${shoulderNumber}</g>` +
    packersProfileNike(contrast, 428) +
    '</g></g></svg>'
  );
}

export function chiefsViews(jersey: 'red' | 'white') {
  return {
    front,
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
