import type { Combination } from '../../core/catalog';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import {
  CHARGERS_FRONT_BUMPER,
  CHARGERS_FRONT_HELMET_BOLT,
  CHARGERS_PROFILE_COLLAR,
  CHARGERS_PROFILE_LEG_BOLT,
  CHARGERS_PROFILE_SLEEVE_BOLT,
} from '../marks/profile';
import { CHARGERS_PALETTE } from '../parts';

const { powderBlue, gold, white, navy } = CHARGERS_PALETTE;
type Jersey = 'powder' | 'white' | 'gold' | 'navy';
type View = keyof typeof packersProfileTemplates;

const garmentColors = { powder: powderBlue, white, gold, navy };

function frontJersey(svg: string) {
  return svg.replace(
    /<path\b(?=[^>]*data-layer-id="chargers-(?:navy-)?bolt-[^"]+-(left|right)")/g,
    (_, side: string) =>
      `<path transform="translate(${side === 'left' ? 16 : 78} 97) scale(.84 .75)"`
  );
}

function frontHelmet({ helmet }: Combination) {
  const dark = helmet === 'navy';
  const shell = dark ? navy : white;
  const panel = dark ? '#143352' : '#F8F9FA';
  const cage = dark ? navy : gold;
  const edge = dark ? '#30465F' : '#ACB7C3';
  const bolt = `<path d="${CHARGERS_FRONT_HELMET_BOLT}" fill="${dark ? white : gold}" stroke="${dark ? gold : powderBlue}" stroke-width="2"/>`;
  const bumper = `<path d="${CHARGERS_FRONT_BUMPER}" transform="translate(270 88) scale(1 .75)" fill="${dark ? navy : powderBlue}" fill-rule="evenodd"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', shell)
      .replace('#EFDFB8', panel)
      .replace('#9F957F', edge)
      .replace('#AAA08B', edge)
      .replace('#445251', panel)
      .replace('#DAAF33', panel)
      .replace('#384645', edge)
      .replace('#353F3F', cage)
      .replace('#7D9492', dark ? '#536880' : '#E39B0E')
      .replace(
        '<path d="M166 130',
        bolt + `<g transform="translate(560 0) scale(-1 1)">${bolt}</g><path d="M166 130`
      )
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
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
  if (!mannequin || !helmet) throw new Error('Missing Chargers profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const body = garmentColors[jersey];
  const pantsBody = garmentColors[pants as keyof typeof garmentColors];
  const sockColor = garmentColors[socks as keyof typeof garmentColors];
  const seam =
    jersey === 'navy'
      ? '#344F70'
      : jersey === 'gold'
        ? '#DA9F15'
        : jersey === 'white'
          ? '#B4BFCA'
          : '#016DA9';
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(338 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${pants === 'navy' || pants === 'powder' ? white : powderBlue}"/>`;
  const pantsBoltFill = pants === 'gold' || pants === 'navy' ? white : gold;
  const pantsBoltEdge = pants === 'navy' ? gold : pants === 'powder' ? white : powderBlue;
  const gap =
    pants === 'navy'
      ? `<path d="${CHARGERS_PROFILE_LEG_BOLT}" fill="none" stroke="${navy}" stroke-width="5"/>`
      : '';
  const pantsArt =
    `<path d="${CHARGERS_PROFILE_LEG_BOLT}" fill="${pantsBoltFill}" stroke="${pantsBoltEdge}" stroke-width="12" paint-order="stroke"/>` +
    gap;
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockColor}"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace(
      '#B1A489',
      pantsBody === white
        ? '#B4BFCA'
        : pantsBody === navy
          ? '#344F70'
          : pantsBody === gold
            ? '#DA9F15'
            : '#016DA9'
    );
  const sleeveFill = jersey === 'navy' || jersey === 'gold' ? white : gold;
  const sleeveEdge = jersey === 'navy' ? gold : jersey === 'powder' ? white : powderBlue;
  const sleevePlacement = jersey === 'navy' ? 'translate(25 28) scale(.91)' : 'translate(0 -6)';
  const sleeveBolt = `<path d="${CHARGERS_PROFILE_SLEEVE_BOLT}" fill="${sleeveFill}" stroke="${sleeveEdge}" stroke-width="${jersey === 'navy' ? 12 : 9}" paint-order="stroke"/>`;
  const sleeveGap =
    jersey === 'navy'
      ? `<path d="${CHARGERS_PROFILE_SLEEVE_BOLT}" fill="none" stroke="${navy}" stroke-width="5"/>`
      : '';
  const helmetArt =
    view === 'left'
      ? helmet[1].replace(
          /<path[^>]*data-layer-id="chargers-helmet-[^"]+-number"[^>]*>(?:<\/path>)?/g,
          (number) => `<g transform="translate(795.3 0) scale(-1 1)">${number}</g>`
        )
      : helmet[1];
  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsArt}${pantsNike}</g></g>` +
    colored(torso) +
    `<path d="${CHARGERS_PROFILE_COLLAR}" fill="none" stroke="${seam}" stroke-width="5"/></g>` +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)"><g transform="${sleevePlacement}">${sleeveBolt}${sleeveGap}</g></g>` +
    packersProfileNike(jersey === 'white' || jersey === 'gold' ? powderBlue : white, 487) +
    '</g></g></svg>'
  );
}

export function chargersViews(jersey: Jersey) {
  return {
    front: frontJersey,
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
