import type { Combination } from '../../core/catalog';
import { nflShield, NFL_SHIELD_PAINTS } from '../../core/nfl-shield';
import { packersProfileNike } from '../../packers/marks/profile';
import {
  packersProfileTemplates,
  packersRivalriesFrontHelmet,
} from '../../packers/views/rivalries';
import { BENGALS_COLOR_RUSH_CHEST } from '../marks/chest-b';
import { BENGALS_BLOCK_NUMBER_THREE } from '../marks/numbers';
import {
  BENGALS_BROW_STRIPES,
  BENGALS_PROFILE_CUFF,
  BENGALS_PROFILE_COLLAR,
  BENGALS_PROFILE_LEGACY_SLEEVE,
  BENGALS_PROFILE_SLEEVE_STRIPES,
  BENGALS_FRONT_SLEEVE,
  BENGALS_FRONT_LEGACY_SLEEVE,
  BENGALS_PROFILE_PANTS,
  BENGALS_PROFILE_COLOR_RUSH_PANTS,
  BENGALS_PROFILE_HOME_PANTS,
} from '../marks/profile';
import { BENGALS_PALETTE } from '../parts';

type View = keyof typeof packersProfileTemplates;
type Jersey = 'black' | 'white' | 'orange' | 'color-rush';

const { black, orange, white } = BENGALS_PALETTE;

function frontHelmet({ helmet }: Combination) {
  const whiteShell = helmet === 'white';
  const shell = whiteShell ? white : orange;
  const edge = whiteShell ? '#ADB5B8' : '#971F00';
  const bumper =
    '<g transform="translate(95 -229) scale(.63)">' +
    BENGALS_COLOR_RUSH_CHEST.layers
      .map((layer) => {
        if (!('fill' in layer)) return '';
        return `<path d="${layer.d}" fill="${BENGALS_PALETTE[layer.fill as keyof typeof BENGALS_PALETTE]}" fill-rule="evenodd"/>`;
      })
      .join('') +
    '</g>';

  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace('#EBDBB2', shell)
      .replace('#EFDFB8', shell)
      .replace('#9F957F', edge)
      .replace('#AAA08B', edge)
      .replace(/ {2}<path[^\n]*fill="#(?:445251|DAAF33)"[^\n]*\n/g, '')
      .replace(/ {2}<path[^\n]*stroke="#384645"[^\n]*\n/, '')
      .replace(
        '<path d="M166 130',
        BENGALS_BROW_STRIPES.map((d) => `<path d="${d}" fill="${black}"/>`).join('') +
          '<path d="M166 130'
      )
      .replace('<g fill="#D1D6DE"', bumper + '<g fill="#D1D6DE"')
      .replace('#353F3F', black)
      .replace('#7D9492', '#42464B')
  );
}

function front(svg: string) {
  return svg.replace(
    /<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g,
    (path, id: string) => {
      if (/^bengals-(pants-tiger|pants-knee-claw)-/.test(id) || id.includes('-sleeve-nike-')) {
        return '';
      }
      const modern = id.match(/^bengals-sleeve-tiger-(left|right)$/);
      const legacy = id.match(/^bengals-color-rush-stripe-(top|middle|lower)-(left|right)$/);
      if (modern || legacy) {
        const d = legacy
          ? BENGALS_FRONT_LEGACY_SLEEVE[['top', 'middle', 'lower'].indexOf(legacy[1])]
          : BENGALS_FRONT_SLEEVE;
        const mirror = (modern?.[1] ?? legacy?.[2]) === 'right';
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g${mirror ? ' transform="translate(588 0) scale(-1 1)"' : ''}>${path.replace(clip, '').replace(/ d="[^"]+"/, ` d="${d}"`)}</g></g>`;
      }
      if (id.includes('-shoulder-number-')) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
      }
      return path;
    }
  );
}

