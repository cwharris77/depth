import type {
  FormationSlot,
  Player,
  Position,
  PositionGroup,
  RenderSlot,
  TeamRosterSeed,
  Unit,
} from '@/lib/types';
import { getPlayerById, getPlayersByPosition, playersInSeats } from '@/lib/utils/roster/roster';

// Maps a granular Position to the broad group nflverse's count-only personnel data can
// resolve against (lib/types.ts's PositionGroup doc comment). Used only by group-based
// slots below (the five OL slots, buildDlSlots/buildLbSlots/buildDbSlots, the RB slots,
// and BASE_DEFENSE) — the depth chart, player cards, and compare view match
// the full granular Position everywhere else. A total Record (not a switch with a
// `default`) so adding a Position to the union without a group entry here is a compile
// error — the same enforcement POSITION_FULL_NAMES and lib/teams/_build.ts's BUILD rely
// on. Without it, a future granular position could silently resolve to `undefined` here
// and get dropped from every nflverse-driven real-formation slot with no tsc error to
// catch it — exactly the risk class this PR's own spec flagged as highest-priority.
const POSITION_GROUP: Record<Position, PositionGroup | undefined> = {
  QB: undefined,
  RB: 'RB',
  FB: 'RB',
  WR: undefined,
  TE: undefined,
  LT: 'OL',
  LG: 'OL',
  C: 'OL',
  RG: 'OL',
  RT: 'OL',
  OT: 'OL',
  G: 'OL',
  DE: 'DL',
  LDE: 'DL',
  RDE: 'DL',
  DT: 'DL',
  NT: 'DL',
  LB: 'LB',
  WLB: 'LB',
  LILB: 'LB',
  RILB: 'LB',
  SLB: 'LB',
  CB: 'CB',
  LCB: 'CB',
  RCB: 'CB',
  NB: 'CB',
  S: 'S',
  SS: 'S',
  FS: 'S',
  DB: undefined,
  K: undefined,
  P: undefined,
  LS: undefined,
  KR: undefined,
  PR: undefined,
};

function positionGroup(position: Position): PositionGroup | undefined {
  return POSITION_GROUP[position];
}

function getPlayersByPositionGroup(roster: TeamRosterSeed, group: PositionGroup): Player[] {
  // Seats, not player rows: an athlete holding two seats belongs in the pool once per
  // seat, tagged with that seat's position.
  return playersInSeats(roster, (p) => positionGroup(p) === group);
}

// Assigns players to a set of same-group slots in three passes:
//   1. a slot with `preferredPosition` claims the best-ranked player carrying that exact
//      tag (so DB_SLOTS' "SS" dot gets the roster's actual strong safety, not just
//      whichever safety sorts first);
//   2. a still-empty slot with `familyPosition` claims the best-ranked player carrying
//      that generic tag (an 'OT' for a tackle slot, a 'G' for a guard slot);
//   3. every remaining slot is filled in original slot order from whatever's left of the
//      depth-ordered pool.
// Passes 2 and 3 skip an athlete already seated by an earlier pass: the pool holds seats,
// so a swing tackle at LT2 and RT1 appears twice and would otherwise fill a second dot.
// Pass 1 keeps exact-tag seating as it has always been.
function assignPositionGroup(pool: Player[], slots: FormationSlot[]): (Player | undefined)[] {
  const remaining = [...pool];
  const result: (Player | undefined)[] = new Array(slots.length).fill(undefined);
  const seated = new Set<string>();

  const claim = (i: number, matches: (p: Player) => boolean): void => {
    const idx = remaining.findIndex((p) => matches(p));
    if (idx === -1) return;
    result[i] = remaining[idx];
    seated.add(remaining[idx].id);
    remaining.splice(idx, 1);
  };

  slots.forEach((slot, i) => {
    if (slot.preferredPosition) claim(i, (p) => p.position === slot.preferredPosition);
  });
  slots.forEach((slot, i) => {
    if (result[i] || !slot.familyPosition) return;
    claim(i, (p) => p.position === slot.familyPosition && !seated.has(p.id));
  });
  slots.forEach((_, i) => {
    if (!result[i]) claim(i, (p) => !seated.has(p.id));
  });

  return result;
}

