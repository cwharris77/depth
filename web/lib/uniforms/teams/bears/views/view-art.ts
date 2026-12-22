import { readFileSync } from 'node:fs';
import type { Combination } from '../../core/catalog';
import { BEARS_NUMBER_THREE } from '../marks/numbers';
import { orangeHelmetDetails, sleeveBandPath } from '../marks/profile';
import { BEARS_PALETTE, BEARS_SPEC } from '../parts';

const templates = {
  left: readFileSync(new URL('./home-left.svg', import.meta.url), 'utf8'),
  right: readFileSync(new URL('./home-right.svg', import.meta.url), 'utf8'),
};

const helmetPaint = {
  HELMET_0B162A_892602: ['#0B162A', '#892602'],
  HELMET_0B162A_972A02: ['#0B162A', '#972A02'],
  HELMET_0C172B_9B2B02: ['#0C172B', '#9B2B02'],
  HELMET_0D182C_9F2C02: ['#0D182C', '#9F2C02'],
  HELMET_0E192D_A32E02: ['#0E192D', '#A32E02'],
  HELMET_0F1A2E_A72F02: ['#0F1A2E', '#A72F02'],
  HELMET_101B2F_AA3003: ['#101B2F', '#AA3003'],
  HELMET_111C30_AE3103: ['#111C30', '#AE3103'],
  HELMET_111C30_B03103: ['#111C30', '#B03103'],
  HELMET_121D31_B23203: ['#121D31', '#B23203'],
  HELMET_121D31_B43203: ['#121D31', '#B43203'],
  HELMET_131E32_B83403: ['#131E32', '#B83403'],
  HELMET_141F33_BA3403: ['#141F33', '#BA3403'],
  HELMET_152034_BE3503: ['#152034', '#BE3503'],
  HELMET_152034_C03603: ['#152034', '#C03603'],
  HELMET_162135_C23603: ['#162135', '#C23603'],
  HELMET_172236_C63703: ['#172236', '#C63703'],
  HELMET_172236_C83803: ['#172236', '#C83803'],
  HELMET_192438_CE3A03: ['#192438', '#CE3A03'],
  HELMET_1B263A_D63C03: ['#1B263A', '#D63C03'],
  HELMET_1F2A3E_E64003: ['#1F2A3E', '#E64003'],
  HELMET_1F2A3E_E94104: ['#1F2A3E', '#E94104'],
  HELMET_202B3F_ED4204: ['#202B3F', '#ED4204'],
  HELMET_C83803_0B162A: ['#C83803', '#0B162A'],
} as const;

const navyFrontHelmet = readFileSync(new URL('./home-front-helmet.svg', import.meta.url), 'utf8');

function paint(key: string): string {
  const color = BEARS_PALETTE[key as keyof typeof BEARS_PALETTE];
  if (!color) throw new Error(`Unknown Bears paint: ${key}`);
  return color;
}

function band(x: number, y: number, width: number, height: number, color: string): string {
  return `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${paint(color)}"/>`;
}

const pantsSeam: Record<string, string> = { white: '#AAB0B8', navy: '#3C4B62', orange: '#AC7458' };

type BearsJersey = 'navy' | 'white' | 'orange' | 'rivalries';

export function bearsSide(
  view: keyof typeof templates,
  { pants: pantsKey, socks: socksKey, helmet }: Combination,
  jersey: BearsJersey
) {
  const pants = BEARS_SPEC.pants[pantsKey];
  const socks = socksKey && BEARS_SPEC.socks?.[socksKey];
  if (
    !pants ||
    !pants.stripes ||
    pants.stripes === 'none' ||
    !socks ||
    !socks.stripes ||
    socks.stripes === 'none'
  ) {
    throw new Error(`No Bears profile for ${pantsKey} pants and ${socksKey} socks`);
  }

  const seam = pantsSeam[pants.body];
  if (!seam) throw new Error(`No Bears profile seam paint for ${pants.body}`);

  const { edge, bands: sockBands } = socks.stripes;
  const tokens: Record<string, string> = {
    PANTS: paint(pants.body),
    PANTS_SEAM: seam,
    PANTS_BANDS: pants.stripes.bands
      .map(({ color }, i) => band(255 + 16 * i, 762, 16, 389, color))
      .join(''),
    SOCKS: paint(socks.color),
    SOCK_BANDS: sockBands
      .map(({ color }, i) => {
        if (jersey === 'rivalries') return band(190, 1255 + 16 * i, 230, 8, color);
        const y = 1350 + 22 * i;
        const piping = edge && edge !== 'none' ? band(190, y - 2, 230, 17, edge) : '';
        return piping + band(190, y, 230, 13, color);
      })
      .join(''),
  };
  const template = templates[view].replace(/\{\{([A-Z0-9_]+)\}\}/g, (_, token: string) => {
    if (token in helmetPaint) {
      const paints = helmetPaint[token as keyof typeof helmetPaint];
      return paints[helmet === 'orange-c' ? 1 : 0];
    }
    return tokens[token];
  });
  if (jersey === 'navy') return template;

  const svg =
    helmet === 'orange-c'
      ? template.replace(
          '<g id="sock"',
          `${orangeHelmetDetails(jersey === 'rivalries')}<g id="sock"`
        )
      : template;
  return projectJersey(svg, jersey, view);
}

