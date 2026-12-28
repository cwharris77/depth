import Foundation

// The wire shape of `v1/teams/{team_id}/stats/{season}.json`. Every field is optional and
// the numeric maps reuse `StatLineDTO`, so a file from a newer pipeline (an added metric,
// a section this build doesn't know) still decodes and a missing value stays nil.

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

/// The precomputed `league_ranks` block: one rank per metric in snake_case, the metric
/// keys that tie another team, and the ranked-team count per offensive-line metric.
/// Every rank is optional and unknown keys are ignored so a newer pipeline still decodes.
struct TeamLeagueRanksDTO: Decodable, Equatable {
    let winPercent: Int?
    let pointsFor: Int?
    let pointsAgainst: Int?
    let pointDifferential: Int?
    let passingYards: Int?
    let rushingYards: Int?
    let turnoverMargin: Int?
    let offensiveEPAPerPlay: Int?
    let sackRate: Int?
    let passingEPA: Int?
    let rushingEPA: Int?
    let passingInterceptions: Int?
    let fumblesLost: Int?
    let defensiveSacks: Int?
    let quarterbackHitsPerGame: Int?
    let defensiveTakeaways: Int?
    let defensiveInterceptions: Int?
    let fieldGoalPercentage: Int?
    let netPuntYardsPerAttempt: Int?
    let puntReturnYardsPerAttempt: Int?
    let kickoffReturnYardsPerAttempt: Int?
    let adjustedLineYards: Int?
    let stuffedRate: Int?
    let powerSuccessRate: Int?
    let secondLevelYardsPerRush: Int?
    let openFieldYardsPerRush: Int?
    let lineSackRate: Int?
    let pressureRate: Int?
    let avgTimeToThrow: Int?
    let avgPassRushers: Int?
    let tied: [String]?
    let lineRankPopulation: [String: LossyDTO<Int>]?

    enum CodingKeys: String, CodingKey {
        case tied
        case winPercent = "win_percent"
        case pointsFor = "points_for"
        case pointsAgainst = "points_against"
        case pointDifferential = "point_differential"
        case passingYards = "passing_yards"
        case rushingYards = "rushing_yards"
        case turnoverMargin = "turnover_margin"
        case offensiveEPAPerPlay = "offensive_epa_per_play"
        case sackRate = "sack_rate"
        case passingEPA = "passing_epa"
        case rushingEPA = "rushing_epa"
        case passingInterceptions = "passing_interceptions"
        case fumblesLost = "fumbles_lost"
        case defensiveSacks = "defensive_sacks"
        case quarterbackHitsPerGame = "quarterback_hits_per_game"
        case defensiveTakeaways = "defensive_takeaways"
        case defensiveInterceptions = "defensive_interceptions"
        case fieldGoalPercentage = "field_goal_percentage"
        case netPuntYardsPerAttempt = "net_punt_yards_per_attempt"
        case puntReturnYardsPerAttempt = "punt_return_yards_per_attempt"
        case kickoffReturnYardsPerAttempt = "kickoff_return_yards_per_attempt"
        case adjustedLineYards = "adjusted_line_yards"
        case stuffedRate = "stuffed_rate"
        case powerSuccessRate = "power_success_rate"
        case secondLevelYardsPerRush = "second_level_yards_per_rush"
        case openFieldYardsPerRush = "open_field_yards_per_rush"
        case lineSackRate = "line_sack_rate"
        case pressureRate = "pressure_rate"
        case avgTimeToThrow = "avg_time_to_throw"
        case avgPassRushers = "avg_pass_rushers"
        case lineRankPopulation = "line_rank_population"
    }
}

/// One team-season's slim stat file. Either block may be absent; the publisher omits the
/// key rather than writing null. `league_ranks` is wrapped so a block this build cannot
/// read degrades to no ranks instead of failing the whole file.
struct TeamSeasonStatsFileDTO: Decodable, Equatable {
    let season: Int
    let derived: TeamDerivedDTO?
    let leagueRanks: LossyDTO<TeamLeagueRanksDTO>?

    enum CodingKeys: String, CodingKey {
        case season, derived
        case leagueRanks = "league_ranks"
    }
}
