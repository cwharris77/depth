// A declarative jersey description: named construction primitives and palette tokens, no
// coordinates. expandJersey() owns all geometry, fitted once to the shared mannequin, and emits
// ordinary UniformPart layers.
import { placeMark, placeMarkOnPair, type AnchorPair, type Mark, type PlacedMark } from './marks';
import type { PaletteRef, PartLayer, UniformPart } from './parts';
import { JERSEY_NUMBER_THREE } from '../../jersey-art';
import {
  GENERIC_COLLAR_PATH,
  LEGACY_ROUNDED_COLLAR_PATH,
  modernInsetVCollar,
  narrowVCollar,
} from './shared';

export type JerseySize = 's' | 'm' | 'l';
export type JerseyBand = { color: string; size: JerseySize };
export type JerseyGap = 'none' | 'hairline' | 'narrow' | 'wide' | 'broad';

declare const anchored: unique symbol;

// A mark placed by anchor from its own box. Built only by anchoredMark(), which checks the slot
// map against the mark's own slots at compile time.
export interface AnchoredJerseyMark {
  paint: 'under' | 'over';
  mark: Mark;
  anchor:
    | AnchorPair
    | 'sleeve-left'
    | 'sleeve-right'
    | 'shoulder-left'
    | 'shoulder-right'
    | 'sleeve-top-left'
    | 'sleeve-top-right';
  slots: Readonly<Record<string, PaletteRef | null>>;
  // Layer id stem, prefixed with the jersey's prefix.
  id: string;
  readonly [anchored]: true;
}

export function anchoredMark<S extends string>(use: {
  paint: 'under' | 'over';
  mark: Mark<S>;
  anchor: AnchoredJerseyMark['anchor'];
  slots: Record<S, PaletteRef | null>;
  id: string;
}): AnchoredJerseyMark {
  return use as unknown as AnchoredJerseyMark;
}

// Art on the jersey: a mark already in mannequin space, or a mark placed by anchor. 'under' paints
// before the construction (a logo that sits beneath stripes and numerals), 'over' after it.
export type JerseyMarkUse = { paint: 'under' | 'over'; mark: PlacedMark } | AnchoredJerseyMark;

export interface JerseyNumber {
  // Optional chest-only height, extending downward from the authored top.
  height?: number;
  fill: string;
  outline: string;
  outlineWeight: 'none' | 'thin' | 'regular' | 'heavy' | 'x-heavy';
  // 'mesh' overlays the numeral with the shared mesh texture; 'plain' draws it flat.
  texture?: 'mesh' | 'plain';
  glyphPath?: string;
  glyphLabel?: string;
  // A second, wider outline in this colour drawn outside `outline`.
  outerOutline?: string;
  outerOutlineWeight?: JerseyNumber['outlineWeight'];
}

export interface JerseySpec {
  body: string;
  collar: {
    style: 'shallow-v' | 'inset-v' | 'narrow-v' | 'rounded' | 'none';
    color?: string;
    trim?: string;
    // Fill for the neck opening inside the V. Defaults to the body color; a darker shade of the
    // body reads as the jersey's inside without needing an outline.
    inside?: string;
    // inset-v only: see modernInsetVCollar.
    lining?: string;
    backBar?: string;
    ribFill?: string;
    // inset-v and narrow-v.
    outline?: boolean;
    // narrow-v only: hairlines of this colour along both edges of the trim.
    trimEdge?: string;
  };
  // Color blocks stacked down from the top of each sleeve. The first band is the cap: it fills up
  // to the shoulder seam with a curved inner edge. Every band edge slopes down toward the body.
  shoulderPanel?: { bands: JerseyBand[] };
  // Canted stripes running down from the shoulder line, listed from the collar outward. Each
  // stripe leans its lower end toward the body.
  shoulderStripes?: { bands: JerseyBand[]; gap: JerseyGap };
  // The numeral lying along the top of each shoulder, its top toward the collar, with an optional
  // thin outline.
  shoulderNumber?: { fill: string; outline?: string };
  // Horizontal stripes around the upper arm, below any shoulder panel. `edge` pipes every band
  // with a thin band of that colour above and below it; the gap is measured between pipings.
  // `position: 'hem'` ends the stack at the sleeve hem instead of starting it on the upper arm.
  sleeveStripes?: { bands: JerseyBand[]; gap: JerseyGap; edge?: string; position?: 'hem' };
  // A solid band at the sleeve opening.
  cuff?: { color: string; size: JerseySize };
  // The numeral repeated small and upright on the lower outer face of each sleeve.
  // 'upper' sets the numeral on the upper arm, above a sleeve stripe stack.
  sleeveNumber?: { fill: string; outline?: string; position?: 'upper' };
  number: JerseyNumber;
  // Logos and wordmarks. Omitted, the jersey carries none.
  marks?: readonly JerseyMarkUse[];
}

