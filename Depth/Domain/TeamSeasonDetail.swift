import Foundation

// The season detail page's content: unit ranks against the previous season, the point margin
// of each game, and the measured differences from the previous season. Every string states
// numbers and never why they happened.

struct TeamSeasonRankRow: Equatable, Sendable {
    let label: String
    let rank: Int
    let priorRank: Int?
    let tied: Bool
    /// Nil with no earlier rank, or an unchanged one.
    var improved: Bool? {
        guard let priorRank, priorRank != rank else { return nil }
        return rank < priorRank
    }
}

struct TeamMarginBar: Equatable, Sendable, Identifiable {
    var id: Int { week }
    let week: Int
    let margin: Int
    /// Nil when the game had no starter or one quarterback started every game.
    let starter: String?
}

struct TeamFactorRow: Equatable, Sendable, Identifiable {
    var id: String { title }
    let title: String
    let value: String?
    let detail: String?
    let playerId: String?
}

struct TeamSeasonDetail: Equatable, Sendable {
    let season: Int
    let ranks: [TeamSeasonRankRow]
    let margins: [TeamMarginBar]
    /// Starter names in first-start order, for the chart legend. Empty when one started
    /// every game.
    let starters: [String]
    /// The starter with the most games, when `starters` is not empty.
    let primaryStarter: String?
    let factors: [TeamFactorRow]
}

enum TeamSeasonDetailBuilder {
    static let rateChangePoints = 1.5
    static let ratingChange = 15.0
    static let rushingFloor = 700.0
    static let receivingFloor = 700.0
    static let sackFloor = 5.0

    static func detail(
        season: Int, teamName: String, scoring: TeamScoringSummary?, prior: TeamScoringSummary?,
        recordRank: Int?, recordRankTied: Bool = false, priorRecordRank: Int?,
        factors: [TeamSeasonFactor], coach: TeamSeasonCoach?, priorCoach: TeamSeasonCoach?
    ) -> TeamSeasonDetail {
        let starts = factors.compactMap { factor -> TeamSeasonFactor.QuarterbackStarts? in
            guard case .quarterbackStarts(let starts) = factor, starts.starts > 0 else {
                return nil
            }
            return starts
        }
        let results = scoring?.results ?? []
        let inFirstStartOrder = starts.sorted { ($0.weeks.min() ?? 0) < ($1.weeks.min() ?? 0) }
        let shaded = starts.count > 1
        let margins = results.map { game in
            TeamMarginBar(
                week: game.week, margin: game.margin,
                starter: shaded
                    ? starts.first { $0.weeks.contains(game.week) }?.player.name : nil)
        }
        // The file lists starters most games first, ties in first-start order.
        let primary = starts.first

        var rows: [TeamFactorRow] = []
        if let row = quarterbackRow(
            starts, factors: factors, games: results.count, season: season)
        {
            rows.append(row)
        }
        for factor in factors {
            if case .starterChange(let change) = factor, let row = changeRow(change, season: season)
            {
                rows.append(row)
            }
        }
        for factor in factors {
            if case .absentLeader(let player, let stat, let value) = factor,
                let row = absentRow(
                    player, stat: stat, value: value, teamName: teamName, season: season)
            {
                rows.append(row)
            }
        }
        if let coach, let priorCoach, coach.name != priorCoach.name {
            rows.append(
                TeamFactorRow(
                    title: "New head coach", value: nil,
                    detail: "\(coach.name) · \(priorCoach.name) in \(season - 1)",
                    playerId: nil))
        }

        return TeamSeasonDetail(
            season: season,
            ranks: rankRows(
                scoring: scoring, prior: prior, recordRank: recordRank,
                recordRankTied: recordRankTied, priorRecordRank: priorRecordRank),
            margins: margins,
            starters: shaded ? inFirstStartOrder.map(\.player.name) : [],
            primaryStarter: shaded ? primary?.player.name : nil,
            factors: rows)
    }

    private static func rankRows(
        scoring: TeamScoringSummary?, prior: TeamScoringSummary?, recordRank: Int?,
        recordRankTied: Bool, priorRecordRank: Int?
    ) -> [TeamSeasonRankRow] {
        var rows: [TeamSeasonRankRow] = []
        if let scoring {
            for unit in [TeamIdentityUnit.offense, .defense, .turnovers] {
                guard let rank = unit.rank(scoring) else { continue }
                rows.append(
                    TeamSeasonRankRow(
                        label: unit.rowLabel, rank: rank,
                        priorRank: prior.flatMap(unit.rank), tied: unit.tied(scoring)))
            }
        }
        if let recordRank {
            rows.append(
                TeamSeasonRankRow(
                    label: "Record", rank: recordRank, priorRank: priorRecordRank,
                    tied: recordRankTied))
        }
        return rows
    }

