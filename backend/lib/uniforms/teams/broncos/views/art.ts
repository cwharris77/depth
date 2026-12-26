import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { nflShield, NFL_SHIELD_PAINTS } from '../../core/nfl-shield';
import { NIKE_MARK, pantsLogos } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { BRONCOS_BLOCK_NUMBER_THREE } from '../marks/numbers';
import {
  BRONCOS_ALTITUDE_MARK,
  BRONCOS_CAP_PEAK,
  BRONCOS_CAP_TOP,
  BRONCOS_CRUSH_FRONT_COLLAR,
  BRONCOS_CRUSH_PANTS_CENTER,
  BRONCOS_CRUSH_PANTS_FIELD,
  BRONCOS_CRUSH_SLEEVE_BANDS,
  BRONCOS_MODERN_SIDE_ACCENT,
  BRONCOS_MODERN_SIDE_STRIPE,
  BRONCOS_PROFILE_COLLAR,
  BRONCOS_SIDE_TRIANGLES,
} from '../marks/profile';
import { BRONCOS_PALETTE } from '../parts';

const { navy, orange, white, royal, crushOrange } = BRONCOS_PALETTE;
type Jersey = 'orange' | 'white' | 'crush';
type View = keyof typeof packersProfileTemplates;

function frontHelmet({ helmet }: Combination) {
  const crush = helmet === 'royal-d';
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', crush ? royal : navy)
      .replaceAll('#EFDFB8', crush ? royal : navy)
      .replace('#9F957F', '#112948')
      .replace('#AAA08B', '#162E4B')
      .replace('#445251', crush ? white : navy)
      .replace('#DAAF33', crush ? crushOrange : navy)
      .replace('#353F3F', crush ? '#E1E6ED' : navy)
      .replace('#7D9492', crush ? '#B3BDC8' : '#53657C')
      .replace(
        '<g fill="#D1D6DE"',
        (crush
          ? ''
          : `<path d="${BRONCOS_ALTITUDE_MARK}" transform="translate(259 91) scale(.92 .72)" fill="${orange}" fill-rule="evenodd"/>`) +
          '<g fill="#D1D6DE"'
      )
  );
}

function front(svg: string, jersey: Jersey) {
  const body = svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (!id.includes('-shoulder-number-')) return path;
      const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
      return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
    }
  );
  if (jersey !== 'crush') return body;
  const marks = [...nflShield('broncos-crush'), ...pantsLogos('broncos-crush', royal)]
    .map((layer) =>
      layer.kind === 'fill'
        ? `<path d="${layer.d}" fill="${NFL_SHIELD_PAINTS[layer.fill] ?? layer.fill}"/>`
        : `<path d="${layer.d}" fill="none" stroke="${NFL_SHIELD_PAINTS[layer.stroke]}" stroke-width="${layer.strokeWidth}"/>`
    )
    .join('');
  return body.replace(
    '</svg>',
    `<path d="${BRONCOS_CRUSH_FRONT_COLLAR}" fill="none" stroke="#DB3B12" stroke-width="4"/>${marks}</svg>`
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
  if (!mannequin || !helmet) throw new Error('Missing Broncos profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const crush = jersey === 'crush';
  const body = crush ? crushOrange : BRONCOS_PALETTE[jersey];
  const pantsBody = BRONCOS_PALETTE[pants as 'white' | 'navy' | 'orange'];
  const sockColor =
    socks === 'crush' ? royal : BRONCOS_PALETTE[socks as 'white' | 'navy' | 'orange'];
  const seam = body === white ? '#B4BDC6' : '#D04618';
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const pantsNike = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(337 800) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${pants === 'navy' ? white : crush ? royal : navy}"/>`;
  const classicSleeve = BRONCOS_CRUSH_SLEEVE_BANDS.map(
    (d, i) => `<path d="${d}" fill="none" stroke="${i === 1 ? white : royal}" stroke-width="19"/>`
  ).join('');
  const modernSleeve =
    `<path d="${BRONCOS_CAP_TOP}" fill="${jersey === 'orange' ? white : orange}"/>` +
    `<path d="${BRONCOS_CAP_PEAK}" fill="${navy}"/>`;
  const numeral = crush
    ? readableInProfile(
        view,
        `<path d="${BRONCOS_BLOCK_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(BRONCOS_BLOCK_NUMBER_THREE))}" fill="${white}" stroke="${royal}" stroke-width="9" paint-order="stroke"/>`
      )
    : '';
  const modernPantsColors =
    pants === 'orange' ? [navy, white] : pants === 'navy' ? [white, orange] : [navy, orange];
  const inscription = `<g transform="${view === 'left' ? 'translate(554 0) scale(-1 1)' : ''}"><path d="${BRONCOS_ALTITUDE_MARK}" transform="translate(${view === 'left' ? 288 : 267} 1037) rotate(90) scale(.65)" fill="${pants === 'navy' ? '#B7BCC4' : '#627B9A'}" fill-rule="evenodd"/></g>`;
  const pantsArt = crush
    ? `<path d="${BRONCOS_CRUSH_PANTS_FIELD}" fill="${crushOrange}"/><path d="${BRONCOS_CRUSH_PANTS_CENTER}" fill="${royal}"/>`
    : `<path d="${BRONCOS_MODERN_SIDE_STRIPE}" fill="${modernPantsColors[0]}"/><path d="${BRONCOS_MODERN_SIDE_ACCENT}" fill="${modernPantsColors[1]}"/>${inscription}`;
  const sockBands = crush
    ? '<g clip-path="url(#sock-boundary)">' +
      [1237, 1282, 1327]
        .map(
          (y) =>
            `<rect x="199" y="${y}" width="185" height="30" fill="${white}"/><rect x="199" y="${y + 5}" width="185" height="20" fill="${crushOrange}"/>`
        )
        .join('') +
      `<rect x="199" y="1385" width="185" height="50" fill="${white}"/></g>`
    : '';
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockColor}"`)
    .replace('</g>\n    <g id="cleat"', `${sockBands}</g>\n    <g id="cleat"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace(
      '#B1A489',
      pantsBody === white ? '#B4BDC6' : pantsBody === navy ? '#384D66' : '#D04618'
    );
  const helmetWithoutCrown = helmet[1].replace(
    /<path[^>]*data-layer-id="broncos-crush-crown-[^"]+"[^>]*>(?:<\/path>)?/g,
    ''
  );

  const sideHelmet =
    crush && view === 'left'
      ? helmetWithoutCrown.replace(
          /<path[^>]*data-layer-id="broncos-decal-(?:under|over)"[^>]*>(?:<\/path>)?/g,
          (mark) => `<g transform="translate(828.8 0) scale(-1 1)">${mark}</g>`
        )
      : helmetWithoutCrown;

  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${sideHelmet}</g>` +
    legShapes +
    `<g clip-path="url(#leg-boundary)">${pantsArt}${pantsNike}</g></g>` +
    colored(torso) +
    (crush
      ? ''
      : `<path d="${BRONCOS_PROFILE_COLLAR}" fill="none" stroke="${navy}" stroke-width="6"/><path d="${BRONCOS_SIDE_TRIANGLES}" fill="${jersey === 'white' ? orange : navy}"/>`) +
    '</g>' +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${crush ? classicSleeve : modernSleeve}</g>` +
    numeral +
    packersProfileNike(crush ? white : navy, crush ? 438 : 422) +
    '</g></g></svg>'
  );
}

export function broncosViews(jersey: Jersey) {
  return {
    front: (svg: string) => front(svg, jersey),
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