// A generic tag that belongs to more than one group. A `DB` can play corner or safety, so it
// sits in neither group's pool and only fills a CB- or S-group slot that is still empty
// after both groups have run all three passes. Any tagged corner or safety seats first.
const GROUP_OVERFLOW: Partial<Record<PositionGroup, Position>> = { CB: 'DB', S: 'DB' };

// Resolves every group-based slot in a formation, one group at a time, so a slot in the
// 'S' group and a slot in the 'CB' group don't compete for the same pool. Overflow tags
// then fill the remaining empty slots in slot order, each athlete at most once.
function resolveGroupedSlots(
  roster: TeamRosterSeed,
  slots: FormationSlot[]
): (Player | undefined)[] {
  const result: (Player | undefined)[] = new Array(slots.length).fill(undefined);
  // The nickel back is a corner or safety who moves into the slot in five-DB fronts, so
  // the nickel slot seats the best-ranked charted nickel first and he leaves any base spot
  // he also holds, which the next player at that spot fills.
  const nickelIdx = slots.findIndex((s) => s.preferredPosition === 'NB');
  const nickel = nickelIdx === -1 ? undefined : getPlayersByPosition(roster, 'NB')[0];
  if (nickel) result[nickelIdx] = nickel;

  const groups = new Set(
    slots.map((s) => s.group).filter((g): g is PositionGroup => g !== undefined)
  );
  for (const group of groups) {
    const indices: number[] = [];
    slots.forEach((s, i) => {
      if (s.group === group && !(nickel && i === nickelIdx)) indices.push(i);
    });
    const pool = getPlayersByPositionGroup(roster, group).filter((p) => p.id !== nickel?.id);
    const assigned = assignPositionGroup(
      pool,
      indices.map((i) => slots[i])
    );
    indices.forEach((slotIdx, j) => {
      result[slotIdx] = assigned[j];
    });
  }

  const seated = new Set(result.filter((p): p is Player => p !== undefined).map((p) => p.id));
  const overflowPools = new Map<Position, Player[]>();
  slots.forEach((slot, i) => {
    const tag = slot.group && GROUP_OVERFLOW[slot.group];
    if (result[i] || !tag) return;
    if (!overflowPools.has(tag))
      overflowPools.set(
        tag,
        playersInSeats(roster, (p) => p === tag)
      );
    const player = overflowPools.get(tag)?.find((p) => !seated.has(p.id));
    if (!player) return;
    result[i] = player;
    seated.add(player.id);
  });
  return result;
}

// The five line slots, shared by OFFENSE_FORMATION and every real formation. Group-based
// so a roster without sides still fills the line: an exact LT/LG/C/RG/RT tag seats first,
// then the generic family (OT at tackle, G at guard), then any remaining lineman in depth
// order. A fully sided roster seats all five on the exact tag, exactly as before.
const OL_SLOTS: FormationSlot[] = [
  {
    id: 'off-lt-0',
    position: 'LT',
    index: 0,
    group: 'OL',
    preferredPosition: 'LT',
    familyPosition: 'OT',
    x: 34,
    y: 51,
    label: 'LT',
    onLine: true,
  },
  {
    id: 'off-lg-0',
    position: 'LG',
    index: 0,
    group: 'OL',
    preferredPosition: 'LG',
    familyPosition: 'G',
    x: 42,
    y: 51,
    label: 'LG',
    onLine: true,
  },
  {
    id: 'off-c-0',
    position: 'C',
    index: 0,
    group: 'OL',
    preferredPosition: 'C',
    x: 50,
    y: 51,
    label: 'C',
    onLine: true,
  },
  {
    id: 'off-rg-0',
    position: 'RG',
    index: 0,
    group: 'OL',
    preferredPosition: 'RG',
    familyPosition: 'G',
    x: 58,
    y: 51,
    label: 'RG',
    onLine: true,
  },
  {
    id: 'off-rt-0',
    position: 'RT',
    index: 0,
    group: 'OL',
    preferredPosition: 'RT',
    familyPosition: 'OT',
    x: 66,
    y: 51,
    label: 'RT',
    onLine: true,
  },
];

