import { readFileSync } from 'node:fs';
import type { Combination } from '../../core/catalog';
import { NIKE_MARK } from '../../core/pants-logos';
import { ninersProfileSleeveBand } from '../marks/profile';
import { NINERS_NUMBER_THREE } from '../marks/numbers';
import { NINERS_PALETTE as colors } from '../parts';
import { packersProfileTemplates } from '../../packers/views/rivalries';

type View = keyof typeof packersProfileTemplates;
type Jersey = 'red' | 'white' | 'black' | 'throwback-red' | 'throwback-white';
const { red, white, gold, black } = colors;
const frontHelmet = readFileSync(
  new URL('../../packers/views/rivalries-front-helmet.svg', import.meta.url),
  'utf8'
);

function renderFrontHelmet({ helmet }: Combination) {
  const dark = helmet === 'black';
  return Buffer.from(
    frontHelmet
      .replaceAll('#EBDBB2', dark ? black : gold)
      .replaceAll('#EFDFB8', dark ? '#252932' : '#C3AA72')
      .replaceAll('#9F957F', dark ? '#444950' : '#877345')
      .replaceAll('#AAA08B', dark ? '#444950' : '#877345')
      .replace('fill="#445251"', `fill="${red}"`)
      .replace('#DAAF33', dark ? black : white)
      .replaceAll('#445251', dark ? gold : '#93989E')
      .replaceAll('#687976', dark ? '#897348' : '#666D74')
  );
}
function renderFront(svg: string) {
  const clips = ['left', 'right']
    .map(
      (side, i) =>
        `<clipPath id="sf-${side}"><rect x="${i ? 535 : 25}" y="460" width="28" height="130"/></clipPath>`
    )
    .join('');
  return svg
    .replace('</defs>', clips + '</defs>')
    .replace(/<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g, (path, id: string) => {
      if (id.startsWith('49ers-pants-') && id.includes('-stripe-')) return '';
      if (id.includes('-sleeve-nike-')) return '';
      if (id.includes('-shoulder-number-')) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
      }
      if (/^49ers-jersey-.+-stripe-/.test(id)) {
        const view = id.endsWith('-left') ? 'left' : 'right';
        return `<g clip-path="url(#sf-${view})">${path}</g>`;
      }
      return path;
    });
}
function renderSideHelmet(svg: string, view: View): string {
  const originalStart = '<g transform="translate(80.25 11) scale(0.5)">';
  const start = svg.indexOf(originalStart);
  const end = svg.lastIndexOf('</g></svg>');
  if (start < 0 || end < start) throw new Error('Missing renderer helmet geometry');
  return svg
    .slice(start, end)
    .replace(originalStart, '<g id="helmet" transform="translate(60.25 -34) scale(0.5)">')
    .replace(/<path data-layer-id="niners-[^"]*-crown-[^>]+><\/path>/g, '')
    .replace(/<path data-layer-id="niners-[^>]+><\/path>/g, (mark) =>
      view === 'left' ? `<g transform="translate(847 0) scale(-1 1)">${mark}</g>` : mark
    );
}
function renderSide(view: View, combination: Combination, svg: string, jersey: Jersey) {
  const { pants, socks } = combination;
  const dark = jersey === 'black';
  const body = dark ? black : jersey.endsWith('white') ? white : red;
  const ink = body === red ? white : red;
  const seam = pants === 'gold' ? '#877345' : pants === 'black' ? '#41444D' : '#ADB5B8';
  const template = packersProfileTemplates[view];
  const helmetStart = template.indexOf('<g transform="translate(60.25 -34)');
  const sockStart = template.indexOf('<g id="sock"');
  if (helmetStart < 0 || sockStart < helmetStart) throw new Error('Missing profile shape');
  const equipment = renderSideHelmet(svg, view);
  const bands = [471, 493, 515]
    .map((y) => `<path d="${ninersProfileSleeveBand(y)}" stroke="${ink}" stroke-width="13"/>`)
    .join('');
  // The template mirrors the entire profile. Keep the hook toward the chest on both sleeves.
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 60 / (x1 - x0);
  const thread = dark ? gold : ink;
  const edge = dark ? '#896D36' : ink === red ? '#790B12' : '#D8D8D8';
  const swoosh = `<path d="${NIKE_MARK.paths[0].d}" transform="translate(279 443) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${thread}" stroke="${edge}" stroke-width="${1 / scale}" stroke-linejoin="round"/>`;
  const number = jersey.startsWith('throwback')
    ? ''
    : `<g transform="${view === 'left' ? 'translate(550 0) scale(-1 1)' : ''}"><path d="${NINERS_NUMBER_THREE}" transform="translate(184 307) scale(.32 .16)" fill="${ink}" stroke="${dark ? gold : ink}" stroke-width="${dark ? 8 : 0}"/></g>`;
  const sleeveArt = `${number}${swoosh}<g clip-path="url(#sleeve-boundary)">${bands}</g>`;
  const jerseyStart = template.indexOf('<g id="jersey"');
  const shapes = template
    .slice(jerseyStart)
    .match(
      /^(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
    );
  if (jerseyStart < sockStart || !shapes) throw new Error('Missing jersey profile shape');
  const [, torso, sleeve] = shapes;
  const anatomy = (part: string) =>
    part
      .replaceAll('#445251', body)
      .replaceAll('#63716B', body === white ? '#ADB5B8' : dark ? '#41444D' : '#800000');

  const legs = template
    .slice(sockStart, jerseyStart)
    .replace(/(<g id="sock"[^>]*>\s*<path[^>]*fill=")[^"]+/, `$1${socks === 'red' ? red : white}`)
    .replace(
      'fill="#EBDBB2" stroke="#8A9096"',
      `fill="${colors[pants as keyof typeof colors]}" stroke="#8A9096"`
    )
    .replace('stroke="#B1A489"', `stroke="${seam}"`)
    .replace('height="389" fill="#445251"', `height="389" fill="${red}"`)
    .replace(
      'height="389" fill="#DAAF33"',
      `height="389" fill="${pants === 'gold' ? white : black}"`
    );
  return (
    template.slice(0, helmetStart) +
    equipment +
    legs +
    `${anatomy(torso)}</g>${anatomy(sleeve)}${sleeveArt}</g></g></svg>`
  );
}

export function ninersViews(jersey: Jersey) {
  return {
    front: renderFront,
    helmet: renderFrontHelmet,
    side: (view: View, combination: Combination, svg: string) =>
      renderSide(view, combination, svg, jersey),
  };
}
