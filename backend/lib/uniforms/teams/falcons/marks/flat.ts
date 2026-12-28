// Falcons marks for the flat figure. Numerals are in chest-numeral space.
import { FALCONS_DECAL } from './construction';

// 2020: a tall squared 3 with a notched waist and a diagonal cut under the top arm.
export const FLAT_2020_THREE =
  'M243,539H346V618.5L329,636.5L346,654.5V734H243V701H308V653H260V620H308V572H265L243,600Z';
// 2026: a block 3 with flat ends and one flat-topped spike under the top arm.
export const FLAT_2026_THREE =
  'M257,539H331L346.8,554V601L336,616.5L346.8,632V679L331,694H257L241.2,679V651H274V664H314V632H279V601H314V571L324.5,566H274V582H241.2V554Z';

// The joined ATL lettering on the 2020 chest and on both front bumpers.
export const FLAT_ATL =
  'M30,0H127L156,100H115L105,76H56L44,100H0L45,17ZM83,30L70,55H99L92,30ZM148,0H285L286,22H227L240,33V100H195V25H157ZM293,0H356L358,75H412L413,100H315L312,15Z';
export const FLAT_ATL_WING = {
  body: 'M-4,-6L30,2L10,44L-2,96C-22,70 -28,24 -4,-6Z',
  streaks: 'M-8,14L14,10M-12,32L8,28M-10,50L0,48',
};

// 2020 side panel and pants stripe; the stripe narrows to a point above the hem.
export const FLAT_2020_PANEL = 'M266 480H292L299 765H257Z';
export const FLAT_2020_STRIPE = 'M257 755H299C301 900 293 1030 279 1130C264 1030 254 900 257 755Z';

// 2026 pants stripe: seven touching bands, the same outward from the red on both sides.
export function flat2026Stripe(
  paints: Readonly<Record<'silver' | 'white' | 'black' | 'red', string>>
): string {
  const bands = [
    [paints.silver, 253.5, 5.5],
    [paints.white, 259, 4.5],
    [paints.black, 263.5, 9.5],
    [paints.red, 273, 10],
    [paints.black, 283, 9.5],
    [paints.white, 292.5, 4.5],
    [paints.silver, 297, 5.5],
  ] as const;
  return bands
    .map(([color, x, width]) => `<path d="M${x},755H${x + width}V1160H${x}Z" fill="${color}"/>`)
    .join('');
}

// 2026 lettering, one unit to 1% of letter height: advance width, then outline.
const LETTERS: Record<string, readonly [number, string]> = {
  F: [134, 'M0,3L16,0H126V19H59V46H112L105,64H59V100H22L19,18Z'],
  A: [136, 'M5,3L20,0H98L135,100H98L90,73H48L38,100H0L28,20ZM56,24L45,56H82L72,24Z'],
  L: [118, 'M0,3L14,0H62V80H115L113,100H20V16Z'],
  C: [124, 'M0,3L14,0H118V19H58V79H117V100H19V20Z'],
  O: [141, 'M0,3L14,0H131V100H20V22ZM44,20V28L58,36V78H93V20Z'],
  N: [141, 'M0,3L14,0H42L92,46V3H128V100H98L56,54V98H22V20Z'],
  S: [128, 'M0,3L14,0H118V21H54V42H114V100H15V80H78V62H16V20Z'],
  T: [126, 'M0,3L6,0H118V17H82V100H43V17H8Z'],
  D: [136, 'M0,3L14,0H112L130,18V82L112,100H20V20ZM58,19V81H84L92,73V27L84,19Z'],
  I: [68, 'M0,3L14,0H58V100H20V20Z'],
  R: [
    140,
    'M0,3L14,0H110L126,14V52L112,64L134,100H92L72,68H58V100H20V20ZM58,19V49H80L88,42V26L80,19Z',
  ],
  Y: [134, 'M0,3L10,0H40L66,38L92,0H130L86,62V100H46V62Z'],
  B: [
    136,
    'M0,3L14,0H108L122,12V38L112,48L126,60V88L112,100H20V20ZM58,18V40H84V18ZM58,58V82H86V58Z',
  ],
};

/** One word above the chest numeral, 82 units wide. */
export function flatChestWord(word: string, color: string): string {
  let x = 0;
  const letters = [...word].map((letter) => {
    const [advance, d] = LETTERS[letter];
    const path = `<path fill-rule="evenodd" transform="translate(${x} 0)" d="${d}"/>`;
    x += advance;
    return path;
  });
  const scale = 82 / (x - 10);
  return `<g fill="${color}" transform="translate(253 521) scale(${scale} ${Math.max(scale, 0.092)})">${letters.join('')}</g>`;
}

/** Lettering that follows the curve of the empty collar's back band. */
export function flatCollarLettering(words: string, color: string): string {
  const advance = (letter: string) => LETTERS[letter]?.[0] ?? 70;
  const total = [...words].reduce((sum, letter) => sum + advance(letter), 0) - 10;
  const scale = 72 / total;
  let x = 0;
  const letters = [...words].map((letter) => {
    const glyph = LETTERS[letter];
    const offset = (x + advance(letter) / 2 - total / 2) * scale;
    x += advance(letter);
    if (!glyph) return '';
    const y = 407.5 - offset ** 2 / 165;
    const angle = (Math.atan((-2 * offset) / 165) * 180) / Math.PI;
    return `<path fill-rule="evenodd" transform="translate(${294 + offset} ${y}) rotate(${angle}) scale(${scale} ${scale * 1.12}) translate(${-glyph[0] / 2} -50)" d="${glyph[1]}"/>`;
  });
  return `<g fill="${color}">${letters.join('')}</g>`;
}

/** The falcon on a sleeve seen from the side, beak toward the chest. */
export function flatSleeveFalcon(
  centerX: number,
  centerY: number,
  scale: number,
  paints: Record<string, string>
): string {
  const paths = FALCONS_DECAL.layers
    .map((layer) => {
      const slot = layer.kind === 'fill' ? layer.fill : layer.stroke;
      return `<path d="${layer.d}" fill="${paints[slot]}"/>`;
    })
    .join('');
  return `<g transform="translate(${centerX} ${centerY}) scale(${scale}) translate(-432.6 -262.15)">${paths}</g>`;
}
