import { readFileSync } from 'node:fs';
import type { Combination } from '../../core/catalog';
import { PACKERS_NUMBER_THREE } from '../marks/numbers';
import {
  PACKERS_FRONT_BUMPER,
  PACKERS_PROFILE_COLLAR,
  packersProfileNike,
  packersProfileSleeveBand,
} from '../marks/profile';
import { PACKERS_PALETTE } from '../parts';
import { packersProfileTemplates } from './rivalries';

type View = keyof typeof packersProfileTemplates;
type Jersey = 'green' | 'white';

const { green, gold, white } = PACKERS_PALETTE;
const frontHelmet = readFileSync(new URL('./rivalries-front-helmet.svg', import.meta.url), 'utf8');

function renderFrontHelmet({ helmet }: Combination): Buffer {
  const winter = helmet === 'white';
  const shell = winter ? white : gold;
  const outline = winter ? '#A6ADB5' : '#C28A19';
  // Match the shaded bar and highlight in the side helmet, independent of the crown stripe.
  const cage = winter ? '#D9D9D9' : '#13221E';
  return Buffer.from(
    frontHelmet
      .replaceAll('#EBDBB2', shell)
      .replaceAll('#EFDFB8', winter ? '#F5F6F8' : '#FFC73D')
      .replaceAll('#9F957F', outline)
      .replaceAll('#AAA08B', outline)
      .replace('fill="#445251"', `fill="${green}"`)
      .replace('fill="#DAAF33"', 'fill="#FFFFFF"')
      .replace('#353F3F', cage)
      .replace('#7D9492', winter ? '#CDCDCD' : '#4D8576')
      .replace('<g fill="#D1D6DE"', `${PACKERS_FRONT_BUMPER}<g fill="#D1D6DE"`)
  );
}

function renderFront(svg: string, { socks }: Combination): string {
  const clips = [
    '<clipPath id="packers-wrap-left"><rect x="25" y="460" width="28" height="130"/></clipPath>',
    '<clipPath id="packers-wrap-right"><rect x="535" y="460" width="28" height="130"/></clipPath>',
    '<clipPath id="packers-lower-sock"><rect x="0" y="1388" width="588" height="80"/></clipPath>',
  ].join('');

  return svg
    .replace('</defs>', clips + '</defs>')
    .replace(/<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g, (path, id: string) => {
      if (id.startsWith('packers-pants-') && id.includes('-stripe-')) return '';
      if (id.includes('-swoosh-nike-')) return '';
      if (id.includes('-shoulder-number-')) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
      }
      if (/^packers-jersey-(green|white)-stripe-/.test(id)) {
        const view = id.endsWith('-left') ? 'left' : 'right';
        return `<g clip-path="url(#packers-wrap-${view})">${path}</g>`;
      }
      return path;
    })
    .replace(/<path d="M(?:118|360),1197[^>]+><\/path>/g, (path) => {
      if (socks !== 'green') return path;
      const lowerSock = path.replace(`fill="${green}"`, 'fill="#FFFFFF"');
      return path + `<g clip-path="url(#packers-lower-sock)">${lowerSock}</g>`;
    });
}

function renderSideHelmet(svg: string, view: View, winter: boolean): string {
  const originalStart = '<g transform="translate(80.25 11) scale(0.5)">';
  const start = svg.indexOf(originalStart);
  const end = svg.lastIndexOf('</g></svg>');
  if (start < 0 || end < start) throw new Error('Missing Packers renderer helmet geometry');
  return svg
    .slice(start, end)
    .replace(originalStart, '<g id="helmet" transform="translate(60.25 -34) scale(0.5)">')
    .replace(/<path data-layer-id="packers-helmet-stripe[^>]+><\/path>/g, '')
    .replace(
      /<path data-layer-id="packers-decal-([^"]+)"[^>]+><\/path>/g,
      (mark, layer: string) => {
        if (winter && layer === 'gold') return '';
        return view === 'left' ? `<g transform="translate(822 0) scale(-1 1)">${mark}</g>` : mark;
      }
    )
    .replace(/fill="#([A-F0-9]{6})"/g, (original, hex: string) => {
      if (!winter) return original;
      const r = Number.parseInt(hex.slice(0, 2), 16);
      const g = Number.parseInt(hex.slice(2, 4), 16);
      const b = Number.parseInt(hex.slice(4, 6), 16);
      if (r < 110 || r > 190 || Math.max(r, g, b) - Math.min(r, g, b) > 2) return original;
      const tint = Math.round(210 + (r - 110) * 0.46)
        .toString(16)
        .padStart(2, '0');
      return `fill="#${tint}${tint}${tint}"`;
    });
}

