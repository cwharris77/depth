import Foundation

/// One lineup change placed on the field: the formation to draw, the spot to light, and the
/// player who left it.
struct FeedLineup: Equatable, Sendable {
    let unit: Unit
    let formation: TeamFormation?
    let slotKey: String
    let incomingName: String
    let outgoingLabel: String?

    /// Nil when the new starter is off the roster or no formation has his spot; the change is
    /// then told in words alone.
    static func make(event: TeamEvent, snapshot: TeamSnapshot) -> FeedLineup? {
        guard event.isLineupChange, let playerId = event.playerId,
            let position = event.payload.position.flatMap(Position.init(chartKey:))
        else { return nil }
        let roster = Roster(
            players: snapshot.players, specialTeams: snapshot.specialTeams,
            depthChart: snapshot.depthChart)
        // He may have moved since; a spot he holds elsewhere is not this change.
        guard getPlayers(in: roster, at: position).contains(where: { $0.id == playerId }) else {
            return nil
        }
        let unit = position.unit
        let ranked = snapshot.formations.filter { $0.unit == unit }.sorted { $0.rank < $1.rank }
        let candidates: [TeamFormation?] = ranked.isEmpty || unit == .special ? [nil] : ranked
        for formation in candidates {
            let real = formation.flatMap { formationSlots(for: unit, formation: $0) }
            let slots = resolveUnit(roster: roster, unit: unit, realFormation: real)
            guard let slot = slots.first(where: { $0.player?.id == playerId }),
                let player = slot.player
            else { continue }
            return FeedLineup(
                unit: unit, formation: formation, slotKey: slot.key,
                incomingName: formatLastName(player.name).uppercased(),
                outgoingLabel: outgoingLabel(event))
        }
        return nil
    }

    private static func outgoingLabel(_ event: TeamEvent) -> String? {
        if event.type == "starter_change" {
            return event.payload.previousPlayerName.map { formatLastName($0).uppercased() }
        }
        guard event.payload.direction == "out", let name = event.payload.playerName else {
            return nil
        }
        let isReserve = event.payload.designation?.lowercased().contains("injured reserve") == true
        return "\(formatLastName(name).uppercased()), \(isReserve ? "IR" : "OUT")"
    }
}
