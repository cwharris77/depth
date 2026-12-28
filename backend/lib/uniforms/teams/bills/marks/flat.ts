import { flatSwoosh } from '../../core/flat-figure';
import type { PlacedMark } from '../../core/marks';
import {
  BILLS_RIVALRIES_CHEST_WORDMARK,
  BILLS_RIVALRIES_COLLAR_LABEL,
  billsChestWordmark,
} from './jersey-art';

export const BILLS_ROYAL = '#00338D';
export const BILLS_RED = '#C60C30';
export const BILLS_NAVY = '#13213C';
const WHITE = '#FFFFFF';
const ICE = '#A9ADB1';
const ICE_LIGHT = '#D6D8DA';
const NICKEL_INK = '#52515A';
const NICKEL_FINE = '#67666E';

const path = (d: string, fill: string) => `<path d="${d}" fill="${fill}"/>`;
const line = (d: string, stroke: string, width: number) =>
  `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${width}"/>`;
const group = (transform: string, art: string) => `<g transform="${transform}">${art}</g>`;
const rect = (x: number, y: number, width: number, height: number, fill: string) =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${fill}"/>`;

// The block digit has four corner cuts, shallow square terminals, and a pinched right waist.
const THREE =
  'M260 539H333L350 555V606L340 615L351 624V675L334 694H253L237 678V650H269V661H316V628H279V598H315V565H269V575H238V554Z';

export type BillsJersey = 'blue' | 'white' | 'rivalries' | 'nickel-city';

export function billsNumeral(jersey: BillsJersey, shoulder = false): string {
  const fill = {
    blue: WHITE,
    white: BILLS_ROYAL,
    rivalries: 'url(#bills-silver-twill)',
    'nickel-city': BILLS_ROYAL,
  }[jersey];
  const cold = jersey === 'rivalries';
  const nickel = jersey === 'nickel-city';
  const outer = cold ? '#F2F5F9' : nickel ? BILLS_RED : BILLS_NAVY;
  const inner = cold ? BILLS_ROYAL : nickel ? WHITE : BILLS_RED;
  const outerWidth = shoulder ? (cold ? 15 : 11) : cold ? 13 : 8;
  return (
    `<path d="${THREE}" fill="${fill}" stroke="${outer}" stroke-width="${outerWidth}" paint-order="stroke" stroke-linejoin="miter"/>` +
    `<path d="${THREE}" fill="${fill}" stroke="${inner}" stroke-width="${outerWidth - 3}" paint-order="stroke" stroke-linejoin="miter"/>`
  );
}

export const billsProfileNumeral = (numeral: string) =>
  group('translate(278 364) scale(.43 .124) translate(-294 -616.5)', numeral);

const markPaths = (mark: PlacedMark, fill: string) =>
  mark.layers.map((layer) => path(layer.d, fill)).join('');

export function billsChest(jersey: BillsJersey): string {
  let branding: string;
  if (jersey === 'nickel-city') {
    branding = standardBuffalo(396, 473, 43);
  } else if (jersey === 'rivalries') {
    branding = group(
      'translate(294 519) scale(.75 .94) translate(-294 -518)',
      markPaths(BILLS_RIVALRIES_CHEST_WORDMARK, BILLS_ROYAL)
    );
  } else {
    const color = jersey === 'blue' ? WHITE : BILLS_ROYAL;
    branding = group(
      'translate(294 519) scale(.84 .89) translate(-294 -518)',
      markPaths(billsChestWordmark(color), color)
    );
  }
  return branding + billsNumeral(jersey);
}

const BILLS_CHEST_SEAM = 'M103 447C155 458 225 475 271 487Q294 495 317 487C363 475 433 458 485 447';
const COLLAR_RIGHT = {
  outer: 'M208 383H236C237 399 252 415 270 432L258 456Q211 423 208 383Z',
  inner: 'M232 383H236C237 399 252 415 270 432L267 440C242 420 229 400 232 383Z',
  red: 'M226 383H233C232 399 245 419 268 437L264 444C240 424 227 405 226 383Z',
};