function renderSide(view: View, combination: Combination, svg: string, jersey: Jersey): string {
  const { helmet, pants, socks } = combination;
  const isGreen = jersey === 'green';
  const number = isGreen ? white : green;
  const seam = pants === 'gold' ? '#BC8C2F' : '#ADB5B8';
  const template = packersProfileTemplates[view];
  const helmetStart = template.indexOf('<g transform="translate(60.25 -34)');
  const sockStart = template.indexOf('<g id="sock"');
  if (helmetStart < 0 || sockStart < helmetStart) throw new Error('Missing Packers profile shape');
  const equipment = renderSideHelmet(svg, view, helmet === 'white');
  const collar = `<path d="${PACKERS_PROFILE_COLLAR}" fill="none" stroke="${isGreen ? gold : green}" stroke-width="11"/><path d="${PACKERS_PROFILE_COLLAR}" fill="none" stroke="${isGreen ? white : gold}" stroke-width="3"/>`;
  const bands = [468, 488, 507]
    .map((y, index) => {
      const color = (isGreen ? [gold, white, gold] : [green, gold, green])[index];
      const width = index === 1 ? 11 : 17;
      return `<path d="${packersProfileSleeveBand(y)}" fill="none" stroke="${color}" stroke-width="${width}"/>`;
    })
    .join('');
  const readable = view === 'left' ? 'translate(550 0) scale(-1 1)' : '';
  const sleeveArt = `<g transform="${readable}"><path d="${PACKERS_NUMBER_THREE}" transform="translate(195 329) skewX(-8) scale(.31 .132)" fill="${number}"/></g>${packersProfileNike(number, 443)}<g clip-path="url(#sleeve-boundary)">${bands}</g>`;

  const jerseyStart = template.indexOf('<g id="jersey"');
  const shapes = template
    .slice(jerseyStart)
    .match(
      /^(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
    );
  if (jerseyStart < sockStart || !shapes) throw new Error('Missing Packers jersey profile shape');
  const [, torso, sleeve] = shapes;
  const anatomy = (part: string) =>
    part
      .replaceAll('#445251', PACKERS_PALETTE[jersey])
      .replaceAll('#63716B', isGreen ? '#435E55' : '#ADB5B8');

  const legs = template
    .slice(sockStart, jerseyStart)
    .replace(
      /(<g id="sock"[^>]*>\s*<path[^>]*fill=")[^"]+/,
      `$1${socks === 'green' ? green : white}`
    )
    .replace(
      '</g>\n    <g id="cleat"',
      `${socks === 'green' ? '<rect x="190" y="1343" width="230" height="95" fill="#FFFFFF" clip-path="url(#sock-boundary)"/>' : ''}</g>\n    <g id="cleat"`
    )
    .replace(
      'fill="#EBDBB2" stroke="#8A9096"',
      `fill="${pants === 'gold' ? gold : white}" stroke="#8A9096"`
    )
    .replace('stroke="#B1A489"', `stroke="${seam}"`)
    .replace('height="389" fill="#445251"', `height="389" fill="${green}"`)
    .replace(
      'height="389" fill="#DAAF33"',
      `height="389" fill="${pants === 'gold' ? white : gold}"`
    );
  return (
    template.slice(0, helmetStart) +
    equipment +
    legs +
    `${anatomy(torso)}${collar}</g>${anatomy(sleeve)}${sleeveArt}</g></g></svg>`
  );
}

export function packersRegularViews(jersey: Jersey) {
  return {
    front: renderFront,
    helmet: renderFrontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      renderSide(view, combination, svg, jersey),
  };
}