const SIZE_PX: Record<JerseySize, number> = { s: 11, m: 16, l: 28 };
const GAP_PX: Record<JerseyGap, number> = { none: 0, hairline: 3, narrow: 6, wide: 12, broad: 18 };
const OUTLINE_PX = { none: 0, thin: 8, regular: 14, heavy: 20, 'x-heavy': 26 };
// How much wider the outer outline's stroke is than the inner outline's.
const OUTER_OUTLINE_EXTRA = 16;

type Sleeve = { outer: number; inner: number };
const SLEEVE_LEFT: Sleeve = { outer: 30, inner: 96 };
const SLEEVE_RIGHT: Sleeve = { outer: 558, inner: 492 };

const SHOULDER_TOP = 428; // where the shoulder panel starts at the outer sleeve edge
const SHOULDER_SLANT = 22; // how much lower each band edge sits at the inner end
const CAP_REACH = 60; // the cap extends this far above its band; the silhouette clip trims it
const STRIPES_TOP = 476;
const STRIPE_EDGE_PX = 3;
// The shoulder bar's top edge at its outer and collar ends on the left sleeve, following the
// silhouette's shoulder line about 14 units below it.
// The left shoulder line the shoulder numeral sits on, outer end to collar end.
const SHOULDER_LINE_OUTER = [87, 433] as const;
const SHOULDER_LINE_INNER = [159, 420] as const;
const SHOULDER_NUMBER_HEIGHT = 70;
const SHOULDER_NUMBER_OUTLINE = 1.5;
const SHOULDER_STRIPE_REF_Y = 400; // where the first stripe's collar-side edge is placed
const SHOULDER_STRIPE_START_X = 156; // that edge's x on the left sleeve at SHOULDER_STRIPE_REF_Y
const SHOULDER_STRIPE_LEAN = 0.25; // inward x shift per unit of drop
const SHOULDER_STRIPE_TOP = 360; // above the shoulder line; the silhouette clip trims it
const SHOULDER_STRIPE_BOTTOM = 495;
const MIRROR_X = SLEEVE_LEFT.outer + SLEEVE_RIGHT.outer;
const CUFF_BOTTOM = 591;
const SLEEVE_NUMBER_HEIGHT = 40;
const SLEEVE_NUMBER_CENTER_Y = 542;
const UPPER_SLEEVE_NUMBER_CENTER_Y = 453;

function slantedBand(side: Sleeve, yOuter: number, yInner: number, h: number) {
  return `M${side.outer},${yOuter} L${side.inner},${yInner} L${side.inner},${yInner + h} L${side.outer},${yOuter + h} Z`;
}

function cap(side: Sleeve, yBottomOuter: number, yBottomInner: number) {
  const top = yBottomOuter - CAP_REACH;
  const xMid = side.outer + 0.5 * (side.inner - side.outer);
  return `M${side.outer},${yBottomOuter} L${side.outer},${top} L${xMid},${top} Q${side.inner},${top + 10} ${side.inner},${yBottomInner} Z`;
}

// One canted stripe spanning [xOuter, xInner] on the left sleeve at SHOULDER_STRIPE_REF_Y,
// mirrored onto the right sleeve.
function shoulderStripe(side: Sleeve, xOuter: number, xInner: number) {
  const at = (x: number, y: number) => {
    const lx = x + SHOULDER_STRIPE_LEAN * (y - SHOULDER_STRIPE_REF_Y);
    return `${side === SLEEVE_LEFT ? lx : MIRROR_X - lx},${y}`;
  };
  const [t, b] = [SHOULDER_STRIPE_TOP, SHOULDER_STRIPE_BOTTOM];
  return `M${at(xOuter, t)} L${at(xInner, t)} L${at(xInner, b)} L${at(xOuter, b)} Z`;
}

