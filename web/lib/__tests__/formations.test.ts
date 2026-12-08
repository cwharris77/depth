import { describe, it, expect } from 'vitest';
import {
  OFFENSE_FORMATION,
  BASE_DEFENSE,
  resolveUnit,
  buildRealFormation,
  buildRealDefenseFormation,
  alignmentLabel,
} from '@/lib/utils/depth-chart/formations';
import { getPlayersByPosition, TEAMS } from '@/lib/teams';
import type { FormationSlot, Player, TeamRoster, TeamRosterSeed } from '@/lib/types';

// Minimal roster factory — only the fields the resolver touches.
function player(
  p: Partial<Player> & Pick<Player, 'id' | 'position' | 'depthRank' | 'number'>
): Player {
  return {
    name: p.id,
    status: 'starter',
    age: 25,
    college: '',
    experience: 1,
    height: '6\'0"',
    weight: 200,
    bio: '',
    ...p,
  } as Player;
}

function roster(players: Player[], specialTeams: TeamRoster['specialTeams'] = []): TeamRoster {
  return {
    team: {
      id: 't',
      city: 'Test',
      name: 'Team',
      abbrev: 'TST',
      conference: 'NFC',
      division: 'West',
      colors: {
        primary: '#000',
        secondary: '#fff',
        accent: '#888',
        uiAccent: '#fff',
        onAccent: '#000',
      },
    },
    players,
    specialTeams,
    uniforms: [],
  };
}

describe('getPlayersByPosition — deterministic order', () => {
  it('sorts by depthRank, then jersey number as a stable tiebreak', () => {
    // Three WR1s in scrambled input order and number order.
    const r = roster([
      player({ id: 'c', position: 'WR', depthRank: 1, number: 16 }),
      player({ id: 'a', position: 'WR', depthRank: 1, number: 11 }),
      player({ id: 'b', position: 'WR', depthRank: 1, number: 14 }),
      player({ id: 'd', position: 'WR', depthRank: 2, number: 80 }),
    ]);
    expect(getPlayersByPosition(r, 'WR').map((p) => p.id)).toEqual(['a', 'b', 'c', 'd']);
  });

  it('is stable regardless of input array order', () => {
    const a = player({ id: 'a', position: 'QB', depthRank: 1, number: 7 });
    const b = player({ id: 'b', position: 'QB', depthRank: 2, number: 19 });
    expect(getPlayersByPosition(roster([a, b]), 'QB').map((p) => p.id)).toEqual(['a', 'b']);
    expect(getPlayersByPosition(roster([b, a]), 'QB').map((p) => p.id)).toEqual(['a', 'b']);
  });
});

describe('resolveUnit — offense/defense via shared formation', () => {
  it('fills each formation slot with the player at that position+index', () => {
    const r = roster([
      player({ id: 'wr1', position: 'WR', depthRank: 1, number: 11 }),
      player({ id: 'wr2', position: 'WR', depthRank: 1, number: 14 }),
      player({ id: 'wr3', position: 'WR', depthRank: 1, number: 16 }),
      player({ id: 'qb1', position: 'QB', depthRank: 1, number: 7 }),
    ]);
    const resolved = resolveUnit(r, 'offense');
    const wrSlots = resolved.filter((s) => s.label === 'WR');
    expect(wrSlots.map((s) => s.player?.id)).toEqual(['wr1', 'wr2', 'wr3']);
    expect(resolved.find((s) => s.key === 'off-qb-0')?.player?.id).toBe('qb1');
  });

  it('leaves a slot empty (no crash) when the roster has no player at that index', () => {
    // Only one WR, but the formation has three WR slots.
    const r = roster([player({ id: 'wr1', position: 'WR', depthRank: 1, number: 11 })]);
    const resolved = resolveUnit(r, 'offense');
    const wrSlots = resolved.filter((s) => s.label === 'WR');
    expect(wrSlots[0].player?.id).toBe('wr1');
    expect(wrSlots[1].player).toBeUndefined();
    expect(wrSlots[2].player).toBeUndefined();
  });

  it('leaves every slot empty for an empty roster, without throwing', () => {
    const resolved = resolveUnit(roster([]), 'defense');
    expect(resolved).toHaveLength(BASE_DEFENSE.length);
    expect(resolved.every((s) => s.player === undefined)).toBe(true);
  });
});

describe('resolveUnit — special teams via explicit assignments', () => {
  it('resolves explicit playerId references', () => {
    const r = roster(
      [player({ id: 'kicker', position: 'K', depthRank: 1, number: 3 })],
      [{ id: 'st-k', playerId: 'kicker', x: 50, y: 80, label: 'K' }]
    );
    const resolved = resolveUnit(r, 'special');
    expect(resolved[0].player?.id).toBe('kicker');
  });

  it('renders an empty slot for an unmarked (null) returner — no guess, no crash', () => {
    const r = roster([], [{ id: 'st-pr', playerId: null, x: 70, y: 18, label: 'PR' }]);
    const resolved = resolveUnit(r, 'special');
    expect(resolved[0].label).toBe('PR');
    expect(resolved[0].player).toBeUndefined();
  });

  it('renders an empty slot when the referenced player is missing from the roster', () => {
    const r = roster([], [{ id: 'st-k', playerId: 'ghost', x: 50, y: 80, label: 'K' }]);
    expect(resolveUnit(r, 'special')[0].player).toBeUndefined();
  });
});

