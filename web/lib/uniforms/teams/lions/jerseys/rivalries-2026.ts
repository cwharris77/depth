import type { CompleteJerseySpec } from '../../core/complete';
import { LIONS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import {
  LIONS_RIVALRIES_CHEST,
  LIONS_RIVALRIES_COLLAR_LABEL,
  LIONS_RIVALRIES_SHOULDERS,
} from '../marks/rivalries-2026';

// Grey body, blue-lined V collar, carbon shoulder claws and a carbon numeral edged in blue.
export const LIONS_JERSEY_RIVALRIES: CompleteJerseySpec = {
  body: 'concrete',
  collar: {
    style: 'inset-v',
    color: 'concrete',
    trim: 'none',
    inside: 'body',
    lining: 'blue',
    backBar: 'blue',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: 'none',
  sleeveStripes: 'none',
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: 185,
    fill: 'pattern:lions-carbon',
    outline: 'blue',
    outlineWeight: 'regular',
    texture: 'plain',
    glyphPath: LIONS_RIVALRIES_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: LIONS_RIVALRIES_SHOULDERS },
    { paint: 'over', mark: LIONS_RIVALRIES_CHEST },
    { paint: 'over', mark: LIONS_RIVALRIES_COLLAR_LABEL },
  ],
};