// Shared, generic formations. Every team's offense/defense renders on these — slots
// resolve to players by position group + depth index, so adding a team is data-only.
//
//   index 0 = first at that position (by depthRank, then jersey number)
//   index 1 = second, etc.  If the roster has no player at that index → empty slot.
//
// Coords are percentages: x = 0–100 across, y = 0–100 down. y=50 = line of scrimmage.

// Base 11-personnel look. The OL + TE + the left split-end WR sit ON the line of scrimmage
// (y just past 50); the right flanker and left slot WR are off the line, QB under center,
// RB behind.
// Exactly 7 onLine, per the rule.
export const OFFENSE_FORMATION: FormationSlot[] = [
  { id: 'off-wr-0', position: 'WR', index: 0, x: 88, y: 54, label: 'WR', onLine: false },
  { id: 'off-wr-1', position: 'WR', index: 1, x: 12, y: 51, label: 'WR', onLine: true },
  { id: 'off-wr-2', position: 'WR', index: 2, x: 21, y: 54, label: 'WR', onLine: false },
  { id: 'off-te-0', position: 'TE', index: 0, x: 74, y: 51, label: 'TE', onLine: true },
  ...OL_SLOTS,
  { id: 'off-qb-0', position: 'QB', index: 0, x: 50, y: 66, label: 'QB', onLine: false },
  // group: 'RB' + preferredPosition: 'RB' — prefers an exact RB tag (the common case: a
  // real halfback fills this dot) but falls back to the roster's best-ranked FB when the
  // team has no player tagged RB at all, so a true fullback isn't invisible on the
  // fallback formation either. resolveUnit's FB relabel then reads this dot
  // "FB" instead of "RB" whenever that fallback fires.
  {
    id: 'off-rb-0',
    position: 'RB',
    group: 'RB',
    preferredPosition: 'RB',
    index: 0,
    x: 50,
    y: 78,
    label: 'RB',
    onLine: false,
  },
];

// True 3-4 base: a 3-man front (LDE/NT/RDE) + 4 linebackers (WLB/LILB/RILB/SLB) = 7 in
// the box, plus 2 corners and 2 safeties — matching what every sampled team's real ESPN
// depth chart names "Base 3-4 D". Formerly a 4-3-shaped DEFENSE_FORMATION
// (2 DE + 2 DT + 3 LB) that no team's real data actually described. onLine marks the DL
// front.
//
// Every slot is group-based with a preferredPosition, exactly like the real-formation
// builders below. Position-exact resolution here was a silent whole-unit
// failure for any roster tagged with the generic vocabulary: nflverse's historical
// rosters carry no side/role tags at all (lib/nflverse/positions.ts collapses every end
// to 'DE', backer to 'LB', safety to 'S') and a past season has no formation rows to
// swap in a real front, so all 11 dots resolved to nothing and the defense rendered
// empty. preferredPosition keeps a granularly-tagged roster seating exactly as before.
export const BASE_DEFENSE: FormationSlot[] = [
  {
    id: 'def-ss-0',
    position: 'S',
    index: 0,
    group: 'S',
    preferredPosition: 'SS',
    x: 34,
    y: 14,
    label: 'SS',
    onLine: false,
  },
  {
    id: 'def-fs-0',
    position: 'S',
    index: 1,
    group: 'S',
    preferredPosition: 'FS',
    x: 66,
    y: 14,
    label: 'FS',
    onLine: false,
  },
  {
    id: 'def-lcb-0',
    position: 'CB',
    index: 0,
    group: 'CB',
    preferredPosition: 'LCB',
    x: 10,
    y: 26,
    label: 'LCB',
    onLine: false,
  },
  {
    id: 'def-rcb-0',
    position: 'CB',
    index: 1,
    group: 'CB',
    preferredPosition: 'RCB',
    x: 90,
    y: 26,
    label: 'RCB',
    onLine: false,
  },
  {
    id: 'def-wlb-0',
    position: 'LB',
    index: 0,
    group: 'LB',
    preferredPosition: 'WLB',
    x: 22,
    y: 37,
    label: 'WLB',
    onLine: false,
  },
  {
    id: 'def-lilb-0',
    position: 'LB',
    index: 1,
    group: 'LB',
    preferredPosition: 'LILB',
    x: 42,
    y: 37,
    label: 'LILB',
    onLine: false,
  },
  {
    id: 'def-rilb-0',
    position: 'LB',
    index: 2,
    group: 'LB',
    preferredPosition: 'RILB',
    x: 58,
    y: 37,
    label: 'RILB',
    onLine: false,
  },
  {
    id: 'def-slb-0',
    position: 'LB',
    index: 3,
    group: 'LB',
    preferredPosition: 'SLB',
    x: 78,
    y: 37,
    label: 'SLB',
    onLine: false,
  },
  {
    id: 'def-lde-0',
    position: 'DE',
    index: 0,
    group: 'DL',
    preferredPosition: 'LDE',
    x: 26,
    y: 45,
    label: 'LDE',
    onLine: true,
  },
  {
    id: 'def-nt-0',
    position: 'DT',
    index: 0,
    group: 'DL',
    preferredPosition: 'NT',
    x: 50,
    y: 45,
    label: 'NT',
    onLine: true,
  },
  {
    id: 'def-rde-0',
    position: 'DE',
    index: 1,
    group: 'DL',
    preferredPosition: 'RDE',
    x: 74,
    y: 45,
    label: 'RDE',
    onLine: true,
  },
];

