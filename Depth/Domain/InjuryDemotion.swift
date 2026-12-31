import Foundation

/// Out and injured reserve only. Doubtful still leaves the athlete a chance to play, so the
/// listed order stands.
private func isSidelined(_ player: Player) -> Bool {
    guard player.status == .injured else { return false }
    return ["out", "injured reserve"].contains(player.injuryDesignation?.lowercased())
}

/// Moves sidelined athletes behind everyone else at their position, so the next man up is
/// seated as the starter. The order is otherwise kept, and a position with nobody left to move
/// up is left alone.
func demotingOutPlayers(_ snapshot: TeamSnapshot) -> TeamSnapshot {
    let roster = Roster(
        players: snapshot.players, specialTeams: snapshot.specialTeams,
        depthChart: snapshot.depthChart
    )
    var playersById = Dictionary(
        snapshot.players.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    var seats = seatsOf(roster)
    var replacements: [Position: String] = [:]

    for position in Set(seats.map(\.position)) {
        let group = getPlayers(in: roster, at: position).sorted(by: byDepthOrder)
        let available = group.filter { !isSidelined($0) }
        let out = group.filter(isSidelined)
        guard let next = available.first, !out.isEmpty else { continue }
        replacements[position] = next.id
        let ordered = available + out
        guard ordered.map(\.id) != group.map(\.id) else { continue }

        let ranks = Dictionary(
            ordered.enumerated().map { ($0.element.id, $0.offset + 1) },
            uniquingKeysWith: { first, _ in first })
        seats = seats.map { seat in
            guard seat.position == position, let rank = ranks[seat.playerId] else { return seat }
            return DepthSeat(position: position, depthRank: rank, playerId: seat.playerId)
        }
        // A cross-listed athlete's identity row changes only for their own position, except
        // that taking over the top spot anywhere makes them a starter.
        for player in rerankedPlayers(ordered) {
            guard let stored = playersById[player.id],
                stored.position == position || player.depthRank == 1
            else { continue }
            playersById[player.id] = player.seated(
                at: stored.position,
                depthRank: stored.position == position ? player.depthRank : stored.depthRank)
        }
    }

    // Kickers, punters and snappers are named by id, so an out one is replaced here too.
    // Returners are editorial picks with no listed backup.
    let specialTeams = snapshot.specialTeams.map { slot in
        guard let id = slot.playerId, let player = playersById[id], isSidelined(player),
            [.k, .p, .ls].contains(player.position),
            let next = replacements[player.position]
        else { return slot }
        return SpecialSlot(id: slot.id, playerId: next, x: slot.x, y: slot.y, label: slot.label)
    }

    let players = snapshot.players.compactMap { playersById[$0.id] }
    guard
        players != snapshot.players || seats != seatsOf(roster)
            || specialTeams != snapshot.specialTeams
    else {
        return snapshot
    }
    return TeamSnapshot(
        team: snapshot.team,
        players: players,
        specialTeams: specialTeams,
        uniforms: snapshot.uniforms,
        formations: snapshot.formations,
        depthChart: snapshot.depthChart == nil ? nil : seats,
        listedRoster: roster
    )
}

extension Player {
    var fieldDesignation: String? {
        guard status == .injured else { return nil }
        switch injuryDesignation?.lowercased() {
        case "out": return "Out"
        case "injured reserve": return "IR"
        case "questionable": return "Q"
        case "doubtful": return "D"
        default: return nil
        }
    }
}

/// Reserve the formation's other players before filling holes. Moving every receiver
/// up one rank would name a receiver already on the field as the replacement.
func fieldProjection(listed: [RenderSlot], roster: Roster, unit: Unit) -> [RenderSlot] {
    var occupied = Set(listed.compactMap { $0.player?.id })
    return listed.map { slot in
        guard let starter = slot.player, isSidelined(starter),
            unit != .special || ["K", "P", "LS"].contains(slot.label)
        else { return slot }
        let group = getPlayers(in: roster, at: starter.position)
        guard let index = group.firstIndex(where: { $0.id == starter.id }),
            let next = group.dropFirst(index + 1).first(where: {
                !occupied.contains($0.id) && !isSidelined($0)
            })
        else { return slot }
        occupied.insert(next.id)
        return RenderSlot(
            key: slot.key, x: slot.x, y: slot.y, label: slot.label, player: next,
            onLine: slot.onLine, replaced: starter)
    }
}

extension TeamSnapshot {
    func fieldSlots(unit: Unit, formation: TeamFormation?, showsAvailability: Bool) -> [RenderSlot]
    {
        let roster = Roster(
            players: players, specialTeams: specialTeams,
            depthChart: depthChart)
        // Pass the caller's selected real formation (formationSlots builds its
        // layout from the TeamFormation) so the field renders the team's actual FTN-charted
        // alignment instead of the generic synthetic layout. nil (no data, special, or
        // historical) falls back to the generic layout, matching web.
        let real = formation.flatMap { formationSlots(for: unit, formation: $0) }
        if showsAvailability, let listed = listedRoster {
            return fieldProjection(
                listed: resolveUnit(roster: listed, unit: unit, realFormation: real),
                roster: listed, unit: unit)
        }
        return resolveUnit(roster: roster, unit: unit, realFormation: real)
    }
}

/// A listed starter with a designation, and whoever the field shows in his place.
struct InjuryReportRow: Equatable {
    let key: String
    let spot: String
    let listed: Player
    let movedUp: Player?
}

func injuryReport(_ slots: [RenderSlot]) -> [InjuryReportRow] {
    var rows: [InjuryReportRow] = []
    for slot in slots {
        let listed: Player
        var movedUp: Player?
        if let replaced = slot.replaced {
            (listed, movedUp) = (replaced, slot.player)
        } else if let player = slot.player, player.fieldDesignation != nil {
            listed = player
        } else {
            continue
        }
        // One player can hold two spots, such as both returners.
        if let index = rows.firstIndex(where: { $0.listed.id == listed.id }) {
            let row = rows[index]
            rows[index] = InjuryReportRow(
                key: row.key, spot: "\(row.spot)/\(slot.label)", listed: row.listed,
                movedUp: row.movedUp ?? movedUp)
        } else {
            rows.append(
                InjuryReportRow(key: slot.key, spot: slot.label, listed: listed, movedUp: movedUp))
        }
    }
    return rows
}

/// "2 out · 1 Q", counting injured reserve as out.
func injurySummary(_ rows: [InjuryReportRow]) -> String {
    let marks = rows.compactMap { $0.listed.fieldDesignation }
    return [
        (marks.filter { $0 == "Out" || $0 == "IR" }.count, "out"),
        (marks.filter { $0 == "D" }.count, "D"),
        (marks.filter { $0 == "Q" }.count, "Q"),
    ]
    .filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " · ")
}