describe('shipped rosters resolve fully against the formation', () => {
  // Guards real data: a team missing a starter at a formation position would leave a
  // visible empty slot on the field. Every shipped roster should fill all 11 + ST.
  for (const [id, roster] of Object.entries(TEAMS)) {
    it(`${id}: every offense and defense slot has a player`, () => {
      for (const unit of ['offense', 'defense'] as const) {
        const empties = resolveUnit(roster, unit)
          .filter((s) => !s.player)
          .map((s) => s.key);
        expect(empties, `empty ${unit} slots`).toEqual([]);
      }
    });

    it(`${id}: every special-teams slot resolves to a real player`, () => {
      const empties = resolveUnit(roster, 'special')
        .filter((s) => !s.player)
        .map((s) => s.key);
      expect(empties).toEqual([]);
    });
  }
});

describe('formations are well-formed', () => {
  it('every formation slot index is non-negative', () => {
    for (const slot of [...OFFENSE_FORMATION, ...BASE_DEFENSE]) {
      expect(slot.index).toBeGreaterThanOrEqual(0);
    }
  });

  it('slot ids are unique within each unit', () => {
    const offIds = OFFENSE_FORMATION.map((s) => s.id);
    const defIds = BASE_DEFENSE.map((s) => s.id);
    expect(new Set(offIds).size).toBe(offIds.length);
    expect(new Set(defIds).size).toBe(defIds.length);
  });

  it('offense has exactly 7 players on the line of scrimmage', () => {
    expect(OFFENSE_FORMATION.filter((s) => s.onLine).length).toBe(7);
  });

  it('the 5 interior offensive linemen are always on the line', () => {
    const ol = new Set(['LT', 'LG', 'C', 'RG', 'RT']);
    const olSlots = OFFENSE_FORMATION.filter((s) => ol.has(s.position));
    expect(olSlots).toHaveLength(5);
    expect(olSlots.every((s) => s.onLine)).toBe(true);
  });

  it('a slot with preferredPosition names a tag that actually belongs to its own group', () => {
    // Cheap insurance against a future data-entry mismatch: a slot claiming
    // preferredPosition: 'FS' inside group: 'CB' would silently never match (findIndex
    // never finds it) and regress to the fallback-only behavior with no
    // compile or test failure to catch it -- this pins the known group membership for
    // every preferredPosition value in use today.
    const GROUP_OF: Record<string, string> = {
      LT: 'OL',
      LG: 'OL',
      C: 'OL',
      RG: 'OL',
      RT: 'OL',
      OT: 'OL',
      G: 'OL',
      RB: 'RB',
      FB: 'RB',
      LCB: 'CB',
      RCB: 'CB',
      NB: 'CB',
      SS: 'S',
      FS: 'S',
      LDE: 'DL',
      RDE: 'DL',
      NT: 'DL',
      WLB: 'LB',
      LILB: 'LB',
      RILB: 'LB',
      SLB: 'LB',
    };
    const allRealSlots = [
      ...buildRealDefenseFormation('4-3-4'),
      ...buildRealDefenseFormation('3-2-6'),
      ...OFFENSE_FORMATION,
    ];
    for (const slot of allRealSlots) {
      if (!slot.group) continue;
      if (slot.preferredPosition) expect(GROUP_OF[slot.preferredPosition]).toBe(slot.group);
      if (slot.familyPosition) expect(GROUP_OF[slot.familyPosition]).toBe(slot.group);
    }
  });

  it('a group-based slot whose label promises a specific tag actually seats that tag', () => {
    // The DL/LB bug (Jarren Reid rendering as NT on the wrong dot, fixed alongside this
    // test): buildDlSlots labeled a slot "NT" without ever setting preferredPosition:
    // 'NT', so the label promised a specific player but the resolver filled it by raw
    // depth rank -- any DL could land there. A slot's generic bucket label always equals
    // its own `position` field (bare 'DE'/'DT'/'CB'/'S'/'LB'/'RB'); the moment a builder
    // gives a slot a more specific label (an L/R side, NT, or a role like SS/FS/WLB), the
    // resolver can only honor that promise via preferredPosition -- so any group-based
    // slot either seats exactly what its label names (preferredPosition === label) or
    // carries the group's generic bucket label and no preferredPosition, which is the
    // only label group-by-depth resolution can seat honestly. Both halves are asserted:
    // a set preferredPosition must equal the label, and a slot without one must label
    // a generic bucket -- not a granular tag, even when that tag equals its `position`
    // field (a hypothetical buildOlSlots emitting position: 'LT' + group: 'OL' + label:
    // 'LT' with no preferredPosition would clear a bare label !== position check, yet
    // group-by-depth would still seat an LG under an 'LT'-labeled dot -- the real O-line
    // is the most likely next join point to hit this, so the check is written to catch
    // it whether the builder uses a generic 'OL' position or granular OL tags; adding a
    // group that uses a new generic bucket label requires registering it below).
    // Swept across every front shape the DL/LB/DB counts can realistically take, the
    // generic offense/defense fallbacks, and every RB/TE personnel shape, so a future
    // builder (or a new field on an existing one) that reintroduces this gap fails here
    // instead of waiting for someone to notice a misplaced dot on a team page.
    const GENERIC_LABELS = new Set(['DE', 'DT', 'LB', 'CB', 'S', 'RB']);
    const allGroupSlots: FormationSlot[] = [...OFFENSE_FORMATION, ...BASE_DEFENSE];
    for (let dl = 0; dl <= 7; dl++) {
      for (let lb = 0; lb <= 7; lb++) {
        const db = 11 - dl - lb;
        if (db < 0 || db > 8) continue;
        allGroupSlots.push(...buildRealDefenseFormation(`${dl}-${lb}-${db}`));
      }
    }
    for (let rb = 0; rb <= 2; rb++) {
      for (let te = 0; te <= 3 - rb; te++) {
        if (5 - rb - te < 0) continue;
        allGroupSlots.push(...buildRealFormation('SHOTGUN', `${rb}${te}`));
      }
    }

    const mislabeled = allGroupSlots.filter(
      (s) =>
        s.group &&
        ((s.preferredPosition && s.preferredPosition !== s.label) ||
          (!s.preferredPosition && (s.label !== s.position || !GENERIC_LABELS.has(s.label))))
    );
    expect(mislabeled).toEqual([]);
  });
});

