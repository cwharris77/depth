import Foundation

// A one-line description of a team from its offense, defense and turnover ranks, plus one
// line on the largest change from the previous season. Ranks are per game among 32 teams.

enum TeamIdentityUnit: String, CaseIterable, Sendable {
    case defense = "points_allowed"
    case offense = "points_scored"
    case turnovers = "turnover_margin"

    var noun: String {
        switch self {
        case .defense: "defense"
        case .offense: "offense"
        case .turnovers: "turnover margin"
        }
    }

    /// `noun` as the start of a sentence.
    var rowTitle: String { noun.prefix(1).uppercased() + noun.dropFirst() }

    var rowLabel: String {
        switch self {
        case .defense: "Points allowed"
        case .offense: "Points scored"
        case .turnovers: "Turnover margin"
        }
    }

    /// The measure named after the ordinal in the last-season line, if any.
    var measure: String? {
        switch self {
        case .defense: "points allowed"
        case .offense: "scoring"
        case .turnovers: nil
        }
    }

    func rank(_ scoring: TeamScoringSummary) -> Int? {
        switch self {
        case .defense: scoring.pointsAllowedRank
        case .offense: scoring.pointsRank
        case .turnovers: scoring.turnoverMarginRank
        }
    }

    func tied(_ scoring: TeamScoringSummary) -> Bool {
        switch self {
        case .defense: scoring.pointsAllowedRankTied
        case .offense: scoring.pointsRankTied
        case .turnovers: scoring.turnoverMarginRankTied
        }
    }

    func perGame(_ scoring: TeamScoringSummary) -> String? {
        switch self {
        case .defense: String(format: "%.1f per game", scoring.pointsAllowedPerGame)
        case .offense: String(format: "%.1f per game", scoring.pointsPerGame)
        case .turnovers:
            scoring.turnoverMarginPerGame.map { value in
                let sign = value < 0 ? "\u{2212}" : value > 0 ? "+" : ""
                return sign + String(format: "%.1f per game", abs(value))
            }
        }
    }
}

enum TeamIdentityTier: Equatable, Sendable {
    case top3, top10, middle, bottom10, bottom3

    init(rank: Int) {
        switch rank {
        case ...3: self = .top3
        case 4...10: self = .top10
        case 11...22: self = .middle
        case 23...29: self = .bottom10
        default: self = .bottom3
        }
    }

    var label: String? {
        switch self {
        case .top3: "top-3"
        case .top10: "top-10"
        case .middle: nil
        case .bottom10: "bottom-10"
        case .bottom3: "bottom-3"
        }
    }

    var isTop: Bool { self == .top3 || self == .top10 }
}

struct TeamIdentityRow: Equatable, Sendable {
    let unit: TeamIdentityUnit
    let label: String
    let perGame: String
    let rank: Int
    let tied: Bool

    var rankText: String { (tied ? "T-" : "") + ordinal(rank) }
}

struct TeamIdentity: Equatable, Sendable {
    let headline: String
    let lastSeason: String?
    let rows: [TeamIdentityRow]
    let subjects: Set<String>
}

enum TeamIdentityBuilder {
    static let minimumGames = 4

    static func identity(
        season: Int, scoring: TeamScoringSummary?, prior: TeamScoringSummary?
    ) -> TeamIdentity? {
        guard let scoring, scoring.games >= minimumGames else { return nil }
        let named: [(unit: TeamIdentityUnit, rank: Int, tier: TeamIdentityTier)] =
            TeamIdentityUnit.allCases.compactMap { unit in
                guard let rank = unit.rank(scoring) else { return nil }
                let tier = TeamIdentityTier(rank: rank)
                return tier.label == nil ? nil : (unit, rank, tier)
            }
        let sides = named.filter { $0.unit != .turnovers }.sorted { $0.rank < $1.rank }
        guard !named.isEmpty else { return nil }

        var headline: String
        if sides.count == 2, let first = sides.first, let second = sides.last,
            let firstLabel = first.tier.label, let secondLabel = second.tier.label
        {
            if first.tier.isTop == second.tier.isTop {
                headline =
                    firstLabel == secondLabel
                    ? "A \(firstLabel) offense and defense"
                    : "A \(firstLabel) \(first.unit.noun) and \(secondLabel) \(second.unit.noun)"
            } else {
                headline =
                    "A \(firstLabel) \(first.unit.noun) with a \(secondLabel) \(second.unit.noun)"
            }
        } else {
            // Turnover margin stands alone only when neither side is named.
            let only = sides.first ?? named[0]
            headline = "A \(only.tier.label ?? "") \(only.unit.noun)"
        }
        if !sides.isEmpty, let turnovers = named.first(where: { $0.unit == .turnovers }) {
            headline +=
                turnovers.tier.isTop
                ? " that wins the turnover battle" : " that turns the ball over"
        }
        headline += "."

        let rows = named.sorted { $0.rank < $1.rank }.compactMap { entry -> TeamIdentityRow? in
            guard let perGame = entry.unit.perGame(scoring) else { return nil }
            return TeamIdentityRow(
                unit: entry.unit, label: entry.unit.rowLabel, perGame: perGame,
                rank: entry.rank, tied: entry.unit.tied(scoring))
        }

        let move = prior.flatMap { prior in
            named.compactMap { entry -> (unit: TeamIdentityUnit, prior: Int, size: Int)? in
                guard let before = entry.unit.rank(prior) else { return nil }
                let size = abs(entry.rank - before)
                let crossed = (entry.rank <= 10) != (before <= 10)
                return size >= 10 || crossed ? (entry.unit, before, size) : nil
            }
            .min { left, right in
                left.size != right.size
                    ? left.size > right.size
                    : order(left.unit) < order(right.unit)
            }
        }
        let lastSeason = move.flatMap { move -> String? in
            guard let rank = move.unit.rank(scoring), let prior else { return nil }
            func text(_ rank: Int, in summary: TeamScoringSummary) -> String {
                (move.unit.tied(summary) ? "T-" : "") + ordinal(rank)
            }
            let measure = move.unit.measure.map { " in \($0)" } ?? ""
            return "\(move.unit.rowTitle): \(text(rank, in: scoring))\(measure), "
                + "compared to \(text(move.prior, in: prior)) in \(season - 1)."
        }

        var subjects = Set(named.map(\.unit.rawValue))
        subjects.insert("record")
        if let move { subjects.insert("move:\(move.unit.rawValue)") }
        return TeamIdentity(
            headline: headline, lastSeason: lastSeason, rows: rows, subjects: subjects)
    }

    private static func order(_ unit: TeamIdentityUnit) -> Int {
        switch unit {
        case .offense: 0
        case .defense: 1
        case .turnovers: 2
        }
    }
}
