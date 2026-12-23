export const BILLS_PANTS_STRIPE = 'M279 757 V1156';
export const BILLS_NICKEL_PANTS_STRIPES = [259, 272, 285, 298].map((x) => `M${x} 757V1156`);

function sleeveBand(y: number) {
  return `M194 ${y + 2}Q276 ${y - 3} 364 ${y + 2}`;
}

export const BILLS_REGULAR_SLEEVE_BANDS = [477, 515].map(sleeveBand);
export const BILLS_NICKEL_SLEEVE_BANDS = [466, 485, 504, 523].map(sleeveBand);
export const BILLS_PROFILE_COLLAR = 'M233 348Q277 358 333 351';
export const BILLS_PROFILE_COLLAR_TRIM = 'M234 345Q277 355 333 348';

export const BILLS_ICE_SLEEVE_PANEL = 'M193 457H363V549H193Z';
export const BILLS_ICE_LOGO_FACETS =
  'M382 163l35 39 8-60zm50 36 27-76 34 32zm27 49 24 39 13-48zm-85 17 51 17-16-26zm-102 26 45-20-26 32z';
export const BILLS_ICE_TEXTURE =
  '<defs><pattern id="bills-ice" width="54" height="71" patternUnits="userSpaceOnUse"><path d="M0 0H54V71H0Z" fill="#E5EBF2"/><path d="M0 14L15 25 28 20 43 36 54 39M15 25L11 46 30 57 38 71M40 0L37 12 46 21M0 62L11 46" fill="none" stroke="#F4F7FA" stroke-width="1.6"/></pattern></defs>';
