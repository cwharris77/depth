import Foundation

/// One league-wide postseason, shaped as the NFL bracket: four rounds, every conference
/// slot present whether or not the game has been played. Unfilled slots stay `nil`
/// (TBD) rather than being omitted, so the grid never reflows as rounds resolve.
struct PostseasonBracket: Equatable, Sendable {
    let season: Int
    let rounds: [PostseasonBracketRound]
    /// Teams that skipped the Wild Card round, by conference then seed.
    let byes: [BracketTeam]

    /// True when no slot has a team yet — the clean no-data state.
    var isEmpty: Bool {
        rounds.allSatisfy { round in
            round.matchups.allSatisfy { $0.home == nil && $0.away == nil }
        }
    }
}

struct PostseasonBracketRound: Equatable, Sendable, Identifiable {
    let kind: PostseasonRoundKind
    /// AFC slots first, then NFC; the Super Bowl is a single neutral slot.
    let matchups: [BracketMatchup]

    var id: PostseasonRoundKind { kind }
}

struct BracketTeam: Equatable, Sendable {
    let team: Team
    /// The team's conference seed when it is a real playoff seed for the season.
    let seed: Int?
}

struct BracketMatchup: Equatable, Sendable, Identifiable {
    let id: String
    /// The underlying game's id; nil for an unfilled (TBD) slot.
    let gameId: String?
    /// nil for the Super Bowl, which is not played inside a conference.
    let conference: String?
    var home: BracketTeam?
    var away: BracketTeam?
    let homeScore: Int?
    let awayScore: Int?
    let date: String?
    /// Eastern "HH:mm"; nil until the league sets it.
    var kickoffTime: String? = nil
    let isNeutralSite: Bool

    /// The winning team's id once the game has a decisive score.
    var winnerId: String? {
        guard let home, let away, let homeScore, let awayScore, homeScore != awayScore else {
            return nil
        }
        return homeScore > awayScore ? home.team.id : away.team.id
    }
}

extension BracketMatchup {
    var winner: BracketTeam? {
        guard let winnerId else { return nil }
        return home?.team.id == winnerId ? home : away
    }

    func includes(_ teamId: String?) -> Bool {
        guard let teamId else { return false }
        return home?.team.id == teamId || away?.team.id == teamId
    }
}
