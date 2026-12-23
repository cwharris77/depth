import Foundation

/// The back of a trading card: a row for each season, the totals under them and two career
/// marks. The columns follow the player's lead stat category.
struct PlayerCardTable {
    struct Column: Hashable {
        let title: String
        /// What VoiceOver reads for the column.
        let spoken: String
        /// The category's headline number, set bold in the player's best season.
        var isLead = false
    }

    struct Row: Hashable {
        enum Kind { case season, stay, career }

        let kind: Kind
        /// "2024", "2009–16" for older seasons rolled into one row, "With MIN" or "Career".
        let label: String
        let team: String?
        let games: String
        /// One for each column.
        let values: [String]
        var isBest = false
    }

    struct Mark: Hashable {
        let text: String
        let detail: String
    }

    /// The most season rows a card has room for; older ones are summed into the first row.
    static let rowLimit = 9

    let columns: [Column]
    let rows: [Row]
    let marks: [Mark]

    /// `seasons` are the regular seasons the card covers, in any order. For a past stay,
    /// `career` is every season the player has, and the table ends with both totals.
    init(
        seasons: [PlayerSeasonStats], career: [PlayerSeasonStats], position: Position,
        stayLabel: String? = nil
    ) {
        let played = seasons.sorted { $0.season < $1.season }
        let categories = PlayerStatCategory.categories(for: played, position: position)
        let lead = categories.first
        let cells = lead.map(Self.cells) ?? []
        columns = cells.map(\.column)

        func row(
            _ kind: Row.Kind, _ label: String, _ stats: PlayerSeasonStats, isBest: Bool = false
        ) -> Row {
            Row(
                kind: kind, label: label, team: stats.teamAbbrev,
                games: stats.games.map(String.init) ?? "–", values: cells.map { $0.value(stats) },
                isBest: isBest)
        }

        // `careerBest` takes the first of tied seasons, so it is asked newest first.
        let best = lead?.careerBest(among: played.reversed())
        let overflow = max(0, played.count - Self.rowLimit)
        // Two rows make room for the one that sums them.
        let rolled = overflow > 0 ? Array(played.prefix(overflow + 1)) : []
        var rows: [Row] = []
        if let first = rolled.first, let last = rolled.last {
            let years =
                first.season == last.season
                ? "\(first.season)" : "\(first.season)–\(String(last.season).suffix(2))"
            rows.append(row(.season, years, PlayerStatLedger.careerTotals(rolled)))
        }
        rows += played.dropFirst(rolled.count).map {
            row(.season, String($0.season), $0, isBest: $0.id == best?.id && played.count > 1)
        }
        if let stayLabel, played.count > 1 {
            rows.append(row(.stay, stayLabel, PlayerStatLedger.careerTotals(played)))
        }
        if !career.isEmpty {
            rows.append(row(.career, "Career", PlayerStatLedger.careerTotals(career)))
        }
        self.rows = rows

        var marks: [Mark] = []
        let scope = stayLabel ?? "Career"
        if let lead, let best, played.count > 1 {
            marks.append(
                Mark(
                    text: "\(lead.headline(best).value) \(lead.shortUnit) in \(best.season)",
                    detail: stayLabel == nil ? "Most in a season" : "Most in a season there"))
        }
        let totals = PlayerStatLedger.careerTotals(played)
        for category in categories.dropFirst() where marks.count < 2 && category != .penalties {
            guard category.primaryValue(totals) > 0 else { continue }
            let touchdowns = category.touchdowns(totals) ?? 0
            marks.append(
                Mark(
                    text: "\(category.headline(totals).value) \(category.unit)",
                    detail: touchdowns == 0
                        ? scope
                        : "\(scope), with \(touchdowns) touchdown\(touchdowns == 1 ? "" : "s")"))
        }
        self.marks = marks
    }

    // MARK: - Columns

    private struct Cell {
        let column: Column
        let value: (PlayerSeasonStats) -> String
    }

    private static func cells(for category: PlayerStatCategory) -> [Cell] {
        func cell(_ title: String, _ stat: PlayerStatColumn, lead: Bool = false) -> Cell {
            Cell(
                column: Column(title: title, spoken: stat.accessibleName, isLead: lead),
                value: { stat.value(for: $0) })
        }
        switch category {
        case .passing:
            return [
                Cell(
                    column: Column(title: "Comp %", spoken: "Completion percentage"),
                    value: { stats in
                        guard let attempts = stats.attempts, attempts > 0 else { return "–" }
                        return String(
                            format: "%.1f",
                            Double(stats.completions ?? 0) / Double(attempts) * 100)
                    }),
                cell("Yards", .passingYards, lead: true), cell("TD", .passingTds),
                cell("INT", .passingInterceptions),
            ]
        case .rushing:
            return [
                cell("Carries", .carries), cell("Yards", .rushingYards, lead: true),
                cell("Avg", .rushingYardsPerCarry), cell("TD", .rushingTds),
            ]
        case .receiving:
            return [
                cell("Catches", .receptions), cell("Yards", .receivingYards, lead: true),
                cell("Avg", .receivingYardsPerReception), cell("TD", .receivingTds),
            ]
        case .returns:
            return [
                cell("Punts", .puntReturns), cell("Yards", .puntReturnYards),
                cell("Kicks", .kickoffReturns), cell("Yards", .kickoffReturnYards),
            ]
        case .tackles, .passRush, .turnovers:
            return [
                cell("Tackles", .tackles, lead: category == .tackles),
                cell("Sacks", .sacks, lead: category == .passRush), cell("PD", .passDefended),
                cell("INT", .interceptions, lead: category == .turnovers),
            ]
        case .kicking:
            return [
                cell("FG", .fieldGoalsMade, lead: true), cell("Tries", .fieldGoalsAttempted),
                cell("FG %", .fieldGoalPercentage), cell("XP", .patMade),
            ]
        case .punting:
            return [
                cell("Punts", .punts), cell("Yards", .puntYards, lead: true),
                cell("Avg", .puntAverage),
            ]
        case .snaps:
            return [
                Cell(
                    column: Column(title: "Snaps", spoken: "Snaps", isLead: true),
                    value: { category.headline($0).value })
            ]
        case .penalties:
            return [cell("Penalties", .penalties, lead: true), cell("Yards", .penaltyYards)]
        case .games:
            return []
        }
    }
}

private extension PlayerStatCategory {
    /// The headline number's unit beside other categories' ("1,064 rushing yards").
    var unit: String {
        switch self {
        case .passing: "passing yards"
        case .rushing: "rushing yards"
        case .receiving: "receiving yards"
        case .returns: "return yards"
        case .tackles: "solo tackles"
        case .passRush: "sacks"
        case .turnovers: "interceptions"
        case .kicking: "field goals"
        case .punting: "punt yards"
        case .snaps: "snaps"
        case .penalties: "penalties"
        case .games: "games"
        }
    }

    /// The unit under a table that already names the category ("4,319 yards in 2024").
    var shortUnit: String {
        switch self {
        case .passing, .rushing, .receiving, .punting: "yards"
        case .tackles: "tackles"
        default: unit
        }
    }

    func touchdowns(_ stats: PlayerSeasonStats) -> Int? {
        switch self {
        case .passing: stats.passingTds
        case .rushing: stats.rushingTds
        case .receiving: stats.receivingTds
        case .returns: stats.specialTeamsTds
        default: nil
        }
    }
}