export function billsCollar(jersey: BillsJersey) {
  const cold = jersey === 'rivalries';
  const nickel = jersey === 'nickel-city';
  const band = jersey === 'blue' ? WHITE : BILLS_ROYAL;
  const color = nickel ? BILLS_ROYAL : cold ? '#E1E8F0' : band;
  const front =
    cold || nickel
      ? path(
          'M208 383H236C237 395 242 402 249 408L294 451L339 408C346 402 351 395 352 383H380C382 406 372 424 356 438L294 495L232 438C216 424 206 406 208 383Z',
          color
        )
      : path(COLLAR_RIGHT.outer, color) +
        path(COLLAR_RIGHT.red, BILLS_RED) +
        path(COLLAR_RIGHT.inner, BILLS_NAVY);
  const side =
    cold || nickel
      ? path('M222 336L284 348Q323 353 353 366L353 373C334 360 310 353 286 349L221 338Z', color)
      : line('M222 339L284 350Q324 356 350 370', color, 9) +
        line('M222 336L284 347Q324 353 350 367', BILLS_RED, 2.6) +
        line('M222 334L284 345Q324 351 350 365', BILLS_NAVY, 1.2);
  return {
    frontArt: cold || nickel ? front : front + group('translate(588 0) scale(-1 1)', front),
    sideArt: side,
    outerPath:
      cold || nickel
        ? 'M208 383C206 406 216 424 232 438L294 495L356 438C372 424 382 406 380 383'
        : 'M208 383Q208 420 258 456L274 451L280 466Q294 485 308 466L314 451L330 456Q380 420 380 383',
  };
}

export function billsChestSeam(jersey: BillsJersey, seam: string): string {
  if (jersey === 'rivalries') {
    return (
      path(
        'M26 378H562V468C495 470 435 481 367 485L294 495L221 485C153 481 93 470 26 468Z',
        'url(#bills-shoulder-frost)'
      ) + line('M65 466Q147 468 221 485L294 495L367 485Q441 468 523 466', seam, 1.35)
    );
  }
  const tonalSeam = { blue: '#193D80', white: '#D5DDE7', 'nickel-city': '#85828A' }[jersey];
  return line(BILLS_CHEST_SEAM, tonalSeam, 1.6);
}

function verticalBands(start: number, bands: ReadonlyArray<readonly [number, string]>): string {
  let x = start;
  return bands
    .map(([width, color]) => {
      const band = rect(x, 759, width, 396, color);
      x += width;
      return band;
    })
    .join('');
}

export function billsPantsStripe(pants: string): string {
  if (pants === 'rivalries') {
    return (
      rect(249, 759, 59, 396, 'url(#bills-pants-frost)') +
      line('M249 760V1153M308 760V1153', '#D4DDE7', 1.2)
    );
  }
  if (pants === 'nickel-city') {
    return (
      verticalBands(249, [
        [3, NICKEL_FINE],
        [6, 'none'],
        [11, NICKEL_INK],
        [6, 'none'],
        [11, NICKEL_INK],
        [6, 'none'],
        [3, NICKEL_FINE],
      ]) + standardBuffalo(278, 839, 60)
    );
  }
  const edge = pants === 'blue' ? WHITE : BILLS_ROYAL;
  return (
    verticalBands(255, [
      [2, BILLS_NAVY],
      [9, edge],
      [24, BILLS_RED],
      [9, edge],
      [2, BILLS_NAVY],
    ]) + standardBuffalo(278, 817, 61)
  );
}

export const BILLS_SOCK_ANKLE_FRONT = rect(106, 1419, 124, 41, WHITE);
export const BILLS_SOCK_ANKLE_SIDE = rect(212, 1374, 170, 63, WHITE);

