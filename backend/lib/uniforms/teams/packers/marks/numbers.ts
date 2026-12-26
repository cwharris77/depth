import type { PatternDef } from '../../core/types';

// A full-width, very heavy block numeral with long arm ends and small counters.
export const PACKERS_NUMBER_THREE =
  'M256.2,539 L331.8,539 L346.8,554 L346.8,609.5 L339.8,616.5 L346.8,623.5 L346.8,679 L331.8,694 L256.2,694 L241.2,679 L241.2,644 L277.2,644 L277.2,660 L310.8,660 L310.8,629 L275,629 L275,604 L310.8,604 L310.8,573 L277.2,573 L277.2,589 L241.2,589 L241.2,554 Z';

// A curved three with round ball terminals, thin top and bottom strokes, heavy bowls and a
// pointed waist.
export const PACKERS_RIVALRIES_NUMBER_THREE =
  'M262,583 C254,583 248,577 248,569 C248,551 268,539 293,539 C321,539 337,554 337,575 C337,592 327,604 314,611 C332,617 341,632 341,652 C341,678 320,694 293,694 C266,694 247,681 247,663 C247,655 254,648 262,648 C270,648 277,655 277,663 C278,677 285,686 295,686 C308,686 316,673 316,654 C316,634 305,620 289,620 L270,620 L264,613 L270,606 L287,606 C302,606 311,595 311,579 C311,561 303,547 292,547 C283,547 277,553 275,559 C276,562 276,566 276,569 C276,577 270,583 262,583 Z';

// Each curved engraving advances one tile across as it descends. The second path wraps the
// stroke across the left edge so the diagonal continues through adjacent tiles.
export const PACKERS_NUMBER_PATTERNS: Record<string, PatternDef> = {
  'packers-engraving': {
    width: 5,
    height: 10,
    shapes: [
      { d: 'M0,0 H5 V10 H0 Z', fill: 'alabaster' },
      {
        d: 'M1,0 C1.5,3 5.5,7 6,10 H6.7 C6.2,7 2.2,3 1.7,0 Z M-4,0 C-3.5,3 0.5,7 1,10 H1.7 C1.2,7 -2.8,3 -3.3,0 Z',
        fill: 'rivalriesGold',
      },
    ],
  },
};
