import type { CompleteJerseySpec } from '../../core/complete';
import { JAGUARS_MODERN_COLLAR } from '../marks/construction';
import { JAGUARS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import {
  JAGUARS_RIVALRIES_CHEST_SCRIPT,
  JAGUARS_RIVALRIES_COLLAR_LABEL,
  JAGUARS_RIVALRIES_NUMBER_SHADOW,
  JAGUARS_RIVALRIES_SLEEVE_HEADS,
  JAGUARS_RIVALRIES_YOKE_SEAM,
} from '../marks/rivalries-2026';

// White body with black and teal bands down the collar sides, a black script wordmark edged in gold,
// black serif numerals outlined in gold over a gold-edged teal drop shadow, the jaguar head on each
// sleeve and a narrow black binding at the sleeve hem.
export const JAGUARS_JERSEY_RIVALRIES: CompleteJerseySpec = {
  body: 'white',
  collar: { style: 'none' },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: 'none',
  sleeveStripes: {
    bands: [{ color: 'black', size: 's' }],
    gap: 'none',
    edge: 'none',
    position: 'hem',
  },
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: 190,
    fill: 'black',
    outline: 'gold',
    outlineWeight: 'thin',
    texture: 'plain',
    glyphPath: JAGUARS_RIVALRIES_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: JAGUARS_RIVALRIES_YOKE_SEAM },
    { paint: 'over', mark: JAGUARS_RIVALRIES_SLEEVE_HEADS },
    { paint: 'over', mark: JAGUARS_RIVALRIES_NUMBER_SHADOW },
    { paint: 'over', mark: JAGUARS_RIVALRIES_CHEST_SCRIPT },
    { paint: 'over', mark: JAGUARS_MODERN_COLLAR('white', 'black', 'teal') },
    { paint: 'over', mark: JAGUARS_RIVALRIES_COLLAR_LABEL },
  ],
};