export const BILLS_COLD_SIDE_YOKE = path(
  'M187 335H364L409 430Q329 436 279 437Q219 436 156 434Z',
  'url(#bills-shoulder-frost)'
);

export function billsSleeve(jersey: BillsJersey, swoosh: string): string {
  const logo = flatSwoosh(278, 404, 42, swoosh);
  if (jersey === 'rivalries') {
    return (
      rect(185, 375, 185, 120, 'url(#bills-shoulder-frost)') +
      logo +
      buffalo('bills-sleeve-ice-buffalo', 278, 455, 101)
    );
  }
  if (jersey === 'nickel-city') {
    return (
      logo +
      [422, 456]
        .map(
          (y) =>
            rect(184, y, 192, 2.2, NICKEL_FINE) +
            rect(184, y + 7, 192, 9, NICKEL_INK) +
            rect(184, y + 21, 192, 2.2, NICKEL_FINE)
        )
        .join('')
    );
  }
  const stripe = jersey === 'blue' ? WHITE : BILLS_ROYAL;
  return (
    logo +
    [425, 455]
      .map(
        (y) =>
          rect(184, y, 192, 21, BILLS_NAVY) +
          rect(184, y + 1.5, 192, 18, BILLS_RED) +
          rect(184, y + 5.5, 192, 10, stripe)
      )
      .join('')
  );
}

export function billsCollarLettering(jersey: BillsJersey): string {
  if (jersey === 'rivalries') {
    return group('translate(0 5)', markPaths(BILLS_RIVALRIES_COLLAR_LABEL, BILLS_ROYAL));
  }
  if (jersey === 'nickel-city') {
    return group(
      'translate(269 397.5) scale(.63)',
      path(
        'M0 3L3 0H11V3H5L4 4V10L5 11H8V8H6V6H12V14H3L0 11Z M15 3L18 0H24L27 3V11L24 14H18L15 11ZM19 4V10H23V4Z M34 0H43L46 2V6L44 7L46 8V12L43 14H34V11H36V3H34ZM40 3V6H42V3ZM40 8V11H42V8Z M49 0H56V3H54V11H56V14H49V11H51V3H49Z M59 0H66V3H64V11H68V8H71V14H59V11H61V3H59Z M74 0H81V3H79V11H83V8H86V14H74V11H76V3H74Z M89 2L91 0H100V5H97V3H93V5L98 6L100 8V12L98 14H89V9H92V11H96V9L91 8L89 6Z',
        WHITE
      )
    );
  }
  return '';
}

// Center stripe and partial side decals appear behind the mask and hardware.
export function billsFrontHelmetArt(kind: string): string {
  if (kind === 'charge') return '';
  const cold = kind === 'ice';
  const stripe = cold
    ? path(
        'M258 0H261Q260 42 264.5 85H262Q258 45 258 0ZM299 0H302Q302 45 298 85H295.5Q300 42 299 0Z',
        '#A3AFBC'
      ) + path('M268 0H292Q292 40 289 85H271Q268 40 268 0Z', 'url(#bills-helmet-frost)')
    : path('M253 -1H307Q307 38 301.5 90H258.5Q253 38 253 -1Z', BILLS_NAVY) +
      path('M254.5 -1H305.5Q305.5 38 300 90H260Q254.5 38 254.5 -1Z', BILLS_ROYAL) +
      path('M265 -1H295Q295 38 292 90H268Q265 38 265 -1Z', BILLS_RED);
  const end = cold
    ? path('M172 55Q179 37 195 29L209 24L202 34L193 41L188 56L183 57L175 74L165 76Z', ICE) +
      line('M175 74L183 57L188 56L193 41L202 34L209 24', BILLS_ROYAL, 1.35)
    : path('M172 55Q178 38 196 28L213 22L207 31L196 38L192 50L186 54L180 65L166 72Z', BILLS_ROYAL) +
      path('M168 62L194 43L191 51L168 69Z', BILLS_RED);
  return stripe + end + group('translate(560 0) scale(-1 1)', end);
}

