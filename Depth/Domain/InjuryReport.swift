import Foundation

// A team's latest published injury report, from nflverse (CC BY 4.0): wherever this is
// shown, `attribution` is shown with it. A status the report doesn't state stays nil.
struct InjuryReport: Equatable, Codable, Sendable {
    static let attribution = "nflverse"

    let teamId: String
    let freshness: InjuryReportFreshness
    let season: Int?
    let week: Int?
    /// When the source file was published; the feed has no per-player report date.
    let sourceUpdatedAt: String?
    let players: [PlayerInjuryReport]

    static func unavailable(teamId: String) -> InjuryReport {
        InjuryReport(
            teamId: teamId, freshness: .unavailable, season: nil, week: nil,
            sourceUpdatedAt: nil, players: [])
    }
}

enum InjuryReportFreshness: String, Codable, Sendable {
    case current
    /// A report exists but has fallen behind the schedule; show it with its date.
    case stale
    case unavailable
}

struct PlayerInjuryReport: Equatable, Codable, Sendable {
    let playerId: String
    let reportStatus: InjuryReportStatus?
    let practiceStatus: InjuryPracticeStatus?
    let primaryInjury: String?
    let secondaryInjury: String?
}

enum InjuryReportStatus: String, Codable, Sendable {
    case out, doubtful, questionable
}

enum InjuryPracticeStatus: String, Codable, Sendable {
    case didNotParticipate = "did_not_participate"
    case limited, full
}
