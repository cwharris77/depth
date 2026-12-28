import Foundation

// The `TeamStatsRanks` contract: one team's league position (1 = best) per metric, per
// season, as precomputed by the stat-file publisher and read from the slim per-season
// files.
//
// A rank is absent whenever the team's own source value is missing, so the Stats page
// renders the value with no rank caption rather than implying a last-place finish.
//
// Why the Stats page needs this at all: a Compare table answers "which of these two is
// bigger"; a single-team page answers "where does this team sit in the league". The
// league rank is what replaces Compare's second team column, so every metric the Stats
// page renders needs one.

struct TeamStatsRanks: Equatable, Codable, Sendable {
    var winPercent: Int?
    var pointsFor: Int?
    var pointsAgainst: Int?
    var pointDifferential: Int?
    var passingYards: Int?
    var rushingYards: Int?
    // Team-level (rendered in the record breakdown, beside DIFF)
    var turnoverMargin: Int?
    // Offense
    var offensiveEPAPerPlay: Int?
    var sackRate: Int?
    var passingEPA: Int?
    var rushingEPA: Int?
    var passingInterceptions: Int?
    var fumblesLost: Int?
    // Defense
    var defensiveSacks: Int?
    var quarterbackHitsPerGame: Int?
    var defensiveTakeaways: Int?
    var defensiveInterceptions: Int?
    // Special teams
    var fieldGoalPercentage: Int?
    var netPuntYardsPerAttempt: Int?
    var puntReturnYardsPerAttempt: Int?
    var kickoffReturnYardsPerAttempt: Int?
    // Offensive line (team_line_stats; nflverse pbp, pressure via FTN charting). ALY and
    // the level-yard rates rank higher-first; stuffed/sack/pressure rates rank ascending
    // (fewer is better).
    var adjustedLineYards: Int?
    var stuffedRate: Int?
    var powerSuccessRate: Int?
    var secondLevelYardsPerRush: Int?
    var openFieldYardsPerRush: Int?
    var lineSackRate: Int?
    var pressureRate: Int?
    var avgTimeToThrow: Int?
    var avgPassRushers: Int?
    /// Per-metric populations after the line-stat coverage/null filters. This prevents a
    /// qualified subset from being presented as a rank across all 32 NFL teams.
    var lineRankPopulation: [String: Int] = [:]
    /// Property names of the metrics whose value this team shares with at least one other
    /// team, so the caption can say "T-1st" instead of claiming the rank outright.
    var tiedMetrics: Set<String> = []
}

extension TeamStatsRanks {
    enum CodingKeys: String, CodingKey {
        case winPercent, pointsFor, pointsAgainst, pointDifferential, passingYards, rushingYards
        case turnoverMargin, offensiveEPAPerPlay, sackRate, passingEPA, rushingEPA
        case passingInterceptions, fumblesLost, defensiveSacks, quarterbackHitsPerGame
        case defensiveTakeaways, defensiveInterceptions, fieldGoalPercentage
        case netPuntYardsPerAttempt, puntReturnYardsPerAttempt, kickoffReturnYardsPerAttempt
        case adjustedLineYards, stuffedRate, powerSuccessRate, secondLevelYardsPerRush
        case openFieldYardsPerRush, lineSackRate, pressureRate, avgTimeToThrow, avgPassRushers
        case lineRankPopulation, tiedMetrics
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        winPercent = try container.decodeIfPresent(Int.self, forKey: .winPercent)
        pointsFor = try container.decodeIfPresent(Int.self, forKey: .pointsFor)
        pointsAgainst = try container.decodeIfPresent(Int.self, forKey: .pointsAgainst)
        pointDifferential = try container.decodeIfPresent(Int.self, forKey: .pointDifferential)
        passingYards = try container.decodeIfPresent(Int.self, forKey: .passingYards)
        rushingYards = try container.decodeIfPresent(Int.self, forKey: .rushingYards)
        turnoverMargin = try container.decodeIfPresent(Int.self, forKey: .turnoverMargin)
        offensiveEPAPerPlay = try container.decodeIfPresent(Int.self, forKey: .offensiveEPAPerPlay)
        sackRate = try container.decodeIfPresent(Int.self, forKey: .sackRate)
        passingEPA = try container.decodeIfPresent(Int.self, forKey: .passingEPA)
        rushingEPA = try container.decodeIfPresent(Int.self, forKey: .rushingEPA)
        passingInterceptions = try container.decodeIfPresent(
            Int.self, forKey: .passingInterceptions)
        fumblesLost = try container.decodeIfPresent(Int.self, forKey: .fumblesLost)
        defensiveSacks = try container.decodeIfPresent(Int.self, forKey: .defensiveSacks)
        quarterbackHitsPerGame = try container.decodeIfPresent(
            Int.self, forKey: .quarterbackHitsPerGame)
        defensiveTakeaways = try container.decodeIfPresent(Int.self, forKey: .defensiveTakeaways)
        defensiveInterceptions = try container.decodeIfPresent(
            Int.self, forKey: .defensiveInterceptions)
        fieldGoalPercentage = try container.decodeIfPresent(Int.self, forKey: .fieldGoalPercentage)
        netPuntYardsPerAttempt = try container.decodeIfPresent(
            Int.self, forKey: .netPuntYardsPerAttempt)
        puntReturnYardsPerAttempt = try container.decodeIfPresent(
            Int.self, forKey: .puntReturnYardsPerAttempt)
        kickoffReturnYardsPerAttempt = try container.decodeIfPresent(
            Int.self, forKey: .kickoffReturnYardsPerAttempt)
        adjustedLineYards = try container.decodeIfPresent(Int.self, forKey: .adjustedLineYards)
        stuffedRate = try container.decodeIfPresent(Int.self, forKey: .stuffedRate)
        powerSuccessRate = try container.decodeIfPresent(Int.self, forKey: .powerSuccessRate)
        secondLevelYardsPerRush = try container.decodeIfPresent(
            Int.self, forKey: .secondLevelYardsPerRush)
        openFieldYardsPerRush = try container.decodeIfPresent(
            Int.self, forKey: .openFieldYardsPerRush)
        lineSackRate = try container.decodeIfPresent(Int.self, forKey: .lineSackRate)
        pressureRate = try container.decodeIfPresent(Int.self, forKey: .pressureRate)
        avgTimeToThrow = try container.decodeIfPresent(Int.self, forKey: .avgTimeToThrow)
        avgPassRushers = try container.decodeIfPresent(Int.self, forKey: .avgPassRushers)
        lineRankPopulation =
            try container.decodeIfPresent([String: Int].self, forKey: .lineRankPopulation) ?? [:]
        tiedMetrics =
            try container.decodeIfPresent(Set<String>.self, forKey: .tiedMetrics) ?? []
    }
}