export const billsBumper = (cold: boolean) =>
  buffalo(cold ? 'bills-cold-buffalo' : 'bills-standard-buffalo', 280, 94.5, 18);

export function billsSideHelmetArt(kind: string): string {
  if (kind === 'charge') {
    return (
      path(
        'M42 234C140 160 252 150 405 153Q371 169 359 192Q351 211 369 226Q307 223 254 232C177 246 108 276 42 315Z',
        WHITE
      ) +
      path(
        'M42 247C141 178 247 164 377 164Q348 187 352 214Q305 214 251 224C176 239 108 264 42 298Z',
        BILLS_RED
      )
    );
  }
  const cold = kind === 'ice';
  const crown = cold
    ? path(
        'M85 219C155 124 251 75 374 61Q474 56 562 110L615 153L605 163Q510 83 400 81C267 72 157 140 87 237Z',
        ICE_LIGHT
      ) +
      path(
        'M85 225C155 130 252 78 374 66Q474 63 560 115L610 153L607 157Q514 82 401 76C268 69 160 139 86 231Z',
        'url(#bills-helmet-frost)'
      ) +
      line('M86 235C154 143 267 77 401 81Q516 87 604 165', '#B7C2CF', 2)
    : path(
        'M85 218C155 124 251 75 374 61Q474 56 562 110L615 153L605 163Q510 83 400 81C267 72 157 140 87 240Z',
        BILLS_NAVY
      ) +
      path(
        'M86 221C155 126 253 75 374 62Q474 58 561 112L614 153L606 162Q514 84 400 80C269 72 158 140 87 238Z',
        BILLS_ROYAL
      ) +
      path(
        'M86 225C155 130 253 77 374 65Q474 62 559 115L612 154L609 158Q512 82 401 77C268 71 158 140 87 233Z',
        BILLS_RED
      );
  return crown + buffalo(cold ? 'bills-cold-buffalo' : 'bills-standard-buffalo', 346, 256, 356);
}

function buffalo(id: string, x: number, y: number, width: number): string {
  return group(
    `translate(${x} ${y}) scale(${width / 470}) translate(-250 -250)`,
    `<use href="#${id}"/>`
  );
}

const standardBuffalo = (x: number, y: number, width: number) =>
  buffalo('bills-standard-buffalo', x, y, width);

// The same cracked, off-white ice character changes scale with each physical material.
const frost = (name: string, size: number, base: string, dark: string, light: string) =>
  `<pattern id="bills-${name}-frost" patternUnits="userSpaceOnUse" width="${size}" height="${size}" viewBox="0 0 80 80">` +
  rect(0, 0, 80, 80, base) +
  path(
    'M0 19L21 8L44 15L37 29L51 40L35 47L15 42Z M65 3L80 8V23L68 24L58 17Z M54 51L78 47L80 70L63 74L49 65Z M0 56L14 58L24 76L0 80Z',
    dark
  ) +
  line(
    'M0 19L21 8L38 4L44 15L37 29L51 40L35 47L15 42L0 46M37 29L59 27L68 24L80 28M51 40L54 51L49 65L34 71L24 76M59 27L70 36L78 47M15 42L14 58L0 56',
    light,
    1.5
  ) +
  path(
    'M8 9h2v2H8ZM28 24h2v2h-2ZM8 34h2v2H8ZM59 44h2v2h-2ZM68 61h2v2h-2ZM26 59h2v2h-2ZM39 77h2v2h-2ZM75 74h2v2h-2Z',
    light
  ) +
  '</pattern>';