// Resolve a unit to render-ready slots for a given roster. `realFormation` lets a
// caller swap in a real per-team layout (buildRealFormation / buildRealDefenseFormation,
// below) for the offense or defense unit — ignored for special, which has no such
// override.
export function resolveUnit(
  roster: TeamRosterSeed,
  unit: Unit,
  realFormation?: FormationSlot[]
): RenderSlot[] {
  if (unit === 'special') {
    return roster.specialTeams.map((slot) => ({
      key: slot.id,
      x: slot.x,
      y: slot.y,
      label: slot.label,
      player: slot.playerId ? getPlayerById(roster, slot.playerId) : undefined,
    }));
  }

  const fallback = unit === 'offense' ? OFFENSE_FORMATION : BASE_DEFENSE;
  const formation = realFormation ?? fallback;
  const groupedPlayers = resolveGroupedSlots(roster, formation);

  return formation.map((slot, i) => {
    const player = slot.group
      ? groupedPlayers[i]
      : getPlayersByPosition(roster, slot.position)[slot.index];
    // An RB-group slot that actually resolved to a fullback reads as "FB", not "RB" —
    // the taxonomy pull this label distinction exists for otherwise never surfaces on
    // the field.
    const label = slot.group === 'RB' && player?.position === 'FB' ? 'FB' : slot.label;
    return { key: slot.id, x: slot.x, y: slot.y, label, onLine: slot.onLine, player };
  });
}

// --- Real per-team formations -----------------------------------------------------
//
// A "real formation" is the pair (qbAlignment, personnelCode) nflverse participation
// data reliably gives: qbAlignment is FTN's charted offense_formation, personnelCode is
// the standard NFL shorthand `{RB count}{TE count}` (WR count is implied — 5 skill
// spots total). buildRealFormation turns that pair into the same FormationSlot[] shape
// OFFENSE_FORMATION uses, so resolveUnit needs no changes to render it.

export type QbAlignment = 'SHOTGUN' | 'UNDER CENTER' | 'PISTOL';

const ALIGNMENT_LABELS: Record<string, string> = {
  SHOTGUN: 'Shotgun',
  'UNDER CENTER': 'Under center',
  PISTOL: 'Pistol',
  EMPTY: 'Empty',
  I_FORM: 'I-Form',
  SINGLEBACK: 'Singleback',
  JUMBO: 'Jumbo',
  WILDCAT: 'Wildcat',
};

