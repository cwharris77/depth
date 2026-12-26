import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { CARDINALS_RIVALRIES_JERSEY_ART } from '../marks/jersey-art';
import { CARDINALS_NUMBER_THREE } from '../marks/numbers';
import {
  CARDINALS_PROFILE_COLLAR,
  CARDINALS_PROFILE_COPPER_EDGE,
  CARDINALS_PROFILE_SLEEVE_BAND,
  CARDINALS_PROFILE_SLEEVE_RAILS,
  CARDINALS_PROFILE_STRIPE,
  CARDINALS_PROFILE_STRIPE_RAILS,
  CARDINALS_PROFILE_WORDMARK,
} from '../marks/profile';
import { CARDINALS_JERSEY_SPECKLES, CARDINALS_PANTS_SPECKLES } from '../marks/speckles';
import { CARDINALS_PALETTE } from '../parts';

const { red, black, white, cream, rivalRed, rivalOrange, silver, speckle, numberKeyline } =
  CARDINALS_PALETTE;
type Jersey = 'red' | 'white' | 'black' | 'rivalries';
type View = keyof typeof packersProfileTemplates;

function frontHelmet({ helmet }: Combination) {
  const rival = helmet === 'cream';
  const dark = helmet === 'black';
  const shell = rival ? cream : dark ? black : white;
  const shellHighlight = dark ? '#1E2024' : shell;
  const shellEdge = dark ? '#373A3E' : '#AAB3BE';
  const cage = rival ? rivalRed : dark ? black : '#BAC1C8';
  const wordmark = CARDINALS_RIVALRIES_JERSEY_ART.layers.find(({ id }) =>
    id.endsWith('chest-arizona')
  );
  if (rival && !wordmark) throw new Error('Missing Cardinals helmet bumper wordmark');
  const bumper =
    rival && wordmark
      ? `<path d="${wordmark.d}" transform="translate(195 -187) scale(.29 .55)" fill="${rivalRed}"/>`
      : '';
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', shell)
      .replace('#EFDFB8', shellHighlight)
      .replace('#9F957F', shellEdge)
      .replace('#AAA08B', shellEdge)
      .replace('#445251', shellHighlight)
      .replace('#DAAF33', shellHighlight)
      .replace('#384645', shellEdge)
      .replace('#353F3F', cage)
      .replace('#7D9492', dark ? '#51545A' : rival ? '#8C252E' : '#919AA4')
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

function front(svg: string) {
  return svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (/^cardinals-pants.*-stripe-/.test(id)) return '';
      if (!id.includes('shoulder-number-')) return path;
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
  const jerseyBoundary = mannequin?.[3].match(/<path d="([^"]+)"/)?.[1];
  if (!mannequin || !helmet || !jerseyBoundary)
    throw new Error('Missing Cardinals profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const rival = jersey === 'rivalries';
  const home = jersey === 'red';
  const body = rival ? cream : CARDINALS_PALETTE[jersey];
  const pantsBody = CARDINALS_PALETTE[pants as 'red' | 'black' | 'white' | 'cream'];
  const sockColor =
    socks === 'rivalries' ? rivalRed : CARDINALS_PALETTE[socks as 'red' | 'black' | 'white'];
  const seam = rival ? '#D2C4AC' : home ? '#791521' : body === black ? '#33343A' : '#B8C0CA';
  const mark = home ? white : rival ? rivalRed : body === black ? silver : red;
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(338 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${mark}"/>`;
  const pantsArt = home
    ? ''
    : rival
      ? `<path d="${CARDINALS_PROFILE_STRIPE}" stroke="${rivalRed}" stroke-width="44"/><path d="${CARDINALS_PROFILE_COPPER_EDGE}" stroke="${rivalOrange}" stroke-width="8"/>`
      : `<path d="${CARDINALS_PROFILE_STRIPE}" stroke="${body === white ? '#D4D8DB' : white}" stroke-width="26"/>` +
        CARDINALS_PROFILE_STRIPE_RAILS.map(
          (d) => `<path d="${d}" stroke="${red}" stroke-width="9"/>`
        ).join('');
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockColor}"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('#B1A489', seam);
  const patch = CARDINALS_RIVALRIES_JERSEY_ART.layers
    .filter(({ id }) => /patch-.+-left$/.test(id))
    .map((layer) =>
      layer.kind === 'fill'
        ? `<path d="${layer.d}" fill="${CARDINALS_PALETTE[layer.fill as keyof typeof CARDINALS_PALETTE]}"/>`
        : ''
    )
    .join('');
  if (!patch) throw new Error('Missing Cardinals sleeve marks');
  const numberTransform = view === 'left' ? 'translate(554 0) scale(-1 1)' : '';
  const armArt = home
    ? readableInProfile(
        view,
        `<path d="${CARDINALS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(CARDINALS_NUMBER_THREE))}" fill="${white}" stroke="${silver}" stroke-width="8" paint-order="stroke"/>`
      )
    : rival
      ? `<g transform="${numberTransform}"><g transform="translate(214 -74) scale(1.7 1.12)">${patch}</g></g>`
      : `<path d="${CARDINALS_PROFILE_SLEEVE_BAND}" fill="none" stroke="${silver}" stroke-width="30"/>` +
        CARDINALS_PROFILE_SLEEVE_RAILS.map(
          (d) => `<path d="${d}" fill="none" stroke="${red}" stroke-width="9"/>`
        ).join('') +
        `<g transform="${numberTransform}"><path d="${CARDINALS_PROFILE_WORDMARK}" transform="translate(222 493) skewX(-9) scale(1.29 1.2)" fill-rule="evenodd" fill="${numberKeyline}"/></g>`;
  const jerseyTexture = rival
    ? `<path d="${CARDINALS_JERSEY_SPECKLES}" transform="translate(0 -42)" fill="${speckle}" opacity=".67"/>`
    : '';
  const pantsTexture = rival
    ? `<path d="${CARDINALS_PANTS_SPECKLES.layers[0].d}" transform="translate(0 -45)" fill="${speckle}" opacity=".67"/>`
    : '';
  const jerseyClip = rival
    ? `<defs><clipPath id="cardinals-jersey"><path d="${jerseyBoundary}"/></clipPath></defs>`
    : '';
  return (
    start +
    jerseyClip +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmet[1]}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsTexture}<g fill="none">${pantsArt}</g>${pantsNike}</g></g>` +
    colored(torso) +
    (rival ? `<g clip-path="url(#cardinals-jersey)">${jerseyTexture}</g>` : '') +
    `<path d="${CARDINALS_PROFILE_COLLAR}" fill="none" stroke="${seam}" stroke-width="5"/></g>` +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${jerseyTexture}${armArt}</g>` +
    packersProfileNike(mark, 439) +
    '</g></g></svg>'
  );
}

export function cardinalsViews(jersey: Jersey) {
  return {
    front,
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
