import { placed } from '../../core/marks';
import type { PartLayer } from '../../core/parts';
import type { PatternDef } from '../../core/types';
import { seatedCrownStripe } from '../../core/shared';
import { LEFT_LEG_EDGE, LEG_EDGE_INSET } from '../../core/pants-spec';
import { vikingsHorn } from './construction';

const fill = (id: string, surface: PartLayer['surface'], d: string, color: string): PartLayer => ({
  id,
  surface,
  d,
  clip: true,
  kind: 'fill',
  fill: color,
});

// Top of the plaited band on the sleeve; the sleeve pattern is anchored here so a whole row of
// plait sits inside the band.
const SLEEVE_PLAIT_TOP = 486;

// Three gold strands plaited on purple across a 34-unit band, one full twist every 30 units. Each
// strand is a sine ribbon a third of a twist behind the last; at every crossing the strand heading
// down is redrawn on top of a purple gap so the crossings read as over-and-under knotwork.
const PLAIT_WIDTH = 30;
const PLAIT_HEIGHT = 34;
const STRAND_HALF = 3.2;
const PHASES = [0, PLAIT_WIDTH / 3, (2 * PLAIT_WIDTH) / 3];
const angle = (x: number, phase: number) => ((x + phase) / PLAIT_WIDTH) * 2 * Math.PI;
const ribbon = (phase: number, from: number, to: number, half: number) => {
  const y = (x: number) => PLAIT_HEIGHT / 2 + (PLAIT_HEIGHT / 2 - 4) * Math.cos(angle(x, phase));
  const xs = Array.from({ length: 13 }, (_, i) => from + ((to - from) * i) / 12);
  const r = (v: number) => Math.round(v * 100) / 100;
  const top = xs.map((x, i) => `${i === 0 ? 'M' : 'L'}${r(x)},${r(y(x) - half)}`);
  const bottom = [...xs].reverse().map((x) => `L${r(x)},${r(y(x) + half)}`);
  return `${top.join(' ')} ${bottom.join(' ')} Z`;
};
// Two strands cross where their cosines agree: x = (n * width - phaseA - phaseB) / 2.
const CROSSINGS = PHASES.flatMap((a, i) =>
  PHASES.slice(i + 1).flatMap((b) =>
    [-1, 0, 1, 2, 3].map((n) => {
      const x = (n * PLAIT_WIDTH - a - b) / 2;
      return { x, over: Math.sin(angle(x, a)) < 0 ? a : b };
    })
  )
).filter(({ x }) => x > -4 && x < PLAIT_WIDTH + 4);
const PLAIT_SHAPES = [
  {
    d: `M0,0 L${PLAIT_WIDTH},0 L${PLAIT_WIDTH},${PLAIT_HEIGHT} L0,${PLAIT_HEIGHT} Z`,
    fill: 'purpleDynasty',
  },
  ...PHASES.map((phase) => ({
    d: ribbon(phase, -1, PLAIT_WIDTH + 1, STRAND_HALF),
    fill: 'metallicGold',
  })),
  ...CROSSINGS.flatMap(({ x, over }) => [
    { d: ribbon(over, x - 1.8, x + 1.8, STRAND_HALF + 1.2), fill: 'purpleDynasty' },
    { d: ribbon(over, x - 2.4, x + 2.4, STRAND_HALF), fill: 'metallicGold' },
  ]),
];

// The sleeve band as nested outlines inset `o` from the outer one: straight from the body side,
// closing in a point toward the outer edge of the sleeve. Drawn for the right sleeve and mirrored
// about x = 294 for the left.
const BAND_TOP = 478;
const BAND_BOTTOM = 528;
const bandOutline = (o: number, mirror: boolean) => {
  const [top, bottom, mid] = [BAND_TOP + o, BAND_BOTTOM - o, (BAND_TOP + BAND_BOTTOM) / 2];
  const [start, shoulder, tip] = [492, 526 - 0.5 * o, 556 - 1.7 * o];
  const bend = shoulder + (tip - shoulder) * 0.6;
  const x = (v: number) => String(Math.round((mirror ? 588 - v : v) * 100) / 100);
  return (
    `M${x(start)},${top} L${x(shoulder)},${top} Q${x(bend)},${top} ${x(tip)},${mid} ` +
    `Q${x(bend)},${bottom} ${x(shoulder)},${bottom} L${x(start)},${bottom} Z`
  );
};
const sleeveBand = (id: string, o: number, color: string): PartLayer[] => [
  fill(`${id}-left`, 'sleeve-left', bandOutline(o, true), color),
  fill(`${id}-right`, 'sleeve-right', bandOutline(o, false), color),
];

