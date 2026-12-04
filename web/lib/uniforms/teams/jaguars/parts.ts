// Jacksonville as a complete team spec: every helmet, jersey, pants and socks part, with its own
// art drawn by the marks in ./marks.
import type { TeamSpec } from '../core/team-spec';
import { JAGUARS_HELMET_DECAL } from './marks/construction';
import { JAGUARS_JERSEY_BLACK_ALT } from './jerseys/black-alt';
import { JAGUARS_JERSEY_RIVALRIES } from './jerseys/rivalries-2026';
import { JAGUARS_JERSEY_TEAL } from './jerseys/teal';
import { JAGUARS_JERSEY_THROWBACK } from './jerseys/throwback';
import { JAGUARS_JERSEY_WHITE } from './jerseys/white';

export { JAGUARS_PALETTE } from './palette';

const none = 'none' as const;

export const JAGUARS_SPEC: TeamSpec = {
  helmets: {
    // The black shell with the jaguar-head decal and a black cage, on every current kit.
    black: { shell: 'black', facemask: 'black', decal: JAGUARS_HELMET_DECAL, number: none },
    // The throwback's bare black shell.
    'black-bare': { shell: 'black', facemask: 'black', decal: none, number: none },
    // The Rivalries teal shell with the jaguar-head decal and a gold cage.
    rivalries: { shell: 'teal', facemask: 'gold', decal: JAGUARS_HELMET_DECAL, number: none },
  },
  jerseys: {
    teal: JAGUARS_JERSEY_TEAL,
    white: JAGUARS_JERSEY_WHITE,
    throwback: JAGUARS_JERSEY_THROWBACK,
    'black-alt': JAGUARS_JERSEY_BLACK_ALT,
    rivalries: JAGUARS_JERSEY_RIVALRIES,
  },
  pants: {
    white: { body: 'white', stripes: none, marks: [] },
    teal: { body: 'teal', stripes: none, marks: [] },
    black: { body: 'black', stripes: none, marks: [] },
    // A teal stripe piped in gold between two black stripes, down the outer seam.
    throwback: {
      body: 'white',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'black', size: 's' },
          { color: 'teal', size: 'm', edge: 'gold' },
          { color: 'black', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
    // A teal stripe between two gold stripes down the outer seam of the black Rivalries pants.
    rivalries: {
      body: 'black',
      stripes: {
        position: 'leg-edge',
        bands: [
          { color: 'gold', size: 's' },
          { color: 'teal', size: 'l' },
          { color: 'gold', size: 's' },
        ],
        gap: 'none',
        edge: 'none',
      },
      marks: [],
    },
  },
  socks: {
    white: { color: 'white', stripes: none },
    black: { color: 'black', stripes: none },
  },
};
