import { placed } from '../../core/marks';
import type { PatternDef } from '../../core/types';
import type { PartLayer } from '../../core/parts';
import { seatedCrownStripe } from '../../core/shared';
import { LIONS_DECAL_PATHS } from './decal';

// A small diagonal weave standing in for carbon fibre.
export const LIONS_CARBON_PATTERNS: Record<string, PatternDef> = {
  'lions-carbon': {
    width: 7,
    height: 7,
    shapes: [
      { d: 'M0,0 H7 V7 H0 Z', fill: 'carbon' },
      { d: 'M0,7 L7,0 L7,3 L3,7 Z M0,0 L3,0 L0,3 Z', fill: 'carbonWeave' },
    ],
  },
};

// A curved carbon claw on each shoulder with a blue wedge tapering along its outer edge.
export const LIONS_RIVALRIES_SHOULDERS = placed([
  {
    id: 'lions-rivalries-wedge-left',
    surface: 'jersey',
    kind: 'fill',
    fill: 'blue',
    clip: true,
    d: 'M52,414 L108,408 C122,436 142,460 170,481 C128,464 90,440 52,414 Z',
  },
  {
    id: 'lions-rivalries-stripe-left',
    surface: 'jersey',
    kind: 'fill',
    fill: 'pattern:lions-carbon',
    clip: true,
    d: 'M104,398 L134,396 C144,428 166,456 190,473 C200,480 210,486 224,489 L216,501 C198,500 180,491 164,477 C138,454 116,428 104,398 Z',
  },
  {
    id: 'lions-rivalries-wedge-right',
    surface: 'jersey',
    kind: 'fill',
    fill: 'blue',
    clip: true,
    d: 'M536,414 L480,408 C466,436 446,460 418,481 C460,464 498,440 536,414 Z',
  },
  {
    id: 'lions-rivalries-stripe-right',
    surface: 'jersey',
    kind: 'fill',
    fill: 'pattern:lions-carbon',
    clip: true,
    d: 'M484,398 L454,396 C444,428 422,456 398,473 C388,480 378,486 364,489 L372,501 C390,500 408,491 424,477 C450,454 472,428 484,398 Z',
  },
]);

// The chest word, drawn as its own letterforms because no available font has its head spurs.
export const LIONS_RIVALRIES_CHEST = placed([
  {
    id: 'lions-rivalries-chest',
    surface: 'jersey',
    kind: 'fill',
    fill: 'blue',
    clip: true,
    d: 'M230.99,500.65 L246.74,500.79 Q249.97,501.37 250.32,504.59 L248.89,523.56 Q248.53,525.71 246.39,526.28 L231.14,525.85 L232.71,504.59 Q232.42,502.08 230.99,500.65 Z M238.51,507.67 L237.58,519.48 L241.16,519.48 Q242.3,519.48 242.66,518.55 L243.74,507.67 Z M250.9,501.01 L269.08,501.15 L268.44,507.67 L258.34,507.67 L258.06,510.53 L264.64,510.68 L264.07,516.76 L257.63,516.62 L257.34,519.98 L267.22,520.2 L266.94,527 L251.18,526.43 L252.47,505.31 Q252.33,502.44 250.9,501.01 Z M270.52,501.01 L288.13,501.15 L287.56,508.31 L282.54,508.31 L281.11,523.56 Q281.11,525.71 282.4,527 L274.1,526.71 L275.96,508.31 L270.23,507.45 Z M289.7,500.65 L305.31,500.79 Q307.96,501.37 307.75,504.59 L306.89,512.82 Q306.53,514.97 304.6,515.54 Q306.17,516.76 306.03,519.27 L305.6,523.56 Q305.81,525.71 307.46,527.29 L299.73,527.14 L300.3,519.27 Q300.3,518.26 299.16,518.26 L294.36,518.19 L293.28,527 L287.7,526.86 L289.35,504.59 Q289.2,502.08 289.7,500.65 Z M295.07,507.24 L294.57,512.25 L300.8,512.25 L301.3,507.31 Z M308.68,500.79 L326.58,500.29 Q328.73,501.37 328.37,504.59 L327.51,515.69 L326.08,527 L310.47,526.86 Q308.68,525.71 308.53,523.92 L310.11,504.59 Q310.11,502.44 308.68,500.79 Z M316.05,507.45 L314.76,519.98 L320.64,519.98 L321.57,507.45 Z M329.8,500.29 L337.82,500.51 L336.1,523.56 Q335.89,525.71 336.82,527.29 L328.51,527 L330.16,502.08 Z M339.11,500.44 L356.72,500.58 L356.15,507.74 L351.14,507.74 L349.7,522.99 Q349.7,525.14 350.99,526.43 L342.69,526.14 L344.55,507.74 L338.82,506.88 Z',
  },
]);