// The sleeve band, outside in: a gold-piped ivory border around the plait on purple.
export const VIKINGS_RIVALRIES_SLEEVES = placed([
  ...sleeveBand('vikings-rivalries-sleeve-gold-outer', 0, 'metallicGold'),
  ...sleeveBand('vikings-rivalries-sleeve-ivory', 1.5, 'ivory'),
  ...sleeveBand('vikings-rivalries-sleeve-gold-inner', 5, 'metallicGold'),
  ...sleeveBand('vikings-rivalries-sleeve-purple', 6.5, 'purpleDynasty'),
  ...sleeveBand(
    'vikings-rivalries-sleeve-plait',
    SLEEVE_PLAIT_TOP - BAND_TOP,
    'pattern:vikings-plait-sleeve'
  ),
]);

// The chest word in ivory, centred above the numeral.
export const VIKINGS_RIVALRIES_WORDMARK = placed([
  fill(
    'vikings-rivalries-wordmark',
    'jersey',
    'M273.48,513.34 L270.27,529.0 L268.29,529.0 L265.1,513.34 L267.47,513.34 L269.26,524.27 L269.3,524.27 L271.1,513.34 ZM275.39,529.0 L275.39,513.34 L277.63,513.34 L277.63,529.0 ZM280.31,529.0 L280.31,513.34 L282.56,513.34 L282.56,520.49 L282.6,520.49 L285.88,513.34 L288.12,513.34 L285.06,519.61 L288.69,529.0 L286.32,529.0 L283.76,522.05 L282.56,524.31 L282.56,529.0 ZM290.25,529.0 L290.25,513.34 L292.49,513.34 L292.49,529.0 ZM295.08,529.0 L295.08,513.34 L297.24,513.34 L300.63,522.77 L300.67,522.77 L300.67,513.34 L302.92,513.34 L302.92,529.0 L300.8,529.0 L297.37,519.58 L297.33,519.58 L297.33,529.0 ZM305.31,517.03 Q305.31,516.09 305.64,515.36 Q305.97,514.63 306.52,514.15 Q307.04,513.69 307.72,513.45 Q308.39,513.2 309.07,513.2 Q309.75,513.2 310.42,513.45 Q311.09,513.69 311.64,514.15 Q312.17,514.63 312.5,515.36 Q312.83,516.09 312.83,517.03 L312.83,517.82 L310.59,517.82 L310.59,517.03 Q310.59,516.22 310.14,515.83 Q309.69,515.45 309.07,515.45 Q308.45,515.45 308.0,515.83 Q307.55,516.22 307.55,517.03 L307.55,525.3 Q307.55,526.12 308.0,526.5 Q308.45,526.89 309.07,526.89 Q309.69,526.89 310.14,526.5 Q310.59,526.12 310.59,525.3 L310.59,522.36 L308.81,522.36 L308.81,520.38 L312.83,520.38 L312.83,525.3 Q312.83,526.29 312.5,527.0 Q312.17,527.7 311.64,528.16 Q311.09,528.65 310.42,528.89 Q309.75,529.13 309.07,529.13 Q308.39,529.13 307.72,528.89 Q307.04,528.65 306.52,528.16 Q305.97,527.7 305.64,527.0 Q305.31,526.29 305.31,525.3 ZM322.57,517.85 L320.33,517.85 L320.33,517.34 Q320.33,516.57 319.96,516.01 Q319.6,515.45 318.74,515.45 Q318.28,515.45 318.0,515.62 Q317.71,515.8 317.53,516.06 Q317.36,516.35 317.29,516.71 Q317.23,517.08 317.23,517.47 Q317.23,517.93 317.26,518.24 Q317.29,518.55 317.42,518.79 Q317.56,519.03 317.81,519.21 Q318.06,519.39 318.5,519.56 L320.22,520.24 Q320.96,520.53 321.43,520.91 Q321.89,521.3 322.15,521.81 Q322.39,522.33 322.48,523.0 Q322.57,523.68 322.57,524.53 Q322.57,525.52 322.37,526.37 Q322.18,527.22 321.74,527.81 Q321.27,528.43 320.52,528.78 Q319.78,529.13 318.7,529.13 Q317.88,529.13 317.18,528.85 Q316.48,528.56 315.97,528.05 Q315.46,527.55 315.17,526.88 Q314.87,526.21 314.87,525.41 L314.87,524.58 L317.12,524.58 L317.12,525.28 Q317.12,525.9 317.48,526.39 Q317.84,526.89 318.7,526.89 Q319.27,526.89 319.59,526.72 Q319.91,526.56 320.08,526.25 Q320.26,525.94 320.29,525.51 Q320.33,525.08 320.33,524.56 Q320.33,523.94 320.28,523.54 Q320.24,523.15 320.11,522.91 Q319.95,522.66 319.7,522.51 Q319.45,522.36 319.03,522.18 L317.42,521.52 Q315.97,520.93 315.48,519.95 Q314.98,518.97 314.98,517.49 Q314.98,516.61 315.22,515.82 Q315.46,515.03 315.95,514.46 Q316.41,513.89 317.13,513.54 Q317.84,513.2 318.83,513.2 Q319.67,513.2 320.36,513.51 Q321.05,513.82 321.56,514.33 Q322.57,515.38 322.57,516.75 Z',
    'ivory'
  ),
]);

