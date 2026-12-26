import { placed } from '../../core/marks';

// The inset V's centre trim, re-stroked over a wider dark band so the gold reads piped in green on
// both edges inside the alabaster collar. Both strokes follow the shared trim's centre line and
// stop square where it reaches the mesh placket, leaving the shield clear.
const TRIM_TO_PLACKET =
  'M216,383 C210,414 219,429 243,447 L270,464.2 M372,383 C378,414 369,429 345,447 L318,464.2';

export const PACKERS_RIVALRIES_COLLAR_PIPING = placed([
  {
    id: 'packers-rivalries-collar-piping',
    surface: 'collar',
    kind: 'stroke',
    stroke: 'rivalriesGreen',
    strokeWidth: 12,
    lineCap: 'butt',
    clip: true,
    d: TRIM_TO_PLACKET,
  },
  {
    id: 'packers-rivalries-collar-stripe',
    surface: 'collar',
    kind: 'stroke',
    stroke: 'rivalriesGold',
    strokeWidth: 8,
    lineCap: 'butt',
    clip: true,
    d: TRIM_TO_PLACKET,
  },
]);
