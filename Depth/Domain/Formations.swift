import Foundation

// Direct Swift port of web/lib/utils/depth-chart/formations.ts. The TS file is the oracle —
// this must match it exactly, verified by the shared fixtures under web/fixtures/domain/
// (DepthTests/FormationsParityTests.swift). Keep in lockstep: when formations.ts
// changes, regenerate fixtures (`npx tsx web/fixtures/generate.mts` in web/) and
// port the same change here.

// Maps a granular Position to the broad group nflverse's count-only personnel data can
// resolve against, by way of its family. Mirrors formations.ts's POSITION_GROUP.
private func positionGroup(_ position: Position) -> PositionGroup? {
    switch position.family {
    case .backfield: .rb
    case .offensiveLine: .ol
    case .edge, .interiorLine: .dl
    case .linebacker: .lb
    case .corner: .cb
    case .safety: .s
    case .quarterback, .receiver, .defensiveBack, .kicker, .punter, .longSnapper, .returner:
        nil
    }
}

// Seats, not player rows: an athlete holding two seats belongs in the pool once per
// seat, tagged with that seat's position.
private func players(in roster: Roster, group: PositionGroup) -> [Player] {
    playersInSeats(in: roster) { positionGroup($0) == group }
}

/// Assigns players to a set of same-group slots in three passes: an exact
/// `preferredPosition` match, then a generic `familyPosition` match (OT at tackle, G at
/// guard), then whatever's left of the depth-ordered pool in slot order. Passes 2 and 3
/// skip an athlete already seated, since the pool holds seats and one athlete can hold
/// two. Mirrors assignPositionGroup exactly.
private func assignPositionGroup(pool: [Player], slots: [FormationSlot]) -> [Player?] {
    var remaining = pool
    var result = [Player?](repeating: nil, count: slots.count)
    var seated = Set<String>()

    func claim(_ i: Int, _ matches: (Player) -> Bool) {
        guard let idx = remaining.firstIndex(where: matches) else { return }
        result[i] = remaining[idx]
        seated.insert(remaining[idx].id)
        remaining.remove(at: idx)
    }

    for (i, slot) in slots.enumerated() {
        if let preferred = slot.preferredPosition {
            claim(i) { $0.position == preferred }
        }
    }
    for (i, slot) in slots.enumerated() where result[i] == nil {
        if let family = slot.familyPosition {
            claim(i) { $0.position == family && !seated.contains($0.id) }
        }
    }
    for i in slots.indices where result[i] == nil {
        claim(i) { !seated.contains($0.id) }
    }

    return result
}

/// A generic tag that belongs to more than one group. A `DB` can play corner or safety, so it
/// sits in neither group's pool and only fills a CB- or S-group slot that is still empty
/// after both groups have run all three passes. Mirrors GROUP_OVERFLOW.
private let groupOverflow: [PositionGroup: Position] = [.cb: .db, .s: .db]

/// Resolves every group-based slot in a formation, one group at a time, so a slot in the
/// 'S' group and a slot in the 'CB' group don't compete for the same pool. Overflow tags
/// then fill the remaining empty slots in slot order, each athlete at most once. Mirrors
/// resolveGroupedSlots exactly (iteration order over the group set follows first
/// appearance in `slots`, matching JS Set's insertion-order iteration).
private func resolveGroupedSlots(roster: Roster, slots: [FormationSlot]) -> [Player?] {
    var result = [Player?](repeating: nil, count: slots.count)
    // The nickel back is a corner or safety who moves into the slot in five-DB fronts, so
    // the nickel slot seats the best-ranked charted nickel first and he leaves any base spot
    // he also holds, which the next player at that spot fills.
    let nickelIdx = slots.firstIndex { $0.preferredPosition == .nb }
    let nickel = nickelIdx.flatMap { _ in getPlayers(in: roster, at: .nb).first }
    if let nickelIdx, let nickel { result[nickelIdx] = nickel }

    var seenGroups: [PositionGroup] = []
    for slot in slots {
        if let g = slot.group, !seenGroups.contains(g) {
            seenGroups.append(g)
        }
    }
    for group in seenGroups {
        var indices: [Int] = []
        for (i, s) in slots.enumerated() where s.group == group {
            if nickel != nil && i == nickelIdx { continue }
            indices.append(i)
        }
        let pool = players(in: roster, group: group).filter { $0.id != nickel?.id }
        let assigned = assignPositionGroup(pool: pool, slots: indices.map { slots[$0] })
        for (j, slotIdx) in indices.enumerated() {
            result[slotIdx] = assigned[j]
        }
    }

    var seated = Set(result.compactMap { $0?.id })
    var overflowPools: [Position: [Player]] = [:]
    for (i, slot) in slots.enumerated() where result[i] == nil {
        guard let group = slot.group, let tag = groupOverflow[group] else { continue }
        if overflowPools[tag] == nil {
            overflowPools[tag] = playersInSeats(in: roster) { $0 == tag }
        }
        guard let player = overflowPools[tag]?.first(where: { !seated.contains($0.id) }) else {
            continue
        }
        result[i] = player
        seated.insert(player.id)
    }
    return result
}

