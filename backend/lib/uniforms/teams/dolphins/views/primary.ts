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
import { DOLPHINS_NUMBER_THREE } from '../marks/numbers';
import {
  DOLPHINS_FRONT_CROWN,
  DOLPHINS_FRONT_CROWN_EDGE,
  DOLPHINS_FRONT_CROWN_GAP,
  DOLPHINS_PROFILE_COLLAR,
  DOLPHINS_PROFILE_PANTS_SEAM,
} from '../marks/profile';
import { DOLPHINS_SLEEVE_DOLPHIN } from '../marks/sleeves';
import { DOLPHINS_PALETTE } from '../parts';

type View = keyof typeof packersProfileTemplates;
const { orange, teal, white } = DOLPHINS_PALETTE;
const helmetOutline = '#B4BFCA';

function frontHelmet() {
  const stripe = `<path d="${DOLPHINS_FRONT_CROWN_GAP}" fill="${white}"/><path d="${DOLPHINS_FRONT_CROWN}" fill="${teal}"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', white)
      .replace('#EFDFB8', white)
      .replace('#9F957F', helmetOutline)
      .replace('#AAA08B', helmetOutline)
      .replace(
        `<path d="${DOLPHINS_FRONT_CROWN_EDGE}" fill="#445251"/>`,
        (edge) => edge.replace('#445251', orange) + stripe
      )
      .replace(`<path d="${DOLPHINS_FRONT_CROWN}" fill="#DAAF33"/>`, '')
      .replace('#384645', helmetOutline)
      .replace('#353F3F', white)
      .replace('#7D9492', helmetOutline)
  );
}

function sleeveArt() {
  const dolphin = DOLPHINS_SLEEVE_DOLPHIN.paths
    .map(
      ({ d, slot }) =>
        `<path d="${d}" fill="${DOLPHINS_PALETTE[slot as keyof typeof DOLPHINS_PALETTE]}"/>`
    )
    .join('');
  const placement = sleeveMarkTransform(DOLPHINS_SLEEVE_DOLPHIN.box, 492, 84);
  return packersProfileNike(orange, 432) + `<g transform="${placement}">${dolphin}</g>`;
}

function front(svg: string) {
  const figure = svg
    .replace(
      /<path\b[^>]*data-layer-id="dolphins-(?:home-nike|modern-sleeve)-[^"]+"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace(
      /<path\b[^>]*data-layer-id="dolphins-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace(
      /<path\b[^>]*data-layer-id="[^"]+-shoulder-number-[^"]+"[^>]*>(?:<\/path>)?/g,
      (path) => {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .55 0 179)">${path.replace(clip, '')}</g></g>`;
      }
    );
  return wrapSleevesOntoFront(figure, sleeveArt);
}

function side(view: View, _combination: unknown, svg: string) {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Dolphins profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const helmetArt = helmet[1].replace(
    /<path\b[^>]*data-layer-id="dolphins-crown-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
  const jerseyPaint = (part: string) =>
    part.replaceAll('#445251', teal).replaceAll('#63716B', '#227D81');
  const legShapes = legs
    .replace('#445251', teal)
    .replace('#EBDBB2', white)
    .replace('#B1A489', helmetOutline);
  const stripe = (color: string, width: number) =>
    `<path d="${DOLPHINS_PROFILE_PANTS_SEAM}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
  const numeral = `<path d="${DOLPHINS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(DOLPHINS_NUMBER_THREE))}" fill="${white}" stroke="${orange}" stroke-width="5" paint-order="stroke"/>`;
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${stripe(orange, 48)}${stripe(teal, 34)}</g></g>` +
    jerseyPaint(torso) +
    `<path d="${DOLPHINS_PROFILE_COLLAR}" fill="none" stroke="#227D81" stroke-width="5"/></g>` +
    jerseyPaint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${readableInProfile(view, numeral)}${sleeveArt()}</g>` +
    '</g></g></svg>'
  );
}

export const dolphinsHomeViews = { front, helmet: frontHelmet, side };
