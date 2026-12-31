import {
  readableInProfile,
  shoulderNumberTransform,
  wrapSleevesOntoFront,
} from '../../core/front-wrap';
import { boundsOf } from '../../core/marks';

import { packersProfileTemplates } from '../../packers/views/rivalries';
import { JERSEY_NUMBER_THREE } from '../../../jersey-art';
import type { Combination } from '../../core/catalog';

import { SEAHAWKS_PALETTE as p } from '../parts';

import {
  type Kit,
  legs,
  bodies,
  legArt,
  helmetFront,
  sleeve,
  collar,
  shoulderBand,
} from '../marks/profile';
type View = keyof typeof packersProfileTemplates;
export function seahawksViews(kit: Kit) {
  const classic = kit === 'throwback',
    wave = kit === 'rivalries';
  const body = bodies[kit],
    band = kit === 'home' ? p.wolfGrey : p.navy;
  const sleeveArt = () => sleeve(kit, band);
  function front(svg: string) {
    const figure = svg.replace(
      /<path\b[^>]*data-layer-id="seahawks-(?:[^"]*pants-(?![^"]*(?:nike|nfl))|(?:throwback-)?sleeve-|jersey-[^"]+-shoulder-cap-)[^"]*"[^>]*>(?:<\/path>)?/g,
      ''
    );
    // Only the chest portion continues past the wrapped sleeve into the collar.
    const chest = figure.replace(
      /<path data-layer-id="seahawks-jersey-[^"]+-shoulder-band-(left|right)"[^>]*>(?:<\/path>)?/g,
      (_, side) =>
        `<path d="${shoulderBand}" fill="${band}" transform="${side === 'left' ? '' : 'translate(588 0) scale(-1 1)'}"/>`
    );
    const masked = wave
      ? chest
          .replace(
            /<path data-layer-id="seahawks-rivalries-soundwave-\d"[^>]*>(?:<\/path>)?/g,
            (path) => `<g clip-path="url(#seattle-chest)">${path}</g>`
          )
          .replace(
            '</svg>',
            '<defs><clipPath id="seattle-chest"><rect x="109" width="370" height="600"/></clipPath></defs></svg>'
          )
      : chest;
    return wrapSleevesOntoFront(masked, sleeveArt);
  }
  function side(view: View, combination: Combination, svg: string) {
    const mannequin = packersProfileTemplates[view].match(
      /^([\s\S]*?)<g transform="translate\(60\.25 -34\)[\s\S]*?(<g id="sock"[\s\S]*?)<g clip-path="url\(#leg-boundary\)">[\s\S]*?<\/g><\/g>\s*(<g id="jersey"[^>]*>\s*<path[^>]+\/>\s*<path[^>]+\/>)[\s\S]*?(<g id="sleeve"[^>]*>\s*<path[^>]+\/>)/
    );
    const helmet = svg.match(
      /<g transform="translate\(80\.25 11\) scale\(0\.5\)">([\s\S]*)<\/g><\/g><\/svg>$/
    );
    if (!mannequin || !helmet) throw new Error('Missing Seahawks profile geometry');
    const [, start, legsTemplate, torso, sleeveBase] = mannequin;
    const helmetArt = helmet[1];

    const pants = legs[combination.pants as keyof typeof legs];
    if (!pants) throw new Error('Unknown Seattle pants');
    const sock = classic
      ? p.throwbackRoyal
      : combination.socks === 'white'
        ? p.white
        : combination.socks === 'green'
          ? p.actionGreen
          : p.pantsNavy;
    const jerseyPaint = (part: string) =>
      part.replaceAll('#445251', body).replaceAll('#63716B', p.wolfGrey);
    const legShapes = legsTemplate
      .replace('#445251', sock)
      .replace('#EBDBB2', pants)
      .replace('#B1A489', p.wolfGrey);
    const numeral = wave
      ? ''
      : `<path d="${JERSEY_NUMBER_THREE}" transform="translate(0 1) ${shoulderNumberTransform(boundsOf(JERSEY_NUMBER_THREE))}" fill="${classic ? p.white : band}"/>`;
    return (
      start +
      `<g id="helmet" transform="translate(60.25 -34) scale(0.5)">${helmetArt}</g>` +
      legShapes +
      `<g clip-path="url(#leg-boundary)">${legArt(combination.pants)}</g></g>` +
      jerseyPaint(torso) +
      `<path d="${collar}" fill="none" stroke="${classic ? p.throwbackGreen : wave ? p.navy : p.green}" stroke-width="5"/></g>` +
      jerseyPaint(sleeveBase) +
      `<g clip-path="url(#sleeve-boundary)">${readableInProfile(view, numeral)}${sleeveArt()}</g>` +
      '</g></g></svg>'
    );
  }

  return { front, side, helmet: () => helmetFront(kit) };
}
