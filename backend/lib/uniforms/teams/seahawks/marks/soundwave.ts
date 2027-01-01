// The Rivalries soundwave: dark foil slashes laid like bricks along lines that run from the back,
// over the shoulder and down the chest. The body and the sleeve carry separate prints that meet at
// the armhole seam: long needles on the body, and on the sleeve one long column under the swoosh
// that breaks into lozenges and then dots toward either edge.
import { FRONT_SLEEVE } from '../../core/flat-figure';
import { SEAHAWKS_PALETTE as P } from '../parts';

// The foil is one colour: near black, turning green where light catches it.
const FOIL = ['#15302B', '#1F453C', P.rivalriesPine];
const foil = (light: number) => FOIL[Math.round(Math.min(1, Math.max(0, light)) * 2)];

type Point = readonly [x: number, y: number];

const round = (value: number) => Math.round(value * 10) / 10;
const ramp = (value: number, from: number, to: number) =>
  Math.min(1, Math.max(0, (value - from) / (to - from)));
const mix = (from: number, to: number, t: number) => from + (to - from) * t;

const place = ([x1, y1]: Point, [x2, y2]: Point) =>
  `transform="translate(${round((x1 + x2) / 2)} ${round((y1 + y2) / 2)}) rotate(${round((Math.atan2(y2 - y1, x2 - x1) * 180) / Math.PI)})"`;

/** A slash that tapers to a point at both ends. */
function needle(from: Point, to: Point, width: number, fill: string): string {
  const a = round(Math.hypot(to[0] - from[0], to[1] - from[1]) / 2);
  const [b, k] = [round(width / 1.6), round(a * 0.3)];
  return `<path d="M${-a} 0C${-k} ${-b} ${k} ${-b} ${a} 0C${k} ${b} ${-k} ${b} ${-a} 0Z" ${place(from, to)} fill="${fill}"/>`;
}

/** A slanted lozenge with rounded corners; `slant` is how far its ends lean. */
function lozenge(from: Point, to: Point, width: number, slant: number, fill: string): string {
  const a = round(Math.hypot(to[0] - from[0], to[1] - from[1]) / 2 - 1.5);
  const [b, lean] = [round(width / 2 - 1.5), round(slant)];
  const edge = round(b * 0.4);
  return `<path d="M${-a} ${edge}L${round(lean - a)} ${-b}H${round(a - lean / 3)}L${a} ${-edge}L${round(a - lean)} ${b}H${round(lean / 3 - a)}Z" ${place(from, to)} fill="${fill}" stroke="${fill}" stroke-width="3"/>`;
}

/** A long slash, blunt at the `from` end and tapering to the other. */
function taper(from: Point, to: Point, width: number, fill: string): string {
  const a = round(Math.hypot(to[0] - from[0], to[1] - from[1]) / 2);
  const b = round(width / 2);
  const x = (part: number) => round(a * part);
  return `<path d="M${-a} ${round(b * 0.5)}Q${x(-0.96)} ${-b} ${x(-0.7)} ${-b}C${x(-0.1)} ${-b} ${x(0.5)} ${round(-b * 0.7)} ${a} ${round(-b * 0.3)}C${x(0.7)} ${round(b * 0.6)} ${x(0.1)} ${b} ${x(-0.75)} ${b}Q${-a} ${b} ${-a} ${round(b * 0.5)}Z" ${place(from, to)} fill="${fill}"/>`;
}

// Where the collar's outer seam runs, so the print stops against it.
const collarSeam = (y: number) => (y < 437 ? 192 + (y - 383) * 0.5 : 219 + (y - 437) * 1.35);

// Head on, the body's lines drop off the shoulder and lean in toward the collar's point. Lanes
// count in from the armhole seam, starting outside it so the lean leaves no gap at the armpit, and
// `t` counts slashes down from the shoulder. They stop just above the chest word.
const LANES = 13;
const ROWS = 3.4;
function frontBody(lane: number, t: number): Point {
  const across = lane / (LANES - 1);
  const drop = mix(112, 118, across) * (t / ROWS) ** mix(0.84, 1.14, across);
  return [mix(97, 192, across) + 0.2 * drop + 0.0026 * drop ** 2, 374 + drop];
}

function bodyFront(): string {
  let art = '';
  for (let lane = -6; lane < LANES; lane++) {
    for (let row = -1; row < ROWS; row++) {
      const start = row + (lane & 1) * 0.5;
      const [from, to] = [Math.max(start, 0), Math.min(start + 0.86, ROWS)];
      if (to - from < 0.3) continue;
      const [head, tail] = [frontBody(lane, from), frontBody(lane, to)];
      if ([head, tail].some(([x, y]) => x + 7 > collarSeam(y))) continue;
      const low = ramp(head[1], 395, 470);
      const light = 1 - Math.abs(head[1] - 425) / 32 - (lane % 3) * 0.12;
      art += needle(head, tail, mix(5.8, 3.2, low), foil(light));
    }
  }
  return art;
}

