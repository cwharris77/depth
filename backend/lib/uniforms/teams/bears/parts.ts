// Chicago as a complete team spec: every helmet, jersey, pants and socks part, with its own art
// drawn by the marks in ./marks.
import type { TeamSpec } from '../core/team-spec';
import { BEARS_C_DECAL, BEARS_ORANGE_C_DECAL } from './marks/construction';
import { BEARS_JERSEY_NAVY } from './jerseys/navy';
import { BEARS_JERSEY_ORANGE } from './jerseys/orange';
import { BEARS_JERSEY_RIVALRIES } from './jerseys/rivalries-2026';
import { BEARS_JERSEY_WHITE } from './jerseys/white';

// Jersey hexes — the same three the curated rows carry.
export const BEARS_PALETTE = { navy: '#0B162A', orange: '#C83803', white: '#FFFFFF' };

// Three equal stripes on the leg's seam line, stopping at the hem.
const seamStripe = (outer: string, middle: string) => ({
  position: 'center' as const,
  bands: [
    { color: outer, size: 's' as const },
    { color: middle, size: 's' as const },
    { color: outer, size: 's' as const },
  ],
  gap: 'none' as const,
  edge: 'none' as const,
});

export const BEARS_SPEC: TeamSpec = {
  helmets: {
    'orange-c': { shell: 'orange', facemask: 'navy', decal: BEARS_ORANGE_C_DECAL, number: 'none' },
    'navy-c': { shell: 'navy', facemask: 'navy', decal: BEARS_C_DECAL, number: 'none' },
  },
  jerseys: {
    navy: BEARS_JERSEY_NAVY,
    white: BEARS_JERSEY_WHITE,
    orange: BEARS_JERSEY_ORANGE,
    rivalries: BEARS_JERSEY_RIVALRIES,
  },
  pants: {
    navy: { body: 'navy', stripes: seamStripe('orange', 'white'), marks: [] },
    white: { body: 'white', stripes: seamStripe('navy', 'orange'), marks: [] },
    orange: { body: 'orange', stripes: seamStripe('navy', 'white'), marks: [] },
  },
  socks: {
    orange: {
      color: 'orange',
      stripes: {
        bands: [
          { color: 'navy', size: 'm' },
          { color: 'navy', size: 'm' },
          { color: 'navy', size: 'm' },
        ],
        gap: 'wide',
        edge: 'white',
      },
    },
    // Worn with the navy pants.
    white: {
      color: 'white',
      stripes: {
        bands: [
          { color: 'navy', size: 'm' },
          { color: 'orange', size: 'm' },
          { color: 'navy', size: 'm' },
        ],
        gap: 'wide',
        edge: 'none',
      },
    },
    // Worn with the white pants.
    navy: {
      color: 'navy',
      stripes: {
        bands: [
          { color: 'orange', size: 'm' },
          { color: 'orange', size: 'm' },
          { color: 'orange', size: 'm' },
        ],
        gap: 'wide',
        edge: 'white',
      },
    },
    // Worn with the orange pants: plain orange hoops.
    rivalries: {
      color: 'navy',
      stripes: {
        bands: [
          { color: 'orange', size: 's' },
          { color: 'orange', size: 's' },
          { color: 'orange', size: 's' },
        ],
        gap: 'wide',
        edge: 'none',
      },
    },
  },
};
