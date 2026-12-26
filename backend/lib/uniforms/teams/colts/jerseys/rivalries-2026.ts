import type { CompleteJerseySpec } from '../../core/complete';
import { COLTS_RIVALRIES_SLEEVE_HORSESHOE } from '../marks/construction';
import { COLTS_NUMBER_THREE } from '../marks/numbers';
import {
  COLTS_RIVALRIES_COLLAR_LABEL,
  COLTS_RIVALRIES_SHOULDER_STRIPES,
  COLTS_RIVALRIES_YOKE_SEAM,
} from '../marks/rivalries-2026';

// Anthracite body and collar with a royal back band, an angled yoke, black-edged royal shoulder
// stripes, the silver horseshoe on each sleeve, and royal twill numerals outlined in white with a
// thin black edge.
export const COLTS_JERSEY_RIVALRIES: CompleteJerseySpec = {
  body: 'anthracite',
  collar: {
    style: 'inset-v',
    color: 'anthracite',
    trim: 'none',
    inside: 'body',
    lining: 'none',
    backBar: 'rivalriesRoyal',
    outline: true,
  },
  shoulderPanel: 'none',
  shoulderStripes: 'none',
  shoulderNumber: 'none',
  sleeveStripes: 'none',
  cuff: 'none',
  sleeveNumber: 'none',
  number: {
    height: 195,
    fill: 'rivalriesRoyal',
    outline: 'white',
    outlineWeight: 'thin',
    outerOutline: 'black',
    outerOutlineWeight: 'regular',
    texture: 'plain',
    glyphPath: COLTS_NUMBER_THREE,
  },
  marks: [
    { paint: 'over', mark: COLTS_RIVALRIES_YOKE_SEAM },
    { paint: 'over', mark: COLTS_RIVALRIES_SHOULDER_STRIPES },
    { paint: 'over', mark: COLTS_RIVALRIES_SLEEVE_HORSESHOE },
    { paint: 'over', mark: COLTS_RIVALRIES_COLLAR_LABEL },
  ],
};
