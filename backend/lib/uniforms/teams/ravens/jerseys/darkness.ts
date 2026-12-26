import type { CompleteJerseySpec } from '../../core/complete';
import { RAVENS_2026_HOME_WORDMARK, ravensCollarWings } from '../marks/primary-2026';
import { ravensSleeveShields } from '../marks/shield';
import { RAVENS_NUMBER_THREE } from '../marks/numbers';

// Black body and collar with purple slashes down the collar band, white rounded numerals
// with a purple outline on the chest and shoulders, a tonal purple shield on each sleeve, a purple
// cuff at each sleeve hem and the white chest wordmark.
export const RAVENS_JERSEY_DARKNESS: CompleteJerseySpec = {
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
  shoulderNumber: { fill: 'white', outline: 'midnight' },
  sleeveStripes: 'none',
  cuff: { color: 'midnight', size: 's' },
  sleeveNumber: 'none',
  number: {
    height: 200,
    glyphPath: RAVENS_NUMBER_THREE,
    glyphLabel: '3',
    fill: 'white',
    outline: 'midnight',
    outlineWeight: 'regular',
    texture: 'mesh',
  },
  marks: [
    { paint: 'over', mark: ravensCollarWings('midnight') },
    {
      paint: 'over',
      mark: ravensSleeveShields('ravens-darkness-shield', 'midnight', {
        black: 'black',
        gold: 'midnight',
        white: 'midnight',
        red: 'black',
      }),
    },
    { paint: 'over', mark: RAVENS_2026_HOME_WORDMARK },
  ],
};
