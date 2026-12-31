// The Rivalries soundwave: lens-shaped slashes strung along lines that run level over the sleeve and
// steepen toward the chest, longest on top of the shoulder and shrinking to dots at the hem.
import { SEAHAWKS_PALETTE as P } from '../parts';

const PAINTS = [
  P.rivalriesPine,
  P.rivalriesJerseyNavy,
  P.rivalriesPine,
  P.rivalriesJerseyNavy,
  P.rivalriesJerseyOlive,
];

interface Wave {
  from: number;
  to: number;
  top: number;
  bottom: number;
  // Distance between lines, measured straight down.
  pitch: number;
  /** Degrees below level, heading toward the chest. */
  angle: (x: number) => number;
  /** Slash length, or 0 where the print stops. */
  length: (x: number, y: number) => number;
  width: (length: number) => number;
}

const slash = (
  x: number,
  y: number,
  degrees: number,
  length: number,
  width: number,
  fill: string
) =>
  `<path d="M${-length / 2} 0Q0 ${-width} ${length / 2} 0Q0 ${width} ${-length / 2} 0Z" transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${degrees.toFixed(1)})" fill="${fill}"/>`;

function soundwave({ from, to, top, bottom, pitch, angle, length, width }: Wave): string {
  let art = '';
  for (let row = 0; top + row * pitch < bottom; row++) {
    let x = from - (row % 2) * 9;
    let y = top + row * pitch;
    for (let i = 0; x < to; i++) {
      const size = length(x, y);
      const step = Math.max(size, 7) + 5;
      const radians = (angle(x) * Math.PI) / 180;
      const [dx, dy] = [step * Math.cos(radians), step * Math.sin(radians)];
      if (size > 0) {
        art += slash(
          x + dx / 2,
          y + dy / 2,
          angle(x),
          size,
          width(size),
          PAINTS[(row * 2 + i) % PAINTS.length]
        );
      }
      x += dx;
      y += dy;
    }
  }
  return art;
}

const ramp = (value: number, from: number, to: number) =>
  Math.min(1, Math.max(0, (value - from) / (to - from)));

// Where the collar's outer seam runs, so the print stops against it.
const collarSeam = (y: number) => (y < 437 ? 192 + (y - 383) * 0.5 : 219 + (y - 437) * 1.35);

/** The right shoulder head on, in front template space. The left one is its mirror image. */
export const SOUNDWAVE_FRONT = soundwave({
  from: 22,
  to: 226,
  top: 150,
  bottom: 540,
  pitch: 11.5,
  angle: (x) => 14 + 42 * ramp(x, 60, 190),
  length: (x, y) => {
    // Below the armpit the print narrows to the chest beside the collar's point.
    if (x > 92 && y > 466 + 0.16 * (x - 92)) return 0;
    if (x + 16 > collarSeam(y + 18)) return 0;
    return 28 - 22 * ramp(y, 430, 520) * (1 - ramp(x, 90, 150));
  },
  width: (length) => 2.6 + length * 0.06,
});

const side = (stop: (x: number) => number) =>
  soundwave({
    from: 160,
    to: 380,
    top: 150,
    bottom: 440,
    pitch: 11.5,
    angle: (x) => 10 + 30 * ramp(x, 300, 350),
    length: (x, y) =>
      y > stop(x) ? 0 : 6 + 25 * ramp(x, 200, 262) * (1 - 0.72 * ramp(y, 335, 425)),
    width: (length) => 3.2 + length * 0.12,
  });

/** The right sleeve in side figure space, down to the cuff. */
export const SOUNDWAVE_SLEEVE = side(() => 440);

/** The shoulder in front of and behind the sleeve, stopping at the yoke. */
export const SOUNDWAVE_BODY = side((x) => (x > 260 ? 352 + (x - 320) * 0.7 : 352));
