import type { CompleteJerseySpec } from '../../core/complete';
import { VIKINGS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import {
  VIKINGS_RIVALRIES_COLLAR_RUNES,
  VIKINGS_RIVALRIES_NUMBER_HEIGHT,
  VIKINGS_RIVALRIES_SLEEVES,
  VIKINGS_RIVALRIES_WORDMARK,
} from '../marks/rivalries-2026';

// Deep purple body and same-colour V collar with ivory runes inside the neck; two-tone ivory
// chiseled numerals edged in gold; a gold-piped ivory and plaited sleeve band; ivory chest word.
export const VIKINGS_JERSEY_RIVALRIES_2026: CompleteJerseySpec = {
  body: 'purpleDynasty',
  collar: {
    style: 'inset-v',
    color: 'purpleDynasty',
    trim: 'none',
    inside: 'body',
    lining: 'none',
    backBar: 'none',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: 'none',
  sleeveStripes: 'none',
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: VIKINGS_RIVALRIES_NUMBER_HEIGHT,
    fill: 'pattern:vikings-number-bevel',
    outline: 'metallicGold',
    outlineWeight: 'thin',
    texture: 'plain',
    glyphPath: VIKINGS_RIVALRIES_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: VIKINGS_RIVALRIES_SLEEVES },
    { paint: 'over', mark: VIKINGS_RIVALRIES_WORDMARK },
    { paint: 'over', mark: VIKINGS_RIVALRIES_COLLAR_RUNES },
  ],
};
