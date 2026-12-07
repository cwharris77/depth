import Foundation

// Exact projection rows for the injury read. Statuses decode as strings so a value added
// to the table later can't fail the whole report on an installed build.
struct InjuryReportDTO: Decodable, Sendable {
    let week: Int
    let playerId: String
    let reportStatus: String?
    let practiceStatus: String?
    let primaryInjury: String?
    let secondaryInjury: String?
    let sourceUpdatedAt: String

    enum CodingKeys: String, CodingKey {
        case week
        case playerId = "player_id"
        case reportStatus = "report_status"
        case practiceStatus = "practice_status"
        case primaryInjury = "primary_injury"
        case secondaryInjury = "secondary_injury"
        case sourceUpdatedAt = "source_updated_at"
    }
}

/// The team's schedule rows, only as far as freshness needs them.
struct InjuryScheduleGameDTO: Decodable, Sendable {
    let week: Int
    let gameType: String
    let gameday: String?
    let homeScore: Int?

    enum CodingKeys: String, CodingKey {
        case week
        case gameType = "game_type"
        case gameday
        case homeScore = "home_score"
    }
}
