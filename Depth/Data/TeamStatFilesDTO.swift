import Foundation

// The wire shape of `v1/teams/{team_id}/seasons.json`. Every field is optional and the numeric
// maps reuse `StatLineDTO`, so a file from a newer pipeline (an added metric, a section this
// build doesn't know) still decodes and a missing value stays nil.

struct TeamGameDTO: Decodable, Equatable {
    let week: Int
    let seasonType: String?
    let gameId: String?
    let opponent: String?
    let offense: StatLineDTO?
    let allowed: StatLineDTO?

    enum CodingKeys: String, CodingKey {
        case week, opponent, offense, allowed
        case seasonType = "season_type"
        case gameId = "game_id"
    }
}

struct TeamWindowDTO: Decodable, Equatable {
    let games: Int?
    let throughWeek: Int?
    let allowedPerGame: StatLineDTO?
    let rankedTeams: Int?
    let ranks: StatLineDTO?

    enum CodingKeys: String, CodingKey {
        case games, ranks
        case throughWeek = "through_week"
        case allowedPerGame = "allowed_per_game"
        case rankedTeams = "ranked_teams"
    }
}

/// A value this build may not be able to read: a wrong shape decodes as nil instead of
/// failing the whole file.
struct LossyDTO<Value: Decodable & Equatable>: Decodable, Equatable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// A signal comparison entry, which is a name or a number depending on its key.
enum SignalScalarDTO: Decodable, Equatable {
    case text(String)
    case number(Double)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else {
            self = .text(try container.decode(String.self))
        }
    }
}

struct TeamGameResultDTO: Decodable, Equatable {
    let week: Int
    let pointsFor: Int
    let pointsAgainst: Int
    enum CodingKeys: String, CodingKey {
        case week
        case pointsFor = "points_for"
        case pointsAgainst = "points_against"
    }
}

struct TeamFactorPlayerDTO: Decodable, Equatable {
    let espnId: String
    let name: String
    enum CodingKeys: String, CodingKey {
        case name
        case espnId = "espn_id"
    }
}

struct TeamFactorDTO: Decodable, Equatable {
    let kind: String
    let player: TeamFactorPlayerDTO?
    let stat: String?
    let weeks: [Int]?
    let values: [String: LossyDTO<Double>]?
}

struct TeamScoringDTO: Decodable, Equatable {
    let games: Int
    let pointsPerGame: Double
    let pointsRank: Int?
    let pointsAllowedPerGame: Double
    let pointsAllowedRank: Int?
    let rankedTeams: Int?
    let pointsRankTied: Int?
    let pointsAllowedRankTied: Int?
    let turnoverMarginPerGame: Double?
    let turnoverMarginRank: Int?
    let turnoverMarginRankTied: Int?
    let results: LossyDTO<[LossyDTO<TeamGameResultDTO>]>?

    enum CodingKeys: String, CodingKey {
        case games, results
        case pointsRankTied = "points_rank_tied"
        case pointsAllowedRankTied = "points_allowed_rank_tied"
        case turnoverMarginPerGame = "turnover_margin_per_game"
        case turnoverMarginRank = "turnover_margin_rank"
        case turnoverMarginRankTied = "turnover_margin_rank_tied"
        case pointsPerGame = "points_per_game"
        case pointsRank = "points_rank"
        case pointsAllowedPerGame = "points_allowed_per_game"
        case pointsAllowedRank = "points_allowed_rank"
        case rankedTeams = "ranked_teams"
    }
}

struct TeamSignalDTO: Decodable, Equatable {
    let kind: String
    let family: String
    let score: Double
    let games: Int
    let values: [String: LossyDTO<Double>]?
    let comparison: [String: LossyDTO<SignalScalarDTO>]?
    let evidence: [String]?
}

struct TeamDerivedDTO: Decodable, Equatable {
    let games: Int?
    let allowedPerGame: StatLineDTO?
    let rankedTeams: Int?
    let ranks: StatLineDTO?
    let recent: TeamWindowDTO?
    let scoring: LossyDTO<TeamScoringDTO>?
    let signals: LossyDTO<[LossyDTO<TeamSignalDTO>]>?
    let factors: LossyDTO<[LossyDTO<TeamFactorDTO>]>?

    enum CodingKeys: String, CodingKey {
        case games, ranks, recent, scoring, signals, factors
        case allowedPerGame = "allowed_per_game"
        case rankedTeams = "ranked_teams"
    }
}

struct TeamSeasonEntryDTO: Decodable, Equatable {
    let season: Int
    let games: [TeamGameDTO]?
    let derived: TeamDerivedDTO?
}

struct TeamSeasonsFileDTO: Decodable, Equatable {
    let seasons: [TeamSeasonEntryDTO]
}