    /// Every quarterback with a start, most first; nil when nobody has one.
    private static func quarterbackRow(
        _ starts: [TeamSeasonFactor.QuarterbackStarts], factors: [TeamSeasonFactor], games: Int,
        season: Int
    ) -> TeamFactorRow? {
        let listed = starts.filter { $0.starts > 0 }.sorted {
            $0.starts != $1.starts
                ? $0.starts > $1.starts : ($0.weeks.first ?? 0) < ($1.weeks.first ?? 0)
        }
        guard !listed.isEmpty else { return nil }
        let started = listed.reduce(0) { $0 + $1.starts }
        let regulars = listed.filter { $0.starts >= 2 }

        var first = listed.map { entry in
            "\(lastName(entry.player.name)) \(entry.starts) "
                + "(\(record(entry.wins, entry.losses, entry.ties)))"
        }
        for factor in factors {
            if case .priorStarter = factor { first.append("\(season - 1) starter: 0 starts") }
        }
        var lines = [first.joined(separator: " · ")]
        lines += regulars.dropFirst().map { entry in
            let opponents = record(entry.opponentWins, entry.opponentLosses, entry.opponentTies)
            let name = possessive(lastName(entry.player.name))
            return "Opponents in \(name) starts: \(opponents) combined"
        }

        return TeamFactorRow(
            title: "Quarterback starts",
            value: started < games ? "in \(started) of \(games) games" : "\(started) games",
            detail: lines.joined(separator: "\n"),
            playerId: regulars.count == 1 ? regulars.first?.player.linkId : nil)
    }

    static func possessive(_ name: String) -> String {
        name.hasSuffix("s") ? name + "'" : name + "'s"
    }

    /// Nil unless a rate or the rating moved by a large amount.
    private static func changeRow(
        _ change: TeamSeasonFactor.StarterChange, season: Int
    ) -> TeamFactorRow? {
        let interceptions = percent(change.interceptions, of: change.attempts)
        let priorInterceptions = percent(change.priorInterceptions, of: change.priorAttempts)
        let touchdowns = percent(change.touchdowns, of: change.attempts)
        let priorTouchdowns = percent(change.priorTouchdowns, of: change.priorAttempts)
        let interceptionMove = abs(interceptions - priorInterceptions)
        let touchdownMove = abs(touchdowns - priorTouchdowns)
        let ratingMove = abs(change.rating - change.priorRating)
        guard
            interceptionMove >= rateChangePoints || touchdownMove >= rateChangePoints
                || ratingMove >= ratingChange
        else { return nil }

        let name = lastName(change.player.name)
        // A tenth of a rating point competes with one point of a rate.
        let largest = max(interceptionMove, touchdownMove, ratingMove / 10)
        let (title, value, detail): (String, String, String) =
            if largest == interceptionMove {
                (
                    "\(name) interceptions", percentText(interceptions),
                    "\(change.interceptions) in \(season) · "
                        + "\(percentText(priorInterceptions)) of attempts in \(season - 1)"
                )
            } else if largest == touchdownMove {
                (
                    "\(name) touchdowns", percentText(touchdowns),
                    "\(change.touchdowns) in \(season) · "
                        + "\(percentText(priorTouchdowns)) of attempts in \(season - 1)"
                )
            } else {
                (
                    "\(name) passer rating", oneDecimal(change.rating),
                    "\(oneDecimal(change.priorRating)) in \(season - 1)"
                )
            }
        return TeamFactorRow(
            title: title, value: value, detail: detail, playerId: change.player.linkId)
    }

    /// Nil for a leader whose total is below the floor for that stat.
    private static func absentRow(
        _ player: TeamFactorPlayer, stat: TeamSeasonFactor.LeaderStat, value: Double,
        teamName: String, season: Int
    ) -> TeamFactorRow? {
        let (floor, kind, total): (Double, String, String) =
            switch stat {
            case .rushingYards: (rushingFloor, "rushing", "\(grouped(value)) yds")
            case .receivingYards: (receivingFloor, "receiving", "\(grouped(value)) yds")
            case .sacks: (sackFloor, "sack", "\(grouped(value)) sacks")
            }
        guard value >= floor else { return nil }
        return TeamFactorRow(
            title: "\(season - 1) \(kind) leader", value: "0 games",
            detail: "\(player.name) · \(total) in \(season - 1) · "
                + "hasn't played for \(teamName) in \(season)",
            playerId: player.linkId)
    }

    /// "Kenneth Walker III" -> "Walker III", "Sam Darnold" -> "Darnold".
    static func lastName(_ name: String) -> String {
        let parts = name.split(separator: " ").map(String.init)
        guard parts.count > 1, let last = parts.last else { return name }
        let suffixes: Set<String> = ["Jr.", "Jr", "Sr.", "II", "III", "IV", "V"]
        if suffixes.contains(last), parts.count > 2 {
            return parts[parts.count - 2] + " " + last
        }
        return last
    }

    private static func record(_ wins: Int, _ losses: Int, _ ties: Int) -> String {
        ties > 0 ? "\(wins)-\(losses)-\(ties)" : "\(wins)-\(losses)"
    }

    private static func percent(_ part: Int, of whole: Int) -> Double {
        whole > 0 ? Double(part) / Double(whole) * 100 : 0
    }

    private static func oneDecimal(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func percentText(_ value: Double) -> String { oneDecimal(value) + "%" }

    /// "1,027" or "8.5": grouped, with at most one decimal.
    private static func grouped(_ value: Double) -> String {
        value.formatted(
            .number.precision(.fractionLength(0...1)).locale(Locale(identifier: "en_US")))
    }
}