// The front of the sleeve turns away head on, so it shows only the short end of the sleeve print.
function sleeveFront(): string {
  let art = '';
  for (let lane = 0; lane < 10; lane++) {
    for (let row = 0; row < 11; row++) {
      const [x, y] = [23 + lane * 10.2, 378 + (row + (lane % 2) * 0.5) * 15];
      const size = mix(15, 7, ramp(y, 385, 480)) * mix(0.75, 1, ramp(x, 24, 70));
      art += lozenge([x, y], [x + 0.42 * size, y + size], 4.8, size * 0.2, FOIL[0]);
    }
  }
  return art;
}

/** The right shoulder head on, in front template space. The left one is its mirror image. */
export const SOUNDWAVE_FRONT =
  `<g clip-path="url(#soundwave-body)">${bodyFront()}</g>` +
  `<g clip-path="url(#soundwave-sleeve)">${sleeveFront()}</g>`;
export const SOUNDWAVE_FRONT_CLIPS =
  `<clipPath id="soundwave-sleeve"><path d="${FRONT_SLEEVE}"/></clipPath>` +
  `<clipPath id="soundwave-body"><path clip-rule="evenodd" d="M0 300H300V600H0Z${FRONT_SLEEVE}"/></clipPath>`;

// Edges between the sleeve's columns, front to back, in side figure space. The long column pulls
// back from the front toward the hem.
const SLEEVE_EDGES: readonly (readonly [top: number, hem: number])[] = [
  [331, 326],
  [321, 313],
  [312, 300],
  [303, 287],
  [238, 241],
  [221, 224],
  [208, 211],
  [198, 201],
  [189, 192],
  [180, 183],
];
const PITCH = 17.5;
// The long slash that the swoosh lies on.
const SWOOSH_ROW = 4;

function sleeve(): string {
  let art = '';
  for (let column = 0; column < SLEEVE_EDGES.length - 1; column++) {
    for (let row = 0; row < 12; row++) {
      const y = 257 + (row + (column % 2) * 0.5) * PITCH;
      const edge = ([top, hem]: readonly [number, number]) => mix(top, hem, ramp(y, 274, 430));
      const [front, back] = [edge(SLEEVE_EDGES[column]), edge(SLEEVE_EDGES[column + 1])];
      const at = (x: number, drop = 0): Point => [x, y + drop + (x - 260) * 0.1];
      const light = 1 - Math.abs(y - 385) / 38 - Math.abs(back - 235) / 60;
      if (front - back < 30) {
        const gap = front - back > 14 ? 0.5 : 1.8;
        const size = front - back - 2 * gap;
        art += lozenge(
          at(back + gap),
          at(front - gap),
          size > 12 ? 7 : 6,
          size * 0.22,
          foil(light)
        );
        continue;
      }
      // Slashes behind the navy swoosh catch the light, which keeps it readable.
      const sheen = foil(row === SWOOSH_ROW ? 1 : light + 0.2);
      const [blunt, tip] = [at(back - 2 + (row % 3) * 2), at(front + 3 - ((row * 2) % 3) * 3)];
      art += row % 3 === 1 ? taper(tip, blunt, 7, sheen) : taper(blunt, tip, 7, sheen);
      // Shorter slashes lie in the gaps of the long column.
      if (row === SWOOSH_ROW) continue;
      const [tail, nose] = [
        [14, 6],
        [4, 17],
        [9, 9],
      ][row % 3];
      art += taper(at(back + tail, PITCH / 2), at(front - nose, PITCH / 2), 5, foil(light));
    }
  }
  return art;
}

/** The right sleeve in side figure space, down to the cuff. */
export const SOUNDWAVE_SLEEVE = sleeve();

// From the side only the edges of the body's print show, falling away in front of and behind the
// sleeve and stopping at the yoke.
function bodySide(): string {
  let art = '';
  for (let lane = 0; lane < 11; lane++) {
    for (let row = 0; row < 5; row++) {
      const y = 262 + (row + (lane % 2) * 0.5) * 24;
      const fall = (x: number, way: number, end: number) => {
        const at = (drop: number): Point => [x + way * drop * 0.26, y + drop];
        return y + 20 < end ? needle(at(0), at(20), 3.6, foil(ramp(y, 290, 350) * 0.6)) : '';
      };
      art += fall(300 + lane * 6.2, 1, 368) + fall(216 - lane * 6.2, -1, 352);
    }
  }
  return art;
}
export const SOUNDWAVE_BODY = bodySide();

/** The right pants leg in side figure space: rows of needles behind the navy line. */
export const SOUNDWAVE_PANTS = Array.from({ length: 95 }, (_, i) => {
  const [row, column] = [Math.floor(i / 5), i % 5];
  const [x, y] = [265 - column * 7.6, 762 + row * 22 - column * 1.6];
  return needle([x - 4, y], [x, y + 17], 3.3, foil(0.9 - Math.abs(row - 4) / 4));
}).join('');
