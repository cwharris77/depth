import Foundation

/// One season of a player beside the one before it, grouped into short tables.
struct PlayerSeasonSheet {
    struct Line: Hashable {
        let label: String
        let current: String
        /// Nil when there is no earlier season, or that season has no such figure.
        let prior: String?
    }

    struct Table: Hashable {
        let title: String
        let lines: [Line]
    }

    let season: Int
    let priorSeason: Int?
    let games: Int
    let categories: [PlayerStatCategory]

    private let current: PlayerSeasonStats
    private let prior: PlayerSeasonStats?

    /// The regular season `pinned` names, or the newest one played, against the newest season
    /// before it. A traded player's stays in one season are added together. Nil when that
    /// season has no games.
    init?(stats: [PlayerSeasonStats], position: Position, pinned: Int?) {
        let played = PlayerStatLedger.playedSeasons(stats, in: .regular)
        guard let season = pinned ?? played.map(\.season).max() else { return nil }
        func total(_ year: Int) -> PlayerSeasonStats? {
            let rows = played.filter { $0.season == year }
            return rows.count > 1 ? PlayerStatLedger.careerTotals(rows) : rows.first
        }
        guard let current = total(season) else { return nil }
        let categories = PlayerStatCategory.categories(for: [current], position: position)
        guard !categories.isEmpty else { return nil }
        self.season = season
        self.current = current
        self.categories = categories
        games = current.games ?? 0
        priorSeason = played.map(\.season).filter { $0 < season }.max()
        prior = priorSeason.flatMap(total)
    }

    func tables(for category: PlayerStatCategory) -> [Table] {
        Self.groups(for: category).compactMap { group in
            let lines = group.stats.compactMap { stat in
                stat.value(current).map {
                    Line(label: stat.label, current: $0, prior: prior.flatMap(stat.value))
                }
            }
            return lines.isEmpty ? nil : Table(title: group.title, lines: lines)
        }
    }

    // MARK: - Vocabulary

    private struct Stat {
        let label: String
        /// Nil when the season's source doesn't carry the figure.
        let value: (PlayerSeasonStats) -> String?
    }

    private typealias Key = KeyPath<PlayerSeasonStats, Int?>

    private static func count(_ label: String, _ key: Key) -> Stat {
        Stat(label: label) { $0[keyPath: key].map { $0.formatted(.number.locale(enUS)) } }
    }

    private static func signed(_ label: String, _ key: KeyPath<PlayerSeasonStats, Double?>)
        -> Stat
    {
        Stat(label: label) { $0[keyPath: key].map { String(format: "%+.1f", $0) } }
    }

    private static func pair(_ label: String, _ made: Key, _ tried: Key) -> Stat {
        Stat(label: label) { stats in
            guard let tried = stats[keyPath: tried] else { return nil }
            return "\(stats[keyPath: made] ?? 0)/\(tried)"
        }
    }

    private static func rate(_ label: String, _ part: Key, _ whole: Key) -> Stat {
        Stat(label: label) { stats in
            guard let whole = stats[keyPath: whole], whole > 0 else { return nil }
            return String(
                format: "%.1f%%", Double(stats[keyPath: part] ?? 0) / Double(whole) * 100)
        }
    }

    private static func average(_ label: String, _ total: Key, _ per: Key) -> Stat {
        Stat(label: label) { stats in
            guard let total = stats[keyPath: total], let per = stats[keyPath: per], per > 0
            else { return nil }
            return String(format: "%.1f", Double(total) / Double(per))
        }
    }

    private static func column(
        _ label: String, _ column: PlayerStatColumn,
        when isPresent: @escaping (PlayerSeasonStats) -> Bool
    ) -> Stat {
        Stat(label: label) { isPresent($0) ? column.value(for: $0) : nil }
    }

    private static let enUS = Locale(identifier: "en_US")

