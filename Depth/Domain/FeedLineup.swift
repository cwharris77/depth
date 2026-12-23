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
    /// then told as a headline.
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

/// The words under a lineup change.
struct FeedLineupCopy: Equatable, Sendable {
    let headline: String
    let reason: String?

    /// `incoming` is the new starter's name as the roster has it.
    init(event: TeamEvent, incoming: String?) {
        let position = event.payload.position.flatMap(Position.init(chartKey:))
        let name =
            incoming
            ?? (event.payload.direction == "out"
                ? event.payload.replacementName : event.payload.playerName)
        guard let name, let position else {
            headline = event.headline
            reason = event.detail
            return
        }
        let spot = position.fullName.lowercased()
        if event.type == "starter_availability", event.payload.direction == "back" {
            headline = "\(name) is back at \(spot)"
            reason = event.payload.replacementName.map { "\($0) had been filling in." }
        } else if event.type == "starter_availability" {
            headline = "\(name) steps in at \(spot)"
            reason = event.detail
        } else {
            headline = "\(name) steps in at \(spot)"
            reason = event.payload.previousPlayerName.map { "\($0) had been the starter." }
        }
    }
}
