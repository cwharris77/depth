import type { CompleteJerseySpec } from '../../core/complete';
import { STEELERS_CHEST_LOGO, STEELERS_SLEEVE_STRIPES } from '../marks/construction';
import { STEELERS_NUMBER_THREE } from '../marks/numbers';

// Black body with a body-coloured V collar and grey keylines, white shoulder numerals, the gold and white sleeve stripe set, plain white numerals and the logo patch over the heart.
export const STEELERS_JERSEY_BLACK = {
  body: 'black',
  collar: {
    style: 'inset-v',
    color: 'black',
    trim: 'none',
    inside: 'body',
    lining: 'none',
    backBar: 'none',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: { fill: 'white', outline: 'none' },
  sleeveStripes: 'none',
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: 175,
    fill: 'white',
    outline: 'black',
    outlineWeight: 'none',
    texture: 'mesh',
    glyphPath: STEELERS_NUMBER_THREE,
  },
  marks: [
    { paint: 'under', mark: STEELERS_SLEEVE_STRIPES },
    { paint: 'over', mark: STEELERS_CHEST_LOGO },
  ],
} satisfies CompleteJerseySpec;
