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
