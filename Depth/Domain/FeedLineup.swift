import Foundation

/// One event's player placed on the field: the formation to draw, the spot to light, and for a
/// lineup change the player who left it.
struct FeedLineup: Equatable, Sendable {
    let unit: Unit
    let formation: TeamFormation?
    let slotKey: String
    let incomingName: String
    let outgoingLabel: String?
    /// He doesn't start, so he stands behind the player at `slotKey`, and `outgoingLabel` is him.
    var isBench = false
    var benchNumber: Int?
    var hasLeft = false

    /// An older event can refer to a different pairing than today's formation.
    static func matches(_ event: TeamEvent, slot: RenderSlot) -> Bool {
        guard event.type == "starter_availability" else { return true }
        if event.payload.direction == "out" {
            guard let replaced = slot.replaced, replaced.id == event.payload.starterId else {
                return false
            }
            return replaced.position == event.payload.position.flatMap(Position.init(chartKey:))
        }
        return event.payload.direction == "back" && slot.replaced == nil
            && slot.player?.position == event.payload.position.flatMap(Position.init(chartKey:))
            && slot.player?.fieldDesignation != "Out" && slot.player?.fieldDesignation != "IR"
    }

    /// Nil when no formation has his spot, which leaves the team's lineup as it is.
    static func make(event: TeamEvent, snapshot: TeamSnapshot, showsAvailability: Bool = false)
        -> FeedLineup?
    {
        starting(event: event, snapshot: snapshot, showsAvailability: showsAvailability)
            ?? (event.isLineupChange
                ? nil
                : bench(event: event, snapshot: snapshot, showsAvailability: showsAvailability))
    }

    private static func starting(event: TeamEvent, snapshot: TeamSnapshot, showsAvailability: Bool)
        -> FeedLineup?
    {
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
        guard
            !event.isLineupChange
                || getPlayers(in: roster, at: position).contains(where: { $0.id == playerId })
        else { return nil }
        let unit = position.unit
        let ranked = snapshot.formations.filter { $0.unit == unit }.sorted { $0.rank < $1.rank }
        let candidates: [TeamFormation?] = ranked.isEmpty || unit == .special ? [nil] : ranked
        for formation in candidates {
            let slots = snapshot.fieldSlots(
                unit: unit, formation: formation, showsAvailability: showsAvailability)
            guard let slot = slots.first(where: { $0.player?.id == playerId }),
                let player = slot.player,
                !showsAvailability || matches(event, slot: slot)
            else { continue }
            return FeedLineup(
                unit: unit, formation: formation, slotKey: slot.key,
                incomingName: formatLastName(player.name).uppercased(),
                outgoingLabel: outgoingLabel(event))
        }
        return nil
    }

    /// A player who doesn't start, or has left, beside whoever has the spot he plays.
    private static func bench(event: TeamEvent, snapshot: TeamSnapshot, showsAvailability: Bool)
        -> FeedLineup?
    {
        let player = event.isDeparture ? nil : snapshot.players.first { $0.id == event.playerId }
        guard let name = event.payload.playerName ?? player?.name, !name.isEmpty else { return nil }
        let spots =
            player.map { Position.spots(for: $0.position.rawValue) }
            ?? event.payload.position.map(Position.spots) ?? []
        guard let unit = spots.first?.unit else { return nil }
        let formation =
            unit == .special
            ? nil : snapshot.formations.filter { $0.unit == unit }.min { $0.rank < $1.rank }
        let slots = snapshot.fieldSlots(
            unit: unit, formation: formation, showsAvailability: showsAvailability)
        for spot in spots {
            guard let slot = slots.first(where: { $0.player?.position == spot }) else { continue }
            let left = event.type == "cut" ? ", CUT" : event.isDeparture ? ", TRADED" : ""
            return FeedLineup(
                unit: unit, formation: formation, slotKey: slot.key, incomingName: "",
                outgoingLabel: formatLastName(name).uppercased() + left, isBench: true,
                benchNumber: player?.number, hasLeft: event.isDeparture)
        }
        return nil
    }

    /// Where the field draws a player: the first of `units` that seats him, in the formation the
    /// reader has picked when he is in it.
    static func seat(
        of playerId: String, in units: [Unit], snapshot: TeamSnapshot,
        preferring picked: [Unit: TeamFormation] = [:], showsAvailability: Bool = false,
        event: TeamEvent? = nil
    ) -> (unit: Unit, formation: TeamFormation?)? {
        for unit in units {
            let ranked = snapshot.formations.filter { $0.unit == unit }.sorted { $0.rank < $1.rank }
            let preferred = picked[unit].flatMap { ranked.contains($0) ? $0 : nil }
            let candidates: [TeamFormation?] =
                ranked.isEmpty || unit == .special ? [nil] : (preferred.map { [$0] } ?? []) + ranked
            for formation in candidates {
                let slots = snapshot.fieldSlots(
                    unit: unit, formation: formation, showsAvailability: showsAvailability)
                if slots.contains(where: { slot in
                    guard slot.player?.id == playerId else { return false }
                    guard showsAvailability, let event else { return true }
                    return matches(event, slot: slot)
                }) {
                    return (unit, formation)
                }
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