// The inside-neck line on the blue back band, in the same letterforms as the chest word.
export const LIONS_RIVALRIES_COLLAR_LABEL = placed([
  {
    id: 'lions-rivalries-collar-label',
    surface: 'collar',
    kind: 'fill',
    fill: 'white',
    clip: true,
    d: 'M240,390.26 L246.14,389.85 Q247.4,389.97 247.54,391.18 L246.98,398.37 Q246.84,399.19 246,399.47 L240.06,399.76 L240.67,391.69 Q240.56,390.76 240,390.26 Z M242.93,392.68 L242.57,397.16 L243.97,397.05 Q244.41,397.02 244.55,396.66 L244.97,392.52 Z M248.49,389.76 L255.58,389.37 L255.33,391.84 L251.39,392.08 L251.28,393.17 L253.85,393.06 L253.63,395.37 L251.12,395.47 L251,396.75 L254.86,396.59 L254.75,399.16 L248.6,399.34 L249.1,391.34 Q249.05,390.26 248.49,389.76 Z M256.53,389.26 L263.63,388.95 L263.38,391.42 L259.44,391.61 L259.33,392.7 L261.9,392.62 L261.67,394.93 L259.16,395 L258.82,398.93 L256.45,398.96 L257.15,390.84 Q257.09,389.77 256.53,389.26 Z M264.58,388.85 L271.67,388.63 L271.42,391.09 L267.48,391.24 L267.37,392.33 L269.94,392.28 L269.72,394.58 L267.2,394.63 L267.09,395.9 L270.94,395.84 L270.83,398.4 L264.69,398.43 L265.19,390.45 Q265.14,389.37 264.58,388.85 Z M272.62,388.41 L279.6,388.27 Q280.58,388.47 280.5,389.69 L279.74,398.15 L276.81,398.22 L277.42,390.92 L276.2,390.95 L275.58,398.26 L272.84,398.34 L273.46,389.87 Q273.4,388.92 272.62,388.41 Z M281.5,388.18 L287.65,388.15 Q288.9,388.35 289.04,389.57 L288.48,396.73 Q288.34,397.54 287.51,397.76 L281.56,397.68 L282.17,389.65 Q282.06,388.71 281.5,388.18 Z M284.43,390.78 L284.07,395.24 L285.47,395.22 Q285.91,395.21 286.05,394.86 L286.47,390.75 Z M294.29,388.2 L301.16,388.29 L300.94,390.99 L298.99,390.97 L298.43,396.72 Q298.43,397.53 298.93,398.02 L295.69,397.89 L296.42,390.96 L294.18,390.63 Z M302.45,388.12 L305.69,388.22 L305.41,391.81 L307.14,391.84 L307.45,388.25 L310.35,388.27 L309.6,396.89 Q309.54,397.7 309.99,398.19 L306.75,398.12 L307,394.35 L305.21,394.31 L304.91,398.09 L302.11,398 L303.01,389.61 Q302.95,388.66 302.45,388.12 Z M311.3,388.42 L318.4,388.7 L318.14,391.15 L314.21,391.02 L314.09,392.09 L316.66,392.23 L316.44,394.52 L313.93,394.38 L313.82,395.65 L317.67,395.86 L317.56,398.42 L311.41,398.01 L311.92,390.06 Q311.86,388.98 311.3,388.42 Z M323.53,388.72 L329.68,389.08 Q330.94,389.36 331.08,390.59 L330.52,397.71 Q330.38,398.51 329.54,398.68 L323.59,398.23 L324.2,390.24 Q324.09,389.29 323.53,388.72 Z M326.47,391.51 L326.1,395.94 L327.5,396.01 Q327.95,396.03 328.09,395.69 L328.51,391.61 Z M332.02,389.29 L339.12,389.79 L338.87,392.23 L334.93,391.97 L334.82,393.05 L337.39,393.26 L337.16,395.54 L334.65,395.33 L334.54,396.59 L338.39,396.92 L338.28,399.48 L332.14,398.88 L332.64,390.95 Q332.58,389.86 332.02,389.29 Z M340.07,389.67 L347.05,390.24 Q348.03,390.54 347.94,391.74 L347.19,400.13 L344.26,399.91 L344.87,392.66 L343.64,392.57 L343.03,399.81 L340.29,399.62 L340.91,391.21 Q340.85,390.26 340.07,389.67 Z',
  },
]);