// Human label for a stored alignment value. Unrecognized input (defensive only — the
// ingest step only ever writes the three FTN values) passes through verbatim.
export function alignmentLabel(alignment: string): string {
  return ALIGNMENT_LABELS[alignment] ?? alignment;
}

const PERSONNEL_CODE_RE = /^[0-3][0-3]$/;
const LINE_Y = 51; // same row as the 5 OL
const WING_Y = 54; // off-line WR/TE row

const QB_Y: Record<QbAlignment, number> = {
  'UNDER CENTER': 56,
  PISTOL: 63,
  SHOTGUN: 68,
};

// x=10 split end (onLine) / x=90 flanker / x=26,74 slots / x=33 tight slot — in the
// order the 1st..5th WR fill them (spec's locked composition rules).
const WR_SPOTS: { x: number; y: number; onLine: boolean }[] = [
  { x: 10, y: LINE_Y, onLine: true },
  { x: 90, y: WING_Y, onLine: false },
  { x: 26, y: WING_Y, onLine: false },
  { x: 74, y: WING_Y, onLine: false },
  { x: 33, y: WING_Y, onLine: false },
];

interface SkillSlot {
  position: Position;
  group?: PositionGroup;
  index: number;
  x: number;
  y: number;
  onLine: boolean;
  label: string;
}

function slotId(s: Pick<SkillSlot, 'position' | 'index'>): string {
  return `off-${s.position.toLowerCase()}-${s.index}`;
}

// Builds one team's actual offense layout from its most-used (qbAlignment,
// personnelCode) combo. Deterministic geometry from the RB/TE counts the code encodes
// (WR count is implied: 5 skill spots total, less RB and TE). Falls back to the generic
// OFFENSE_FORMATION for a code this repo can't fully place — a personnelCode that isn't
// two digits 0-3, more than 5 total skill players, or more than 2 RBs (the only counts
// the composition rules below define a spot for) — never a crash, never a half-built
// layout.
export function buildRealFormation(alignment: string, code: string): FormationSlot[] {
  if (!PERSONNEL_CODE_RE.test(code)) return OFFENSE_FORMATION;
  const rb = Number(code[0]);
  const te = Number(code[1]);
  const wr = 5 - rb - te;
  if (
    wr < 0 ||
    rb > 2 ||
    alignment === 'JUMBO' ||
    alignment === 'WILDCAT' ||
    (alignment === 'EMPTY' && rb !== 0) ||
    (alignment === 'I_FORM' && rb !== 2) ||
    (alignment === 'SINGLEBACK' && rb !== 1)
  )
    return OFFENSE_FORMATION;
  const underCenter = alignment === 'I_FORM' || alignment === 'SINGLEBACK';

  const wrSlots: SkillSlot[] = Array.from({ length: wr }, (_, i) => ({
    position: 'WR' as const,
    index: i,
    label: 'WR',
    ...WR_SPOTS[i],
  }));

  const teSlots: SkillSlot[] = [];
  if (te >= 1) {
    teSlots.push({ position: 'TE', index: 0, x: 71, y: LINE_Y, onLine: true, label: 'TE' });
  }
  if (te >= 2) {
    // A 2nd in-line TE only when there's no WR to flex out wide; otherwise it wings off
    // the line next to the 1st TE.
    teSlots.push(
      wr < 1
        ? { position: 'TE', index: 1, x: 29, y: LINE_Y, onLine: true, label: 'TE' }
        : { position: 'TE', index: 1, x: 76, y: WING_Y, onLine: false, label: 'TE' }
    );
  }
  if (te >= 3) {
    teSlots.push({ position: 'TE', index: 2, x: 24, y: WING_Y, onLine: false, label: 'TE' });
  }

  // Exactly 7 onLine total (5 OL + 2 skill) — promote off-line WRs, then TEs, in fill
  // order until the invariant holds. Every valid (rb<=2, wr+te<=5) combo already lands
  // on exactly 2 baseline-onLine skill slots or needs exactly one promotion; this loop
  // is the general form of that rule.
  const skillSlots = [...wrSlots, ...teSlots];
  let onLineCount = skillSlots.filter((s) => s.onLine).length;
  for (const slot of skillSlots) {
    if (onLineCount >= 2) break;
    if (!slot.onLine) {
      slot.onLine = true;
      onLineCount++;
    }
  }

  // group: 'RB' since nflverse's RB count can include an FB (no separate personnel
  // digit for it) -- getPlayersByPositionGroup matches either granular Position.
  const isShotgun = alignment === 'SHOTGUN';
  const rbSlots: SkillSlot[] = [];
  if (rb >= 1) {
    rbSlots.push({
      position: 'RB',
      group: 'RB',
      index: 0,
      x: isShotgun ? 58 : 50,
      y: isShotgun ? 70 : 76,
      onLine: false,
      label: 'RB',
    });
  }
  if (rb >= 2) {
    rbSlots.push({
      position: 'RB',
      group: 'RB',
      index: 1,
      x: alignment === 'I_FORM' ? 50 : 42,
      y: alignment === 'I_FORM' ? 68 : 70,
      onLine: false,
      label: 'RB',
    });
  }

  const qbSlot: SkillSlot = {
    position: 'QB',
    index: 0,
    x: 50,
    y: underCenter ? QB_Y['UNDER CENTER'] : (QB_Y[alignment as QbAlignment] ?? QB_Y.SHOTGUN),
    onLine: false,
    label: 'QB',
  };

  return [
    ...OL_SLOTS,
    ...[...skillSlots, ...rbSlots, qbSlot].map((s) => ({ ...s, id: slotId(s) })),
  ];
}

