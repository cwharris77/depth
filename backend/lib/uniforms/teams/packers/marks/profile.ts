import { NIKE_MARK } from '../../core/pants-logos';

export const PACKERS_PROFILE_COLLAR = 'M231 348Q261 351 284 346Q313 344 339 354';

// The template faces right before mirroring. Keep the hook toward the chest.
export function packersProfileNike(color: string, centerY: number): string {
  const [x0, y0, x1, y1] = NIKE_MARK.box;
  const scale = 50 / (x1 - x0);
  return `<path d="${NIKE_MARK.paths[0].d}" transform="translate(279 ${centerY}) scale(${-scale} ${scale}) translate(${-(x0 + x1) / 2} ${-(y0 + y1) / 2})" fill="${color}"/>`;
}

export function packersProfileSleeveBand(y: number): string {
  return `M194 ${y - 13}Q278 ${y + 4} 364 ${y}`;
}

export const PACKERS_FRONT_BUMPER =
  '<path aria-label="PACKERS" transform="translate(254 92) scale(.66)" d="M0 0H10V10H3V17H0ZM3 3V7H7V3Z M11 17L14 0H20L23 17H20L19 13H15L14 17ZM16 10H18L17 3Z M25 0H35V4H28V13H35V17H25Z M37 0H40V7L44 0H48L43 8L48 17H44L40 10V17H37Z M50 0H60V3H53V7H58V10H53V14H60V17H50Z M62 0H72V9H69L73 17H69L65 10V17H62ZM65 3V7H69V3Z M75 0H85V4H78V7H85V17H75V13H82V10H75Z" fill="#203731" fill-rule="evenodd"/>';