    private static func groups(for category: PlayerStatCategory) -> [(title: String, stats: [Stat])]
    {
        switch category {
        case .passing:
            [
                (
                    "Production",
                    [
                        count("Yards", \.passingYards), count("Touchdowns", \.passingTds),
                        count("First downs", \.passingFirstDowns),
                        count("Completions of 20+ yards", \.passing20),
                    ]
                ),
                (
                    "Accuracy",
                    [
                        pair("Completed / thrown", \.completions, \.attempts),
                        rate("Completion rate", \.completions, \.attempts),
                        average("Yards a throw", \.passingYards, \.attempts),
                    ]
                ),
                (
                    "Mistakes and value",
                    [
                        count("Interceptions", \.passingInterceptions),
                        count("Sacks taken", \.sacksSuffered), signed("Pass EPA", \.passingEPA),
                    ]
                ),
            ]
        case .rushing:
            [
                (
                    "Production",
                    [
                        count("Carries", \.carries), count("Yards", \.rushingYards),
                        count("Touchdowns", \.rushingTds),
                        count("First downs", \.rushingFirstDowns),
                    ]
                ),
                (
                    "Efficiency",
                    [
                        average("Yards a carry", \.rushingYards, \.carries),
                        signed("Rush EPA", \.rushingEPA),
                    ]
                ),
                (
                    "Ball security",
                    [
                        count("Fumbles", \.rushingFumbles),
                        count("Fumbles lost", \.rushingFumblesLost),
                    ]
                ),
            ]
        case .receiving:
            [
                (
                    "Production",
                    [
                        count("Catches", \.receptions), count("Yards", \.receivingYards),
                        count("Touchdowns", \.receivingTds),
                        count("First downs", \.receivingFirstDowns),
                    ]
                ),
                (
                    "Efficiency",
                    [
                        count("Targets", \.targets),
                        rate("Catch rate", \.receptions, \.targets),
                        average("Yards a catch", \.receivingYards, \.receptions),
                        signed("Receiving EPA", \.receivingEPA),
                    ]
                ),
            ]
        case .returns:
            [
                (
                    "Punt returns",
                    [
                        count("Returns", \.puntReturns), count("Yards", \.puntReturnYards),
                        average("Yards a return", \.puntReturnYards, \.puntReturns),
                    ]
                ),
                (
                    "Kick returns",
                    [
                        count("Returns", \.kickoffReturns), count("Yards", \.kickoffReturnYards),
                        average("Yards a return", \.kickoffReturnYards, \.kickoffReturns),
                    ]
                ),
            ]
        case .tackles:
            [
                (
                    "Tackling",
                    [
                        count("Solo tackles", \.defTacklesSolo),
                        count("Assists", \.defTackleAssists),
                        count("Tackles for loss", \.defTacklesForLoss),
                        count("Missed tackles", \.missedTackles),
                    ]
                )
            ]
        case .passRush:
            [
                (
                    "Pass rush",
                    [
                        column("Sacks", .sacks) { $0.defSacks != nil },
                        count("Quarterback hits", \.defQbHits),
                    ]
                )
            ]
        case .turnovers:
            [
                (
                    "Coverage and takeaways",
                    [
                        count("Interceptions", \.defInterceptions),
                        count("Passes defended", \.defPassDefended),
                        count("Forced fumbles", \.defFumblesForced),
                        count("Fumble recoveries", \.fumbleRecoveries),
                        count("Touchdowns", \.defTds),
                    ]
                )
            ]
        case .kicking:
            [
                (
                    "Field goals",
                    [
                        pair("Made / tried", \.fgMade, \.fgAtt),
                        rate("Field goal rate", \.fgMade, \.fgAtt), count("Longest", \.fgLong),
                    ]
                ),
                (
                    "Extra points",
                    [
                        pair("Made / tried", \.patMade, \.patAtt),
                        rate("Extra point rate", \.patMade, \.patAtt),
                    ]
                ),
            ]
        case .punting:
            [
                (
                    "Distance",
                    [
                        count("Punts", \.punts), count("Yards", \.puntYards),
                        average("Yards a punt", \.puntYards, \.punts),
                        average("Net yards a punt", \.puntNetYards, \.punts),
                        count("Longest", \.puntLong),
                    ]
                ),
                (
                    "Placement",
                    [
                        count("Inside the 20", \.puntsInside20),
                        count("Touchbacks", \.puntTouchbacks),
                    ]
                ),
            ]
        case .snaps:
            [
                (
                    "Snaps",
                    [
                        Stat(label: "Snaps") { category.headline($0).value },
                        Stat(label: "Share of snaps") { stats in
                            category.details(stats).first.flatMap {
                                $0.value == "—" ? nil : "\($0.value)%"
                            }
                        },
                    ]
                )
            ]
        case .penalties:
            [
                (
                    "Penalties",
                    [count("Penalties", \.penalties), count("Yards", \.penaltyYards)]
                )
            ]
        case .games:
            [("Playing time", [count("Games", \.games)])]
        }
    }
}
