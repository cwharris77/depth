import Foundation

/// A player's draft origin, one `draft_picks` row. Everything but the season can be absent
/// in the source data.
struct DraftPick: Equatable, Sendable {
    let playerId: String
    let season: Int
    let round: Int?
    let pick: Int?
    let teamAbbrev: String?
    let college: String?
}

/// The profile's one draft line, as shown and as read by VoiceOver.
struct PlayerDraftLine: Equatable, Sendable {
    let text: String
    let spoken: String

    static let undrafted = PlayerDraftLine(text: "Undrafted", spoken: "Undrafted")

    init(text: String, spoken: String) {
        self.text = text
        self.spoken = spoken
    }

    init(_ draft: DraftPick) {
        let slot = [draft.round.map { "R\($0)" }, draft.pick.map { "P\($0)" }].compactMap { $0 }
        let lead = (["Drafted"] + slot).joined(separator: " ")
        let team = draft.teamAbbrev.map { " (\($0))" } ?? ""
        text = "\(lead) · \(draft.season)\(team)"
        spoken = [
            "Drafted in \(draft.season)",
            draft.round.map { "round \($0)" },
            draft.pick.map { "pick \($0)" },
            draft.teamAbbrev.map { "by \($0)" },
        ].compactMap { $0 }.joined(separator: ", ")
    }

    /// The line for a completed lookup. A player with no pick reads "Undrafted" only once
    /// they have a season of experience; with none, or unknown, there is no line.
    static func resolve(_ draft: DraftPick?, experience: Int?) -> PlayerDraftLine? {
        if let draft { return PlayerDraftLine(draft) }
        guard let experience, experience > 0 else { return nil }
        return .undrafted
    }
}
