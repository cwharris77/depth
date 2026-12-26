import {
  bumperLetteringTransform,
  readableInProfile,
  sleeveMarkTransform,
  wrapSleevesOntoFront,
  type ProfileView,
} from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { GIANTS_NUMBER_THREE } from '../marks/numbers';
import {
  GIANTS_PROFILE_COLLAR,
  GIANTS_PROFILE_CUFF,
  GIANTS_PROFILE_PANTS_SEAM,
} from '../marks/profile';
import { GIANTS_WORDMARK_LETTERS_PATH } from '../marks/wordmark';
import { GIANTS_PALETTE } from '../parts';

type View = keyof typeof packersProfileTemplates;
const { royal, white, red, cageGrey } = GIANTS_PALETTE;
const wordmarkBox = boundsOf(GIANTS_WORDMARK_LETTERS_PATH);
const [wordmarkLeft, , wordmarkRight] = wordmarkBox;

function frontHelmet() {
  const bumper = `<path d="${GIANTS_WORDMARK_LETTERS_PATH}" transform="${bumperLetteringTransform(wordmarkBox)}" fill="${royal}" fill-rule="evenodd"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', royal)
      .replace('#EFDFB8', royal)
      .replace('#9F957F', royal)
      .replace('#AAA08B', royal)
      .replace('fill="#445251"', `fill="${red}"`)
      .replace(/<path d="[^"]+" fill="#DAAF33"\/>/, '')
      .replace('#384645', royal)
      .replace('#353F3F', white)
      .replace('#7D9492', cageGrey)
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

const stripe = (path: string, color: string, width: number) =>
  `<path d="${path}" fill="none" stroke="${color}" stroke-width="${width}"/>`;

function sleeveArt(view: ProfileView) {
  const placement = sleeveMarkTransform(boundsOf(GIANTS_NUMBER_THREE), 454, 76);
  const numeral = `<path d="${GIANTS_NUMBER_THREE}" transform="${placement}" fill="${white}" stroke="${red}" stroke-width="20" paint-order="stroke"/>`;
  return (
    stripe(GIANTS_PROFILE_CUFF, red, 48) +
    stripe(GIANTS_PROFILE_CUFF, white, 16) +
    readableInProfile(view, numeral) +
    packersProfileNike(white, 398)
  );
}

function front(svg: string) {
  const figure = svg
    .replace(
      /<path\b[^>]*data-layer-id="giants-(?:jersey-throwback-sleeve-(?:number|nike)|cuff-stripe)-[^"]+"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace(/<path\b[^>]*data-layer-id="giants-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g, '')
    .replace(
      '</defs>',
      '<clipPath id="giants-front-lower-sock"><rect y="1373" width="588" height="95"/></clipPath></defs>'
    )
    .replace(
      /<path d="M(?:118|360),1197[^>]+><\/path>/g,
      (path) =>
        path +
        `<g clip-path="url(#giants-front-lower-sock)">${path.replace(`fill="${royal}"`, `fill="${white}"`)}</g>`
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
  if (!mannequin || !helmet) throw new Error('Missing Giants profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const wordmarkMirror = wordmarkLeft + wordmarkRight;
  const helmetArt = helmet[1]
    .replace(
      /<path\b[^>]*data-layer-id="giants-wordmark-helmet-crown-stripe[^"]*"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace(
      /<path\b[^>]*data-layer-id="giants-decal-wordmark-[^"]+"[^>]*>(?:<\/path>)?/g,
      (path) =>
        view === 'left'
          ? `<g transform="translate(${wordmarkMirror} 0) scale(-1 1)">${path}</g>`
          : path
    );
  const jerseyPaint = (part: string) =>
    part.replaceAll('#445251', royal).replaceAll('#63716B', '#3D5288');
  const lowerSock = `<rect x="190" y="1328" width="230" height="110" fill="${white}" clip-path="url(#sock-boundary)"/>`;
  const legShapes = legs
    .replace('#445251', royal)
    .replace('</g>', lowerSock + '</g>')
    .replace('#EBDBB2', white)
    .replace('#B1A489', cageGrey);
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${stripe(GIANTS_PROFILE_PANTS_SEAM, royal, 38)}${stripe(GIANTS_PROFILE_PANTS_SEAM, red, 13)}</g></g>` +
    jerseyPaint(torso) +
    stripe(GIANTS_PROFILE_COLLAR, red, 13) +
    stripe(GIANTS_PROFILE_COLLAR, white, 5) +
    '</g>' +
    jerseyPaint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${sleeveArt(view)}</g>` +
    '</g></g></svg>'
  );
}

export const giantsLegacyViews = { front, helmet: frontHelmet, side };
