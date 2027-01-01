import type { PatternDef } from '../../core/types';

// The modern numerals use a small tonal feather repeat; Rivalries uses repeating twelves.
export const SEAHAWKS_NUMBER_PATTERNS: Record<string, PatternDef> = {
  'seahawks-feathers-grey': {
    width: 8,
    height: 10,
    shapes: [
      { d: 'M0,0 H8 V10 H0 Z', fill: 'wolfGrey' },
      { d: 'M1,1 L4,3 L7,1 L7,7 L4,9 L1,7 Z', fill: 'numberFeatherGrey' },
    ],
  },
  'seahawks-feathers-navy': {
    width: 8,
    height: 10,
    shapes: [
      { d: 'M0,0 H8 V10 H0 Z', fill: 'navy' },
      { d: 'M1,1 L4,3 L7,1 L7,7 L4,9 L1,7 Z', fill: 'numberFeatherNavy' },
    ],
  },
  'seahawks-twelves': {
    width: 12,
    height: 12,
    shapes: [
      { d: 'M0,0 H12 V12 H0 Z', fill: 'rivalriesJerseyOlive' },
      {
        d: 'M1,3 L3,2 L4,2 L4,9 L2.5,9 L2.5,4 L1,4 Z M6,3 L7,2 L10,2 L11,3 L11,5 L8,8 L11,8 L11,9 L6,9 L6,8 L9.5,4.5 L9.5,3.5 L7.5,3.5 L7.5,5 L6,5 Z',
        fill: 'rivalriesJerseyGreen',
      },
    ],
  },
};

// The team's own 3s, in the shared numeral's space: 155 tall and centred on (294, 616.5). The modern
// one is narrow with square-cut arms and a deep notch at the waist.
export const SEAHAWKS_THREE =
  'M252 539H323L336 556V601L321 616.5L336 632V677L323 694H252V668H310V641L300 629.5H271V603.5H300L310 592V565H252Z';

// The throwback's block 3 clips its corners and drops heavy arms at both ends.
export const SEAHAWKS_THROWBACK_THREE =
  'M271.5 539H322.5L336.5 556V608.5L329 616.5L336.5 624.5V677L322.5 694H271.5L251.5 674V652.6H283V661.5L285.5 664H310L312.5 661.5V631.3L310 628.8H286.5V604.2H310L312.5 601.7V571.5L310 569H285.5L283 571.5V580.4H251.5V559Z';
