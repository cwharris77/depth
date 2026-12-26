import type { CompleteJerseySpec } from '../../core/complete';
import { TEXANS_RIVALRIES_NUMBER_THREE } from '../marks/numbers';
import {
  TEXANS_RIVALRIES_CHEST_BULL,
  TEXANS_RIVALRIES_COLLAR_LABEL,
  TEXANS_RIVALRIES_COLLAR_STRIPES,
  TEXANS_RIVALRIES_SLEEVE_TILES,
} from '../marks/rivalries-2026';

// White body; a white collar with a red, blue-tiled crescent down each side of the V; a wide red
// band between rows of blue tiles on the upper sleeve; flat blue stencil-block numerals on the
// chest and shoulders; the white bull over the heart.
export const TEXANS_JERSEY_RIVALRIES: CompleteJerseySpec = {
  body: 'white',
  collar: {
    style: 'inset-v',
    color: 'white',
    trim: 'white',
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
      { color: 'red', size: 'l' },
      { color: 'red', size: 's' },
      { color: 'hTownBlue', size: 's' },
    ],
    gap: 'none',
    edge: 'none',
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
    { paint: 'over', mark: TEXANS_RIVALRIES_COLLAR_STRIPES },
    { paint: 'over', mark: TEXANS_RIVALRIES_CHEST_BULL },
    { paint: 'over', mark: TEXANS_RIVALRIES_COLLAR_LABEL },
  ],
};
