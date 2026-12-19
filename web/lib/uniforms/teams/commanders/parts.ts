import { COMMANDERS_2026_HELMET } from './marks/primary-2026';
import {
  COMMANDERS_JERSEY_BURGUNDY_2026,
  COMMANDERS_JERSEY_WHITE_2026,
} from './jerseys/primary-2026';
// Washington as a complete team spec: every helmet, jersey and pants part, with its own art drawn
// by the marks in ./marks. The 1972 helmet carries its crown stripe and no side decal.
import type { TeamSpec } from '../core/team-spec';
import { COMMANDERS_CROWN_STRIPE_1972, COMMANDERS_W_DECAL } from './marks/construction';
import { COMMANDERS_JERSEY_BURGUNDY } from './jerseys/burgundy';
import { COMMANDERS_JERSEY_WHITE } from './jerseys/white';
import { COMMANDERS_JERSEY_BURGUNDY_1972 } from './jerseys/burgundy-1972';

export const COMMANDERS_PALETTE = {
  burgundy: '#5A1414',
  gold: '#FFB612',
  white: '#FFFFFF',
  // The away numeral's outline.
  black: '#000000',
};

export const COMMANDERS_SPEC: TeamSpec = {
  helmets: {
    'burgundy-2026': {
      shell: 'burgundy',
      facemask: 'gold',
      decal: COMMANDERS_2026_HELMET,
      number: 'none',
    },
    // The burgundy shell with a white cage, worn with every jersey.
    burgundy: { shell: 'burgundy', facemask: 'white', decal: COMMANDERS_W_DECAL, number: 'none' },
    'burgundy-1972': {
      shell: 'burgundy',
      facemask: 'neutral',
      decal: COMMANDERS_CROWN_STRIPE_1972,
      number: 'none',
    },
  },
  jerseys: {
    'burgundy-1972': COMMANDERS_JERSEY_BURGUNDY_1972,
    'burgundy-2026': COMMANDERS_JERSEY_BURGUNDY_2026,
    'white-2026': COMMANDERS_JERSEY_WHITE_2026,
    burgundy: COMMANDERS_JERSEY_BURGUNDY,
    white: COMMANDERS_JERSEY_WHITE,
  },
  pants: {
    'gold-1972': {
      body: 'gold',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'burgundy', size: 's' },
          { color: 'white', size: 's' },
          { color: 'burgundy', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    'white-2026': {
      body: 'white',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'gold', size: 'm' },
          { color: 'burgundy', size: 'm' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    'burgundy-2026': {
      body: 'burgundy',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'white', size: 'm' },
          { color: 'gold', size: 'm' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    burgundy: { body: 'burgundy', stripes: 'none', marks: [] },
    white: { body: 'white', stripes: 'none', marks: [] },
  },
  socks: {
    'hooped-1972': {
      color: 'burgundy',
      foot: 'white',
      stripes: {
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
    },
    burgundy: { color: 'burgundy', stripes: 'none' },
    'white-hooped': {
      color: 'white',
      stripes: {
        bands: [
          { color: 'burgundy', size: 'm' },
          { color: 'gold', size: 'm' },
        ],
        gap: 'none',
        edge: 'none',
      },
    },
  },
};