// SKOL in Younger Futhark runes on the inside back of the collar.
export const VIKINGS_RIVALRIES_COLLAR_RUNES = placed([
  fill(
    'vikings-rivalries-collar-runes',
    'collar',
    'M280.82,403.04 L279.51,403.56 L279.51,403.17 L279.77,403.07 L279.77,397.09 L275.62,399.86 L275.22,399.71 L275.22,393.38 L274.96,393.48 L274.96,393.1 L276.26,392.58 L276.26,392.96 L276.0,393.07 L276.0,399.29 L280.55,396.24 L280.55,402.76 L280.82,402.65 ZM291.31,393.14 L290.62,393.72 L289.89,393.36 L285.63,397.96 L285.63,402.76 L285.89,402.65 L285.89,403.04 L284.59,403.56 L284.59,403.17 L284.85,403.07 L284.85,393.38 L284.59,393.48 L284.59,393.1 L285.89,392.58 L285.89,392.96 L285.63,393.07 L285.63,397.57 L290.21,392.63 ZM303.14,400.7 L301.73,401.63 L299.26,399.76 L299.26,402.76 L299.52,402.65 L299.52,403.04 L298.22,403.56 L298.22,403.17 L298.48,403.07 L298.48,399.17 L295.53,396.93 L294.76,397.46 L294.61,397.22 L296.01,396.3 L298.48,398.16 L298.48,397.14 L295.53,394.9 L294.76,395.43 L294.61,395.19 L296.01,394.27 L298.48,396.12 L298.48,393.38 L298.22,393.48 L298.22,393.1 L299.52,392.58 L299.52,392.96 L299.26,393.07 L299.26,396.71 L302.21,398.94 L302.99,398.42 L303.14,398.67 L301.73,399.6 L299.26,397.72 L299.26,398.74 L302.21,400.97 L302.99,400.45 ZM313.43,395.79 L312.03,396.71 L307.7,393.99 L307.7,402.76 L307.96,402.65 L307.96,403.04 L306.66,403.56 L306.66,403.17 L306.92,403.07 L306.92,393.51 L306.77,393.41 L307.45,392.82 L312.47,396.1 L313.29,395.54 Z',
    'ivory'
  ),
]);

// The legs mirror about x = 294.
const LEG_MIRROR_X = 588;

// The band between offsets `from` and `to` inside the leg's outer silhouette, waist to hem.
const legEdgeBand = (id: string, from: number, to: number, color: string): PartLayer[] =>
  (['left', 'right'] as const).map((side) => {
    const at =
      (offset: number) =>
      ([x, y]: readonly [number, number]) => {
        const lx = x + LEG_EDGE_INSET + offset;
        return `${Math.round((side === 'left' ? lx : LEG_MIRROR_X - lx) * 100) / 100},${y}`;
      };
    const points = [...LEFT_LEG_EDGE.map(at(from)), ...[...LEFT_LEG_EDGE].reverse().map(at(to))];
    return fill(`${id}-${side}`, `leg-${side}`, `M${points.join(' L')} Z`, color);
  });

