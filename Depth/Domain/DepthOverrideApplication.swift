import Foundation

// Native equivalent of the web overlay projection: persisted ids come first, unknown ids
// are ignored, roster additions retain default order, and visible depth labels are reranked.
func applyingDepthOverrides(
    to snapshot: TeamSnapshot,
    orders: [Position: [String]]
) -> TeamSnapshot {
    guard !orders.isEmpty else { return snapshot }
    var playersById = Dictionary(uniqueKeysWithValues: snapshot.players.map { ($0.id, $0) })

    // The position's pool comes from its seats, not from filtering players by their single
    // canonical position. A player can occupy multiple seats, so filtering
    // found only the one athlete canonically tagged RT, so reordering RT moved the wrong
    // list and the profile's ladder read "No backups available" behind him.
    let sourceRoster = Roster(
        players: snapshot.players, specialTeams: snapshot.specialTeams,
        depthChart: snapshot.depthChart
    )
    var seats = seatsOf(sourceRoster)
    var specialists: [Position: String] = [:]

    for (position, playerIds) in orders {
        let group = getPlayers(in: sourceRoster, at: position)
        guard !group.isEmpty else { continue }
        var remaining = Dictionary(uniqueKeysWithValues: group.map { ($0.id, $0) })
        var ordered: [Player] = []
        for playerId in playerIds {
            if let player = remaining.removeValue(forKey: playerId) {
                ordered.append(player)
            }
        }
        ordered.append(contentsOf: remaining.values.sorted(by: byDepthOrder))

        if [.k, .p, .ls].contains(position) { specialists[position] = ordered.first?.id }
        let reranked = rerankedPlayers(ordered)
        // Move this position's seats, which is what the field actually renders from. A
        // cross-listed athlete's other seats are untouched: reordering RT must not
        // reshuffle LT.
        var rankByPlayerId: [String: Int] = [:]
        for player in reranked { rankByPlayerId[player.id] = player.depthRank }
        seats = seats.map { seat in
            guard seat.position == position, let rank = rankByPlayerId[seat.playerId] else {
                return seat
            }
            return DepthSeat(position: position, depthRank: rank, playerId: seat.playerId)
        }

        // Identity rows still carry the reranked status/order for the player card. For an
        // athlete holding seats at two overridden positions the last one wins here; the
        // seat above is what decides where he lines up, so the field stays correct either
        // way.
        for player in reranked {
            playersById[player.id] = player
        }
    }

    return TeamSnapshot(
        team: snapshot.team,
        players: snapshot.players.compactMap { playersById[$0.id] },
        specialTeams: snapshot.specialTeams.map { slot in
            guard let position = Position(rawValue: slot.label), let id = specialists[position]
            else {
                return slot
            }
            return SpecialSlot(id: slot.id, playerId: id, x: slot.x, y: slot.y, label: slot.label)
        },
        uniforms: snapshot.uniforms,
        formations: snapshot.formations,
        // Carried through explicitly: rebuilding a TeamSnapshot without this silently drops
        // every seat, so any saved custom order reverted the whole field to seating players
        // by their canonical position and lose the saved custom order.
        depthChart: snapshot.depthChart == nil ? nil : seats
    )
}

// Literal port of web's statusForRank + rank-capping loop (backend/lib/utils/depth-chart/
// depth-overrides.ts's applyTeamOverride): reorder assignments preserve rookie/injured,
// flip everything else to starter at rank 1 / backup at rank 2+, and cap depthRank at 3.
// Mirrors the whole-player rebuild web does — `Player` is value-typed, so changing rank
// means reconstructing with every field carried through (a partial rebuild silently drops
// college/bio/vitals/status).
func rerankedPlayers(_ players: [Player]) -> [Player] {
    players.enumerated().map { index, player in
        Player(
            id: player.id,
            name: player.name,
            position: player.position,
            depthRank: min(index + 1, 3),
            number: player.number,
            order: index,
            status: statusForRank(player.status, rank: index + 1),
            age: player.age,
            college: player.college,
            experience: player.experience,
            height: player.height,
            weight: player.weight,
            bio: player.bio,
            photoUrl: player.photoUrl,
            injuryDesignation: player.injuryDesignation
        )
    }
}

private func statusForRank(_ previous: PlayerStatus, rank: Int) -> PlayerStatus {
    if previous == .injured || previous == .rookie { return previous }
    return rank == 1 ? .starter : .backup
}
