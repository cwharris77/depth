import { readFileSync } from 'node:fs';
import { packersProfileNike } from '../marks/profile';
import { PACKERS_PALETTE } from '../parts';

export const packersProfileTemplates = {
  left: readFileSync(new URL('./rivalries-left.svg', import.meta.url), 'utf8'),
  right: readFileSync(new URL('./rivalries-right.svg', import.meta.url), 'utf8'),
};

export const packersRivalriesFrontHelmet = readFileSync(
  new URL('./rivalries-front-helmet.svg', import.meta.url)
);

export function packersRivalriesSide(
  view: keyof typeof packersProfileTemplates,
  pants: string,
  socks: string
) {
  if (pants !== 'alabaster' || socks !== 'rivalries') {
    throw new Error(`No Packers Rivalries profile for ${pants} pants and ${socks} socks`);
  }
  return packersProfileTemplates[view].replace(
    '{{SLEEVE_NIKE}}',
    packersProfileNike(PACKERS_PALETTE.rivalriesGold, 445)
  );
}

export function packersRivalriesFront(svg: string): string {
  const clips = [
    '<clipPath id="rivalries-wrap-left"><rect x="25" y="460" width="28" height="130"/></clipPath>',
    '<clipPath id="rivalries-wrap-right"><rect x="535" y="460" width="28" height="130"/></clipPath>',
  ].join('');
  return svg
    .replace('</defs>', clips + '</defs>')
    .replace(/<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g, (path, id: string) => {
      if (
        id.startsWith('packers-pants-alabaster-stripe-') ||
        id.includes('rivalries-sleeve-nike-')
      ) {
        return '';
      }
      if (id.includes('rivalries-shoulder-number-')) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .54 0 183)">${path.replace(clip, '')}</g></g>`;
      }
      if (/rivalries-(stripe|sleeve-(sawtooth|lattice))-/.test(id)) {
        const side = id.endsWith('-left') ? 'left' : 'right';
        return `<g clip-path="url(#rivalries-wrap-${side})">${path}</g>`;
      }
      return path;
    });
}