// The NFL club emblem uses a white backing with separate red and royal fills.
const BUFFALO_EDGE =
  'M64.5744 316.273C97.2488 295.414 107.527 271.916 107.527 271.916L15 285.194L54.3208 215.363L133.325 208.711C133.325 208.711 164.061 181.284 211.648 161.618C211.648 161.618 216.611 152.965 243.789 137.323C243.789 137.323 268.716 122.645 297.103 113.253C297.103 113.253 316.342 106.636 322.02 106.303L320.351 100.185L356.627 97.077L357.562 93.6021C357.562 93.6021 376.498 94.8795 387.359 99.6857L389.497 96.8372C389.497 96.8372 414.84 108.486 433.703 137.108C433.703 137.108 451.998 136.09 468.374 143.925C468.374 143.925 485.729 150.826 484.946 170.971C484.946 170.971 484.829 196.676 477.145 222.151C477.145 222.151 475.965 226.14 474.869 228.518C474.869 228.518 473.273 231.763 470.195 235.86C470.195 235.86 461.6 244.709 458.267 252.501C458.267 252.501 456.461 257.684 452.874 267.1C452.874 267.1 450.113 280.051 431.3 280.77C431.3 280.77 412.99 303.94 405.355 310.591L404.709 304.963C404.709 304.963 391.935 316.797 380.849 323.786L384.593 290.984C384.593 290.984 385.513 285.126 381.794 284.705L372.225 284.475C372.225 284.475 375.358 304.219 371.575 313.346C371.575 313.346 369.167 327.677 346.932 334.5C346.932 334.5 329.753 339.967 310.097 341.503L305.873 340.833L274.932 353.514L283.976 321.07C283.976 321.07 272.382 322.244 271.383 320.791L236.927 335.562L250.47 296.755L259.749 291.616L256.788 287.593L237.74 287.764L230.731 293.216C214.551 289.002 198.82 290.138 198.82 290.138L118.754 355.119L98.6926 399.467L74.735 367.433L82.233 357.625L79.3846 355.482L68.5241 364.027L52.4463 407.332L28.7677 373.914L34.8562 360.332L33.5103 352.012C40.5581 347.357 45.1195 344.239 48.6826 340.236C50.6256 337.73 51.6975 336.859 53.9538 332.645C56.0828 327.496 56.1611 321.921 58.5348 320.154C61.5057 318.138 63.7766 316.782 64.5744 316.273Z';
const BUFFALO_CHARGE =
  'M58.8138 222.361L28.2 276.311L423.224 217.438C423.224 217.438 409.496 206.998 429.396 190.49L58.8138 222.361Z';
