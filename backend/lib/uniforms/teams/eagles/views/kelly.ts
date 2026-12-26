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
import { EAGLES_BLOCK_NUMBER_THREE } from '../marks/numbers';
import {
  EAGLES_FRONT_HELMET_SHELL,
  EAGLES_FRONT_WING,
  EAGLES_PROFILE_COLLAR,
  EAGLES_PROFILE_PANTS_SEAM,
  EAGLES_PROFILE_SOCK_HOOPS,
} from '../marks/profile';
import { EAGLES_CLASSIC_MARK, EAGLES_CLASSIC_PALETTE } from '../marks/classic';
import { EAGLES_PALETTE } from '../parts';

type View = keyof typeof packersProfileTemplates;
const { kelly, silver, white, black } = EAGLES_PALETTE;

function frontHelmet() {
  const wing = `<path d="${EAGLES_FRONT_WING}" fill="${silver}" stroke="${white}" stroke-width="5"/>`;
  const wings = `<clipPath id="eagles-front-shell"><path d="${EAGLES_FRONT_HELMET_SHELL}"/></clipPath><g clip-path="url(#eagles-front-shell)">${wing}<g transform="translate(560 0) scale(-1 1)">${wing}</g></g>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', kelly)
      .replace('#EFDFB8', kelly)
      .replace('#9F957F', kelly)
      .replace('#AAA08B', kelly)
      .replace('#445251', kelly)
      .replace('#DAAF33', kelly)
      .replace('#384645', kelly)
      .replace('#353F3F', silver)
      .replace('#7D9492', white)
      .replace('fill="#F6F7F8" stroke="#BFC5CD"', `fill="${kelly}" stroke="#305C4C"`)
      .replace('<path d="M166 130', (visor) => wings + visor)
  );
}

function sleeveArt() {
  const eagle = EAGLES_CLASSIC_MARK.paths
    .map(({ d, slot }) => `<path d="${d}" fill="${EAGLES_CLASSIC_PALETTE[slot]}"/>`)
    .join('');
  // The source mark faces the wearer's back in template space; the worn eagle flies to the chest.
  const placement = sleeveMarkTransform(EAGLES_CLASSIC_MARK.box, 494, 80, 'flipped');
  return packersProfileNike(white, 430) + `<g transform="${placement}">${eagle}</g>`;
}

function front(svg: string) {
  const figure = svg
    .replace(
      /<path\b[^>]*data-layer-id="[^"]+-sleeve-(?:nike|classic)-[^"]+"[^>]*>(?:<\/path>)?/g,
      ''
    )
    .replace(/<path\b[^>]*data-layer-id="eagles-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g, '')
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
  if (!mannequin || !helmet) throw new Error('Missing Eagles profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const helmetArt = helmet[1];
  const jerseyPaint = (part: string) =>
    part.replaceAll('#445251', kelly).replaceAll('#63716B', '#305C4C');
  const sockHoops = `<g clip-path="url(#sock-boundary)" fill="none"><path d="${EAGLES_PROFILE_SOCK_HOOPS}" stroke="${black}" stroke-width="12"/><path d="${EAGLES_PROFILE_SOCK_HOOPS}" stroke="${kelly}" stroke-width="8"/></g>`;
  const legShapes = legs
    .replace('#445251', white)
    .replace('</g>', sockHoops + '</g>')
    .replace('#EBDBB2', silver)
    .replace('#B1A489', white);
  const stripe = (color: string, width: number) =>
    `<path d="${EAGLES_PROFILE_PANTS_SEAM}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
  const numeral = `<path d="${EAGLES_BLOCK_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(EAGLES_BLOCK_NUMBER_THREE))}" fill="${white}" stroke="${black}" stroke-width="5" paint-order="stroke"/>`;
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${stripe(kelly, 56)}${stripe(black, 21)}${stripe(white, 14)}</g></g>` +
    jerseyPaint(torso) +
    `<path d="${EAGLES_PROFILE_COLLAR}" fill="none" stroke="#305C4C" stroke-width="5"/></g>` +
    jerseyPaint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${readableInProfile(view, numeral)}${sleeveArt()}</g>` +
    '</g></g></svg>'
  );
}

export const eaglesKellyViews = { front, helmet: frontHelmet, side };