// --- Real per-team defensive formations (mirrors buildRealFormation above) ------------
//
// A defensive front is the triple (DL count, LB count, DB count) —
// lib/nflverse/defense-personnel.ts derives this from nflverse's defense_personnel
// column and stores it as the "{dl}-{lb}-{db}" shorthand. Geometry is driven by the
// counts, not by the front's friendly name (Base/Nickel/Dime/...), so any real combo the
// data yields gets a reasonable layout, not just the handful of named fronts.

const DEFENSE_PERSONNEL_CODE_RE = /^(\d+)-(\d+)-(\d+)$/;
// 45, not the 49 this was authored at. Measured against 137 clean snaps of NFL
// tracking data, a defensive lineman aligns 1.3-1.4 yd off the ball with a very tight
// spread (+/-0.5); 49 implied 0.26 yd, so the line was charted almost on top of the ball.
// 45 lands it at 1.3 yd. This was the one charted depth the tracking data showed as
// unambiguously wrong -- the backfield checked out, and the secondary is bimodal enough
// (58% press at corner in the sample game; 47% of snaps league-wide have 7+ in the box)
// that no single value is "correct" there, so those were deliberately left alone.
const DL_Y = 45;
// 4pp of clearance below DL_Y rather than the original 8: at 37 the LB position labels
// overlapped the defensive-line circles in denser fronts (4-2-5 especially). iOS moved
// first (#568, lbY in Depth/Domain/Formations.swift) but only on its own side, which
// broke the cross-language fixture parity test — this is web catching up so both surfaces
// place linebackers identically again. The two constants must move together; changing one
// alone fails realDefenseFormationParity().
const LB_Y = 33;

function spreadX(count: number, minX: number, maxX: number): number[] {
  if (count <= 0) return [];
  if (count === 1) return [(minX + maxX) / 2];
  const step = (maxX - minX) / (count - 1);
  return Array.from({ length: count }, (_, i) => minX + step * i);
}

