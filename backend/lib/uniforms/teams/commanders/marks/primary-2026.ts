import { placed } from '../../core/marks';
import { COMMANDERS_W_DECAL } from './construction';

// The center stripe follows the crown to the front bumper, foreshortened in profile.
const CROWN_OUTER_PATH =
  'M168 181 C221 111 300 74 389 72 C520 63 630 127 669 278 L658 277 C623 141 522 78 389 81 C300 82 227 122 174 188 Z';
const CROWN_INNER_PATH =
  'M170 183 C222 113 300 76 389 74 C521 66 628 130 666 278 L661 277 C625 138 523 75 389 79 C300 80 226 120 172 186 Z';

export const COMMANDERS_2026_HELMET = placed([
  ...COMMANDERS_W_DECAL.layers,
  {
    id: 'commanders-2026-crown-white',
    surface: 'helmet',
    kind: 'fill',
    fill: 'white',
    d: CROWN_OUTER_PATH,
    clip: true,
  },
  {
    id: 'commanders-2026-crown-gold',
    surface: 'helmet',
    kind: 'fill',
    fill: 'gold',
    d: CROWN_INNER_PATH,
    clip: true,
  },
]);