// --- Shared, generic formations --------------------------------------------------
// Coords are percentages: x = 0–100 across, y = 0–100 down. y=50 = line of scrimmage.

/// The five line slots, shared by offenseFormation and every real formation. Group-based
/// so a roster without sides still fills the line: an exact LT/LG/C/RG/RT tag seats
/// first, then the generic family (OT at tackle, G at guard), then any remaining lineman
/// in depth order. A fully sided roster seats all five on the exact tag.
private let olSlots: [FormationSlot] = [
    (Position.lt, Position.ot as Position?, 34.0),
    (.lg, .g, 42),
    (.c, nil, 50),
    (.rg, .g, 58),
    (.rt, .ot, 66),
].map { position, family, x in
    FormationSlot(
        id: "off-\(position.rawValue.lowercased())-0", position: position, index: 0,
        group: .ol, preferredPosition: position, familyPosition: family,
        x: x, y: 51, label: position.rawValue, onLine: true
    )
}

let offenseFormation: [FormationSlot] =
    [
        FormationSlot(
            id: "off-wr-0", position: .wr, index: 0, x: 88, y: 54, label: "WR", onLine: false),
        FormationSlot(
            id: "off-wr-1", position: .wr, index: 1, x: 12, y: 51, label: "WR", onLine: true),
        FormationSlot(
            id: "off-wr-2", position: .wr, index: 2, x: 21, y: 54, label: "WR", onLine: false),
        FormationSlot(
            id: "off-te-0", position: .te, index: 0, x: 74, y: 51, label: "TE", onLine: true),
    ] + olSlots + [
        FormationSlot(
            id: "off-qb-0", position: .qb, index: 0, x: 50, y: 66, label: "QB", onLine: false),
        // group: .rb + preferredPosition: .rb — prefers an exact RB tag but falls back to
        // the roster's best-ranked FB when the team has no player tagged RB at all.
        FormationSlot(
            id: "off-rb-0", position: .rb, index: 0, group: .rb, preferredPosition: .rb,
            x: 50, y: 78, label: "RB", onLine: false
        ),
    ]

// True 3-4 base: a 3-man front (LDE/NT/RDE) + 4 linebackers (WLB/LILB/RILB/SLB).
//
// Every slot is group-based with a preferredPosition, exactly like the real-formation
// builders below. Position-exact resolution here was a silent whole-unit
// failure for any roster tagged with the generic vocabulary: nflverse's historical
// rosters carry no side/role tags at all (web/lib/nflverse/positions.ts collapses every end
// to DE, backer to LB, safety to S) and a past season has no formation rows to swap in a
// real front, so all 11 dots resolved to nothing and the defense rendered empty.
// preferredPosition keeps a granularly-tagged roster seating exactly as before.
let baseDefense: [FormationSlot] = [
    FormationSlot(
        id: "def-ss-0", position: .s, index: 0, group: .s, preferredPosition: .ss,
        x: 34, y: 14, label: "SS", onLine: false
    ),
    FormationSlot(
        id: "def-fs-0", position: .s, index: 1, group: .s, preferredPosition: .fs,
        x: 66, y: 14, label: "FS", onLine: false
    ),
    FormationSlot(
        id: "def-lcb-0", position: .cb, index: 0, group: .cb, preferredPosition: .lcb,
        x: 10, y: 26, label: "LCB", onLine: false
    ),
    FormationSlot(
        id: "def-rcb-0", position: .cb, index: 1, group: .cb, preferredPosition: .rcb,
        x: 90, y: 26, label: "RCB", onLine: false
    ),
    FormationSlot(
        id: "def-wlb-0", position: .lb, index: 0, group: .lb, preferredPosition: .wlb,
        x: 22, y: 37, label: "WLB", onLine: false
    ),
    FormationSlot(
        id: "def-lilb-0", position: .lb, index: 1, group: .lb, preferredPosition: .lilb,
        x: 42, y: 37, label: "LILB", onLine: false
    ),
    FormationSlot(
        id: "def-rilb-0", position: .lb, index: 2, group: .lb, preferredPosition: .rilb,
        x: 58, y: 37, label: "RILB", onLine: false
    ),
    FormationSlot(
        id: "def-slb-0", position: .lb, index: 3, group: .lb, preferredPosition: .slb,
        x: 78, y: 37, label: "SLB", onLine: false
    ),
    FormationSlot(
        id: "def-lde-0", position: .de, index: 0, group: .dl, preferredPosition: .lde,
        x: 26, y: 45, label: "LDE", onLine: true
    ),
    FormationSlot(
        id: "def-nt-0", position: .dt, index: 0, group: .dl, preferredPosition: .nt,
        x: 50, y: 45, label: "NT", onLine: true
    ),
    FormationSlot(
        id: "def-rde-0", position: .de, index: 1, group: .dl, preferredPosition: .rde,
        x: 74, y: 45, label: "RDE", onLine: true
    ),
]