function side(view: View, { pants, socks }: Combination, svg: string, jersey: Jersey) {
  const template = packersProfileTemplates[view];
  const parts = template.match(
    /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
  );
  const helmet = svg.match(
    /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
  );
  if (!parts || !helmet) throw new Error('Missing Bengals profile mannequin geometry');
  const [, start, legs, torso, sleeve] = parts;
  const [, helmetLayers] = helmet;
  const legacy = jersey === 'color-rush';
  const body = legacy ? white : BENGALS_PALETTE[jersey];
  const stripe = jersey === 'black' ? orange : black;
  const seam = body === white ? '#ADB5B8' : body === black ? '#42464B' : '#B33008';
  const pantsBody = pants.startsWith('white')
    ? white
    : BENGALS_PALETTE[pants as 'orange' | 'black'];
  const pantsStripe = pants === 'black' || pants === 'white-orange' ? orange : black;
  const pantsStripes = {
    black: BENGALS_PROFILE_HOME_PANTS,
    white: BENGALS_PROFILE_PANTS,
    orange: BENGALS_PROFILE_PANTS,
    'color-rush': BENGALS_PROFILE_COLOR_RUSH_PANTS,
  }[jersey];
  const pantsArt = pantsStripes.map((d) => `<path d="${d}"/>`).join('');
  const sleeveStripes = legacy ? BENGALS_PROFILE_LEGACY_SLEEVE : BENGALS_PROFILE_SLEEVE_STRIPES;
  const sleeveArt = sleeveStripes
    .map((d) => `<path d="${d}" fill="${legacy ? white : stripe}"/>`)
    .join('');
  const numeral = legacy
    ? `<g transform="${view === 'left' ? 'translate(560 0) scale(-1 1)' : ''}"><path d="${BENGALS_BLOCK_NUMBER_THREE}" transform="translate(191 295) scale(.30 .15)" fill="${black}"/></g>`
    : '';
  const uniformLegs = legs
    .replace('fill="#445251"', `fill="${BENGALS_PALETTE[socks as keyof typeof BENGALS_PALETTE]}"`)
    .replace('fill="#EBDBB2"', `fill="${pantsBody}"`)
    .replace('stroke="#B1A489"', `stroke="${pantsBody === white ? '#ADB5B8' : '#545457'}"`);
  const uniformTop = (part: string) => part.replaceAll('#445251', body).replaceAll('#63716B', seam);

  return (
    start +
    `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetLayers}</g>` +
    uniformLegs +
    `<g clip-path="url(#leg-boundary)" fill="${pantsStripe}">${pantsArt}</g></g>` +
    uniformTop(torso) +
    `<path d="${BENGALS_PROFILE_COLLAR}" fill="none" stroke="${legacy ? black : seam}" stroke-width="${legacy ? 8 : 3}"/></g>` +
    uniformTop(sleeve) +
    `<g clip-path="url(#sleeve-boundary)">${legacy ? `<rect x="196" y="390" width="164" height="165" fill="${black}"/>` : ''}${sleeveArt}${legacy ? `<path d="${BENGALS_PROFILE_CUFF}" fill="${black}"/>` : ''}</g>` +
    numeral +
    packersProfileNike(body === white ? orange : white, 518) +
    '</g></g></svg>'
  );
}

export function bengalsViews(jersey: Jersey) {
  return {
    front: (svg: string) => {
      const body = front(svg);
      if (jersey !== 'color-rush') return body;

      const shield = nflShield('bengals-color-rush', 'pants-shield')
        .map((layer) =>
          layer.kind === 'fill'
            ? `<path d="${layer.d}" fill="${NFL_SHIELD_PAINTS[layer.fill]}"/>`
            : `<path d="${layer.d}" fill="none" stroke="${NFL_SHIELD_PAINTS[layer.stroke]}" stroke-width="${layer.strokeWidth}"/>`
        )
        .join('');
      return body.replace('</svg>', shield + '</svg>');
    },
    helmet: frontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      side(view, combination, svg, jersey),
  };
}
