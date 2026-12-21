import { readFileSync } from 'node:fs';
import { BEARS_PALETTE, BEARS_SPEC } from '../parts';

const templates = {
  left: readFileSync(new URL('./home-left.svg', import.meta.url), 'utf8'),
  right: readFileSync(new URL('./home-right.svg', import.meta.url), 'utf8'),
};

export const homeFrontHelmet = readFileSync(new URL('./home-front-helmet.svg', import.meta.url));

function paint(key: string): string {
  const color = BEARS_PALETTE[key as keyof typeof BEARS_PALETTE];
  if (!color) throw new Error(`Unknown Bears paint: ${key}`);
  return color;
}

function band(x: number, y: number, width: number, height: number, color: string): string {
  return `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${paint(color)}"/>`;
}

export function bearsHomeSide(view: keyof typeof templates, pantsKey: string, socksKey: string) {
  const pants = BEARS_SPEC.pants[pantsKey];
  const socks = BEARS_SPEC.socks?.[socksKey];
  if (
    !pants ||
    !pants.stripes ||
    pants.stripes === 'none' ||
    !socks ||
    !socks.stripes ||
    socks.stripes === 'none'
  ) {
    throw new Error(`Bears Home has no profile for ${pantsKey} pants and ${socksKey} socks`);
  }

  const { edge, bands: sockBands } = socks.stripes;
  const tokens: Record<string, string> = {
    PANTS: paint(pants.body),
    PANTS_SEAM: pants.body === 'white' ? '#AAB0B8' : '#3C4B62',
    PANTS_BANDS: pants.stripes.bands
      .map(({ color }, i) => band(255 + 16 * i, 762, 16, 389, color))
      .join(''),
    SOCKS: paint(socks.color),
    SOCK_BANDS: sockBands
      .map(({ color }, i) => {
        const y = 1350 + 22 * i;
        const piping = edge && edge !== 'none' ? band(190, y - 2, 230, 17, edge) : '';
        return piping + band(190, y, 230, 13, color);
      })
      .join(''),
  };
  return templates[view].replace(/\{\{([A-Z_]+)\}\}/g, (_, token: string) => tokens[token]);
}

export function bearsHomeFront(svg: string): string {
  const clips = [
    '<clipPath id="home-wrap-left"><rect x="25" y="460" width="28" height="130"/></clipPath>',
    '<clipPath id="home-wrap-right"><rect x="535" y="460" width="28" height="130"/></clipPath>',
  ].join('');
  return svg
    .replace('</defs>', clips + '</defs>')
    .replace(/<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g, (path, id: string) => {
      if (
        /^bears-pants-.*-stripe-/.test(id) ||
        id === 'bears-gsh-white' ||
        id.includes('sleeve-nike-')
      ) {
        return '';
      }
      if (id.startsWith('bears-jersey-navy-stripe-')) {
        const side = id.endsWith('-left') ? 'left' : 'right';
        return `<g clip-path="url(#home-wrap-${side})">${path}</g>`;
      }
      const sockHoop = id.match(/^bears-socks-(navy|white)-hoop-(\d+)-/);
      if (sockHoop) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        const [, color, index] = sockHoop;
        const shift = color === 'navy' ? 93 - 6 * Number(index) : 95 - 2 * Number(index);
        return `<g${clip}><g transform="translate(0 ${shift})">${path.replace(clip, '')}</g></g>`;
      }
      if (id.includes('shoulder-number-')) {
        const clip = path.match(/ clip-path="[^"]+"/)?.[0] ?? '';
        return `<g${clip}><g transform="matrix(1 0 0 .52 0 192)">${path.replace(clip, '')}</g></g>`;
      }
      return path;
    });
}
