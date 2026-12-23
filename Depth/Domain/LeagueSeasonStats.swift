import Foundation

/// A team stat every team has a value for. The raw value is the stat's row id on the Stats
/// pages, so a row can look up its league-wide values.
enum LeagueStat: String, CaseIterable, Sendable {
    case pointsFor = "points-for"
    case pointsAgainst = "points-against"
    case pointDifferential = "diff"
    case turnoverMargin = "to-margin"
    case passingYards = "pass-yds"
    case passingTouchdowns = "pass-tds"
    case completionRate = "completion-rate"
    case yardsPerThrow = "yards-per-throw"
    case passingFirstDowns = "pass-first-downs"
    case passingPlaysOf20 = "pass-20"
    case passingEPA = "pass-epa"
    case rushingYards = "rush-yds"
    case rushingTouchdowns = "rush-tds"
    case yardsPerCarry = "yards-per-carry"
    case rushingFirstDowns = "rush-first-downs"
    case rushingEPA = "rush-epa"
    case epaPerPlay = "epa-per-play"
    case sackRate = "sack-rate"
    case interceptionsThrown = "ints-thrown"
    case fumblesLost = "fumbles-lost"
    case sacks
    case quarterbackHitsPerGame = "qb-hits-per-game"
    case takeaways
    case interceptions
    case fieldGoalPercentage = "field-goal-pct"
    case netPuntAverage = "net-punt-per-att"
    case puntReturnAverage = "punt-ret-avg"
    case kickReturnAverage = "kick-ret-avg"
    case adjustedLineYards = "adj-line-yards"
    case stuffedRate = "stuffed-rate"
    case powerSuccess = "power-success"
    case secondLevelPerRush = "second-level-per-rush"
    case openFieldPerRush = "open-field-per-rush"
    case lineSackRate = "line-sack-rate"
    case pressureRate = "pressure-rate"
    case timeToThrow = "time-to-throw"
    case passRushers = "pass-rushers"

    /// The offense page's two tables, in order.
    static let passing: [LeagueStat] = [
        .passingYards, .passingTouchdowns, .completionRate, .yardsPerThrow, .passingFirstDowns,
        .passingPlaysOf20, .passingEPA,
    ]
    static let rushing: [LeagueStat] = [
        .rushingYards, .rushingTouchdowns, .yardsPerCarry, .rushingFirstDowns, .rushingEPA,
    ]

    /// The row's label inside a Passing or Rushing table.
    var offenseLabel: String {
        switch self {
        case .passingYards, .rushingYards: "Yards"
        case .passingTouchdowns, .rushingTouchdowns: "Touchdowns"
        case .completionRate: "Completion rate"
        case .yardsPerThrow: "Yards a throw"
        case .yardsPerCarry: "Yards a carry"
        case .passingFirstDowns, .rushingFirstDowns: "First downs"
        case .passingPlaysOf20: "Plays of 20+ yards"
        case .passingEPA: "Pass EPA"
        case .rushingEPA: "Rush EPA"
        default: rawValue
        }
    }

    var lowerIsBetter: Bool {
        switch self {
        case .pointsAgainst, .sackRate, .interceptionsThrown, .fumblesLost, .stuffedRate,
            .lineSackRate, .pressureRate, .timeToThrow:
            true
        default: false
        }
    }

    func format(_ value: Double) -> String {
        switch self {
        case .completionRate, .sackRate, .fieldGoalPercentage, .stuffedRate, .powerSuccess,
            .lineSackRate, .pressureRate:
            TeamStatsMetricFormat.percent(value)
        case .passingEPA, .rushingEPA: TeamStatsMetricFormat.signed(1)(value)
        case .epaPerPlay: TeamStatsMetricFormat.signed(2)(value)
        case .pointDifferential, .turnoverMargin: TeamStatsMetricFormat.signed(0)(value)
        case .yardsPerThrow, .yardsPerCarry, .sacks, .quarterbackHitsPerGame, .netPuntAverage,
            .puntReturnAverage, .kickReturnAverage, .passRushers:
            TeamStatsMetricFormat.decimal(1)(value)
        case .adjustedLineYards, .secondLevelPerRush, .openFieldPerRush, .timeToThrow:
            TeamStatsMetricFormat.decimal(2)(value)
        default: TeamStatsMetricFormat.integer(value)
        }
    }
}

/// Every team's value for each stat in one regular season.
struct LeagueSeasonStats: Equatable, Codable, Sendable {
    struct TeamValues: Equatable, Codable, Sendable {
        let teamId: String
        let abbrev: String
        /// Keyed by `LeagueStat.rawValue`. A stat the source has no value for is absent.
        let values: [String: Double]
    }

    let season: Int
    let teams: [TeamValues]

    /// One stat across the league, best team first, and where `teamId` sits in it. Nil when
    /// that team has no value.
    func standing(_ stat: LeagueStat, teamId: String) -> LeagueStatStanding? {
        let entries = teams.compactMap { team in
            team.values[stat.rawValue].map {
                LeagueStatStanding.Entry(teamId: team.teamId, abbrev: team.abbrev, value: $0)
            }
        }.sorted { left, right in
            if left.value != right.value {
                return stat.lowerIsBetter ? left.value < right.value : left.value > right.value
            }
            // Teams level on a stat keep a stable order, with this team first.
            if left.teamId == teamId || right.teamId == teamId { return left.teamId == teamId }
            return left.abbrev < right.abbrev
        }
        guard let index = entries.firstIndex(where: { $0.teamId == teamId }) else { return nil }
        let value = entries[index].value
        let place = (entries.firstIndex { $0.value == value } ?? index) + 1
        return LeagueStatStanding(stat: stat, entries: entries, index: index, place: place)
    }
}

struct LeagueStatStanding: Equatable, Sendable {
    struct Entry: Equatable, Sendable {
        let teamId: String
        let abbrev: String
        let value: Double
    }

    let stat: LeagueStat
    /// Best first. Never empty.
    let entries: [Entry]
    /// This team's position in `entries`.
    let index: Int
    /// This team's rank; teams level on the stat share it.
    let place: Int

    var team: Entry { entries[index] }

    /// Each entry's bar height, from a short bar for the lowest value to 1 for the highest.
    var barFractions: [Double] {
        let values = entries.map(\.value)
        guard let low = values.min(), let high = values.max(), high > low else {
            return values.map { _ in 1 }
        }
        return values.map { 0.15 + 0.85 * ($0 - low) / (high - low) }
    }
}
