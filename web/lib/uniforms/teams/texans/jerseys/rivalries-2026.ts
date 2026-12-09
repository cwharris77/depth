import type { CompleteJerseySpec } from '../../core/complete';
import { TEXANS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import {
  TEXANS_RIVALRIES_CHEST_BULL,
  TEXANS_RIVALRIES_COLLAR_LABEL,
  TEXANS_RIVALRIES_SLEEVE_TILES,
} from '../marks/rivalries-2026';

// White body; a red collar stripe between blue bands down each side of the V; a red sleeve band
// between rows of blue tiles just above the hem; flat blue stencil-block numerals on the chest and
// shoulders; the white bull over the heart.
export const TEXANS_JERSEY_RIVALRIES: CompleteJerseySpec = {
  body: 'white',
  collar: {
    style: 'inset-v',
    color: 'hTownBlue',
    trim: 'red',
    inside: 'body',
    lining: 'none',
    backBar: 'white',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: { fill: 'hTownBlue', outline: 'none' },
  sleeveStripes: {
    bands: [
      { color: 'hTownBlue', size: 's' },
      { color: 'red', size: 'm' },
      { color: 'hTownBlue', size: 's' },
      { color: 'white', size: 's' },
    ],
    gap: 'none',
    edge: 'none',
    position: 'hem',
  },
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: 190,
    fill: 'hTownBlue',
    outline: 'hTownBlue',
    outlineWeight: 'none',
    texture: 'plain',
    glyphPath: TEXANS_RIVALRIES_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: TEXANS_RIVALRIES_SLEEVE_TILES },
    { paint: 'over', mark: TEXANS_RIVALRIES_CHEST_BULL },
    { paint: 'over', mark: TEXANS_RIVALRIES_COLLAR_LABEL },
  ],
};
