import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { BILLS_HELMET_DECAL_BUFFALO_PATH, BILLS_HELMET_DECAL_STRIPE_PATH } from '../marks/decal';
import { BILLS_NUMBER_THREE } from '../marks/numbers';
import {
  BILLS_ICE_LOGO_FACETS,
  BILLS_ICE_SLEEVE_PANEL,
  BILLS_ICE_TEXTURE,
  BILLS_NICKEL_PANTS_STRIPES,
  BILLS_NICKEL_SLEEVE_BANDS,
  BILLS_PANTS_STRIPE,
  BILLS_PROFILE_COLLAR,
  BILLS_PROFILE_COLLAR_TRIM,
  BILLS_REGULAR_SLEEVE_BANDS,
} from '../marks/profile';
import { BILLS_PALETTE } from '../parts';

const { navy: royal, red, white, nickel, nickelDark, iceSilver, iceSilverLight } = BILLS_PALETTE;
type Jersey = 'blue' | 'white' | 'cold-front' | 'nickel-city';
type View = keyof typeof packersProfileTemplates;

function buffalo(fill: string, stripe: string, edge: string, transform: string) {
  return (
    `<g transform="${transform}"><path d="${BILLS_HELMET_DECAL_BUFFALO_PATH}" fill="${fill}" stroke="${edge}" stroke-width="12"/>` +
    `<path d="${BILLS_HELMET_DECAL_STRIPE_PATH}" fill="${stripe}" stroke="${edge}" stroke-width="6"/></g>`
  );
}

function frontHelmet({ helmet }: Combination) {
  const charge = helmet === 'charge';
  const ice = helmet === 'ice';
  const shell = charge ? royal : white;
  const outline = charge ? '#072757' : '#ADB5C0';
  const cage = charge ? royal : '#E3E8EF';
  const frontMark = buffalo(
    ice ? iceSilver : royal,
    ice ? iceSilverLight : red,
    ice ? royal : white,
    'translate(259 82) scale(.055 .039)'
  );
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', shell)
      .replaceAll('#EFDFB8', shell)
      .replaceAll('#9F957F', outline)
      .replaceAll('#AAA08B', outline)
      .replace('#445251', charge ? shell : ice ? '#BEC9D6' : royal)
      .replace('#DAAF33', charge ? shell : ice ? '#E5EBF2' : red)
      .replace('#384645', outline)
      .replace('#353F3F', cage)
      .replace('#7D9492', charge ? '#2856A2' : '#A8B1BD')
      .replace('<g fill="#D1D6DE"', frontMark + '<g fill="#D1D6DE"')
  );
}

function front(svg: string) {
  return svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (/^bills-pants-.+-stripe-/.test(id)) return '';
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
  if (!mannequin || !helmet) throw new Error('Missing Bills profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const sideHelmet = helmet[1].replace(
    /<path[^>]*data-layer-id="bills-helmet-crown-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
  const cold = jersey === 'cold-front';
  const gray = jersey === 'nickel-city';
  const regular = !cold && !gray;
  const bluePants = pants === 'blue';
  const body = jersey === 'blue' ? royal : gray ? nickel : white;
  const pantsBody = bluePants ? royal : gray ? nickel : white;
  const seam = body === royal ? '#315BA3' : gray ? nickelDark : '#B5BFCB';
  const number = cold ? BILLS_PALETTE.rivalriesNumber : jersey === 'blue' ? white : royal;
  const numberBorder = cold ? royal : red;
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(338 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${bluePants || gray ? white : royal}"/>`;
  const panel = regular
    ? `<path d="${BILLS_PANTS_STRIPE}" stroke="${bluePants ? white : royal}" stroke-width="46"/><path d="${BILLS_PANTS_STRIPE}" stroke="${red}" stroke-width="26"/>`
    : cold
      ? `<path d="${BILLS_PANTS_STRIPE}" stroke="url(#bills-ice)" stroke-width="62"/>`
      : BILLS_NICKEL_PANTS_STRIPES.map(
          (d) => `<path d="${d}" stroke="${nickelDark}" stroke-width="8"/>`
        ).join('');
  const hipBuffalo =
    bluePants || gray ? buffalo(royal, red, white, 'translate(222 775) scale(.15 .15)') : '';
  const bands = (gray ? BILLS_NICKEL_SLEEVE_BANDS : BILLS_REGULAR_SLEEVE_BANDS)
    .map((d) => {
      return gray
        ? `<path d="${d}" stroke="${nickelDark}" stroke-width="11"/>`
        : `<path d="${d}" stroke="${red}" stroke-width="27"/><path d="${d}" stroke="${number}" stroke-width="15"/>`;
    })
    .join('');
  const sleeveArt = cold
    ? `<path d="${BILLS_ICE_SLEEVE_PANEL}" fill="url(#bills-ice)"/>` +
      buffalo(iceSilver, iceSilverLight, royal, 'translate(146 426) scale(.345 .27)') +
      `<g transform="translate(146 426) scale(.345 .27)"><path d="${BILLS_ICE_LOGO_FACETS}" fill="#D6D8DA"/></g>`
    : bands;
  const numberPath = `<path d="${BILLS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(BILLS_NUMBER_THREE))}"`;
  const outerNumberBorder = gray ? `${numberPath} stroke="${red}" stroke-width="18"/>` : '';
  const numberArt = `${numberPath} fill="${number}" stroke="${gray ? white : numberBorder}" stroke-width="8" paint-order="stroke"/>`;
  const numeral = readableInProfile(view, outerNumberBorder + numberArt);
  const collar = jersey === 'blue' || cold ? white : royal;
  const collarTrim = regular
    ? `<path d="${BILLS_PROFILE_COLLAR_TRIM}" fill="none" stroke="${red}" stroke-width="3"/>`
    : '';
  const legShapes = legs
    .replace('fill="#445251"', `fill="${socks === 'white' ? white : royal}"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('#B1A489', bluePants ? '#315BA3' : gray ? nickelDark : '#B5BFCB');

  return (
    start +
    (cold ? BILLS_ICE_TEXTURE : '') +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${sideHelmet}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)"><g fill="none">${panel}</g>${hipBuffalo}${pantsNike}</g></g>` +
    colored(torso) +
    `<path d="${BILLS_PROFILE_COLLAR}" fill="none" stroke="${collar}" stroke-width="10"/>${collarTrim}</g>` +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)" fill="none">${sleeveArt}</g>` +
    numeral +
    packersProfileNike(body === white ? royal : white, 433) +
    '</g></g></svg>'
  );
}

export function billsViews(jersey: Jersey) {
  return {
    front,
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