// nflverse's count-only defense_personnel data can't say which specific player is the
// nose tackle vs a 4-3 end, or which linebacker is strong/weak/inside — so these slots
// carry a generic `position` ('DE'/'DT'/'LB') plus `group` ('DL'/'LB'), and resolveUnit
// fills them by broad group + index (getPlayersByPositionGroup) as a fallback. Where the
// front shape is one verified as real (single-gap NT, an edge-rush pair, or the true
// 3-4's LDE/NT/RDE), `preferredPosition` seats the exact-tagged player first,
// same as DB_SLOTS/RB — Jarren Reid tagged NT shouldn't render on the
// left edge just because he sorted first in the DL pool. Larger interior counts (4+ DL)
// stay generic: which specific tackle plays which interior gap isn't a settled
// convention the way DB nickel/dime seniority is, so guessing would just trade one wrong
// label for another.
function preferredDlPosition(dl: number, i: number): Position | undefined {
  if (dl === 1) return 'NT';
  if (i === 0) return 'LDE';
  if (i === dl - 1) return 'RDE';
  if (dl === 3) return 'NT'; // the lone interior spot in a true 3-4 front
  return undefined;
}

function buildDlSlots(dl: number): FormationSlot[] {
  const counts: Record<'DE' | 'DT', number> = { DE: 0, DT: 0 };
  return spreadX(dl, 24, 76).map((x, i) => {
    const isEdge = dl > 1 && (i === 0 || i === dl - 1);
    const position: 'DE' | 'DT' = isEdge ? 'DE' : 'DT';
    const preferredPosition = preferredDlPosition(dl, i);
    const label = preferredPosition ?? position;
    const index = counts[position]++;
    return {
      id: '',
      position,
      group: 'DL',
      preferredPosition,
      index,
      x,
      y: DL_Y,
      onLine: true,
      label,
    };
  });
}

// The verified real 3-4 base (WLB/LILB/RILB/SLB, left to right — same order
// BASE_DEFENSE uses) is the only LB-count shape the taxonomy spec confirms as a real
// front; other counts (2-3 LB sub-packages) don't have a settled which-backer-plays-
// where convention the way the 4-man base does, so they stay generic rather than guess.
const LB_TAGS: Position[] = ['WLB', 'LILB', 'RILB', 'SLB'];

function buildLbSlots(lb: number): FormationSlot[] {
  return spreadX(lb, 26, 74).map((x, i) => {
    const preferredPosition = lb === 4 ? LB_TAGS[i] : undefined;
    return {
      id: '',
      position: 'LB',
      group: 'LB',
      preferredPosition,
      index: i,
      x,
      y: LB_Y,
      onLine: false,
      label: preferredPosition ?? 'LB',
    };
  });
}

// Fixed spots, filled in order as the DB count grows past the base 4 (2 edge corners +
// 2 safeties): a 5th DB is a nickel corner, a 6th a dime safety, a 7th a quarter corner —
// standard broadcast/coaching convention, same one defenseAlignmentLabel names the front
// by. Coordinates keep the widest/deepest players (edge CBs, safeties) fixed and fan
// extra DBs in front of them as the box empties out. `label` carries the explicit L/R
// (and nickel) distinction display-only; `position`/`group` stay the generic CB/S group
// match since nflverse's count can't say which specific corner or safety fills which
// spot — but where the label names an exact granular tag (LCB/RCB/SS/FS/NB), that tag is
// also the slot's `preferredPosition`, so resolveGroupedSlots seats the matching real
// player there first instead of just the next-best-ranked group member.
const DB_SLOTS: {
  position: 'CB' | 'S';
  label: string;
  preferredPosition?: Position;
  x: number;
  y: number;
}[] = [
  { position: 'CB', label: 'LCB', preferredPosition: 'LCB', x: 10, y: 26 },
  { position: 'CB', label: 'RCB', preferredPosition: 'RCB', x: 90, y: 26 },
  { position: 'S', label: 'SS', preferredPosition: 'SS', x: 34, y: 14 },
  { position: 'S', label: 'FS', preferredPosition: 'FS', x: 66, y: 14 },
  { position: 'CB', label: 'NB', preferredPosition: 'NB', x: 50, y: 28 },
  { position: 'S', label: 'S', x: 50, y: 10 },
  { position: 'CB', label: 'CB', x: 26, y: 30 },
  { position: 'S', label: 'S', x: 74, y: 30 },
];