// The claw repeated down each outer thigh, its blue wedge at the knee end.
export const LIONS_RIVALRIES_PANTS = placed([
  {
    id: 'lions-rivalries-pant-wedge-left',
    surface: 'pants',
    kind: 'fill',
    fill: 'blue',
    clip: true,
    d: 'M137,972 C135,1010 130,1044 124,1078 L96,1078 C114,1046 128,1010 137,972 Z',
  },
  {
    id: 'lions-rivalries-pant-stripe-left',
    surface: 'pants',
    kind: 'fill',
    fill: 'pattern:lions-carbon',
    clip: true,
    d: 'M146,852 L162,852 C162,930 150,1004 136,1076 L117,1076 C132,1002 144,928 146,852 Z',
  },
  {
    id: 'lions-rivalries-pant-wedge-right',
    surface: 'pants',
    kind: 'fill',
    fill: 'blue',
    clip: true,
    d: 'M451,972 C453,1010 458,1044 464,1078 L492,1078 C474,1046 460,1010 451,972 Z',
  },
  {
    id: 'lions-rivalries-pant-stripe-right',
    surface: 'pants',
    kind: 'fill',
    fill: 'pattern:lions-carbon',
    clip: true,
    d: 'M442,852 L426,852 C426,930 438,1004 452,1076 L471,1076 C456,1002 444,928 442,852 Z',
  },
]);

// A carbon crown stripe with two silver pinlines, and the carbon lion edged in silver and black.
export const LIONS_RIVALRIES_HELMET_DECAL = placed([
  ...seatedCrownStripe([
    { id: 'lions-rivalries-crown-outer', fill: 'black', weight: 9 },
    { id: 'lions-rivalries-crown-pin-top', fill: 'silver', weight: 3 },
    { id: 'lions-rivalries-crown-center', fill: 'pattern:lions-carbon', weight: 8 },
    { id: 'lions-rivalries-crown-pin-bottom', fill: 'silver', weight: 3 },
    { id: 'lions-rivalries-crown-inner', fill: 'black', weight: 10 },
  ]),
  ...LIONS_DECAL_PATHS.map(({ d, fill }, index): PartLayer => ({
    id: `lions-rivalries-decal-${index}`,
    surface: 'helmet',
    d,
    clip: true,
    kind: 'fill',
    fill: fill === 'blue' ? 'pattern:lions-carbon' : index === 2 ? 'black' : 'silver',
  })),
]);