export function bearsFront(svg: string): string {
  const clips = [
    '<clipPath id="home-wrap-left"><rect x="25" y="460" width="28" height="130"/></clipPath>',
    '<clipPath id="home-wrap-right"><rect x="535" y="460" width="28" height="130"/></clipPath>',
  ].join('');
  return svg
    .replace('</defs>', clips + '</defs>')
    .replace(/<path\b[^>]*data-layer-id="([^"]+)"[^>]*>(?:<\/path>)?/g, (path, id: string) => {
      if (
        /^bears-pants-.*-stripe-/.test(id) ||
        /^bears-gsh-/.test(id) ||
        id.includes('sleeve-nike-')
      ) {
        return '';
      }
      if (
        /^bears-jersey-(navy|white|orange)-stripe-|^bears-rivalries-sleeve-(bars|piping)-/.test(id)
      ) {
        const side = id.endsWith('-left') ? 'left' : 'right';
        return `<g clip-path="url(#home-wrap-${side})">${path}</g>`;
      }
      const sockHoop = id.match(/^bears-socks-(navy|white|orange)-hoop-(\d+)-/);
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

function projectJersey(
  svg: string,
  jersey: Exclude<BearsJersey, 'navy'>,
  view: keyof typeof templates
): string {
  const isWhite = jersey === 'white';
  const isRivalries = jersey === 'rivalries';
  const body = isRivalries ? 'navy' : jersey;
  const jerseyStart = svg.indexOf('<g id="jersey"');
  const profile = svg.slice(0, jerseyStart);
  let uniform = svg.slice(jerseyStart).replace('fill="#0B162A"', `fill="${paint(body)}"`);
  const contour = isWhite ? '#AAB0B8' : '#963405';
  if (!isRivalries) {
    uniform = uniform
      .replaceAll('#394658', contour)
      .replace('#0E1B31', isWhite ? '#F3F4F6' : '#D14108');
  }

  const nike = isRivalries ? 'orange' : 'navy';
  uniform = uniform.replace(
    /(transform="translate\(752 -652\) scale\(-1.25 1.23\)" fill=")[^"]+/,
    `$1${paint(nike)}`
  );

  const sleeveBands = isRivalries
    ? [219, 265, 311]
        .map((x) => band(x, 455, 26, 70, 'white') + band(x + 5, 455, 16, 70, 'orange'))
        .join('') + band(198, 525, 159, 19, 'orange')
    : [455, 484, 513]
        .map((y, index) => {
          const d = sleeveBandPath(y, view === 'left' && index === 1);
          const color = isWhite && index === 1 ? 'orange' : 'navy';
          const piping = isWhite
            ? ''
            : `<path d="${d}" fill="none" stroke="#FFFFFF" stroke-width="19"/>`;
          return piping + `<path d="${d}" fill="none" stroke="${paint(color)}" stroke-width="11"/>`;
        })
        .join('');

  uniform = uniform
    .replace(/(<g clip-path="url\(#sleeve-boundary\)">)[\s\S]*?(<\/g>)/, `$1${sleeveBands}$2`)
    .replace(/<path data-layer-id="bears-gsh-white"[^>]*\/>/, (mark) => {
      if (isRivalries) return '';
      if (!isWhite) return mark.replace('stroke="#C83803"', 'stroke="#0B162A"');
      return mark.replace('fill="#FFFFFF"', 'fill="#0B162A"');
    });

  if (!isRivalries) {
    const readable = view === 'left' ? 'translate(550 0) scale(-1 1)' : '';
    const numeral = `<g transform="${readable}"><path d="${BEARS_NUMBER_THREE}" transform="translate(193 334) skewX(-9) scale(.29 .093)" fill="${paint(isWhite ? 'navy' : 'white')}" stroke="${paint(isWhite ? 'orange' : 'navy')}" stroke-width="5" paint-order="stroke fill"/></g>`;
    uniform = uniform.replace(
      '<g clip-path="url(#sleeve-boundary)">',
      numeral + '<g clip-path="url(#sleeve-boundary)">'
    );
  }
  return profile + uniform;
}

export function bearsFrontHelmet({ helmet }: Combination, jersey: BearsJersey): Buffer {
  if (helmet !== 'orange-c') return Buffer.from(navyFrontHelmet);
  const shell = navyFrontHelmet
    .replace('fill="#0B162A" stroke="#314258"', 'fill="#C83803" stroke="#9B2B02"')
    .replace('fill="#101E32" stroke="#344660"', 'fill="#E14003" stroke="#AA3003"')
    .replace('stroke="#364B65"', 'stroke="#A72F02"')
    .replace('translate(257 91)', 'translate(257 89)');
  return Buffer.from(
    jersey === 'rivalries'
      ? shell.replace('aria-label="BEARS" fill="#C83803"', 'aria-label="BEARS" fill="#0B162A"')
      : shell.replace(
          'aria-label="BEARS" fill="#C83803"',
          'aria-label="BEARS" fill="#C83803" stroke="#0B162A" stroke-width="1.4" paint-order="stroke fill"'
        )
  );
}

export function bearsViewArt(jersey: BearsJersey) {
  return {
    front: bearsFront,
    helmet: (combination: Combination) => bearsFrontHelmet(combination, jersey),
    side: (view: keyof typeof templates, combination: Combination) =>
      bearsSide(view, combination, jersey),
  };
}
