export const COWBOYS_PROFILE_PANTS_STRIPE = 'M278 750V1160';
export const COWBOYS_PROFILE_COLLAR = 'M234 348Q280 361 332 351';
export const COWBOYS_WHITE_SLEEVE_BAND_Y = [470, 516];
export const COWBOYS_NAVY_SLEEVE_BAND_Y = 498;
export const COWBOYS_NAVY_SLEEVE_BAND = { total: 40, silver: 21 };
// The navy band stops just inside the sleeve panel's seams.
export const COWBOYS_NAVY_SLEEVE_SPAN = [205, 351] as const;
// The navy star stands twice as tall as its band and sits high on it.
export const COWBOYS_NAVY_SLEEVE_STAR = { centerY: 484, height: 80 };
// The white jersey's bands run the full width of the sleeve panel.
export const COWBOYS_WHITE_SLEEVE_SPAN = [201, 355] as const;
export const COWBOYS_SLEEVE_SWOOSH_Y = 427;

export function cowboysSleeveBand(start: number, end: number, y: number) {
  return `M${start} ${y}H${end}`;
}
