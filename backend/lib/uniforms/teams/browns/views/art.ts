import type { Combination } from '../../core/catalog';
import { readableInProfile, shoulderNumberTransform } from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';
import { NIKE_MARK } from '../../core/pants-logos';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { BROWNS_NUMBER_THREE } from '../marks/numbers';
import {
  BROWNS_1946_PATCH_TEXT,
  BROWNS_PROFILE_COLLAR,
  BROWNS_PROFILE_LEG_STRIPE,
  BROWNS_PROFILE_SLEEVE_BANDS,
} from '../marks/profile';
import { BROWNS_PALETTE } from '../parts';

const { brown, orange, white } = BROWNS_PALETTE;
type Jersey = 'brown' | 'white' | 'throwback';
type View = keyof typeof packersProfileTemplates;

function frontHelmet({ helmet }: Combination) {
  const whiteShell = helmet === 'white';
  const numbered = helmet === 'orange-1946';
  const shell = whiteShell ? white : orange;
  const shoulder = shell === white ? '#ABB4C0' : '#D64617';
  const cage = whiteShell ? brown : numbered ? '#B3BAC1' : '#E8ECF1';
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replaceAll('#EBDBB2', shell)
      .replaceAll('#EFDFB8', shell)
      .replaceAll('#9F957F', shoulder)
      .replaceAll('#AAA08B', shoulder)
      .replace('#445251', numbered ? shell : brown)
      .replace('#DAAF33', whiteShell ? orange : white)
      .replace('#353F3F', cage)
      .replace('#7D9492', whiteShell ? '#705B44' : '#AAB5C2')
      .replace('#384645', shoulder)
  );
}

function front(svg: string, { helmet }: Combination, jersey: Jersey) {
  const body = svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (/^browns-pants.*-stripe-/.test(id)) return '';
      if (id.includes('-sleeve-nike-')) return path.replace(/fill="[^"]+"/, `fill="${orange}"`);
      if (id.includes('pants') && id.endsWith('-nike')) {
        const nike =
          helmet === 'orange-1946'
            ? orange
            : helmet === 'white' && jersey === 'white'
              ? white
              : null;
        if (nike) return path.replace(/fill="[^"]+"/, `fill="${nike}"`);
      }
      if (!id.includes('-shoulder-number-')) return path;
      if (jersey === 'throwback') return '';
      const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
      return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
    }
  );
  if (jersey !== 'throwback' || helmet !== 'orange-1946') return body;
  const patch = `<g transform="translate(372 497)"><ellipse cx="0" cy="0" rx="22" ry="13" fill="${white}" stroke="${brown}" stroke-width="2"/><path d="${BROWNS_1946_PATCH_TEXT}" transform="translate(-16 -6) scale(1.1)" fill="${brown}" fill-rule="evenodd"/></g>`;
  return body.replace('</svg>', patch + '</svg>');
}

function side(
  view: View,
  { helmet, pants, pantsNike, socks }: Combination,
  svg: string,
  jersey: Jersey
) {
  const template = packersProfileTemplates[view];
  const mannequin = template.match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmetArt = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!mannequin || !helmetArt) throw new Error('Missing Browns profile geometry');
  const [, start, legs, torso, sleeve] = mannequin;
  const home = jersey === 'brown';
  const body = home ? brown : white;
  const number = home ? white : brown;
  const seam = home ? '#58452E' : '#B9C2CB';
  const pantsBody = BROWNS_PALETTE[pants as keyof typeof BROWNS_PALETTE];
  const pantsMark =
    helmet === 'orange-1946'
      ? orange
      : helmet === 'white' && jersey === 'white'
        ? white
        : pantsNike
          ? BROWNS_PALETTE[pantsNike as keyof typeof BROWNS_PALETTE]
          : brown;
  const sockBody = socks === 'brown' ? brown : white;
  const sockBand = socks === 'brown' ? white : brown;
  const colored = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);
  const sideHelmet = helmetArt[1].replace(
    /<path[^>]*data-layer-id="browns-helmet-(?:crown-[^"]+|orange-1946-number)"[^>]*>(?:<\/path>)?/g,
    ''
  );
  const helmetNumber =
    helmet === 'orange-1946'
      ? `<g transform="${view === 'left' ? 'translate(482 0) scale(-1 1)' : ''}"><path d="${BROWNS_NUMBER_THREE}" transform="translate(94 -149) scale(.5 .39)" fill="${brown}"/></g>`
      : '';
  const stripe =
    pants === 'brown'
      ? ''
      : `<path d="${BROWNS_PROFILE_LEG_STRIPE}" stroke="${pants === 'orange' ? brown : orange}" stroke-width="49"/><path d="${BROWNS_PROFILE_LEG_STRIPE}" stroke="${pants === 'orange' ? white : brown}" stroke-width="16"/>`;
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 31 / (x1 - x0);
  const hipMark = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(337 804) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${pantsMark}"/>`;
  const sockStart = 1250;
  const sockBandHeight = 13;
  const sockBands = [sockBand, orange, sockBand, orange, sockBand]
    .map(
      (color, i) =>
        `<rect x="199" y="${sockStart + i * sockBandHeight}" width="185" height="${sockBandHeight}" fill="${color}"/>`
    )
    .join('');
  const socksArt = `<g clip-path="url(#sock-boundary)">${sockBands}${socks === 'brown' ? '<rect x="199" y="1322" width="185" height="115" fill="#FFFFFF"/>' : ''}</g>`;
  const legShapes = legs
    .replace('fill="#445251"', `fill="${sockBody}"`)
    .replace('</g>\n    <g id="cleat"', `${socksArt}</g>\n    <g id="cleat"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('#B1A489', pants === 'white' ? '#B9C2CB' : pants === 'brown' ? '#58452E' : '#D4461B');
  const armBands = BROWNS_PROFILE_SLEEVE_BANDS.map(
    (d, i) => `<path d="${d}" stroke="${i % 2 === 0 ? number : orange}" stroke-width="17"/>`
  ).join('');
  const numeral = readableInProfile(
    view,
    `<path d="${BROWNS_NUMBER_THREE}" transform="${shoulderNumberTransform(boundsOf(BROWNS_NUMBER_THREE))}" fill="${number}"/>`
  );

  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${sideHelmet}</g>` +
    helmetNumber +
    legShapes +
    `<g clip-path="url(#leg-boundary)"><g fill="none">${stripe}</g>${hipMark}</g></g>` +
    colored(torso) +
    `<path d="${BROWNS_PROFILE_COLLAR}" fill="none" stroke="${seam}" stroke-width="4"/></g>` +
    colored(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${armBands}</g>` +
    (jersey === 'throwback' ? '' : numeral) +
    packersProfileNike(orange, 441) +
    '</g></g></svg>'
  );
}

export function brownsViews(jersey: Jersey) {
  return {
    front: (svg: string, combination: Combination) => front(svg, combination, jersey),
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
