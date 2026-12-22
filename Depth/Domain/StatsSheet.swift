import Foundation

/// The Stats page's one-line summary in the uniform look, with the numbers behind it.
struct StatsHeadline: Equatable, Sendable {
    let text: String
    let detail: String?
    /// The call sheet line the sentence is about, which the page circles.
    var lineId: String?

    /// A sentence for a stat the team leads the league in. Nil when it leads none.
    static func leader(
        stats: TeamSeasonStats, prior: TeamSeasonStats?, ranks: TeamStatsRanks?, isFinal: Bool
    ) -> StatsHeadline? {
        guard let ranks else { return nil }
        let candidates: [(id: String, rank: Int?, past: String, soFar: String)] = [
            ("pf", ranks.pointsFor, "scored more points", "scored more points"),
            ("pa", ranks.pointsAgainst, "gave up fewer points", "given up fewer points"),
            ("ry", ranks.rushingYards, "ran for more yards", "run for more yards"),
            ("py", ranks.passingYards, "threw for more yards", "thrown for more yards"),
            ("tk", ranks.defensiveTakeaways, "took the ball away more", "taken the ball away more"),
            ("sk", ranks.defensiveSacks, "had more sacks", "had more sacks"),
        ]
        guard let lead = candidates.first(where: { $0.rank == 1 }) else { return nil }
        return StatsHeadline(
            text: isFinal ? "Nobody \(lead.past)." : "Nobody has \(lead.soFar).",
            detail: detail(lead.id, stats: stats, prior: prior), lineId: lead.id)
    }

    /// "17.2 allowed a game, down from 21.6 in 2024."
    private static func detail(
        _ id: String, stats: TeamSeasonStats, prior: TeamSeasonStats?
    ) -> String? {
        let total: (TeamSeasonStats) -> Double?
        let measure: String
        switch id {
        case "pf": (total, measure) = ({ Double($0.pointsFor) }, "scored a game")
        case "pa": (total, measure) = ({ Double($0.pointsAgainst) }, "allowed a game")
        case "ry":
            (total, measure) = ({ $0.rushingYards.map(Double.init) }, "a game on the ground")
        case "py": (total, measure) = ({ $0.passingYards.map(Double.init) }, "a game in the air")
        case "tk":
            (total, measure) = (
                { $0.matchupMetrics?.defensiveTakeaways.map(Double.init) }, "takeaways a game"
            )
        default: (total, measure) = ({ $0.matchupMetrics?.defensiveSacks }, "sacks a game")
        }
        func perGame(_ stats: TeamSeasonStats) -> String? {
            let games = TeamSeasonStoryBuilder.games(stats)
            guard games > 0, let value = total(stats) else { return nil }
            return String(format: "%.1f", value / Double(games))
        }
        guard let now = perGame(stats) else { return nil }
        guard let prior, prior.season == stats.season - 1, let before = perGame(prior) else {
            return "\(now) \(measure)."
        }
        if now == before { return "\(now) \(measure), the same as in \(prior.season)." }
        let isUp = (Double(now) ?? 0) > (Double(before) ?? 0)
        return "\(now) \(measure), \(isUp ? "up" : "down") from \(before) in \(prior.season)."
    }
}

/// The four unit blocks of the Stats page and the two lines it marks by hand.
struct StatsSheet: Equatable, Sendable {
    enum Unit: String, CaseIterable, Sendable {
        case offense, defense, ballSecurity, specialTeams
    }

    struct Line: Identifiable, Equatable, Sendable {
        let id: String
        let label: String
        let value: String
        let place: Int?
    }

    static let leagueSize = 32
    /// A rank this low or lower is one of the league's five worst.
    static let bottomPlace = leagueSize - 4

    let blocks: [Unit: [Line]]

    private var ranked: [Line] {
        Unit.allCases.flatMap { blocks[$0] ?? [] }.filter { $0.place != nil }
    }

