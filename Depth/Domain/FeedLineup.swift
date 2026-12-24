import Foundation

/// One event's player placed on the field: the formation to draw, the spot to light, and for a
/// lineup change the player who left it.
struct FeedLineup: Equatable, Sendable {
    let unit: Unit
    let formation: TeamFormation?
    let slotKey: String
    let incomingName: String
    let outgoingLabel: String?

    /// Nil when he is off the roster or no formation has his spot; the change is
    /// then told in words alone.
    static func make(event: TeamEvent, snapshot: TeamSnapshot) -> FeedLineup? {
        guard let playerId = event.playerId,
            // Other news doesn't always say where he plays.
            let position = event.isLineupChange
                ? event.payload.position.flatMap(Position.init(chartKey:))
                : snapshot.players.first(where: { $0.id == playerId })?.position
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

    /// Where the field draws a player: the first of `units` that seats him, in the formation the
    /// reader has picked when he is in it.
    static func seat(
        of playerId: String, in units: [Unit], snapshot: TeamSnapshot,
        preferring picked: [Unit: TeamFormation] = [:]
    ) -> (unit: Unit, formation: TeamFormation?)? {
        let roster = Roster(
            players: snapshot.players, specialTeams: snapshot.specialTeams,
            depthChart: snapshot.depthChart)
        for unit in units {
            let ranked = snapshot.formations.filter { $0.unit == unit }.sorted { $0.rank < $1.rank }
            let preferred = picked[unit].flatMap { ranked.contains($0) ? $0 : nil }
            let candidates: [TeamFormation?] =
                ranked.isEmpty || unit == .special ? [nil] : (preferred.map { [$0] } ?? []) + ranked
            for formation in candidates {
                let real = formation.flatMap { formationSlots(for: unit, formation: $0) }
                let slots = resolveUnit(roster: roster, unit: unit, realFormation: real)
                if slots.contains(where: { $0.player?.id == playerId }) { return (unit, formation) }
            }
        }
        return nil
    }

    static func outgoingLabel(_ event: TeamEvent) -> String? {
        if event.type == "starter_change" {
            return event.payload.previousPlayerName.map { formatLastName($0).uppercased() }
        }
        guard event.type == "starter_availability", event.payload.direction == "out",
            let name = event.payload.playerName
        else {
            return nil
        }
        let isReserve = event.payload.designation?.lowercased().contains("injured reserve") == true
        return "\(formatLastName(name).uppercased()), \(isReserve ? "IR" : "OUT")"
    }
}
