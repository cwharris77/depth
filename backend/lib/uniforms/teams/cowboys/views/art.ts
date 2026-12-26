import {
  bumperLetteringTransform,
  readableInProfile,
  shoulderNumberTransform,
  sleeveMarkTransform,
  wrapSleevesOntoFront,
} from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { COWBOYS_CHEST_WORDMARK, COWBOYS_SLEEVE_STAR } from '../marks/construction';
import { COWBOYS_NUMBER_THREE } from '../marks/numbers';
import {
  COWBOYS_NAVY_SLEEVE_BAND,
  COWBOYS_NAVY_SLEEVE_BAND_Y,
  COWBOYS_NAVY_SLEEVE_SPAN,
  COWBOYS_NAVY_SLEEVE_STAR,
  COWBOYS_PROFILE_COLLAR,
  COWBOYS_PROFILE_PANTS_STRIPE,
  COWBOYS_SLEEVE_SWOOSH_Y,
  COWBOYS_WHITE_SLEEVE_BAND_Y,
  COWBOYS_WHITE_SLEEVE_SPAN,
  cowboysSleeveBand,
} from '../marks/profile';
import { COWBOYS_PALETTE } from '../parts';

const { deepNavy, helmetSilver, navy, pantsSilverBlue, silver, steelGrey, white } = COWBOYS_PALETTE;
type View = keyof typeof packersProfileTemplates;

function frontHelmet() {
  const wordmark = COWBOYS_CHEST_WORDMARK.layers.find(
    (layer) => layer.id === 'cowboys-chest-wordmark'
  );
  if (!wordmark) throw new Error('Missing Cowboys bumper lettering');
  const bumper = `<path d="${wordmark.d}" transform="${bumperLetteringTransform(boundsOf(wordmark.d))}" fill="${deepNavy}"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', helmetSilver)
      .replace('#EFDFB8', helmetSilver)
      .replace('#9F957F', silver)
      .replace('#AAA08B', silver)
      .replace('#445251', deepNavy)
      .replace('#DAAF33', white)
      .replace('#384645', silver)
      .replace('#353F3F', steelGrey)
      .replace('#7D9492', helmetSilver)
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

function sleeveArt(away: boolean) {
  if (away) {
    const band = (y: number) => cowboysSleeveBand(...COWBOYS_WHITE_SLEEVE_SPAN, y);
    const bands = COWBOYS_WHITE_SLEEVE_BAND_Y.map(
      (y) => stripe(band(y), deepNavy, 34) + stripe(band(y), navy, 28)
    ).join('');
    return bands + packersProfileNike(navy, COWBOYS_SLEEVE_SWOOSH_Y);
  }
  const navyBand = cowboysSleeveBand(...COWBOYS_NAVY_SLEEVE_SPAN, COWBOYS_NAVY_SLEEVE_BAND_Y);
  const [edge] = COWBOYS_SLEEVE_STAR.paths;
  const placement = sleeveMarkTransform(
    boundsOf(edge.d),
    COWBOYS_NAVY_SLEEVE_STAR.centerY,
    COWBOYS_NAVY_SLEEVE_STAR.height
  );
  const star = COWBOYS_SLEEVE_STAR.paths
    .map(({ d, slot }) => `<path d="${d}" fill="${slot === 'keyline' ? white : deepNavy}"/>`)
    .join('');
  return (
    stripe(navyBand, white, COWBOYS_NAVY_SLEEVE_BAND.total) +
    stripe(navyBand, silver, COWBOYS_NAVY_SLEEVE_BAND.silver) +
    `<g transform="${placement}">${star}</g>` +
    packersProfileNike(white, COWBOYS_SLEEVE_SWOOSH_Y)
  );
}

function front(svg: string, away: boolean) {
  const figure = svg
    .replace(/<path\b[^>]*data-layer-id="[^"]+-sleeve-nike-[^"]+"[^>]*>(?:<\/path>)?/g, '')
    .replace(/<path\b[^>]*data-layer-id="cowboys-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g, '')
    .replace(
      /<path\b[^>]*data-layer-id="[^"]+-shoulder-number-[^"]+"[^>]*>(?:<\/path>)?/g,
      (path) => {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .55 0 179)">${path.replace(clip, '')}</g></g>`;
      }
    )
    .replace(
      /<path\b[^>]*data-layer-id="[^"]*(?:cowboys-[^"]*-stripe-|sleeve-star-)[^"]*"[^>]*>(?:<\/path>)?/g,
      ''
    );
  const wrapped = wrapSleevesOntoFront(figure, () => sleeveArt(away));
  if (away) return wrapped;
  return wrapped
    .replace(
      '</defs>',
      '<clipPath id="cowboys-front-upper-sock"><rect width="588" height="1370"/></clipPath></defs>'
    )
    .replace(
      /<path d="M(?:118|360),1197[^>]+><\/path>/g,
      (path) =>
        path +
        `<g clip-path="url(#cowboys-front-upper-sock)">${path.replace(`fill="${white}"`, `fill="${deepNavy}"`)}</g>`
    );
}

function stripe(path: string, color: string, width: number) {
  return `<path d="${path}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
}

function side(view: View, svg: string, away: boolean) {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Cowboys profile geometry');

  const [, start, legs, torso, sleeve] = mannequin;
  const helmetArt = helmet[1].replace(
    /<path\b[^>]*data-layer-id="cowboys-crown-stripe[^"]*"[^>]*>(?:<\/path>)?/g,
    ''
  );
  const body = away ? white : deepNavy;
  const contrast = away ? navy : white;
  const seam = away ? helmetSilver : navy;
  const jerseyPaint = (part: string) =>
    part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const lowerSock = away
    ? ''
    : `<rect x="190" y="1325" width="230" height="113" fill="${white}" clip-path="url(#sock-boundary)"/>`;
  const legShapes = legs
    .replace('fill="#445251"', `fill="${away ? navy : deepNavy}"`)
    .replace('</g>', lowerSock + '</g>')
    .replace('fill="#EBDBB2"', `fill="${away ? pantsSilverBlue : white}"`)
    .replace('#B1A489', helmetSilver);

  const pantsBands =
    stripe(COWBOYS_PROFILE_PANTS_STRIPE, away ? navy : deepNavy, 42) +
    stripe(COWBOYS_PROFILE_PANTS_STRIPE, white, 19);
  const numeral = `<path d="${COWBOYS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(COWBOYS_NUMBER_THREE))}" fill="${contrast}"/>`;
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsBands}</g></g>` +
    jerseyPaint(torso) +
    stripe(COWBOYS_PROFILE_COLLAR, away ? helmetSilver : silver, away ? 4 : 10) +
    '</g>' +
    jerseyPaint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${sleeveArt(away)}${readableInProfile(view, numeral)}</g>` +
    '</g></g></svg>'
  );
}

export function cowboysViews(away: boolean) {
  return {
    front: (svg: string) => front(svg, away),
    helmet: frontHelmet,
    side: (view: View, _combination: unknown, svg: string) => side(view, svg, away),
  };
}