/// Resolve a unit to render-ready slots for a given roster. `realFormation` lets a
/// caller swap in a real per-team layout for offense/defense — ignored for special.
/// Mirrors resolveUnit exactly.
func resolveUnit(roster: Roster, unit: Unit, realFormation: [FormationSlot]? = nil) -> [RenderSlot]
{
    if unit == .special {
        return roster.specialTeams.map { slot in
            RenderSlot(
                key: slot.id, x: slot.x, y: slot.y, label: slot.label,
                player: slot.playerId.flatMap { getPlayer(in: roster, id: $0) },
                onLine: nil
            )
        }
    }

    let fallback = unit == .offense ? offenseFormation : baseDefense
    let formation = realFormation ?? fallback
    let groupedPlayers = resolveGroupedSlots(roster: roster, slots: formation)

    return formation.enumerated().map { i, slot in
        let player: Player? =
            slot.group != nil
            ? groupedPlayers[i]
            : getPlayers(in: roster, at: slot.position)[safe: slot.index]
        // An RB-group slot that actually resolved to a fullback reads as "FB", not "RB".
        let label = (slot.group == .rb && player?.position == .fb) ? "FB" : slot.label
        return RenderSlot(
            key: slot.id, x: slot.x, y: slot.y, label: label, player: player, onLine: slot.onLine)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// --- Real per-team offensive formations -------------------------------------------

enum QbAlignment: String {
    case shotgun = "SHOTGUN"
    case underCenter = "UNDER CENTER"
    case pistol = "PISTOL"
}

private let alignmentLabels: [String: String] = [
    "SHOTGUN": "Shotgun",
    "UNDER CENTER": "Under center",
    "PISTOL": "Pistol",
    "EMPTY": "Empty",
    "I_FORM": "I-Form",
    "SINGLEBACK": "Singleback",
    "JUMBO": "Jumbo",
    "WILDCAT": "Wildcat",
]

/// Human label for a stored alignment value. Unrecognized input passes through verbatim.
func alignmentLabel(_ alignment: String) -> String {
    alignmentLabels[alignment] ?? alignment
}

private let lineY: Double = 51
private let wingY: Double = 54

private func qbY(_ alignment: QbAlignment) -> Double {
    switch alignment {
    case .underCenter: 56
    case .pistol: 63
    case .shotgun: 68
    }
}

private let wrSpots: [(x: Double, y: Double, onLine: Bool)] = [
    (10, lineY, true),
    (90, wingY, false),
    (26, wingY, false),
    (74, wingY, false),
    (33, wingY, false),
]

private struct SkillSlot {
    var position: Position
    var group: PositionGroup?
    var preferredPosition: Position?
    var index: Int
    var x: Double
    var y: Double
    var onLine: Bool
    var label: String
}

private func slotId(_ position: Position, _ index: Int) -> String {
    "off-\(position.rawValue.lowercased())-\(index)"
}

private func isDigits03(_ s: Substring) -> Bool {
    s.count == 1 && "0123".contains(s)
}

/// Builds one team's actual offense layout from its most-used (qbAlignment,
/// personnelCode) combo. Falls back to the generic offenseFormation for a code this
/// repo can't fully place. Mirrors buildRealFormation exactly, including the onLine
/// promotion loop and the 2nd-TE placement rule.
func buildRealFormation(alignment: String, code: String) -> [FormationSlot] {
    guard code.count == 2, isDigits03(code[code.startIndex...code.startIndex]),
        isDigits03(code[code.index(after: code.startIndex)...])
    else { return offenseFormation }

    let chars = Array(code)
    guard let rb = Int(String(chars[0])), let te = Int(String(chars[1])) else {
        return offenseFormation
    }
    let wr = 5 - rb - te
    guard wr >= 0, rb <= 2,
        alignment != "JUMBO", alignment != "WILDCAT",
        alignment != "EMPTY" || rb == 0,
        alignment != "I_FORM" || rb == 2,
        alignment != "SINGLEBACK" || rb == 1
    else { return offenseFormation }
    let underCenter = alignment == "I_FORM" || alignment == "SINGLEBACK"

    let wrSlots: [SkillSlot] = (0..<wr).map { i in
        let spot = wrSpots[i]
        return SkillSlot(
            position: .wr, index: i, x: spot.x, y: spot.y, onLine: spot.onLine, label: "WR")
    }

    var teSlots: [SkillSlot] = []
    if te >= 1 {
        teSlots.append(
            SkillSlot(position: .te, index: 0, x: 71, y: lineY, onLine: true, label: "TE"))
    }
    if te >= 2 {
        // A 2nd in-line TE only when there's no WR to flex out wide; otherwise it wings
        // off the line next to the 1st TE.
        if wr < 1 {
            teSlots.append(
                SkillSlot(position: .te, index: 1, x: 29, y: lineY, onLine: true, label: "TE"))
        } else {
            teSlots.append(
                SkillSlot(position: .te, index: 1, x: 76, y: wingY, onLine: false, label: "TE"))
        }
    }
    if te >= 3 {
        teSlots.append(
            SkillSlot(position: .te, index: 2, x: 24, y: wingY, onLine: false, label: "TE"))
    }

    // Exactly 7 onLine total (5 OL + 2 skill) — promote off-line WRs, then TEs, in fill
    // order until the invariant holds.
    var skillSlots = wrSlots + teSlots
    var onLineCount = skillSlots.filter { $0.onLine }.count
    for i in skillSlots.indices {
        if onLineCount >= 2 { break }
        if !skillSlots[i].onLine {
            skillSlots[i].onLine = true
            onLineCount += 1
        }
    }

    let isShotgun = alignment == QbAlignment.shotgun.rawValue
    var rbSlots: [SkillSlot] = []
    if rb >= 1 {
        rbSlots.append(
            SkillSlot(
                position: .rb, group: .rb, index: 0,
                x: isShotgun ? 58 : 50, y: isShotgun ? 70 : 76, onLine: false, label: "RB"
            ))
    }
    if rb >= 2 {
        rbSlots.append(
            SkillSlot(
                position: .rb, group: .rb, index: 1,
                x: alignment == "I_FORM" ? 50 : 42, y: alignment == "I_FORM" ? 68 : 70,
                onLine: false, label: "RB")
        )
    }

    let qbSlot = SkillSlot(
        position: .qb, index: 0, x: 50,
        y: qbY(underCenter ? .underCenter : QbAlignment(rawValue: alignment) ?? .shotgun),
        onLine: false, label: "QB"
    )

    return olSlots
        + (skillSlots + rbSlots + [qbSlot]).map { s in
            FormationSlot(
                id: slotId(s.position, s.index), position: s.position, index: s.index,
                group: s.group, preferredPosition: s.preferredPosition,
                x: s.x, y: s.y, label: s.label, onLine: s.onLine
            )
        }
}

// --- Real per-team defensive formations -------------------------------------------

// Use 45 rather than 49. A defensive lineman aligns 1.3-1.4 yd off the ball with a very
// tight spread based on tracking data, so 49 would place the line almost on top of the ball.
// 45 lands it at 1.3 yd. This was the one charted depth the tracking data showed as
// unambiguously wrong -- the backfield checked out, and the secondary is bimodal enough
// (58% press at corner in the sample game; 47% of snaps league-wide have 7+ in the box)
// that no single value is "correct" there, so those were deliberately left alone.
private let dlY: Double = 45
private let lbY: Double = 33

private func spreadX(_ count: Int, _ minX: Double, _ maxX: Double) -> [Double] {
    if count <= 0 { return [] }
    if count == 1 { return [(minX + maxX) / 2] }
    let step = (maxX - minX) / Double(count - 1)
    return (0..<count).map { minX + step * Double($0) }
}

/// nflverse's count-only defense_personnel data can't say which specific player is the
/// nose tackle vs a 4-3 end — these slots carry a generic position + group, with
/// preferredPosition seating the exact-tagged player first where the front shape is a
/// verified real one (single-gap NT, an edge-rush pair, or the true 3-4's LDE/NT/RDE).
private func preferredDlPosition(_ dl: Int, _ i: Int) -> Position? {
    if dl == 1 { return .nt }
    if i == 0 { return .lde }
    if i == dl - 1 { return .rde }
    if dl == 3 { return .nt }
    return nil
}

private func buildDlSlots(_ dl: Int) -> [FormationSlot] {
    var deCount = 0
    var dtCount = 0
    return spreadX(dl, 24, 76).enumerated().map { i, x in
        let isEdge = dl > 1 && (i == 0 || i == dl - 1)
        let position: Position = isEdge ? .de : .dt
        let preferredPosition = preferredDlPosition(dl, i)
        let label = preferredPosition?.rawValue ?? position.rawValue
        let index: Int
        if position == .de {
            index = deCount
            deCount += 1
        } else {
            index = dtCount
            dtCount += 1
        }
        return FormationSlot(
            id: "", position: position, index: index, group: .dl,
            preferredPosition: preferredPosition,
            x: x, y: dlY, label: label, onLine: true
        )
    }
}

// The verified real 3-4 base (WLB/LILB/RILB/SLB, left to right) is the only LB-count
// shape supported by the defensive personnel taxonomy; other counts stay generic.
private let lbTags: [Position] = [.wlb, .lilb, .rilb, .slb]

private func buildLbSlots(_ lb: Int) -> [FormationSlot] {
    spreadX(lb, 26, 74).enumerated().map { i, x in
        let preferredPosition = lb == 4 ? lbTags[i] : nil
        return FormationSlot(
            id: "", position: .lb, index: i, group: .lb, preferredPosition: preferredPosition,
            x: x, y: lbY, label: preferredPosition?.rawValue ?? "LB", onLine: false
        )
    }
}

// Fixed spots, filled in order as the DB count grows past the base 4.
private struct DbSpot {
    let position: Position  // .cb or .s (generic group-match position)
    let label: String
    let preferredPosition: Position?
    let x: Double
    let y: Double
}

private let dbSlots: [DbSpot] = [
    DbSpot(position: .cb, label: "LCB", preferredPosition: .lcb, x: 10, y: 26),
    DbSpot(position: .cb, label: "RCB", preferredPosition: .rcb, x: 90, y: 26),
    DbSpot(position: .s, label: "SS", preferredPosition: .ss, x: 34, y: 14),
    DbSpot(position: .s, label: "FS", preferredPosition: .fs, x: 66, y: 14),
    DbSpot(position: .cb, label: "NB", preferredPosition: .nb, x: 50, y: 28),
    DbSpot(position: .s, label: "S", preferredPosition: nil, x: 50, y: 10),
    DbSpot(position: .cb, label: "CB", preferredPosition: nil, x: 26, y: 30),
    DbSpot(position: .s, label: "S", preferredPosition: nil, x: 74, y: 30),
]

private func buildDbSlots(_ db: Int) -> [FormationSlot] {
    var cbCount = 0
    var sCount = 0
    return dbSlots.prefix(min(db, dbSlots.count)).map { spot in
        let index: Int
        let group: PositionGroup
        if spot.position == .cb {
            index = cbCount
            cbCount += 1
            group = .cb
        } else {
            index = sCount
            sCount += 1
            group = .s
        }
        return FormationSlot(
            id: "", position: spot.position, index: index, group: group,
            preferredPosition: spot.preferredPosition, x: spot.x, y: spot.y, label: spot.label,
            onLine: false
        )
    }
}

// The chart names positions, but the field places them schematically.
private func chartedDefenseSlots(
    _ positions: [String: Int], dl: Int, lb: Int, db: Int
) -> [FormationSlot]? {
    let groups = ["DE", "DT", "NT", "OLB", "ILB", "MLB", "LB", "CB", "FS", "SS", "S"]
    guard positions.allSatisfy({ groups.contains($0.key) && (1...11).contains($0.value) })
    else { return nil }

    func repeatPosition(_ position: String) -> [String] {
        Array(repeating: position, count: positions[position] ?? 0)
    }

    func withEdges(_ edges: [String], interior: [String]) -> [String] {
        let left = (edges.count + 1) / 2
        return Array(edges.prefix(left)) + interior + Array(edges.dropFirst(left))
    }

    let tackles = repeatPosition("DT")
    let middle = tackles.count / 2
    let linemen = withEdges(
        repeatPosition("DE"),
        interior:
            Array(tackles.prefix(middle)) + repeatPosition("NT") + Array(tackles.dropFirst(middle)))
    let linebackers = withEdges(
        repeatPosition("OLB"),
        interior:
            repeatPosition("ILB") + repeatPosition("MLB") + repeatPosition("LB"))
    let corners = repeatPosition("CB")
    let safeties = repeatPosition("SS") + repeatPosition("S") + repeatPosition("FS")
    guard linemen.count == dl, linebackers.count == lb, corners.count + safeties.count == db
    else { return nil }

    func slots(
        _ tags: [String], x: [Double], y: Double, group: PositionGroup, onLine: Bool
    ) -> [FormationSlot] {
        var indices: [Position: Int] = [:]
        return zip(tags, x).map { tag, spot in
            let exact = Position(rawValue: tag)
            let position = exact ?? .lb
            let index = indices[position, default: 0]
            indices[position] = index + 1
            return FormationSlot(
                id: "", position: position, index: index, group: group,
                preferredPosition: exact, x: spot, y: y, label: tag, onLine: onLine)
        }
    }

    return slots(linemen, x: spreadX(dl, 24, 76), y: dlY, group: .dl, onLine: true)
        + slots(linebackers, x: spreadX(lb, 26, 74), y: lbY, group: .lb, onLine: false)
        + slots(corners, x: spreadX(corners.count, 10, 90), y: 26, group: .cb, onLine: false)
        + slots(safeties, x: spreadX(safeties.count, 34, 66), y: 14, group: .s, onLine: false)
}

/// Builds one team's actual defensive front from its most-used "{dl}-{lb}-{db}" combo.
/// Falls back to the generic baseDefense for a code this repo can't place (wrong shape,
/// or counts that don't sum to 11). Mirrors buildRealDefenseFormation exactly.
func buildRealDefenseFormation(_ code: String, positions: [String: Int]? = nil) -> [FormationSlot] {
    let parts = code.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3,
        let dl = Int(parts[0]), parts[0].allSatisfy({ $0.isNumber }), !parts[0].isEmpty,
        let lb = Int(parts[1]), parts[1].allSatisfy({ $0.isNumber }), !parts[1].isEmpty,
        let db = Int(parts[2]), parts[2].allSatisfy({ $0.isNumber }), !parts[2].isEmpty
    else { return baseDefense }
    guard dl + lb + db == 11, db <= dbSlots.count else { return baseDefense }

    let charted = positions.flatMap { chartedDefenseSlots($0, dl: dl, lb: lb, db: db) }
    let slots = charted ?? (buildDlSlots(dl) + buildLbSlots(lb) + buildDbSlots(db))
    return slots.map { s in
        FormationSlot(
            id: "def-\(s.position.rawValue.lowercased())-\(s.index)", position: s.position,
            index: s.index,
            group: s.group, preferredPosition: s.preferredPosition,
            x: s.x, y: s.y, label: s.label, onLine: s.onLine
        )
    }
}

/// Returns the unit's top (lowest-`rank`) real formation from its team's formation data —
/// the default pick, mirroring web's `topFormationFor` in web/lib/hooks/depth-chart/use-formations.ts.
/// nil when the unit has no formation rows (special teams always, and any historical
/// season, whose `formations` array is empty). Callers use this for the initial selection
/// and the overflow-menu meta label.
func topFormation(for unit: Unit, formations: [TeamFormation]) -> TeamFormation? {
    formations
        .filter { $0.unit == unit }
        .min(by: { $0.rank < $1.rank })
}

/// Turns one specific `TeamFormation` into its render-ready real-formation slots — what
/// lets the field show a team's actual FTN-charted alignment instead of the generic
/// synthetic layout, for a user-chosen formation as well as the default. nil for special
/// teams (no special-teams formation data, matching web), so `resolveUnit`
/// falls back to the generic layout.
func formationSlots(
    for unit: Unit, formation: TeamFormation, useChartedDefense: Bool = false
) -> [FormationSlot]? {
    switch unit {
    case .offense:
        return buildRealFormation(alignment: formation.chartedAlignment, code: formation.personnel)
    case .defense:
        return buildRealDefenseFormation(
            formation.personnel,
            positions: useChartedDefense
                ? formation.defensePersonnelVariants?.first?.positions : nil)
    case .special:
        return nil
    }
}
