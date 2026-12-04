import type { CompleteJerseySpec } from '../../core/complete';
import {
  BEARS_RIVALRIES_CHEST_PATCH,
  BEARS_RIVALRIES_COLLAR_LABEL,
  BEARS_RIVALRIES_SLEEVE_BARS,
} from '../marks/rivalries-2026';

// Plain navy collar, vertical sleeve bars over an orange cuff, and orange block numerals with a
// thin white outline in the shared block glyph.
export const BEARS_JERSEY_RIVALRIES: CompleteJerseySpec = {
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
  shoulderNumber: 'none',
  sleeveStripes: 'none',
  cuff: { color: 'orange', size: 's' },
  sleeveNumber: 'none',
  number: {
    height: 175,
    fill: 'orange',
    outline: 'white',
    outlineWeight: 'thin',
    texture: 'plain',
  },
  marks: [
    { paint: 'over', mark: BEARS_RIVALRIES_SLEEVE_BARS },
    { paint: 'over', mark: BEARS_RIVALRIES_CHEST_PATCH },
    { paint: 'over', mark: BEARS_RIVALRIES_COLLAR_LABEL },
  ],
};