function buildDbSlots(db: number): FormationSlot[] {
  const counts: Record<'CB' | 'S', number> = { CB: 0, S: 0 };
  return DB_SLOTS.slice(0, Math.min(db, DB_SLOTS.length)).map((spot) => {
    const index = counts[spot.position]++;
    return {
      id: '',
      position: spot.position,
      group: spot.position === 'CB' ? 'CB' : 'S',
      preferredPosition: spot.preferredPosition,
      index,
      x: spot.x,
      y: spot.y,
      onLine: false,
      label: spot.label,
    };
  });
}

function chartedDefenseSlots(
  positions: Record<string, number>,
  dl: number,
  lb: number,
  db: number
): FormationSlot[] | undefined {
  const groups = ['DE', 'DT', 'NT', 'OLB', 'ILB', 'MLB', 'LB', 'CB', 'FS', 'SS', 'S'];
  if (
    Object.entries(positions).some(
      ([tag, n]) => !groups.includes(tag) || !Number.isInteger(n) || n < 1 || n > 11
    )
  ) {
    return undefined;
  }
  const repeat = (tag: string) => Array<string>(positions[tag] ?? 0).fill(tag);
  const withEdges = (edges: string[], interior: string[]) => {
    const left = Math.ceil(edges.length / 2);
    return [...edges.slice(0, left), ...interior, ...edges.slice(left)];
  };
  const tackles = repeat('DT');
  const middle = Math.floor(tackles.length / 2);
  const linemen = withEdges(repeat('DE'), [
    ...tackles.slice(0, middle),
    ...repeat('NT'),
    ...tackles.slice(middle),
  ]);
  const linebackers = withEdges(repeat('OLB'), [
    ...repeat('ILB'),
    ...repeat('MLB'),
    ...repeat('LB'),
  ]);
  const corners = repeat('CB');
  const safeties = [...repeat('SS'), ...repeat('S'), ...repeat('FS')];
  if (linemen.length !== dl || linebackers.length !== lb || corners.length + safeties.length !== db)
    return undefined;

  const slots = (tags: string[], x: number[], y: number, group: PositionGroup, onLine: boolean) => {
    const indices = new Map<Position, number>();
    return tags.map((label, i) => {
      const exact = ['OLB', 'ILB', 'MLB'].includes(label) ? undefined : (label as Position);
      const position = exact ?? 'LB';
      const index = indices.get(position) ?? 0;
      indices.set(position, index + 1);
      return {
        id: '',
        position,
        index,
        group,
        preferredPosition: exact,
        x: x[i],
        y,
        label,
        onLine,
      };
    });
  };

  return [
    ...slots(linemen, spreadX(dl, 24, 76), DL_Y, 'DL', true),
    ...slots(linebackers, spreadX(lb, 26, 74), LB_Y, 'LB', false),
    ...slots(corners, spreadX(corners.length, 10, 90), 26, 'CB', false),
    ...slots(safeties, spreadX(safeties.length, 34, 66), 14, 'S', false),
  ];
}

// Builds one team's actual defensive front from its most-used "{dl}-{lb}-{db}" combo.
// Falls back to the generic BASE_DEFENSE for a code this repo can't place (wrong shape,
// or counts that don't sum to 11) — never a crash, never a half-built layout, same
// posture as buildRealFormation.
export function buildRealDefenseFormation(
  code: string,
  positions?: Record<string, number>
): FormationSlot[] {
  const m = DEFENSE_PERSONNEL_CODE_RE.exec(code);
  if (!m) return BASE_DEFENSE;
  const dl = Number(m[1]);
  const lb = Number(m[2]);
  const db = Number(m[3]);
  if (dl + lb + db !== 11 || db > DB_SLOTS.length) return BASE_DEFENSE;

  const charted = positions && chartedDefenseSlots(positions, dl, lb, db);
  const slots = charted ?? [...buildDlSlots(dl), ...buildLbSlots(lb), ...buildDbSlots(db)];
  return slots.map((s) => ({
    ...s,
    id: `def-${s.position.toLowerCase()}-${s.index}`,
  }));
}
