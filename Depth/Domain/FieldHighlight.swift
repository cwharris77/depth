import Foundation

/// The player an event is about, marked on his team's depth chart, with a few words on why.
struct FieldHighlight: Equatable, Sendable {
    let playerId: String
    let label: String
    /// Who left his spot and why, "BELL, OUT". Nil when nobody did.
    let outgoingLabel: String?

    init?(_ event: TeamEvent) {
        guard let playerId = event.playerId else { return nil }
        self.playerId = playerId
        label = Self.label(event)
        outgoingLabel = FeedLineup.outgoingLabel(event)
    }

    private static func label(_ event: TeamEvent) -> String {
        let payload = event.payload
        switch event.type {
        case "starter_change": return "New starter"
        case "starter_availability":
            return payload.direction == "back" ? "Back in the lineup" : "Filling in"
        case "depth_change": return "Depth change"
        case "injury_change":
            guard let designation = payload.designation else { return "Injury update" }
            return designation.isEmpty ? "Off the injury report" : designation
        case "trade": return payload.direction == "out" ? "Traded away" : "Traded here"
        case "signing": return "Just signed"
        case "cut": return "Cut"
        case "record_chase": return "Record chase"
        case "historic_week", "good_week":
            return payload.week.map { "Big game, Week \($0)" } ?? "Big game"
        default: return "In the news"
        }
    }
}
