import type { CompleteJerseySpec } from '../../core/complete';
import { STEELERS_RUSH_LOGO, STEELERS_RUSH_STRIPES } from '../marks/construction';
import { STEELERS_JERSEY_BLACK } from './black';

export const STEELERS_COLOR_RUSH: CompleteJerseySpec = {
  ...STEELERS_JERSEY_BLACK,
  collar: {
    ...STEELERS_JERSEY_BLACK.collar,
    ribFill: 'emboss',
  },
  shoulderNumber: { fill: 'gold', outline: 'none' },
  number: { height: 200, fill: 'gold', outline: 'black', outlineWeight: 'none', texture: 'plain' },
  marks: [
    { paint: 'under', mark: STEELERS_RUSH_STRIPES },
    { paint: 'over', mark: STEELERS_RUSH_LOGO },
  ],
};