describe('buildRealFormation — real per-team formations', () => {
  const ALIGNMENTS = ['SHOTGUN', 'UNDER CENTER', 'PISTOL'] as const;
  const CODES = ['10', '11', '12', '13', '21', '22'];

  for (const alignment of ALIGNMENTS) {
    for (const code of CODES) {
      it(`${alignment} ${code}: exactly 11 well-formed slots`, () => {
        const slots = buildRealFormation(alignment, code);
        expect(slots).toHaveLength(11);
        expect(slots.filter((s) => s.onLine).length).toBe(7);
        expect(new Set(slots.map((s) => s.id)).size).toBe(11);
        for (const slot of slots) {
          expect(slot.x).toBeGreaterThanOrEqual(5);
          expect(slot.x).toBeLessThanOrEqual(95);
        }
      });
    }
  }

  it('falls back to the generic formation for a code that is not two digits 0-3', () => {
    expect(buildRealFormation('SHOTGUN', '99')).toBe(OFFENSE_FORMATION);
    expect(buildRealFormation('SHOTGUN', '1')).toBe(OFFENSE_FORMATION);
    expect(buildRealFormation('SHOTGUN', 'ab')).toBe(OFFENSE_FORMATION);
  });

  it('falls back to the generic formation when total skill players would exceed 5', () => {
    expect(buildRealFormation('SHOTGUN', '33')).toBe(OFFENSE_FORMATION);
  });

  it('falls back to the generic formation for a 3rd RB (no defined spot)', () => {
    expect(buildRealFormation('SHOTGUN', '30')).toBe(OFFENSE_FORMATION);
  });

  it('flexes the 2nd TE off the line only when a WR is also on the field', () => {
    const twoTeNoWr = buildRealFormation('SHOTGUN', '23'); // rb2 te3 wr0
    const te1 = twoTeNoWr.find((s) => s.position === 'TE' && s.index === 1);
    expect(te1?.onLine).toBe(true);

    const twoTeWithWr = buildRealFormation('SHOTGUN', '12'); // rb1 te2 wr2
    const te1b = twoTeWithWr.find((s) => s.position === 'TE' && s.index === 1);
    expect(te1b?.onLine).toBe(false);
  });

  it('places the QB by alignment', () => {
    expect(buildRealFormation('UNDER CENTER', '11').find((s) => s.position === 'QB')?.y).toBe(56);
    expect(buildRealFormation('PISTOL', '11').find((s) => s.position === 'QB')?.y).toBe(63);
    expect(buildRealFormation('SHOTGUN', '11').find((s) => s.position === 'QB')?.y).toBe(68);
  });

  it('resolveUnit renders a real formation the same way it renders the generic one', () => {
    const r = roster([
      player({ id: 'wr1', position: 'WR', depthRank: 1, number: 11 }),
      player({ id: 'rb1', position: 'RB', depthRank: 1, number: 22 }),
      player({ id: 'te1', position: 'TE', depthRank: 1, number: 88 }),
      player({ id: 'qb1', position: 'QB', depthRank: 1, number: 7 }),
    ]);
    const real = buildRealFormation('SHOTGUN', '11');
    const resolved = resolveUnit(r, 'offense', real);
    expect(resolved).toHaveLength(11);
    expect(resolved.find((s) => s.label === 'QB')?.player?.id).toBe('qb1');
  });
});

