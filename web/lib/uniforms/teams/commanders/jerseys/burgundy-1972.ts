import type { CompleteJerseySpec } from '../../core/complete';

// Burgundy crew neck with three gold sleeve stripes parted by white, under upright sleeve numerals.
// The collar matches the body, so grey keylines mark both of its edges.
export const COMMANDERS_JERSEY_BURGUNDY_1972: CompleteJerseySpec = {
  body: 'burgundy',
  collar: { style: 'rounded', color: 'outline', trim: 'burgundy' },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: 'none',
  sleeveStripes: {
    bands: [
      { color: 'gold', size: 'm' },
      { color: 'white', size: 's' },
      { color: 'gold', size: 'm' },
      { color: 'white', size: 's' },
      { color: 'gold', size: 'm' },
    ],
    gap: 'none',
    edge: 'none',
  },
  cuff: 'none',
  sleeveNumber: { fill: 'white', position: 'upper' },
  number: {
    fill: 'white',
    outline: 'white',
    outlineWeight: 'none',
    texture: 'plain',
  },
  marks: [],
};
