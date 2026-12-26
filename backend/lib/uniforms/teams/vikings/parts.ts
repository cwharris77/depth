import type { TeamSpec } from '../core/team-spec';
import { vikingsHorn } from './marks/construction';
import { VIKINGS_JERSEY_PURPLE } from './jerseys/purple';
import { VIKINGS_JERSEY_WHITE } from './jerseys/white';
import { VIKINGS_JERSEY_WINTER_WHITE } from './jerseys/winter-white';
import { VIKINGS_JERSEY_RIVALRIES_2026 } from './jerseys/rivalries-2026';
import { VIKINGS_RIVALRIES_HELMET, VIKINGS_RIVALRIES_PANTS_STRIPE } from './marks/rivalries-2026';

export const VIKINGS_PALETTE = {
  purple: '#4F2683',
  gold: '#FFC62F',
  white: '#FFFFFF',
  black: '#000000',
  metallicGray: '#A7A9AC',
  // Rivalries colours are unpublished; these are flat estimates of the jersey cloth, the two numeral
  // faces and the metallic trim.
  purpleDynasty: '#312B3B',
  rivalriesHelmetPurple: '#39285F',
  ivory: '#F3EEDF',
  ivoryShade: '#E8DECF',
  metallicGold: '#A18554',
};

export const VIKINGS_SPEC: TeamSpec = {
  helmets: {
    purple: {
      shell: 'purple',
      facemask: 'black',
      decal: vikingsHorn('white', 'gold'),
      number: 'none',
    },
    white: {
      shell: 'white',
      facemask: 'metallicGray',
      decal: vikingsHorn('white', 'metallicGray', 'purple'),
      number: 'none',
    },
    'rivalries-2026': {
      shell: 'rivalriesHelmetPurple',
      facemask: 'metallicGold',
      decal: VIKINGS_RIVALRIES_HELMET,
      number: 'none',
    },
  },
  jerseys: {
    purple: VIKINGS_JERSEY_PURPLE,
    white: VIKINGS_JERSEY_WHITE,
    'winter-white': VIKINGS_JERSEY_WINTER_WHITE,
    'rivalries-2026': VIKINGS_JERSEY_RIVALRIES_2026,
  },
  pants: {
    purpleWhite: {
      body: 'purple',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'white', size: 'm' },
          { color: 'gold', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    purpleGold: {
      body: 'purple',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'gold', size: 'm' },
          { color: 'white', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    white: {
      body: 'white',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'purple', size: 'm' },
          { color: 'gold', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    winterWhite: {
      body: 'white',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'metallicGray', size: 's' },
          { color: 'purple', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    'rivalries-2026': {
      body: 'purpleDynasty',
      stripes: 'none',
      marks: [{ paint: 'over', mark: VIKINGS_RIVALRIES_PANTS_STRIPE }],
    },
  },
  socks: {
    purple: { color: 'purple', stripes: 'none' },
    white: { color: 'white', stripes: 'none' },
    'rivalries-2026': { color: 'purpleDynasty', stripes: 'none' },
  },
};