describe('buildRealDefenseFormation — real per-team defensive fronts', () => {
  const CODES = ['4-2-5', '4-3-4', '3-4-4', '2-4-5', '2-3-6', '1-3-7', '4-4-3'];

  for (const code of CODES) {
    it(`${code}: exactly 11 well-formed slots, all on-field`, () => {
      const slots = buildRealDefenseFormation(code);
      expect(slots).toHaveLength(11);
      expect(new Set(slots.map((s) => s.id)).size).toBe(11);
      for (const slot of slots) {
        expect(slot.x).toBeGreaterThanOrEqual(0);
        expect(slot.x).toBeLessThanOrEqual(100);
        expect(slot.index).toBeGreaterThanOrEqual(0);
      }
    });
  }

  it('a charted front seats the same players as the uncharted one', () => {
    const positions = [
      'LDE',
      'NT',
      'RDE',
      'WLB',
      'LILB',
      'RILB',
      'SLB',
      'LCB',
      'RCB',
      'NB',
      'SS',
      'FS',
    ] as const;
    const r = roster(
      positions.map((position, i) =>
        player({ id: position, position, depthRank: 1, number: i + 1 })
      )
    );
    const seats = (charted?: Record<string, number>) =>
      resolveUnit(r, 'defense', buildRealDefenseFormation('2-4-5', charted)).map(
        (s) => s.player?.id
      );

    expect(seats({ DE: 1, DT: 1, OLB: 2, ILB: 2, CB: 2, SS: 2, FS: 1 })).toEqual(seats());
  });

  it('falls back to the generic defense formation for a malformed code', () => {
    expect(buildRealDefenseFormation('garbage')).toBe(BASE_DEFENSE);
    expect(buildRealDefenseFormation('4-2')).toBe(BASE_DEFENSE);
  });

  it('falls back to the generic defense formation when counts do not sum to 11', () => {
    expect(buildRealDefenseFormation('4-2-4')).toBe(BASE_DEFENSE);
  });

  it('falls back instead of dropping a player when the DB count exceeds its slot capacity', () => {
    expect(buildRealDefenseFormation('1-1-9')).toBe(BASE_DEFENSE);
  });

  it('assigns unique per-position indices (e.g. two DT slots are index 0 and 1)', () => {
    const slots = buildRealDefenseFormation('4-3-4'); // 2 DE + 2 DT
    const dts = slots.filter((s) => s.position === 'DT');
    expect(dts.map((s) => s.index).sort()).toEqual([0, 1]);
    const des = slots.filter((s) => s.position === 'DE');
    expect(des.map((s) => s.index).sort()).toEqual([0, 1]);
  });

  it('a lone lineman is positioned as DT but labeled NT for display', () => {
    const slots = buildRealDefenseFormation('1-4-6');
    const dl = slots.filter((s) => s.position === 'DE' || s.position === 'DT');
    expect(dl).toHaveLength(1);
    expect(dl[0].position).toBe('DT');
    expect(dl[0].label).toBe('NT');
  });

  it('resolveUnit renders a real defensive front the same way it renders the generic one', () => {
    const r = roster([
      player({ id: 'de1', position: 'DE', depthRank: 1, number: 91 }),
      player({ id: 'dt1', position: 'DT', depthRank: 1, number: 99 }),
      player({ id: 'lb1', position: 'LB', depthRank: 1, number: 54 }),
      player({ id: 'cb1', position: 'CB', depthRank: 1, number: 21 }),
      player({ id: 's1', position: 'S', depthRank: 1, number: 32 }),
    ]);
    const real = buildRealDefenseFormation('4-3-4');
    const resolved = resolveUnit(r, 'defense', real);
    expect(resolved).toHaveLength(11);
  });

  it('fills a nflverse-driven layout from a roster tagged with only granular positions (positionGroup() regression)', () => {
    // No plain LB/S/RB entries anywhere on this roster -- if the count-driven slot
    // builders (buildDlSlots/buildLbSlots/buildDbSlots/buildRealFormation's RB slots)
    // ever regress to an exact match on the old collapsed groups instead of
    // getPlayersByPositionGroup, every one of these slots comes back empty.
    const r = roster([
      player({ id: 'lde1', position: 'LDE', depthRank: 1, number: 91 }),
      player({ id: 'nt1', position: 'NT', depthRank: 1, number: 99 }),
      player({ id: 'rde1', position: 'RDE', depthRank: 1, number: 94 }),
      player({ id: 'wlb1', position: 'WLB', depthRank: 1, number: 54 }),
      player({ id: 'lilb1', position: 'LILB', depthRank: 1, number: 55 }),
      player({ id: 'lcb1', position: 'LCB', depthRank: 1, number: 21 }),
      player({ id: 'rcb1', position: 'RCB', depthRank: 1, number: 22 }),
      player({ id: 'nb1', position: 'NB', depthRank: 1, number: 23 }),
      player({ id: 'ss1', position: 'SS', depthRank: 1, number: 32 }),
      player({ id: 'fs1', position: 'FS', depthRank: 1, number: 33 }),
      player({ id: 'ss2', position: 'SS', depthRank: 2, number: 34 }),
      player({ id: 'fb1', position: 'FB', depthRank: 1, number: 44 }),
    ]);

    const realDefense = buildRealDefenseFormation('3-2-6'); // 3 DL, 2 LB, 6 DB
    const resolvedDefense = resolveUnit(r, 'defense', realDefense);
    expect(resolvedDefense.filter((s) => !s.player)).toEqual([]);

    const realOffense = buildRealFormation('SHOTGUN', '12'); // 1 RB (matches FB via group)
    const resolvedOffense = resolveUnit(r, 'offense', realOffense);
    // Relabeled to "FB" (not "RB") since the resolved player is actually tagged FB —
    // see the "relabels an RB-group slot to FB" tests below for the dedicated coverage.
    const rbSlot = resolvedOffense.find((s) => s.label === 'FB');
    expect(rbSlot?.player?.id).toBe('fb1');
  });

  it('group-based resolution sorts by depthRank then jersey number, same as exact-match resolution', () => {
    // Mirrors "getPlayersByPosition — deterministic order" above, but through the
    // group-based path (resolveGroupedSlots' fallback fill) instead of an exact position
    // match -- scrambled input order across plain (non-granular) DL-group tags at the
    // same depthRank must still resolve in ascending jersey-number order. Tagged plain
    // 'DE' (not LDE/RDE/NT) so none of the 3-DL front's preferredPosition slots claim
    // them early -- all three fall to the group's fallback ordering, same as before
    // buildDlSlots gained preferredPosition (PR #299's DL/LB follow-up).
    const r = roster([
      player({ id: 'de-16', position: 'DE', depthRank: 1, number: 16 }),
      player({ id: 'de-11', position: 'DE', depthRank: 1, number: 11 }),
      player({ id: 'de-14', position: 'DE', depthRank: 1, number: 14 }),
    ]);
    const real = buildRealDefenseFormation('3-4-4'); // 3 DL slots, no plain-DE preferredPosition match
    const resolved = resolveUnit(r, 'defense', real);
    const dlIds = real
      .filter((s) => s.group === 'DL')
      .map((s) => resolved.find((r2) => r2.key === s.id)?.player?.id);
    expect(dlIds).toEqual(['de-11', 'de-14', 'de-16']);
  });

  it('group-based LB resolution sorts by depthRank then jersey number too', () => {
    // Same coverage as the DL case above, for buildLbSlots' 'LB' group -- scrambled
    // input order across granular LB positions at the same depthRank must still resolve
    // in ascending jersey-number order.
    const r = roster([
      player({ id: 'lb-58', position: 'SLB', depthRank: 1, number: 58 }),
      player({ id: 'lb-52', position: 'WLB', depthRank: 1, number: 52 }),
      player({ id: 'lb-54', position: 'LILB', depthRank: 1, number: 54 }),
    ]);
    const real = buildRealDefenseFormation('4-3-4'); // 3 LB slots, no preferredPosition
    const resolved = resolveUnit(r, 'defense', real);
    const lbIds = real
      .filter((s) => s.group === 'LB')
      .map((s) => resolved.find((r2) => r2.key === s.id)?.player?.id);
    expect(lbIds).toEqual(['lb-52', 'lb-54', 'lb-58']);
  });

  it("seats the exact-tagged nose tackle in the true 3-4 front's interior DL slot, not by raw depth rank", () => {
    // Regression for the bug this file's DL/LB slots shared with DB_SLOTS pre-#299:
    // a nose tackle who sorts first by depthRank/jersey must still land in the middle
    // (NT) slot, not the left edge, just because he's the top-ranked DL.
    const r = roster([
      player({ id: 'nt1', position: 'NT', depthRank: 1, number: 90 }),
      player({ id: 'lde1', position: 'LDE', depthRank: 2, number: 91 }),
      player({ id: 'rde1', position: 'RDE', depthRank: 3, number: 92 }),
    ]);
    const real = buildRealDefenseFormation('3-4-4'); // true 3-4: LDE/NT/RDE
    const resolved = resolveUnit(r, 'defense', real);
    const byLabel = (label: string) =>
      resolved.find((s) => real.find((slot) => slot.id === s.key)?.label === label)?.player?.id;
    expect(byLabel('LDE')).toBe('lde1');
    expect(byLabel('NT')).toBe('nt1');
    expect(byLabel('RDE')).toBe('rde1');
  });

  it('seats the exact-tagged linebackers in the true 3-4 base front (WLB/LILB/RILB/SLB)', () => {
    const r = roster([
      player({ id: 'slb1', position: 'SLB', depthRank: 1, number: 58 }),
      player({ id: 'wlb1', position: 'WLB', depthRank: 2, number: 54 }),
      player({ id: 'rilb1', position: 'RILB', depthRank: 3, number: 53 }),
      player({ id: 'lilb1', position: 'LILB', depthRank: 3, number: 52 }),
    ]);
    const real = buildRealDefenseFormation('3-4-4'); // 4 LB slots: WLB/LILB/RILB/SLB
    const resolved = resolveUnit(r, 'defense', real);
    const byLabel = (label: string) =>
      resolved.find((s) => real.find((slot) => slot.id === s.key)?.label === label)?.player?.id;
    expect(byLabel('WLB')).toBe('wlb1');
    expect(byLabel('LILB')).toBe('lilb1');
    expect(byLabel('RILB')).toBe('rilb1');
    expect(byLabel('SLB')).toBe('slb1');
  });

  it('falls back to depth-rank order for DL/LB counts with no verified exact-tag mapping', () => {
    // A 4-DL front's 2 interior gaps, and any LB count other than the true 3-4's 4, have
    // no confirmed which-guy-plays-where convention (unlike the 3-4's LDE/NT/RDE or
    // WLB/LILB/RILB/SLB), so they must keep filling by raw group + depth rank -- no
    // preferredPosition guessing. Edges of a 4-DL front are still confidently LDE/RDE.
    const front = buildRealDefenseFormation('4-3-4'); // 4 DL, 3 LB, 4 DB
    const dlSlots = front.filter((s) => s.group === 'DL');
    const lbSlots = front.filter((s) => s.group === 'LB');
    expect(dlSlots.map((s) => s.preferredPosition)).toEqual(['LDE', undefined, undefined, 'RDE']);
    expect(lbSlots.every((s) => s.preferredPosition === undefined)).toBe(true);
  });
});