const BUFFALO_BODY =
  'M459.794 182.977C459.794 182.977 428.95 204.066 439.644 222.258C439.644 222.258 428.451 228.459 440.819 237.186C440.819 237.186 421.702 245.79 426.758 222.18L116.195 269.175C116.195 269.175 109.553 297.298 65.5092 323.928C65.5092 323.928 62.279 325.822 61.9902 329.356C61.9902 329.356 62.3034 333.765 58.295 339.1C58.295 339.1 53.3273 347.758 41.8208 355.119L42.643 360.885L37.2544 373.253L50.4494 392.198L62.3866 359.974L86.0212 341.821C86.0212 341.821 109.152 305.623 147.19 291.454C147.19 291.454 180.75 277.133 229.752 285.243L234.226 280.951L290.956 279.698C290.956 279.698 293.089 280.187 291.665 281.342C291.665 281.342 280.492 289.937 268.251 291.043L269.386 294.533C269.386 294.533 269.719 295.756 268.804 296.05L256.921 300.768L249.06 322.552L271.359 312.847L272.607 313.787C272.607 313.787 292.013 314.991 321.212 309.083C321.212 309.083 341.465 305.075 347.103 278.846L385.646 277.163C385.646 277.163 393.677 278.876 392.669 286.33L389.909 308.183L407.538 292.477L408.761 296.598C408.761 296.598 422.118 282.135 425.544 273.859C425.544 273.859 440.207 274.153 443.824 268.226C443.824 268.226 445.483 266.562 450.172 253.66C450.172 253.66 452.37 244.596 461.429 235.679C461.429 235.679 468.443 229.11 472.338 211.868C472.338 211.868 477.042 186.877 477.003 182.115C477.003 182.115 482.059 157.394 465.119 150.111C465.119 150.111 452.531 143.166 428.965 145.095C428.965 145.095 424.267 128.694 391.783 106.21L389.424 109.724C389.424 109.724 378.324 102.084 362.608 102.26L361.81 104.443C361.81 104.443 352.262 104.374 331.431 106.547L333.37 112.313C333.37 112.313 290.412 114.305 229.473 155.104L228.362 158.442L220.615 162.088L224.75 164.359C224.75 164.359 178.196 181.171 144.317 208.892L459.794 182.977ZM350.974 283.692L364.302 283.54C364.302 283.54 366.969 301.13 365.388 308.976C365.388 308.976 362.76 320.639 350.852 325.2C350.852 325.2 333.311 332.625 307.009 334.309L305.736 333.217L285.797 341.63L292.346 318.441C292.346 318.441 319.073 316.376 327.149 313.958C327.149 313.958 347.871 309.886 350.974 283.692ZM107.121 328.161C139.511 290.01 186.805 290.578 186.805 290.578L112.994 350.377L97.0481 385.709L82.8987 366.748L90.8715 355.76L90.2499 351.39C107.032 342.002 107.121 328.161 107.121 328.161Z';

export const BILLS_FLAT_DEFS =
  `<g id="bills-standard-buffalo">${path(BUFFALO_EDGE, WHITE)}${path(BUFFALO_CHARGE, BILLS_RED)}${path(BUFFALO_BODY, BILLS_ROYAL)}</g>` +
  `<g id="bills-cold-buffalo">${path(BUFFALO_EDGE, BILLS_ROYAL)}${path(BUFFALO_CHARGE, ICE_LIGHT)}${path(BUFFALO_BODY, ICE)}</g>` +
  `<clipPath id="bills-buffalo-shape">${path(BUFFALO_EDGE, WHITE)}</clipPath>` +
  `<g id="bills-sleeve-ice-buffalo">${path(BUFFALO_EDGE, BILLS_ROYAL)}${path(BUFFALO_BODY, ICE)}${path(BUFFALO_CHARGE, ICE_LIGHT)}` +
  `<g clip-path="url(#bills-buffalo-shape)">${path('M22 268L113 235L142 268L89 307Z M151 197L213 171L238 217L183 233Z M258 147L326 124L339 182L280 194Z M359 146L418 171L380 213L338 184Z M234 246L280 210L330 247L276 282Z M348 248L413 232L450 268L385 289Z M274 282L308 345L239 352L225 314Z M187 291L145 365L119 338L149 301Z', '#E1E5EB')}${path('M113 235L151 197L183 233L142 268Z M280 194L339 182L330 247L280 210Z M380 213L418 171L469 213L413 232Z M330 247L348 248L385 289L340 323L308 345L274 282Z M142 268L187 291L149 301L89 307Z', '#65748B')}</g>` +
  `${line(BUFFALO_EDGE, BILLS_ROYAL, 6)}</g>` +
  '<pattern id="bills-silver-twill" patternUnits="userSpaceOnUse" width="11" height="13"><rect width="11" height="13" fill="#AFB8C2"/><circle cx="3" cy="4" r=".6" fill="#CBD2DB"/><circle cx="8" cy="9" r=".6" fill="#A0ABB7"/></pattern>' +
  frost('shoulder', 37, '#EAF0F7', '#E3EAF2', '#F7FAFD') +
  frost('pants', 32, '#E3EAF1', '#DCE5ED', '#F3F7FA') +
  frost('helmet', 24, '#AEB8C5', '#919EAF', '#DDE4EC');
