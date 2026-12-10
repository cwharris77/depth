import Foundation

// Measured differences between a team's season and its previous one, as its stat file carries
// them. Numbers only; which ones are large enough to show is decided where they are worded.

struct TeamFactorPlayer: Equatable, Sendable, Codable {
    let espnId: String
    let name: String

    /// The ESPN athlete id to open, or nil for a player the stat files carry under a source
    /// id (`gsis:…`) because no ESPN id matched.
    var linkId: String? {
        !espnId.isEmpty && espnId.allSatisfy(\.isASCII) && espnId.allSatisfy(\.isNumber)
            ? espnId : nil
    }
}

enum TeamSeasonFactor: Equatable, Sendable, Codable {
    case quarterbackStarts(QuarterbackStarts)
    case priorStarter(player: TeamFactorPlayer, priorStarts: Int)
    case starterChange(StarterChange)
    case absentLeader(player: TeamFactorPlayer, stat: LeaderStat, priorValue: Double)

    struct QuarterbackStarts: Equatable, Sendable, Codable {
        let player: TeamFactorPlayer
        let weeks: [Int]
        let wins: Int, losses: Int, ties: Int
        let opponentWins: Int, opponentLosses: Int, opponentTies: Int
        var starts: Int { weeks.count }
    }
    struct StarterChange: Equatable, Sendable, Codable {
        let player: TeamFactorPlayer
        let attempts: Int, interceptions: Int, touchdowns: Int, rating: Double
        let priorAttempts: Int, priorInterceptions: Int, priorTouchdowns: Int, priorRating: Double
    }
    enum LeaderStat: String, Equatable, Sendable, Codable {
        case rushingYards = "rushing_yards"
        case receivingYards = "receiving_yards"
        case sacks = "def_sacks"
    }
}