describe('grouped slots prefer an exact granular-position match over raw depth rank (DEP-148)', () => {
  it('seats the real FS in the FS-labeled dot and the real SS in the SS-labeled dot, even when the FS out-ranks the SS', () => {
    // Julian Love (FS, depthRank 1) / Ty Okada (SS, depthRank 2) repro from the ticket:
    // indexing the S group by raw rank would put Love (rank 1) in the SS slot and Okada
    // (rank 2) in the FS slot — backwards from what their actual tags say.
    const r = roster([
      player({ id: 'love', position: 'FS', depthRank: 1, number: 20 }),
      player({ id: 'okada', position: 'SS', depthRank: 2, number: 33 }),
    ]);
    const real = buildRealDefenseFormation('4-3-4'); // includes SS + FS DB slots
    const resolved = resolveUnit(r, 'defense', real);
    expect(resolved.find((s) => s.label === 'SS')?.player?.id).toBe('okada');
    expect(resolved.find((s) => s.label === 'FS')?.player?.id).toBe('love');
  });

  it('seats the real LCB in the LCB-labeled dot and the real RCB in the RCB-labeled dot, even when they are reverse-ranked', () => {
    const r = roster([
      player({ id: 'left-corner', position: 'LCB', depthRank: 2, number: 24 }),
      player({ id: 'right-corner', position: 'RCB', depthRank: 1, number: 21 }),
    ]);
    const real = buildRealDefenseFormation('4-3-4');
    const resolved = resolveUnit(r, 'defense', real);
    expect(resolved.find((s) => s.label === 'LCB')?.player?.id).toBe('left-corner');
    expect(resolved.find((s) => s.label === 'RCB')?.player?.id).toBe('right-corner');
  });

  it('falls back to next-best-ranked group member when no player carries the specific tag', () => {
    // Only generic 'S' entries on the roster -- no one tagged SS or FS specifically.
    const r = roster([
      player({ id: 's1', position: 'S', depthRank: 1, number: 30 }),
      player({ id: 's2', position: 'S', depthRank: 2, number: 31 }),
    ]);
    const real = buildRealDefenseFormation('4-3-4');
    const resolved = resolveUnit(r, 'defense', real);
    expect(resolved.find((s) => s.label === 'SS')?.player?.id).toBe('s1');
    expect(resolved.find((s) => s.label === 'FS')?.player?.id).toBe('s2');
  });

  it('an exact-tag match claims its slot before the fallback pass runs, so it is not double-assigned', () => {
    // fs1 must be pulled out of the pool for the FS slot before the generic S entries
    // fill everything else, or fs1 could end up assigned twice.
    const r = roster([
      player({ id: 'fs1', position: 'FS', depthRank: 2, number: 25 }),
      player({ id: 's1', position: 'S', depthRank: 1, number: 30 }),
    ]);
    const real = buildRealDefenseFormation('3-2-6'); // 6 DB slots: LCB/RCB/SS/FS/NB/S
    const resolved = resolveUnit(r, 'defense', real);
    expect(resolved.find((s) => s.label === 'FS')?.player?.id).toBe('fs1');
    expect(resolved.find((s) => s.label === 'SS')?.player?.id).toBe('s1');
    const usedIds = resolved
      .map((s) => s.player?.id)
      .filter((id): id is string => id !== undefined);
    expect(new Set(usedIds).size).toBe(usedIds.length);
  });
});

