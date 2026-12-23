import type { Combination } from '../../core/catalog';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { COLTS_NUMBER_THREE } from '../marks/numbers';
import { COLTS_DECAL_HORSESHOE_NAVY_PATH, COLTS_DECAL_HORSESHOE_WHITE_PATH } from '../marks/paths';
import {
  COLTS_FRONT_NARROW_CROWN,
  COLTS_FRONT_WIDE_CROWN,
  COLTS_INDY_BUMPER,
  COLTS_PROFILE_COLLAR,
  COLTS_PROFILE_CUFF,
  COLTS_PROFILE_DOUBLE_STRIPE,
  COLTS_PROFILE_RIVALRIES_GROMMETS,
  COLTS_PROFILE_RIVALRIES_SHOULDER,
  COLTS_PROFILE_RIVALRIES_STRIPE,
  COLTS_PROFILE_SHOULDER_STRIPES,
  COLTS_PROFILE_YOKE,
} from '../marks/profile';
import { COLTS_PALETTE } from '../parts';

const { navy, white, black, anthracite, rivalriesRoyal, horseshoeSilver, speedwayGrey } =
  COLTS_PALETTE;
type Jersey = 'navy' | 'white' | 'indiana-nights' | 'rivalries';
type View = keyof typeof packersProfileTemplates;

const [shoeX, shoeY, shoeRight] = boundsOf(COLTS_DECAL_HORSESHOE_NAVY_PATH);
const shoeScale = 54 / (shoeRight - shoeX);
const silverSleeve = `<g transform="translate(252 435) scale(${shoeScale}) translate(${-shoeX} ${-shoeY})"><path d="${COLTS_DECAL_HORSESHOE_NAVY_PATH}" fill="${horseshoeSilver}" stroke="${black}" stroke-width="7"/><path d="${COLTS_DECAL_HORSESHOE_WHITE_PATH}" fill="${black}"/></g>`;

function frontHelmet({ helmet }: Combination) {
  const nights = helmet === 'indiana-nights';
  const rivalries = helmet === 'rivalries';
  const shell = rivalries ? rivalriesRoyal : nights ? '#101217' : white;
  const seam = rivalries ? '#173259' : nights ? '#383C47' : '#AFB9C3';
  const stripe = rivalries ? black : navy;
  const cage = nights || rivalries ? '#20232A' : speedwayGrey;
  const bumper = rivalries
    ? `<path d="${COLTS_INDY_BUMPER}" transform="translate(265 92)" fill="${navy}" fill-rule="evenodd"/>`
    : '';
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', shell)
      .replace('#EFDFB8', shell)
      .replace('#9F957F', seam)
      .replace('#AAA08B', seam)
      .replace('#445251', nights ? white : stripe)
      .replace('#DAAF33', stripe)
      .replace(COLTS_FRONT_NARROW_CROWN, COLTS_FRONT_WIDE_CROWN)
      .replace('#384645', seam)
      .replace('#353F3F', cage)
      .replace('#7D9492', nights || rivalries ? '#535962' : '#D0D5D9')
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
  );
}

function front(svg: string) {
  return svg.replace(
    /<path\b[^>]*data-layer-id="colts-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
}

function side(view: View, { socks }: Combination, svg: string, jersey: Jersey) {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Colts profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const nights = jersey === 'indiana-nights';
  const rivalries = jersey === 'rivalries';
  const away = jersey === 'white';
  const body = rivalries ? anthracite : away ? white : navy;
  const seam = rivalries ? '#64616B' : away ? '#B4BFCA' : '#345585';
  const pantsBody = rivalries ? anthracite : nights ? navy : white;
  const sockColor = socks === 'black' ? black : socks === 'white' ? white : navy;
  const colorJersey = (part: string) =>
    part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockColor}"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('#B1A489', rivalries || nights ? seam : '#B4BFCA');
  const pantsBands = rivalries
    ? `<path d="${COLTS_PROFILE_RIVALRIES_STRIPE}" stroke="${black}" stroke-width="46"/><path d="${COLTS_PROFILE_RIVALRIES_STRIPE}" stroke="${rivalriesRoyal}" stroke-width="34"/>`
    : `<path d="${COLTS_PROFILE_DOUBLE_STRIPE}" stroke="${nights ? white : navy}" stroke-width="14"/>`;
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 30 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(335 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${pantsBody === white ? navy : white}"/>`;
  const contrast = away ? navy : white;
  const number = `<path d="${COLTS_NUMBER_THREE}" transform="translate(202 285) scale(.26 .27)" fill="${contrast}"${nights ? ` stroke="${black}" stroke-width="8" paint-order="stroke"` : ''}/>`;
  const numeral =
    view === 'left' ? `<g transform="translate(556 0) scale(-1 1)">${number}</g>` : number;
  const grommets = COLTS_PROFILE_RIVALRIES_GROMMETS.map(
    ({ x, y }) => `<circle cx="${x}" cy="${y}" r="3.5" fill="${black}" stroke="#7E828C"/>`
  ).join('');
  const sleeveArt = rivalries
    ? `<path d="${COLTS_PROFILE_RIVALRIES_SHOULDER}" fill="${rivalriesRoyal}" stroke="${black}" stroke-width="6"/>${grommets}<path d="${COLTS_PROFILE_YOKE}" fill="none" stroke="${seam}" stroke-width="3"/>${silverSleeve}`
    : `<path d="${COLTS_PROFILE_SHOULDER_STRIPES}" fill="${contrast}"/>${numeral}${
        nights ? `<path d="${COLTS_PROFILE_CUFF}" stroke="${black}" stroke-width="15"/>` : ''
      }`;
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmet[1]}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsBands}${pantsNike}</g></g>` +
    colorJersey(torso) +
    `<path d="${COLTS_PROFILE_COLLAR}" fill="none" stroke="${nights ? black : seam}" stroke-width="${nights ? 10 : 5}"/></g>` +
    colorJersey(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${sleeveArt}</g>` +
    packersProfileNike(away ? black : white, rivalries ? 518 : 491) +
    '</g></g></svg>'
  );
}

export function coltsViews(jersey: Jersey) {
  return {
    front,
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
