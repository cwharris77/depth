import { placeMark, placed } from '../../core/marks';
import type { PartLayer } from '../../core/parts';
import { seatedCrownStripe } from '../../core/shared';
import { TEXANS_H_PATH, TEXANS_H_STAR_PATH } from './construction';
import { TEXANS_BULL_KEYLINE_WIDTH } from './decal';
import { TEXANS_LOGO } from './logo';
import { TEXANS_COLLAR_PATHS } from './wordmark';

// The white bull over the heart: the logo's keyline silhouette in blue with the head and horn
// filled white, so the star cut-out shows the keyline colour.
export const TEXANS_RIVALRIES_CHEST_BULL = placed(
  placeMark('texans-rivalries-chest-bull', TEXANS_LOGO, 'chest-left', {
    keyline: 'hTownBlue',
    head: 'white',
    horn: 'white',
  })
);

// The inside-neck word with its third and fourth letters (U, S) in blue. The source path's
// subpaths run H, O (outer, counter), U, S, T, O (outer, counter), N.
const HOUSTON_SUBPATHS = TEXANS_COLLAR_PATHS.houston
  .split('Z')
  .filter((d) => d.trim().length > 0)
  .map((d) => `${d.trim()} Z`);
const collarLetters = (id: string, fill: string, indices: number[]): PartLayer => ({
  id,
  surface: 'collar',
  kind: 'fill',
  fill,
  clip: true,
  d: indices.map((i) => HOUSTON_SUBPATHS[i]).join(' '),
});
export const TEXANS_RIVALRIES_COLLAR_LABEL = placed([
  collarLetters('texans-rivalries-collar-label-red', 'red', [0, 1, 2, 5, 6, 7, 8]),
  collarLetters('texans-rivalries-collar-label-blue', 'hTownBlue', [3, 4]),
]);

// Tile joints across the blue rows of the hem-placed sleeve stack (blue s / red m / blue s /
// white s): blue at y 542-553 and 569-580. Joints repeat every 11 units, one tile per band height.
const tileJoints = (x0: number, x1: number) => {
  const xs: number[] = [];
  for (let x = x0 + 11; x < x1; x += 11) xs.push(x);
  return xs.map((x) => `M${x},542 L${x},553 M${x},569 L${x},580`).join(' ');
};
const sleeveJoints = (side: 'left' | 'right', x0: number, x1: number): PartLayer => ({
  id: `texans-rivalries-sleeve-tiles-${side}`,
  surface: `sleeve-${side}`,
  kind: 'stroke',
  stroke: 'white',
  strokeWidth: 1.4,
  clip: true,
  d: tileJoints(x0, x1),
});
export const TEXANS_RIVALRIES_SLEEVE_TILES = placed([
  sleeveJoints('left', 24, 104),
  sleeveJoints('right', 484, 564),
]);

// The white shell's crown stripe as the side view shows it, red above the near row of blue tiles,
// and the blackletter H in white with a blue keyline inside a red one, beside a red star.
export const TEXANS_RIVALRIES_HELMET = placed([
  ...seatedCrownStripe([
    { id: 'texans-rivalries-crown-red', fill: 'red', weight: 2 },
    { id: 'texans-rivalries-crown-blue', fill: 'hTownBlue', weight: 1 },
  ]),
  {
    id: 'texans-rivalries-h-keyline-red',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'stroke',
    stroke: 'red',
    strokeWidth: TEXANS_BULL_KEYLINE_WIDTH + 8,
  },
  {
    id: 'texans-rivalries-h-keyline-blue',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'stroke',
    stroke: 'hTownBlue',
    strokeWidth: TEXANS_BULL_KEYLINE_WIDTH,
  },
  {
    id: 'texans-rivalries-h-letter',
    surface: 'helmet',
    d: TEXANS_H_PATH,
    clip: true,
    kind: 'fill',
    fill: 'white',
  },
  {
    id: 'texans-rivalries-h-star',
    surface: 'helmet',
    d: TEXANS_H_STAR_PATH,
    clip: true,
    kind: 'fill',
    fill: 'red',
  },
]);