describe('resolveUnit relabels an RB-group slot to "FB" when the resolved player is actually tagged FB (DEP-148)', () => {
  it('relabels the 2nd RB slot to FB when a fullback fills it behind a real featured back', () => {
    const r = roster([
      player({ id: 'rb1', position: 'RB', depthRank: 1, number: 22 }),
      player({ id: 'fb1', position: 'FB', depthRank: 1, number: 44 }),
    ]);
    const real = buildRealFormation('SHOTGUN', '20'); // 2 RB slots, 0 TE
    const resolved = resolveUnit(r, 'offense', real);
    expect(resolved.find((s) => s.label === 'RB')?.player?.id).toBe('rb1');
    expect(resolved.find((s) => s.label === 'FB')?.player?.id).toBe('fb1');
  });

  it('does not relabel a real running back to FB', () => {
    const r = roster([
      player({ id: 'rb1', position: 'RB', depthRank: 1, number: 22 }),
      player({ id: 'rb2', position: 'RB', depthRank: 2, number: 23 }),
    ]);
    const real = buildRealFormation('SHOTGUN', '20');
    const resolved = resolveUnit(r, 'offense', real);
    expect(resolved.filter((s) => s.label === 'RB')).toHaveLength(2);
    expect(resolved.some((s) => s.label === 'FB')).toBe(false);
  });

  it('the generic fallback formation (no real per-team data) prefers a real RB over a fullback', () => {
    // OFFENSE_FORMATION's single RB slot has preferredPosition: 'RB' -- a team's actual
    // starting RB must fill it even if a depth-ranked-higher FB is also on the roster.
    const r = roster([
      player({ id: 'rb1', position: 'RB', depthRank: 1, number: 22 }),
      player({ id: 'fb1', position: 'FB', depthRank: 1, number: 44 }),
    ]);
    const resolved = resolveUnit(r, 'offense');
    expect(resolved.find((s) => s.key === 'off-rb-0')?.player?.id).toBe('rb1');
    expect(resolved.find((s) => s.key === 'off-rb-0')?.label).toBe('RB');
  });

  it('the generic fallback formation shows a fullback (relabeled FB) when the roster has no RB at all', () => {
    const r = roster([player({ id: 'fb1', position: 'FB', depthRank: 1, number: 44 })]);
    const resolved = resolveUnit(r, 'offense');
    const rbDot = resolved.find((s) => s.key === 'off-rb-0');
    expect(rbDot?.player?.id).toBe('fb1');
    expect(rbDot?.label).toBe('FB');
  });
});

describe('alignmentLabel', () => {
  it('maps the three FTN alignment values to display labels', () => {
    expect(alignmentLabel('SHOTGUN')).toBe('Shotgun');
    expect(alignmentLabel('UNDER CENTER')).toBe('Under center');
    expect(alignmentLabel('PISTOL')).toBe('Pistol');
  });

  it('maps the historical NGS formation values to display labels', () => {
    expect(alignmentLabel('EMPTY')).toBe('Empty');
    expect(alignmentLabel('I_FORM')).toBe('I-Form');
    expect(alignmentLabel('SINGLEBACK')).toBe('Singleback');
    expect(alignmentLabel('JUMBO')).toBe('Jumbo');
    expect(alignmentLabel('WILDCAT')).toBe('Wildcat');
  });

  it('passes an unrecognized value through verbatim', () => {
    expect(alignmentLabel('UNKNOWN_FORMATION')).toBe('UNKNOWN_FORMATION');
  });
});