// Scale, rotate and centre a glyph authored with absolute coordinate pairs (M/L/C/Q/Z).
function numeralAt(
  cx: number,
  cy: number,
  height: number,
  angle: number,
  glyph = JERSEY_NUMBER_THREE
) {
  const nums = (glyph.match(/-?\d+(?:\.\d+)?/g) ?? []).map(Number);
  const xs = nums.filter((_, i) => i % 2 === 0);
  const ys = nums.filter((_, i) => i % 2 === 1);
  const [x0, x1, y0, y1] = [Math.min(...xs), Math.max(...xs), Math.min(...ys), Math.max(...ys)];
  const k = height / (y1 - y0);
  const [cos, sin] = [Math.cos(angle), Math.sin(angle)];
  const round = (v: number) => String(Math.round(v * 100) / 100);
  const out: string[] = [];
  const d = glyph.replace(/-?\d+(?:\.\d+)?/g, () => '#');
  for (let i = 0; i < nums.length; i += 2) {
    const dx = (nums[i] - (x0 + x1) / 2) * k;
    const dy = (nums[i + 1] - (y0 + y1) / 2) * k;
    out.push(round(cx + dx * cos - dy * sin), round(cy + dx * sin + dy * cos));
  }
  let j = 0;
  return d.replace(/#/g, () => out[j++]);
}

// Stretch only the chest glyph; shoulder and sleeve placements retain their authored aspect.
function chestNumeral(glyph: string, height: number): string {
  if (!Number.isFinite(height) || height <= 0) throw new Error('Invalid chest numeral height');
  const values = (glyph.match(/-?\d+(?:\.\d+)?/g) ?? []).map(Number);
  const ys = values.filter((_, i) => i % 2 === 1);
  const top = Math.min(...ys);
  const scale = height / (Math.max(...ys) - top);
  let index = 0;
  return glyph.replace(/-?\d+(?:\.\d+)?/g, (value) => {
    const y = index++ % 2 === 1;
    return y ? String(Math.round((top + (Number(value) - top) * scale) * 100) / 100) : value;
  });
}

// Small and upright, centred on the lower outer face of the sleeve.
function sleeveNumber(side: Sleeve, glyph?: string, position?: 'upper') {
  return numeralAt(
    (side.outer + side.inner) / 2,
    position === 'upper' ? UPPER_SLEEVE_NUMBER_CENTER_Y : SLEEVE_NUMBER_CENTER_Y,
    SLEEVE_NUMBER_HEIGHT,
    0,
    glyph
  );
}

// Lying along the shoulder line with the numeral's top toward the collar, so seen from above the two
// tops point at each other. Each is the printed numeral rotated, never reflected: the open side of a
// 3 faces the back on the left sleeve and the front on the right.
function shoulderNumber(side: Sleeve, glyph?: string) {
  const [[xo, yo], [xi, yi]] = [SHOULDER_LINE_OUTER, SHOULDER_LINE_INNER];
  const angle = Math.atan2(xi - xo, -(yi - yo));
  const [cx, cy] = [(xo + xi) / 2, (yo + yi) / 2];
  return side === SLEEVE_LEFT
    ? numeralAt(cx, cy, SHOULDER_NUMBER_HEIGHT, angle, glyph)
    : numeralAt(MIRROR_X - cx, cy, SHOULDER_NUMBER_HEIGHT, -angle, glyph);
}

function bothSleeves(id: string, color: string, shape: (side: Sleeve) => string): PartLayer[] {
  const layer = (
    suffix: string,
    surface: 'sleeve-left' | 'sleeve-right',
    side: Sleeve
  ): PartLayer => ({
    id: `${id}-${suffix}`,
    surface,
    clip: true,
    kind: 'fill',
    fill: color,
    d: shape(side),
  });
  return [layer('left', 'sleeve-left', SLEEVE_LEFT), layer('right', 'sleeve-right', SLEEVE_RIGHT)];
}

function collarLayers(prefix: string, spec: JerseySpec): PartLayer[] {
  const { style, color, trim, inside, lining, backBar, outline, trimEdge } = spec.collar;
  if (style === 'none' || !color) return [];
  const stroke = (id: string, d: string, width: number, c: string): PartLayer => ({
    id: `${prefix}-${id}`,
    surface: 'collar',
    clip: true,
    kind: 'stroke',
    stroke: c,
    strokeWidth: width,
    d,
  });
  switch (style) {
    case 'shallow-v':
      return [
        stroke('collar', GENERIC_COLLAR_PATH, 16, color),
        ...(trim ? [stroke('collar-trim', GENERIC_COLLAR_PATH, 6, trim)] : []),
      ];
    case 'rounded':
      return [
        stroke('collar', LEGACY_ROUNDED_COLLAR_PATH, 12, color),
        ...(trim ? [stroke('collar-trim', LEGACY_ROUNDED_COLLAR_PATH, 4, trim)] : []),
      ];
    case 'inset-v':
      return modernInsetVCollar({
        idPrefix: prefix,
        colors: {
          interior: inside ?? spec.body,
          edge: color,
          inset: trim ?? color,
          placket: color,
          ribFill: spec.collar.ribFill,
          lining,
          backBar,
        },
        outline,
      });
    case 'narrow-v':
      return narrowVCollar({
        idPrefix: prefix,
        colors: { interior: inside ?? spec.body, band: color, trim, trimEdge },
        outline,
      });
  }
}

const isPair = (anchor: AnchoredJerseyMark['anchor']): anchor is AnchorPair =>
  anchor === 'sleeves' ||
  anchor === 'shoulders' ||
  anchor === 'sleeve-tops' ||
  anchor === 'sleeve-logos' ||
  anchor === 'sleeve-wraps' ||
  anchor === 'sleeve-front-logos';

// Layers for one mark use: a placed mark's own layers copied as-is, or a mark placed by anchor.
function markLayers(prefix: string, use: JerseyMarkUse): PartLayer[] {
  if (!('anchor' in use)) return use.mark.layers.map((l) => ({ ...l }));
  const id = `${prefix}-${use.id}`;
  return isPair(use.anchor)
    ? placeMarkOnPair(id, use.mark, use.anchor, use.slots)
    : placeMark(id, use.mark, use.anchor, use.slots);
}

export function expandJersey(prefix: string, spec: JerseySpec): UniformPart {
  const layers: PartLayer[] = [];

  let y = SHOULDER_TOP;
  spec.shoulderPanel?.bands.forEach((band, i) => {
    const h = SIZE_PX[band.size];
    const top = y;
    layers.push(
      ...bothSleeves(`${prefix}-shoulder-${i}`, band.color, (side) =>
        i === 0
          ? cap(side, top + h, top + h + SHOULDER_SLANT)
          : slantedBand(side, top, top + SHOULDER_SLANT, h)
      )
    );
    y += h;
  });

  if (spec.shoulderStripes) {
    const gap = GAP_PX[spec.shoulderStripes.gap];
    let x = SHOULDER_STRIPE_START_X;
    spec.shoulderStripes.bands.forEach((band, i) => {
      const inner = x;
      const outer = x - SIZE_PX[band.size];
      layers.push(
        ...bothSleeves(`${prefix}-shoulder-stripe-${i}`, band.color, (side) =>
          shoulderStripe(side, outer, inner)
        )
      );
      x = outer - gap;
    });
  }

  if (spec.shoulderNumber) {
    const { fill, outline } = spec.shoulderNumber;
    const shoulderGlyph = (side: Sleeve) => shoulderNumber(side, spec.number.glyphPath);
    if (outline) {
      layers.push(
        ...bothSleeves(`${prefix}-shoulder-number-outline`, outline, shoulderGlyph).map(
          (l): PartLayer => ({
            id: l.id,
            surface: l.surface,
            clip: true,
            kind: 'stroke',
            stroke: outline,
            strokeWidth: SHOULDER_NUMBER_OUTLINE * 2,
            d: l.d,
          })
        )
      );
    }
    layers.push(...bothSleeves(`${prefix}-shoulder-number`, fill, shoulderGlyph));
  }

  if (spec.sleeveStripes) {
    const { edge } = spec.sleeveStripes;
    const gap = GAP_PX[spec.sleeveStripes.gap];
    const e = edge ? STRIPE_EDGE_PX : 0;
    const stackHeight = spec.sleeveStripes.bands.reduce(
      (sum, band, i) => sum + SIZE_PX[band.size] + 2 * e + (i > 0 ? gap : 0),
      0
    );
    let sy = spec.sleeveStripes.position === 'hem' ? CUFF_BOTTOM - stackHeight : STRIPES_TOP;
    spec.sleeveStripes.bands.forEach((band, i) => {
      const h = SIZE_PX[band.size];
      const top = sy + e;
      if (edge) {
        layers.push(
          ...bothSleeves(`${prefix}-stripe-${i}-edge`, edge, (side) =>
            slantedBand(side, sy, sy, h + 2 * e)
          )
        );
      }
      layers.push(
        ...bothSleeves(`${prefix}-stripe-${i}`, band.color, (side) =>
          slantedBand(side, top, top, h)
        )
      );
      sy += h + 2 * e + gap;
    });
  }

  if (spec.cuff) {
    const h = SIZE_PX[spec.cuff.size] + 10;
    layers.push(
      ...bothSleeves(`${prefix}-cuff`, spec.cuff.color, (side) =>
        slantedBand(side, CUFF_BOTTOM - h, CUFF_BOTTOM - h, h)
      )
    );
  }

  if (spec.sleeveNumber) {
    const { fill, outline, position } = spec.sleeveNumber;
    const sleeveGlyph = (side: Sleeve) => sleeveNumber(side, spec.number.glyphPath, position);
    if (outline) {
      layers.push(
        ...bothSleeves(`${prefix}-sleeve-number-outline`, outline, sleeveGlyph).map(
          (l): PartLayer => ({
            id: l.id,
            surface: l.surface,
            clip: true,
            kind: 'stroke',
            stroke: outline,
            strokeWidth: SHOULDER_NUMBER_OUTLINE * 2,
            d: l.d,
          })
        )
      );
    }
    layers.push(...bothSleeves(`${prefix}-sleeve-number`, fill, sleeveGlyph));
  }

  layers.push(...collarLayers(prefix, spec));

  const chestPath =
    spec.number.height === undefined
      ? spec.number.glyphPath
      : chestNumeral(spec.number.glyphPath ?? JERSEY_NUMBER_THREE, spec.number.height);

  if (spec.number.outerOutline) {
    layers.push({
      id: `${prefix}-number-outer-outline`,
      surface: 'jersey',
      clip: true,
      kind: 'stroke',
      stroke: spec.number.outerOutline,
      strokeWidth: spec.number.outerOutlineWeight
        ? OUTLINE_PX[spec.number.outerOutlineWeight]
        : OUTLINE_PX[spec.number.outlineWeight] + OUTER_OUTLINE_EXTRA,
      d: chestPath ?? JERSEY_NUMBER_THREE,
    });
  }

  const part: UniformPart = {
    base: spec.body,
    layers,
    number: {
      fill: spec.number.fill,
      outline: spec.number.outline,
      outlineWidth: OUTLINE_PX[spec.number.outlineWeight],
      ...(chestPath
        ? { glyphPath: chestPath, texture: spec.number.texture ?? 'mesh' }
        : spec.number.texture === 'plain' && { glyphPath: JERSEY_NUMBER_THREE }),
      ...(spec.number.glyphLabel && { glyphLabel: spec.number.glyphLabel }),
    },
  };

  if (!spec.marks?.length) return part;
  const under = spec.marks.filter((m) => m.paint === 'under').flatMap((m) => markLayers(prefix, m));
  const over = spec.marks.filter((m) => m.paint === 'over').flatMap((m) => markLayers(prefix, m));
  return { ...part, layers: [...under, ...part.layers, ...over] };
}
