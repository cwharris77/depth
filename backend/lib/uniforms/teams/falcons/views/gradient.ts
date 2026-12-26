import {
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
import { FALCONS_DECAL } from '../marks/construction';
import { FALCONS_GRADIENT_BOTTOM, FALCONS_GRADIENT_TOP } from '../marks/gradient-2020';
import { FALCONS_2020_NUMBER_THREE } from '../marks/numbers';
import {
  FALCONS_FRONT_BUMPER_LETTERS,
  FALCONS_PROFILE_COLLAR,
  FALCONS_PROFILE_JERSEY_SEAM,
  FALCONS_PROFILE_PANTS_SEAM,
} from '../marks/profile';
import { FALCONS_PALETTE } from '../parts';

type View = keyof typeof packersProfileTemplates;
const { black, red, silver, white } = FALCONS_PALETTE;

function frontHelmet() {
  const bumper = `<path aria-label="ATL" transform="matrix(1 0 0 .78 0 16)" fill-rule="evenodd" d="${FALCONS_FRONT_BUMPER_LETTERS}" fill="${black}"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', black)
      .replace('#EFDFB8', black)
      .replace('#9F957F', silver)
      .replace('#AAA08B', black)
      .replace('#445251', black)
      .replace('#DAAF33', black)
      .replace('#384645', black)
      .replace('#353F3F', silver)
      .replace('#7D9492', white)
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

function sleeveArt() {
  const falcon = FALCONS_DECAL.layers
    .map((layer) => {
      const slot = layer.kind === 'fill' ? layer.fill : layer.stroke;
      return `<path d="${layer.d}" fill="${FALCONS_PALETTE[slot as keyof typeof FALCONS_PALETTE]}"/>`;
    })
    .join('');
  const placement = sleeveMarkTransform(boundsOf(FALCONS_DECAL.layers[0].d), 492, 82);
  return packersProfileNike(white, 430) + `<g transform="${placement}">${falcon}</g>`;
}

function front(svg: string) {
  const jerseyClip = svg.match(/<clipPath id="([^"]+-jersey)">/)?.[1];
  if (!jerseyClip) throw new Error('Missing Falcons front jersey geometry');
  // The numerals lie across the shoulder with their tops toward the neck.
  const number = (x: number, angle: number) =>
    `<path d="${FALCONS_2020_NUMBER_THREE}" transform="translate(${x} 412) scale(1 .55) rotate(${angle}) scale(.4) translate(-294 -617)" fill="${white}" stroke="${black}" stroke-width="10" paint-order="stroke"/>`;
  const shoulders = `<g clip-path="url(#${jerseyClip})">${number(125, 80)}${number(463, -80)}</g>`;
  const figure = svg
    .replace(
      /<path\b[^>]*data-layer-id="falcons-(?:pants-(?:stripe|backing)|side-stripe|sleeve)-[^"]+"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace('</svg>', shoulders + '</svg>');
  return wrapSleevesOntoFront(figure, sleeveArt);
}

function side(view: View, _combination: unknown, svg: string) {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Falcons profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const gradient = `<linearGradient id="falcons-profile-gradient" gradientUnits="userSpaceOnUse" x1="0" y1="${FALCONS_GRADIENT_TOP - 45}" x2="0" y2="${FALCONS_GRADIENT_BOTTOM - 45}"><stop stop-color="${red}"/><stop offset="1" stop-color="${black}"/></linearGradient>`;
  const legsArt = legs
    .replace('#445251', black)
    .replace('#EBDBB2', black)
    .replace('#B1A489', silver);
  const paintGradient = (part: string) =>
    part.replace('#445251', 'url(#falcons-profile-gradient)').replace('#63716B', '#7C2836');
  const torsoArt = paintGradient(torso);
  const sleevePanel = paintGradient(sleeve);
  const number = `<path d="${FALCONS_2020_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(FALCONS_2020_NUMBER_THREE))}" fill="${white}" stroke="${black}" stroke-width="5" paint-order="stroke"/>`;
  return (
    start.replace('</defs>', gradient + '</defs>') +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmet[1]}</g>` +
    legsArt +
    `<g clip-path="url(#leg-boundary)"><path d="${FALCONS_PROFILE_PANTS_SEAM}" fill="${red}"/></g></g>` +
    torsoArt +
    `<path d="${FALCONS_PROFILE_JERSEY_SEAM}" fill="${red}"/>` +
    `<path d="${FALCONS_PROFILE_COLLAR}" fill="none" stroke="#7C2836" stroke-width="4"/></g>` +
    sleevePanel +
    `<g clip-path="url(#sleeve-boundary)">${readableInProfile(view, number)}${sleeveArt()}</g>` +
    '</g></g></svg>'
  );
}

export const falconsGradientViews = { front, helmet: frontHelmet, side };