describe('BASE_DEFENSE resolves a generically-tagged roster (historical-defense fix, 2026-09-02)', () => {
  // The historical-season repro: nflverse's roster vocabulary has no side/role tags
  // (lib/nflverse/positions.ts maps every end to 'DE', every backer to 'LB', every
  // safety to 'S'), and a past season has no formation rows, so the field falls back to
  // BASE_DEFENSE. Position-exact slots ('LDE', 'WLB', 'SS', ...) matched nothing on such
  // a roster and every defensive dot vanished.
  const genericDefense = [
    player({ id: 'de1', position: 'DE', depthRank: 1, number: 91 }),
    player({ id: 'dt1', position: 'DT', depthRank: 1, number: 94 }),
    player({ id: 'de2', position: 'DE', depthRank: 2, number: 55 }),
    player({ id: 'lb1', position: 'LB', depthRank: 1, number: 54 }),
    player({ id: 'lb2', position: 'LB', depthRank: 1, number: 50 }),
    player({ id: 'lb3', position: 'LB', depthRank: 2, number: 58 }),
    player({ id: 'lb4', position: 'LB', depthRank: 2, number: 59 }),
    player({ id: 'cb1', position: 'CB', depthRank: 1, number: 24 }),
    player({ id: 'cb2', position: 'CB', depthRank: 1, number: 25 }),
    player({ id: 's1', position: 'S', depthRank: 1, number: 31 }),
    player({ id: 's2', position: 'S', depthRank: 1, number: 33 }),
  ];

  it('fills all 11 slots from the position groups', () => {
    const resolved = resolveUnit(roster(genericDefense), 'defense');
    expect(resolved.filter((s) => !s.player).map((s) => s.key)).toEqual([]);
  });

  it('assigns each player exactly once', () => {
    const ids = resolveUnit(roster(genericDefense), 'defense').map((s) => s.player?.id);
    expect(new Set(ids).size).toBe(ids.length);
  });

  it('still seats granular tags in their own named dots when the roster carries them', () => {
    const r = roster([
      player({ id: 'nose', position: 'NT', depthRank: 2, number: 98 }),
      player({ id: 'edge', position: 'DE', depthRank: 1, number: 91 }),
      player({ id: 'strong', position: 'SS', depthRank: 2, number: 33 }),
      player({ id: 'free', position: 'FS', depthRank: 1, number: 31 }),
    ]);
    const resolved = resolveUnit(r, 'defense');
    expect(resolved.find((s) => s.label === 'NT')?.player?.id).toBe('nose');
    expect(resolved.find((s) => s.label === 'SS')?.player?.id).toBe('strong');
    expect(resolved.find((s) => s.label === 'FS')?.player?.id).toBe('free');
    expect(resolved.find((s) => s.label === 'LDE')?.player?.id).toBe('edge');
  });
});

describe('offensive line seats generic OT/G tags into sided slots', () => {
  const LINE = ['LT', 'LG', 'C', 'RG', 'RT'] as const;
  const line = (r: TeamRosterSeed, formation?: FormationSlot[]) =>
    resolveUnit(r, 'offense', formation)
      .filter((s) => (LINE as readonly string[]).includes(s.label))
      .map((s) => [s.label, s.player?.id]);

  for (const [id, shipped] of Object.entries(TEAMS)) {
    it(`${id}: a sided roster seats each line slot on its exact tag, same as a position lookup`, () => {
      const exact = LINE.map((pos) => [pos, getPlayersByPosition(shipped, pos)[0]?.id]);
      expect(line(shipped)).toEqual(exact);
      expect(line(shipped, buildRealFormation('SHOTGUN', '11'))).toEqual(exact);
    });
  }

  it('seats a coarse 2 OT / 2 G / 1 C roster with tackles outside and guards inside', () => {
    const r = roster([
      player({ id: 'g2', position: 'G', depthRank: 1, number: 66, order: 4 }),
      player({ id: 'ot2', position: 'OT', depthRank: 1, number: 78, order: 2 }),
      player({ id: 'c1', position: 'C', depthRank: 1, number: 60, order: 1 }),
      player({ id: 'ot1', position: 'OT', depthRank: 1, number: 71, order: 1 }),
      player({ id: 'g1', position: 'G', depthRank: 1, number: 64, order: 3 }),
    ]);
    expect(line(r)).toEqual([
      ['LT', 'ot1'],
      ['LG', 'g1'],
      ['C', 'c1'],
      ['RG', 'g2'],
      ['RT', 'ot2'],
    ]);
  });

  it('never seats a guard at tackle while a tackle is unseated, even when the guard ranks higher', () => {
    const r = roster([
      player({ id: 'g1', position: 'G', depthRank: 1, number: 61 }),
      player({ id: 'g2', position: 'G', depthRank: 1, number: 62 }),
      player({ id: 'g3', position: 'G', depthRank: 1, number: 63 }),
      player({ id: 'c1', position: 'C', depthRank: 1, number: 50 }),
      player({ id: 'ot1', position: 'OT', depthRank: 2, number: 79 }),
    ]);
    const seated = Object.fromEntries(line(r));
    expect(seated.LT).toBe('ot1');
    expect(seated.RT).toBe('g3');
  });

  it('leaves slots empty on a short pool and never repeats a player', () => {
    const r = roster([
      player({ id: 'ot1', position: 'OT', depthRank: 1, number: 71 }),
      player({ id: 'c1', position: 'C', depthRank: 1, number: 60 }),
    ]);
    expect(line(r)).toEqual([
      ['LT', 'ot1'],
      ['LG', undefined],
      ['C', 'c1'],
      ['RG', undefined],
      ['RT', undefined],
    ]);
  });

  it('keeps surplus linemen off the field', () => {
    const r = roster(
      ['OT', 'OT', 'OT', 'G', 'G', 'G', 'C', 'C'].map((position, i) =>
        player({
          id: `ol${i}`,
          position: position as Player['position'],
          depthRank: 1,
          number: 60 + i,
        })
      )
    );
    const ids = line(r).map(([, id]) => id);
    expect(ids).toEqual(['ol0', 'ol3', 'ol6', 'ol4', 'ol1']);
    expect(new Set(ids).size).toBe(5);
  });

  it('does not seat a swing tackle a second time in an open line slot', () => {
    const r: TeamRoster = {
      ...roster([
        player({ id: 'lt1', position: 'LT', depthRank: 1, number: 77 }),
        player({ id: 'swing', position: 'LT', depthRank: 2, number: 70 }),
      ]),
      depthChart: [
        { position: 'LT', depthRank: 1, playerId: 'lt1' },
        { position: 'LT', depthRank: 2, playerId: 'swing' },
        { position: 'RT', depthRank: 1, playerId: 'swing' },
      ],
    };
    expect(line(r)).toEqual([
      ['LT', 'lt1'],
      ['LG', undefined],
      ['C', undefined],
      ['RG', undefined],
      ['RT', 'swing'],
    ]);
  });
});

