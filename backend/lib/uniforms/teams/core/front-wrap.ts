export type ProfileView = 'left' | 'right';

// The profile template faces right and is mirrored for the left view. Its sleeve centreline is the
// outermost line of the arm, which is the jersey silhouette's edge in the straight-on front.
const PROFILE_SLEEVE_CENTER_X = 278;
const FRONT_SLEEVE_EDGE = { right: 30, left: 558 };
// The front figure's viewBox starts 45 units down, so shared heights sit 45 units lower there.
const FRONT_Y_OFFSET = 45;

// Half the profile sleeve's width: the arm is treated as a round tube of this radius.
const SLEEVE_RADIUS = 79;
// Strip edges, measured in from the silhouette. The figure renders at one pixel per unit, so whole
// numbers keep antialiasing from leaving hairlines between strips.
const STRIP_EDGES = [0, 1, 2, 3, 5, 8, 12, 17, 23, 30, 38, 47, 57, 68, SLEEVE_RADIUS];

/**
 * How far in from the front silhouette a profile point sits, given its distance from the sleeve's
 * centreline. The front and side views look at the arm a quarter turn apart, so art near the
 * centreline is seen almost edge-on and only the chest-side end of a wide mark opens up.
 */
export function frontSleeveInset(distance: number): number {
  return SLEEVE_RADIUS - Math.sqrt(SLEEVE_RADIUS ** 2 - distance ** 2);
}

function sleeveDistance(inset: number): number {
  return Math.sqrt(SLEEVE_RADIUS ** 2 - (SLEEVE_RADIUS - inset) ** 2);
}

/**
 * Curves profile sleeve art around the arm onto both front sleeves. Heights and vertical sizes match
 * the profile; widths compress toward the silhouette. `art` returns template-space markup, exactly as
 * the profile places it.
 */
export function frontSleeveWrap(jerseyClip: string, art: (view: ProfileView) => string): string {
  const strips = STRIP_EDGES.slice(1).map((outer, index) => {
    const inset = STRIP_EDGES[index];
    const near = sleeveDistance(inset);
    return {
      inset,
      width: outer - inset,
      near,
      scale: (outer - inset) / (sleeveDistance(outer) - near),
    };
  });
  const clips = strips
    .map(
      ({ inset, width }, index) =>
        `<clipPath id="front-sleeve-strip-${index}"><rect x="${inset}" y="0" width="${width}" height="800"/></clipPath>`
    )
    .join('');
  const sleeve = (view: ProfileView) =>
    `<g id="front-sleeve-${view}">` +
    strips
      .map(
        ({ inset, near, scale }, index) =>
          `<g clip-path="url(#front-sleeve-strip-${index})"><g transform="translate(${inset - (PROFILE_SLEEVE_CENTER_X + near) * scale} ${FRONT_Y_OFFSET}) scale(${scale} 1)">${art(view)}</g></g>`
      )
      .join('') +
    '</g>';
  return `<defs>${clips}</defs><g clip-path="url(#${jerseyClip})"><g transform="translate(${FRONT_SLEEVE_EDGE.right} 0)">${sleeve('right')}</g><g transform="translate(${FRONT_SLEEVE_EDGE.left} 0) scale(-1 1)">${sleeve('left')}</g></g>`;
}

/** Adds the wrapped sleeves to a finished front figure, inside its own jersey clip. */
export function wrapSleevesOntoFront(svg: string, art: (view: ProfileView) => string): string {
  const jerseyClip = svg.match(/<clipPath id="([^"]+-jersey)">/)?.[1];
  if (!jerseyClip) throw new Error('Missing front jersey geometry');
  return svg.replace('</svg>', `${frontSleeveWrap(jerseyClip, art)}</svg>`);
}

/** Keeps digits readable in the left profile, which mirrors everything drawn in template space. */
export function readableInProfile(view: ProfileView, digits: string): string {
  return view === 'left'
    ? `<g transform="translate(${PROFILE_SLEEVE_CENTER_X * 2} 0) scale(-1 1)">${digits}</g>`
    : digits;
}

/** Places a mark by its centre and drawn height in template space, facing the chest. */
export function sleeveMarkTransform(
  [x0, y0, x1, y1]: readonly [number, number, number, number],
  centerY: number,
  height: number,
  facing: 'as-drawn' | 'flipped' = 'as-drawn'
): string {
  const scale = height / (y1 - y0);
  const scaleX = facing === 'flipped' ? -scale : scale;
  return `translate(${PROFILE_SLEEVE_CENTER_X} ${centerY}) scale(${scaleX} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`;
}

/**
 * Places a top-of-shoulder number in the profile. It lies nearly flat, so an eye-level side view sees
 * it as wide as the swoosh but less than half as tall.
 */
export function shoulderNumberTransform([x0, y0, x1, y1]: readonly [
  number,
  number,
  number,
  number,
]): string {
  return `translate(${PROFILE_SLEEVE_CENTER_X} 401) scale(${48 / (x1 - x0)} ${21 / (y1 - y0)}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`;
}

/** Fits lettering on the visible strip of the front bumper, above the cage's top rail. */
export function bumperLetteringTransform([x0, y0, x1, y1]: readonly [
  number,
  number,
  number,
  number,
]): string {
  const scale = Math.min(9 / (y1 - y0), 44 / (x1 - x0));
  return `translate(280 93.2) scale(${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})`;
}