// The side stripe, outer edge inward: a gold-piped ivory stripe, the plait on purple, a gold-piped
// ivory stripe.
export const VIKINGS_RIVALRIES_PANTS_STRIPE = placed([
  ...legEdgeBand('vikings-rivalries-pants-gold-outer', 0, 3.5, 'metallicGold'),
  ...legEdgeBand('vikings-rivalries-pants-ivory-outer', 0.8, 2.7, 'ivory'),
  ...legEdgeBand('vikings-rivalries-pants-plait', 4.3, 12.3, 'pattern:vikings-plait-leg'),
  ...legEdgeBand('vikings-rivalries-pants-gold-inner', 13.1, 16.6, 'metallicGold'),
  ...legEdgeBand('vikings-rivalries-pants-ivory-inner', 13.9, 15.8, 'ivory'),
]);

// The centre stripe, top of the shell down: gold-piped ivory, a gold plait band edged in purple,
// gold-piped ivory; the ivory horn edged in gold with a gold crescent.
export const VIKINGS_RIVALRIES_HELMET = placed([
  ...seatedCrownStripe([
    { id: 'vikings-rivalries-crown-gold-1', fill: 'metallicGold', weight: 1 },
    { id: 'vikings-rivalries-crown-ivory-1', fill: 'ivory', weight: 2 },
    { id: 'vikings-rivalries-crown-gold-2', fill: 'metallicGold', weight: 1 },
    { id: 'vikings-rivalries-crown-purple-1', fill: 'purpleDynasty', weight: 0.8 },
    { id: 'vikings-rivalries-crown-plait', fill: 'metallicGold', weight: 2.4 },
    { id: 'vikings-rivalries-crown-purple-2', fill: 'purpleDynasty', weight: 0.8 },
    { id: 'vikings-rivalries-crown-gold-3', fill: 'metallicGold', weight: 1 },
    { id: 'vikings-rivalries-crown-ivory-2', fill: 'ivory', weight: 2 },
    { id: 'vikings-rivalries-crown-gold-4', fill: 'metallicGold', weight: 1 },
  ]),
  ...vikingsHorn('ivory', 'metallicGold', 'metallicGold').layers,
]);

// Chest numeral height on the jersey; the facets below stretch with the glyph from its top.
export const VIKINGS_RIVALRIES_NUMBER_HEIGHT = 175;
const NUMBER_TOP = 539;
// Authored height of the glyph in numbers.ts.
const NUMBER_SCALE = VIKINGS_RIVALRIES_NUMBER_HEIGHT / 155;
const stretched = (d: string) => {
  let index = 0;
  return d.replace(/-?\d+(?:\.\d+)?/g, (value) =>
    index++ % 2 === 1
      ? String(Math.round((NUMBER_TOP + (Number(value) - NUMBER_TOP) * NUMBER_SCALE) * 100) / 100)
      : value
  );
};

// The shaded half of each chiseled stroke: the right half of the upright strokes and the lower
// half of the bars, so every stroke reads as a ridge lit from the upper left.
const NUMBER_FACETS = [
  'M329.5,542.5 L347,560 L347,603 L337,616.5 L347,630 L347,673 L329.5,690.5 Z',
  'M258.5,552 L329.5,552 L329.5,565 L276,565 L276,583 L258.5,583 Z',
  'M280,616.5 L329.5,616.5 L329.5,629 L280,629 Z',
  'M258.5,650 L276,650 L276,681 L329.5,681 L329.5,690.5 L326,694 L262,694 L249,681 L258.5,681 Z',
];

// The numeral face as a fill: ivory with the shaded facets, one tile larger than the numeral so it
// never repeats inside it.
export const VIKINGS_RIVALRIES_NUMBER_PATTERN: PatternDef = {
  width: 600,
  height: 900,
  shapes: [
    { d: 'M0,0 L600,0 L600,900 L0,900 Z', fill: 'ivory' },
    ...NUMBER_FACETS.map((d) => ({ d: stretched(d), fill: 'ivoryShade' })),
  ],
};

export const VIKINGS_RIVALRIES_PATTERNS: Record<string, PatternDef> = {
  'vikings-plait-sleeve': {
    width: PLAIT_WIDTH,
    height: PLAIT_HEIGHT,
    transform: `translate(0,${SLEEVE_PLAIT_TOP})`,
    shapes: PLAIT_SHAPES,
  },
  // The same plait turned to run down the leg at a smaller scale.
  'vikings-plait-leg': {
    width: PLAIT_WIDTH,
    height: PLAIT_HEIGHT,
    transform: 'rotate(90) scale(0.4)',
    shapes: PLAIT_SHAPES,
  },
  'vikings-number-bevel': VIKINGS_RIVALRIES_NUMBER_PATTERN,
};