describe('generic DB tags fill empty corner and safety slots', () => {
  const SECONDARY = ['SS', 'FS', 'LCB', 'RCB', 'NB'];
  const secondary = (r: TeamRosterSeed, formation?: FormationSlot[]) =>
    resolveUnit(r, 'defense', formation)
      .filter((s) => SECONDARY.includes(s.label))
      .map((s) => [s.label, s.player?.id]);

  it('seats tagged corners and safeties first, then DBs in slot order, and leaves the surplus off', () => {
    const r = roster([
      player({ id: 'db1', position: 'DB', depthRank: 1, number: 21 }),
      player({ id: 'cb1', position: 'CB', depthRank: 2, number: 24 }),
      player({ id: 's1', position: 'S', depthRank: 2, number: 30 }),
      player({ id: 'db2', position: 'DB', depthRank: 2, number: 22 }),
      player({ id: 'db3', position: 'DB', depthRank: 3, number: 23 }),
    ]);
    expect(secondary(r)).toEqual([
      ['SS', 's1'],
      ['FS', 'db1'],
      ['LCB', 'cb1'],
      ['RCB', 'db2'],
    ]);
  });

  it('fills a nickel slot from DBs once the corners run out', () => {
    const r = roster([
      player({ id: 'cb1', position: 'CB', depthRank: 1, number: 24 }),
      player({ id: 'cb2', position: 'CB', depthRank: 2, number: 25 }),
      player({ id: 's1', position: 'S', depthRank: 1, number: 30 }),
      player({ id: 'db1', position: 'DB', depthRank: 1, number: 21 }),
      player({ id: 'db2', position: 'DB', depthRank: 2, number: 22 }),
    ]);
    const seated = Object.fromEntries(secondary(r, buildRealDefenseFormation('4-2-5')));
    expect(seated).toEqual({ LCB: 'cb1', RCB: 'cb2', SS: 's1', FS: 'db1', NB: 'db2' });
  });
});

describe('the nickel slot seats its charted holder before the base spots', () => {
  const SECONDARY = ['SS', 'FS', 'LCB', 'RCB', 'NB', 'S', 'CB'];
  const secondary = (r: TeamRosterSeed, formation?: FormationSlot[]) =>
    Object.fromEntries(
      resolveUnit(r, 'defense', formation)
        .filter((s) => SECONDARY.includes(s.label))
        .map((s) => [s.label, s.player?.id])
    );
  const nickelRoster = (extra: TeamRoster['depthChart'] = []): TeamRoster => ({
    ...roster([
      player({ id: 'lcb1', position: 'LCB', depthRank: 1, number: 21 }),
      player({ id: 'rcb1', position: 'RCB', depthRank: 1, number: 22 }),
      player({ id: 'ss1', position: 'SS', depthRank: 1, number: 14 }),
      player({ id: 'ss2', position: 'SS', depthRank: 2, number: 36 }),
      player({ id: 'fs1', position: 'FS', depthRank: 1, number: 32 }),
      player({ id: 'cb3', position: 'CB', depthRank: 2, number: 29 }),
    ]),
    depthChart: [
      { position: 'LCB', depthRank: 1, playerId: 'lcb1' },
      { position: 'RCB', depthRank: 1, playerId: 'rcb1' },
      { position: 'SS', depthRank: 1, playerId: 'ss1' },
      { position: 'SS', depthRank: 2, playerId: 'ss2' },
      { position: 'FS', depthRank: 1, playerId: 'fs1' },
      ...extra,
    ],
  });

  it('moves a starting safety charted at nickel #1 to the nickel spot and seats the next safety', () => {
    const r = nickelRoster([
      { position: 'NB', depthRank: 1, playerId: 'ss1' },
      { position: 'NB', depthRank: 2, playerId: 'cb3' },
    ]);
    expect(secondary(r, buildRealDefenseFormation('4-2-5'))).toEqual({
      LCB: 'lcb1',
      RCB: 'rcb1',
      SS: 'ss2',
      FS: 'fs1',
      NB: 'ss1',
    });
  });

  it('keeps a starter charted only at nickel #2 in his base spot', () => {
    const r = nickelRoster([
      { position: 'NB', depthRank: 1, playerId: 'cb3' },
      { position: 'NB', depthRank: 2, playerId: 'ss1' },
    ]);
    expect(secondary(r, buildRealDefenseFormation('4-2-5'))).toEqual({
      LCB: 'lcb1',
      RCB: 'rcb1',
      SS: 'ss1',
      FS: 'fs1',
      NB: 'cb3',
    });
  });

  it('leaves the nickel #1 in his base spot when the front has no nickel slot', () => {
    const r = nickelRoster([{ position: 'NB', depthRank: 1, playerId: 'ss1' }]);
    expect(secondary(r)).toEqual({ LCB: 'lcb1', RCB: 'rcb1', SS: 'ss1', FS: 'fs1' });
  });
});