    /// The line to circle: the headline's own, else the best rank when it is in the top five.
    func best(headlineLineId: String?) -> Line? {
        if let line = ranked.first(where: { $0.id == headlineLineId }) { return line }
        guard let best = ranked.min(by: { ($0.place ?? 0) < ($1.place ?? 0) }),
            let place = best.place, place <= 5
        else { return nil }
        return best
    }

    /// The lowest rank, when it is in the bottom five.
    var worst: Line? {
        let lowest = ranked.map { $0.place ?? 0 }.max() ?? 0
        guard lowest >= Self.bottomPlace else { return nil }
        return ranked.first { $0.place == lowest }
    }

    static func worstNote(place: Int) -> String {
        place == leagueSize ? "last of \(leagueSize)" : "\(ordinal(place)) of \(leagueSize)"
    }

    init(stats: TeamSeasonStats, ranks: TeamStatsRanks?, showRanks: Bool) {
        let m = stats.matchupMetrics
        let r = showRanks ? ranks : nil
        let int = TeamStatsMetricFormat.integer
        let signed1 = TeamStatsMetricFormat.signed(1)
        let dec1 = TeamStatsMetricFormat.decimal(1)
        func line(
            _ id: String, _ label: String, _ value: Double?, _ format: (Double) -> String,
            _ rank: Int?
        ) -> Line? {
            value.map { Line(id: id, label: label, value: format($0), place: rank) }
        }
        func whole(_ value: Int?) -> Double? { value.map(Double.init) }
        let fieldGoals: Line? = m.flatMap { metrics in
            guard let made = metrics.fieldGoalsMade, let tried = metrics.fieldGoalsAttempted
            else { return nil }
            return Line(
                id: "fg", label: "Field goals", value: "\(made)/\(tried)",
                place: r?.fieldGoalPercentage)
        }
        blocks = [
            .offense: [
                line("pf", "Points", whole(stats.pointsFor), int, r?.pointsFor),
                line("py", "Pass yards", whole(stats.passingYards), int, r?.passingYards),
                line("ry", "Rush yards", whole(stats.rushingYards), int, r?.rushingYards),
                line("pe", "Pass EPA", m?.passingEPA, signed1, r?.passingEPA),
                line("re", "Rush EPA", m?.rushingEPA, signed1, r?.rushingEPA),
            ].compactMap { $0 },
            .defense: [
                line("pa", "Points allowed", whole(stats.pointsAgainst), int, r?.pointsAgainst),
                line("sk", "Sacks", m?.defensiveSacks, int, r?.defensiveSacks),
                line(
                    "in", "Interceptions", whole(m?.defensiveInterceptions), int,
                    r?.defensiveInterceptions),
                line("tk", "Takeaways", whole(m?.defensiveTakeaways), int, r?.defensiveTakeaways),
                line(
                    "qh", "QB hits a game", m?.quarterbackHitsPerGame, dec1,
                    r?.quarterbackHitsPerGame),
            ].compactMap { $0 },
            .ballSecurity: [
                line(
                    "it", "INT thrown", whole(m?.passingInterceptions), int,
                    r?.passingInterceptions),
                line("fl", "Fumbles lost", whole(m?.fumblesLost), int, r?.fumblesLost),
                line(
                    "tm", "Turnover margin", whole(m?.turnoverMargin),
                    TeamStatsMetricFormat.signed(0), r?.turnoverMargin),
                line("sa", "Sacks allowed", whole(m?.sacksSuffered), int, r?.sackRate),
            ].compactMap { $0 },
            .specialTeams: [
                fieldGoals,
                line(
                    "kr", "Kick return avg", m?.kickoffReturnYardsPerAttempt, dec1,
                    r?.kickoffReturnYardsPerAttempt),
                line(
                    "pr", "Punt return avg", m?.puntReturnYardsPerAttempt, dec1,
                    r?.puntReturnYardsPerAttempt),
                line(
                    "np", "Net punt avg", m?.netPuntYardsPerAttempt, dec1, r?.netPuntYardsPerAttempt
                ),
            ].compactMap { $0 },
        ]
    }
}
