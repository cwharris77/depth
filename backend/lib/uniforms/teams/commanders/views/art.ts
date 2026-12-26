import type { Combination } from '../../core/catalog';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { COMMANDERS_NUMBER_THREE } from '../marks/numbers';
import {
  COMMANDERS_CHEST_COMMANDERS,
  COMMANDERS_CHEST_FRAME,
  COMMANDERS_CHEST_PLACEMENT,
  COMMANDERS_CHEST_WASHINGTON,
  COMMANDERS_FRONT_CROWN_CENTER,
  COMMANDERS_FRONT_CROWN_GOLD,
  COMMANDERS_PROFILE_AWAY_STIPPLE,
  COMMANDERS_PROFILE_AWAY_STIPPLE_FIELD,
  COMMANDERS_PROFILE_CAP_BAND,
  COMMANDERS_PROFILE_CAP_PANEL,
  COMMANDERS_PROFILE_COLLAR,
  COMMANDERS_PROFILE_HEM_LOWER,
  COMMANDERS_PROFILE_HEM_UPPER,
  COMMANDERS_PROFILE_PANTS_FRONT_BAND,
  COMMANDERS_PROFILE_PANTS_REAR_BAND,
  COMMANDERS_PROFILE_SOCK_LOWER,
  COMMANDERS_PROFILE_SOCK_UPPER,
} from '../marks/profile';
import { COMMANDERS_PALETTE } from '../parts';

const { burgundy, gold, white, black } = COMMANDERS_PALETTE;
type View = keyof typeof packersProfileTemplates;

function frontHelmet({ helmet }: Combination) {
  const classic = helmet === 'burgundy-2026';
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', burgundy)
      .replace('#EFDFB8', classic ? '#661A21' : burgundy)
      .replace('#9F957F', '#8D5557')
      .replace('#AAA08B', '#814349')
      .replace('#445251', classic ? white : gold)
      .replace('#DAAF33', gold)
      .replace(COMMANDERS_FRONT_CROWN_CENTER, COMMANDERS_FRONT_CROWN_GOLD)
      .replace('#384645', '#75383D')
      .replace('#353F3F', classic ? gold : '#411B25')
      .replace('#7D9492', classic ? '#DCA61B' : '#76505A')
  );
}

function front(svg: string, away: boolean, classic: boolean) {
  const figure = svg.replace(
    /<path\b[^>]*data-layer-id="commanders-pants-[^"]+-stripe-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
  if (classic) return figure;
  const jersey = away
    ? figure.replace(
        /<path\b[^>]*data-layer-id="commanders-band-[^"]+"[^>]*>(?:<\/path>)?/g,
        (path) =>
          path.includes('commanders-band-0-')
            ? path
            : path.replace(
                /fill="[^"]+"/,
                `fill="${path.includes('commanders-band-1-') ? white : black}"`
              )
      )
    : figure;
  const wordmark = away
    ? `<path d="${COMMANDERS_CHEST_WASHINGTON}" fill="${burgundy}"/>`
    : `<g transform="${COMMANDERS_CHEST_PLACEMENT}" fill="${gold}"><path d="${COMMANDERS_CHEST_FRAME}"/><path d="${COMMANDERS_CHEST_COMMANDERS}"/></g>`;
  return jersey.replace('</svg>', wordmark + '</svg>');
}

function stripe(path: string, color: string, width: number) {
  return `<path d="${path}" stroke="${color}" stroke-width="${width}" fill="none"/>`;
}

function side(view: View, combination: Combination, svg: string, away: boolean) {
  const mannequin = packersProfileTemplates[view].match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmet) throw new Error('Missing Commanders profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const profileHelmet = helmet[1].replace(
    /<path\b[^>]*data-layer-id="commanders-(?:2022|2026)-crown-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );
  const classic = combination.helmet === 'burgundy-2026';
  const burgundyPants = combination.pants === 'burgundy' || combination.pants === 'burgundy-2026';
  const hooped = combination.socks === 'white-hooped';
  const body = away ? white : burgundy;
  const seam = away ? '#B9C0C9' : '#915153';
  const paint = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const sockBands = hooped
    ? `<g clip-path="url(#sock-boundary)">${stripe(COMMANDERS_PROFILE_SOCK_UPPER, burgundy, 21)}${stripe(COMMANDERS_PROFILE_SOCK_LOWER, gold, 21)}</g>`
    : '';
  const legsArt = legs
    .replace('fill="#445251"', `fill="${hooped ? white : burgundy}"`)
    .replace('</g>', sockBands + '</g>')
    .replace('fill="#EBDBB2"', `fill="${burgundyPants ? burgundy : white}"`)
    .replace('#B1A489', burgundyPants ? '#915153' : '#B9C0C9');

  const pantsBands = classic
    ? stripe(COMMANDERS_PROFILE_PANTS_REAR_BAND, burgundyPants ? white : burgundy, 23) +
      stripe(COMMANDERS_PROFILE_PANTS_FRONT_BAND, gold, 23)
    : '';
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 28 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(337 805) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${burgundyPants ? white : burgundy}"/>`;
  const needle = away ? burgundy : white;
  const number = `<path d="${COMMANDERS_NUMBER_THREE}" transform="translate(201 258) scale(.26 .235)" fill="${needle}" stroke="${gold}" stroke-width="7" paint-order="stroke"/>`;
  const numeral =
    view === 'left' ? `<g transform="translate(556 0) scale(-1 1)">${number}</g>` : number;
  const sleeveArt = classic
    ? numeral +
      stripe(COMMANDERS_PROFILE_HEM_UPPER, away ? burgundy : white, 17) +
      stripe(COMMANDERS_PROFILE_HEM_LOWER, gold, 17)
    : away
      ? `<path d="${COMMANDERS_PROFILE_CAP_PANEL}" fill="${burgundy}"/><path d="${COMMANDERS_PROFILE_AWAY_STIPPLE_FIELD}" fill="url(#commanders-sleeve-stipple)"/>` +
        stripe(COMMANDERS_PROFILE_HEM_UPPER, black, 17) +
        stripe(COMMANDERS_PROFILE_HEM_LOWER, burgundy, 17)
      : stripe(COMMANDERS_PROFILE_CAP_BAND, gold, 56) +
        stripe(COMMANDERS_PROFILE_CAP_BAND, white, 14);
  return (
    start +
    (!classic && away ? `<defs>${COMMANDERS_PROFILE_AWAY_STIPPLE}</defs>` : '') +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${profileHelmet}</g>` +
    legsArt +
    `<g clip-path="url(#leg-boundary)">${pantsBands}${pantsNike}</g></g>` +
    paint(torso) +
    `<path d="${COMMANDERS_PROFILE_COLLAR}" fill="none" stroke="${!classic && away ? burgundy : seam}" stroke-width="6"/></g>` +
    paint(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${sleeveArt}</g>` +
    packersProfileNike(!classic && away ? gold : needle, classic ? 454 : 410) +
    '</g></g></svg>'
  );
}

export function commandersViews(away: boolean, classic: boolean) {
  return {
    front: (svg: string) => front(svg, away, classic),
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) => side(view, combination, svg, away),
  };
}
