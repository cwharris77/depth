import type { CompleteJerseySpec } from '../../core/complete';
import { TITANS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import { TITANS_RIVALRIES_SLEEVES } from '../marks/construction';
import { TITANS_RIVALRIES_SIDE_STARS } from '../marks/details-2026';
import { TITANS_RIVALRIES_CHEST_SCRIPT, TITANS_RIVALRIES_NECK_TAB } from '../marks/rivalries-2026';

// Navy body and same-colour V collar; Titans blue neon-tube numerals with a white edge and a white
// line along each stroke, on the chest and shoulders; a white-bordered string band near each sleeve
// hem; white "Music City" script across the chest.
export const JERSEY_RIVALRIES_2026: CompleteJerseySpec = {
  body: 'navy',
  collar: {
    style: 'inset-v',
    color: 'navy',
    trim: 'none',
    inside: 'body',
    lining: 'none',
    backBar: 'none',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: { fill: 'lightBlue2026', outline: 'white' },
  sleeveStripes: 'none',
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    fill: 'lightBlue2026',
    outline: 'white',
    outlineWeight: 'thin',
    texture: 'plain',
    glyphPath: TITANS_RIVALRIES_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: TITANS_RIVALRIES_SLEEVES },
    { paint: 'over', mark: TITANS_RIVALRIES_CHEST_SCRIPT },
    { paint: 'over', mark: TITANS_RIVALRIES_NECK_TAB },
    { paint: 'over', mark: TITANS_RIVALRIES_SIDE_STARS },
  ],
};
