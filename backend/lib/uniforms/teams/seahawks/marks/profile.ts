import { sleeveMarkTransform } from '../../core/front-wrap';
import { packersProfileNike } from '../../packers/marks/profile';
import { packersRivalriesFrontHelmet } from '../../packers/views/rivalries';
import { SEAHAWKS_THROWBACK_HAWK } from './throwback-hawk';
import { SEAHAWKS_PALETTE as p } from '../parts';
export const collar = 'M234 349Q278 362 332 352';
export const shoulderBand = 'M106 445L228 410L205 450L106 478Z';
export type Kit = 'home' | 'away' | 'green' | 'throwback' | 'rivalries';
export const legs = {
  navy: p.pantsNavy,
  grey: p.pantsGrey,
  'white-plain': p.white,
  'action-green': p.actionGreen,
  throwback: p.throwbackPantsSilver,
  'rivalries-silver': p.pantsRivalries,
};
export const bodies = {
  home: p.jerseyNavy,
  away: p.white,
  green: p.actionGreen,
  throwback: p.throwbackRoyal,
  rivalries: p.pantsRivalries,
};

export function legArt(pants: string) {
  if (pants === 'throwback')
    return [p.white, p.throwbackGreen, p.white, p.throwbackRoyal]
      .map(
        (color, i) =>
          `<path d="M278 750V1160" stroke="${color}" stroke-width="${[54, 48, 24, 18][i]}"/>`
      )
      .join('');
  if (pants === 'rivalries-silver')
    return (
      `<path d="M299 750V1160" stroke="${p.navy}" stroke-width="10"/>` +
      Array.from(
        { length: 30 },
        (_, i) =>
          `<path d="M244 ${750 + i * 14}l5 3 3 10-5-3z m12 0 5 3 3 10-5-3z m12 0 5 3 3 10-5-3z m12 0 5 3 3 10-5-3z" fill="${p.rivalriesPine}"/>`
      ).join('')
    );
  const feather = pants === 'navy' ? p.green : legs[pants as keyof typeof legs];
  return `<path d="M278 750V1160" stroke="${p.navy}" stroke-width="44"/><path fill="${feather}" d="${Array.from({ length: 12 }, (_, i) => `M261 ${765 + i * 32}l17 6 17-6v23l-17 6-17-6z`).join('')}"/>`;
}

function throwbackSleeve() {
  const colors = {
    royal: p.throwbackRoyal,
    white: p.white,
    eye: p.throwbackGreen,
    block: p.throwbackGreen,
  };
  const hawk = SEAHAWKS_THROWBACK_HAWK.paths
    .map(
      ({ d, slot }) =>
        `<path d="${d}" fill="${colors[slot]}" ${slot === 'royal' ? 'stroke="white" stroke-width="26" paint-order="stroke"' : ''}/>`
    )
    .join('');
  return (
    packersProfileNike(p.white, 428) +
    `<path d="M185 481H370" stroke="white" stroke-width="35"/><path d="M185 481H370" stroke="${p.throwbackGreen}" stroke-width="28"/><g transform="${sleeveMarkTransform(SEAHAWKS_THROWBACK_HAWK.box, 482, 78)}">${hawk}</g>`
  );
}

function soundwave() {
  const rows = Array.from({ length: 14 }, (_, i) =>
    Array.from({ length: 6 }, (_, j) => {
      const width = 5 + Math.round(22 * Math.abs(Math.sin(i / 4 + j / 2)));
      return `M${194 + j * 30} ${357 + i * 14}l${width} -6 -3 6 -${width} 6z`;
    }).join('')
  ).join('');
  return (
    `<path d="${rows}" fill="${p.rivalriesPine}"/><path d="M180 544H375" stroke="${p.navy}" stroke-width="15"/>` +
    packersProfileNike(p.navy, 443)
  );
}

export function helmetFront(kit: Kit) {
  const classic = kit === 'throwback',
    teal = kit === 'rivalries';
  const shell = classic ? p.throwbackSilver : teal ? p.rivalriesTeal : p.navy;
  const cage = classic ? p.throwbackRoyal : teal ? shell : p.facemaskBlack;
  const crown =
    classic || teal
      ? ''
      : `<path fill="${p.crownWedge}" d="${Array.from({ length: 8 }, (_, i) => `M250 ${7 + i * 10}l30 5 30-5v7l-30 5-30-5z`).join('')}"/>`;
  const edge = `<path d="M390 76Q371 65 361 82L366 111Q375 96 396 102Z" fill="${classic ? p.throwbackRoyal : shell}" stroke="${teal ? p.chrome : p.white}" stroke-width="5"/>`;
  const bumper = classic
    ? ''
    : `<path fill="${p.navy}" transform="translate(257 90) scale(.61 .8)" d="M7 0H0V6H5V8H0V10H7V4H2V2H7Z M9 0H16V2H11V4H15V6H11V8H16V10H9Z M18 10L20 0H24L26 10H24L23 7H21L20 10Z M28 0H30V4H33V0H35V10H33V6H30V10H28Z M37 10L39 0H43L45 10H43L42 7H40L39 10Z M46 0H48L49 7L51 2L53 7L54 0H56L55 10H52L51 7L50 10H47Z M58 0H60V4L63 0H66L62 5L66 10H63L60 6V10H58Z M75 0H68V6H73V8H68V10H75V4H70V2H75Z"/>`;
  return Buffer.from(
    packersRivalriesFrontHelmet
      .toString('utf8')
      .replace(/#(?:EBDBB2|EFDFB8|445251|DAAF33)/g, shell)
      .replace(/#(?:9F957F|AAA08B|384645|7D9492)/g, p.wolfGrey)
      .replaceAll('#353F3F', cage)
      .replace(
        '<path d="M166 130',
        (v) => crown + edge + `<g transform="translate(560 0) scale(-1 1)">${edge}</g>` + v
      )
      .replace('</svg>', bumper + '</svg>')
  );
}

export function sleeve(kit: Kit, band: string) {
  const body = bodies[kit];
  if (kit === 'throwback') return throwbackSleeve();
  if (kit === 'rivalries') return soundwave();
  return (
    `<path fill="${band}" d="M184 400L226 431L242 447H314L330 431L357 400H375V433L357 433L325 464L304 488H252L231 464L184 433Z"/><path fill="${kit === 'home' ? p.green : p.navy}" stroke="${body}" stroke-width="5" d="M230 424Q278 415 326 424L308 457L278 467L248 457Z"/>` +
    packersProfileNike(kit === 'home' ? p.navy : p.green, 441)
  );
}
