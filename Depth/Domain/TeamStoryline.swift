import Foundation

// Words the season signals a team's stat file carries and picks which ones to show: one lead
// and up to two threads. A signal is a measured gap between expectation and result, so every
// sentence states numbers and never why they happened.

/// Per-game scoring over the games the signals were measured on.
struct TeamScoringSummary: Equatable, Sendable, Codable {
    let games: Int
    let pointsPerGame: Double
    let pointsRank: Int?
    let pointsAllowedPerGame: Double
    let pointsAllowedRank: Int?
    let rankedTeams: Int?
    var pointsRankTied: Bool = false
    var pointsAllowedRankTied: Bool = false
    var turnoverMarginPerGame: Double? = nil
    var turnoverMarginRank: Int? = nil
    var turnoverMarginRankTied: Bool = false
    /// Regular-season games with final scores, in week order.
    var results: [TeamGameResult] = []
}

struct TeamGameResult: Equatable, Sendable, Codable {
    let week: Int
    let pointsFor: Int
    let pointsAgainst: Int
    var margin: Int { pointsFor - pointsAgainst }
}

/// One signal record from the stat file. Raw values match the file's `kind` strings.
struct TeamSignal: Equatable, Sendable, Codable {
    enum Kind: String, Sendable, Codable {
        case bigMove = "big-move"
        case lopsided
        case oneScore = "one-score"
        case profileMismatch = "profile-mismatch"
        case recordVsScoring = "record-vs-scoring"
        case streak
        case trajectory
        case turnoverExtreme = "turnover-extreme"
    }

    let kind: Kind
    let family: String
    /// How unusual the gap is, in standard deviations.
    let score: Double
    /// Games the signal covers. For `oneScore` that is only the one-score games.
    let games: Int
    let values: [String: Double]
    /// The comparison's string entries (units, tier, streak result).
    let terms: [String: String]
    /// The comparison's numeric entries (prior season, window sizes).
    let numbers: [String: Double]
    let evidence: [String]
}

struct TeamStorylineRow: Equatable, Sendable {
    let label: String
    let value: String
    let rank: String?
}

/// The team's league position by record, with the games that position was computed over.
struct TeamStorylineRecordRank: Equatable, Sendable {
    let rank: Int
    let tied: Bool
    let games: Int
}

/// One worded signal.
struct TeamStorylinePhrase: Equatable, Sendable {
    let kind: TeamSignal.Kind
    let family: String
    let games: Int
    /// The sentence when the signal leads.
    let headline: String
    /// The short form when it is a thread.
    let line: String
    let rows: [TeamStorylineRow]
    let note: String?
    /// What the sentence is about; a thread adding nothing new here is redundant.
    let subjects: Set<String>
    /// Reference-ledger row ids the signal is built from.
    let metricIds: Set<String>
}

struct TeamStoryline: Equatable, Sendable {
    let season: Int
    let lead: TeamStorylinePhrase
    let threads: [TeamStorylinePhrase]
    let games: Int?
    let rankedTeams: Int
    let isFinal: Bool

    var metricIds: Set<String> {
        threads.reduce(into: lead.metricIds) { $0.formUnion($1.metricIds) }
    }

    var scope: String {
        Self.scope(season: season, games: games, rankedTeams: rankedTeams, isFinal: isFinal)
    }

    static func scope(season: Int, games: Int?, rankedTeams: Int, isFinal: Bool) -> String {
        let sample =
            isFinal
            ? "\(season) regular season, final"
            : games.map { "Through \($0) games" } ?? "Regular season"
        guard rankedTeams != TeamSeasonStoryBuilder.leagueSize else { return sample }
        return "\(sample) · ranked among \(rankedTeams) teams"
    }
}

enum TeamStorylineBuilder {
    private static let maximumThreads = 2

    /// Nil when no signal can be worded.
    static func storyline(
        season: Int,
        signals: [TeamSignal],
        scoring: TeamScoringSummary?,
        isFinal: Bool,
        recordRank: TeamStorylineRecordRank? = nil
    ) -> TeamStoryline? {
        let rankedTeams = scoring?.rankedTeams ?? TeamSeasonStoryBuilder.leagueSize
        let context = Context(
            season: season, isFinal: isFinal, rankedTeams: rankedTeams, recordRank: recordRank)
        let worded = signals.compactMap { signal in
            phrase(signal, context).map { (phrase: $0, score: signal.score) }
        }
        // A mismatch names the same two ranks a lopsided does and adds the record, so it
        // stands in for that lopsided and takes its place in the order.
        let covers = { (mismatch: TeamStorylinePhrase, other: TeamStorylinePhrase) in
            mismatch.kind == .profileMismatch && other.kind == .lopsided
                && other.subjects.isSubset(of: mismatch.subjects)
        }
        let phrases =
            worded
            .filter { entry in !worded.contains { covers($0.phrase, entry.phrase) } }
            .map { entry in
                let replaced = worded.filter { covers(entry.phrase, $0.phrase) }.map(\.score)
                return (phrase: entry.phrase, score: max(entry.score, replaced.max() ?? 0))
            }
            .enumerated()
            .sorted { ($1.element.score, $0.offset) < ($0.element.score, $1.offset) }
            .map(\.element.phrase)
        guard let lead = phrases.first else { return nil }

        var cited = lead.subjects
        var families: Set<String> = []
        var threads: [TeamStorylinePhrase] = []
        for phrase in phrases where threads.count < maximumThreads {
            guard !families.contains(phrase.family), !phrase.subjects.isSubset(of: cited) else {
                continue
            }
            threads.append(phrase)
            families.insert(phrase.family)
            cited.formUnion(phrase.subjects)
        }

        return TeamStoryline(
            season: season,
            lead: lead,
            threads: threads,
            games: scoring?.games ?? (lead.kind == .oneScore ? nil : lead.games),
            rankedTeams: rankedTeams,
            isFinal: isFinal
        )
    }

    // MARK: Wording

    private struct Context {
        let season: Int
        let isFinal: Bool
        let rankedTeams: Int
        let recordRank: TeamStorylineRecordRank?

        func tense(_ current: String, _ final: String) -> String {
            isFinal ? final : current
        }
    }

    private struct Wording {
        let headline: String
        var line: String?
        let rows: [TeamStorylineRow]
        var note: String?
        let subjects: Set<String>
    }

    private static func phrase(_ signal: TeamSignal, _ context: Context) -> TeamStorylinePhrase? {
        let wording: Wording? =
            switch signal.kind {
            case .profileMismatch: profileMismatch(signal, context)
            case .recordVsScoring: recordVsScoring(signal, context)
            case .lopsided: lopsided(signal, context)
            case .oneScore: oneScore(signal, context)
            case .turnoverExtreme: turnoverExtreme(signal, context)
            case .bigMove: bigMove(signal, context)
            case .trajectory: trajectory(signal, context)
            case .streak: streak(signal, context)
            }
        guard let wording else { return nil }
        return TeamStorylinePhrase(
            kind: signal.kind,
            family: signal.family,
            games: signal.games,
            headline: wording.headline,
            line: wording.line ?? String(wording.headline.dropLast()),
            rows: wording.rows,
            note: wording.note,
            subjects: wording.subjects,
            metricIds: Set(signal.evidence)
        )
    }

    private static func profileMismatch(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let unit = signal.terms["unit"].flatMap(Unit.init),
            let tier = signal.terms["tier"],
            let record = recordText(signal.values),
            let rank = signal.values.int("rank"),
            let value = signal.values["value"],
            let winPct = signal.values["win_pct"],
            let peers = recordText(signal.values, prefix: "tier_")
        else { return nil }

        let isTop = tier == "top"
        let subject: String
        if rank == (isTop ? 1 : context.rankedTeams) {
            let end = isTop ? "top" : "worst"
            subject =
                isTop && unit == .pointsScored
                ? "The league’s top-scoring offense" : "The league’s \(end) \(unit.noun)"
        } else {
            subject = "A \(tier)-five \(unit.noun)"
        }
        // A mismatch is measured against the tier, not against .500, so the record can be
        // on the same side as the unit.
        let headline: String
        if winPct == 0.5 {
            headline =
                subject
                + context.tense(" with an even record.", " that finished with an even record.")
        } else if isTop == (winPct < 0.5) {
            let side = isTop ? "losing" : "winning"
            headline =
                subject
                + context.tense(" with a \(side) record.", " that finished with a \(side) record.")
        } else if isTop {
            headline =
                subject + context.tense(", but only \(record).", " that finished only \(record).")
        } else {
            headline =
                subject + context.tense(", yet \(record).", " that still finished \(record).")
        }

        var rows = [row(unit, value: value, rank: rank)]
        var subjects: Set<String> = [unit.rawValue]
        if let weak = signal.terms["weak_link_unit"].flatMap(Unit.init),
            let weakRank = signal.values.int("weak_link_rank"),
            let weakValue = signal.values["weak_link_value"]
        {
            rows.append(row(weak, value: weakValue, rank: weakRank))
            subjects.insert(weak.rawValue)
        }
        let recordRank = context.recordRank.flatMap { position in
            // A position over a different set of games would contradict the record beside it.
            position.games == signal.games
                ? (position.tied ? "T-" : "") + ordinal(position.rank) : nil
        }
        rows.append(TeamStorylineRow(label: "Record", value: record, rank: recordRank))

        return Wording(
            headline: headline, rows: rows,
            note: "Other \(tier)-five \(unit.plural): \(peers) combined", subjects: subjects)
    }

    private static func recordVsScoring(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let record = recordText(signal.values),
            let wins = signal.values.int("wins"),
            let losses = signal.values.int("losses"),
            let expected = signal.values["expected_wins"],
            let scored = signal.values.int("points_for"),
            let allowed = signal.values.int("points_against")
        else { return nil }

        let headline: String
        if wins > losses && scored < allowed {
            headline = context.tense(
                "A winning record despite being outscored.",
                "Finished with a winning record despite being outscored.")
        } else if losses > wins && scored > allowed {
            headline = context.tense(
                "A losing record despite outscoring opponents.",
                "Finished with a losing record despite outscoring opponents.")
        } else if Double(wins) > expected {
            headline = context.tense(
                "More wins than the scoring points to.",
                "Won more games than the scoring pointed to.")
        } else {
            headline = context.tense(
                "Fewer wins than the scoring points to.",
                "Won fewer games than the scoring pointed to.")
        }
        return Wording(
            headline: headline,
            rows: [
                TeamStorylineRow(label: "Record", value: record, rank: nil),
                TeamStorylineRow(label: "Points scored", value: String(scored), rank: nil),
                TeamStorylineRow(label: "Points allowed", value: String(allowed), rank: nil),
                TeamStorylineRow(
                    label: context.tense(
                        "Wins the scoring points to", "Wins the scoring pointed to"),
                    value: oneDecimal(expected), rank: nil),
            ],
            subjects: [signal.kind.rawValue])
    }

    private static func lopsided(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let best = signal.terms["best_unit"].flatMap(Unit.init),
            let worst = signal.terms["worst_unit"].flatMap(Unit.init),
            let bestRank = signal.values.int("best_rank"),
            let worstRank = signal.values.int("worst_rank"),
            let bestValue = signal.values["best_value"],
            let worstValue = signal.values["worst_value"]
        else { return nil }
        let verb = context.tense("Ranks", "Ranked")
        return Wording(
            headline:
                "\(verb) \(ordinal(bestRank)) in \(best.lowercaseLabel) and \(ordinal(worstRank)) in \(worst.lowercaseLabel).",
            rows: [
                row(best, value: bestValue, rank: bestRank),
                row(worst, value: worstValue, rank: worstRank),
            ],
            subjects: [best.rawValue, worst.rawValue])
    }

    private static func oneScore(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let record = recordText(signal.values),
            let overall = signal.values["overall_win_pct"]
        else { return nil }
        // The rest of the schedule is what makes the one-score record stand out. Files built
        // before the overall record was published fall back to the win rate alone.
        guard let rest = restRecord(signal.values) else {
            return Wording(
                headline: context.tense(
                    "\(record) in one-score games.", "Went \(record) in one-score games."),
                rows: [
                    TeamStorylineRow(label: "One-score games", value: record, rank: nil),
                    TeamStorylineRow(
                        label: "Win rate, all games", value: percent(overall), rank: nil),
                ],
                subjects: [signal.kind.rawValue])
        }
        return Wording(
            headline: context.tense(
                "\(record) in one-score games, \(rest) in the rest.",
                "Went \(record) in one-score games and \(rest) in the rest."),
            rows: [
                TeamStorylineRow(label: "One-score games", value: record, rank: nil),
                TeamStorylineRow(label: "Other games", value: rest, rank: nil),
            ],
            subjects: [signal.kind.rawValue])
    }

    /// The overall record minus the one-score games, or nil without an overall record.
    private static func restRecord(_ values: [String: Double]) -> String? {
        guard let wins = values.int("overall_wins"), let losses = values.int("overall_losses"),
            let closeWins = values.int("wins"), let closeLosses = values.int("losses")
        else { return nil }
        let ties = (values.int("overall_ties") ?? 0) - (values.int("ties") ?? 0)
        return recordText([
            "wins": Double(wins - closeWins), "losses": Double(losses - closeLosses),
            "ties": Double(ties),
        ])
    }

    private static func turnoverExtreme(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let tier = signal.terms["tier"],
            let perGame = signal.values["per_game"],
            let rank = signal.values.int("rank"),
            let margin = signal.values.int("margin")
        else { return nil }
        let subject = "\(tier)-three turnover margin."
        return Wording(
            headline: context.tense("A \(subject)", "Finished with a \(subject)"),
            rows: [
                row(.turnoverMargin, value: perGame, rank: rank),
                TeamStorylineRow(
                    label: "Takeaways minus giveaways",
                    value: margin > 0 ? "+\(margin)" : String(margin), rank: nil),
            ],
            subjects: [Unit.turnoverMargin.rawValue])
    }

    private static func bigMove(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let metric = signal.terms["metric"].flatMap(Unit.init),
            let prior = signal.numbers.int("prior_season"),
            let rank = signal.values.int("rank"),
            let priorRank = signal.values.int("prior_rank"),
            let value = signal.values["value"],
            let priorValue = signal.values["prior_value"]
        else { return nil }
        let improved = rank < priorRank
        let place = rankText(rank, tied: signal.values["tied"] == 1)
        let priorPlace = rankText(priorRank, tied: signal.values["prior_tied"] == 1)
        // Naming the unit as well lets this stand in for a thread that only restates the
        // current rank; a thread that adds last season still shows after a current-rank lead.
        let subjects: Set<String> = ["move:\(metric.rawValue)", metric.rawValue]

        if metric == .winPct {
            // A record move is told with the records themselves; a file without them has
            // nothing worth saying, since a record rank alone reads as jargon.
            guard let record = recordText(signal.values),
                let priorRecord = recordText(signal.values, prefix: "prior_")
            else { return nil }
            let direction = improved ? "up" : "down"
            return Wording(
                headline: context.tense(
                    "\(record), \(direction) from \(priorRecord) in \(prior).",
                    "Finished \(record), \(direction) from \(priorRecord) in \(prior)."),
                rows: [
                    TeamStorylineRow(
                        label: "Record, \(context.season)", value: record, rank: place),
                    TeamStorylineRow(
                        label: "Record, \(prior)", value: priorRecord, rank: priorPlace),
                ],
                subjects: subjects)
        }

        let verb = context.tense(improved ? "up" : "down", improved ? "rose" : "fell")
        let line = "\(metric.moveName) \(verb) from \(priorPlace) in \(prior)"
        return Wording(
            headline: "\(line) to \(place).",
            line: line,
            rows: [
                TeamStorylineRow(
                    label: "\(metric.label), \(context.season)", value: metric.format(value),
                    rank: place),
                TeamStorylineRow(
                    label: "\(metric.label), \(prior)", value: metric.format(priorValue),
                    rank: priorPlace),
            ],
            subjects: subjects)
    }

    private static func trajectory(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let early = recordText(signal.values, prefix: "early_"),
            let recent = recordText(signal.values, prefix: "recent_"),
            let earlyDiff = signal.values["early_point_diff_per_game"],
            let recentDiff = signal.values["recent_point_diff_per_game"],
            let window = signal.numbers.int("recent_games")
        else { return nil }
        return Wording(
            headline: context.tense(
                "\(early) early, \(recent) over the last \(window) games.",
                "Started \(early) and closed \(recent)."),
            rows: [
                TeamStorylineRow(label: "Earlier games", value: early, rank: nil),
                TeamStorylineRow(label: "Last \(window) games", value: recent, rank: nil),
                TeamStorylineRow(
                    label: "Point margin, earlier", value: signedPerGame(earlyDiff), rank: nil),
                TeamStorylineRow(
                    label: "Point margin, last \(window)", value: signedPerGame(recentDiff),
                    rank: nil),
            ],
            subjects: ["form"])
    }

    private static func streak(_ signal: TeamSignal, _ context: Context) -> Wording? {
        guard let length = signal.values.int("length"), let result = signal.terms["result"] else {
            return nil
        }
        let run = "\(length) straight \(result == "win" ? "wins" : "losses")"
        return Wording(
            headline: context.tense("\(run).", "Ended with \(run)."),
            rows: [
                TeamStorylineRow(
                    label: context.tense("Current streak", "Closing streak"),
                    value: "\(result == "win" ? "W" : "L")\(length)", rank: nil)
            ],
            subjects: ["form"])
    }

    // MARK: Units

    /// A measured side of the ball. Raw values match the file's unit and metric ids.
    private enum Unit: String {
        case pointsScored = "points_scored"
        case pointsAllowed = "points_allowed"
        case turnoverMargin = "turnover_margin"
        case offensiveEpa = "offensive_epa"
        case defensiveEpa = "defensive_epa"
        case winPct = "win_pct"

        var label: String {
            switch self {
            case .pointsScored: "Points scored"
            case .pointsAllowed: "Points allowed"
            case .turnoverMargin: "Turnover margin"
            case .offensiveEpa: "Offensive EPA"
            case .defensiveEpa: "EPA allowed"
            case .winPct: "Win rate"
            }
        }

        var lowercaseLabel: String {
            switch self {
            case .offensiveEpa: "offensive EPA"
            case .defensiveEpa: "EPA allowed"
            default: label.lowercased()
            }
        }

        var noun: String {
            switch self {
            case .pointsScored: "scoring offense"
            case .pointsAllowed: "scoring defense"
            case .turnoverMargin: "turnover margin"
            case .offensiveEpa: "offense by EPA"
            case .defensiveEpa: "defense by EPA"
            case .winPct: "record"
            }
        }

        var plural: String {
            switch self {
            case .pointsScored: "offenses"
            case .pointsAllowed: "defenses"
            case .turnoverMargin: "turnover margins"
            case .offensiveEpa: "offenses by EPA"
            case .defensiveEpa: "defenses by EPA"
            case .winPct: "records"
            }
        }

        var moveName: String {
            switch self {
            case .pointsScored: "Scoring offense"
            case .pointsAllowed: "Scoring defense"
            case .turnoverMargin: "Turnover margin"
            case .offensiveEpa: "Offense by EPA"
            case .defensiveEpa: "Defense by EPA"
            case .winPct: "Record"
            }
        }

        func format(_ value: Double) -> String {
            switch self {
            case .pointsScored, .pointsAllowed: "\(oneDecimal(value)) / game"
            case .turnoverMargin, .offensiveEpa, .defensiveEpa: signedPerGame(value)
            case .winPct: percent(value)
            }
        }
    }

    private static func row(_ unit: Unit, value: Double, rank: Int) -> TeamStorylineRow {
        TeamStorylineRow(label: unit.label, value: unit.format(value), rank: ordinal(rank))
    }

    private static func rankText(_ rank: Int, tied: Bool) -> String {
        (tied ? "T-" : "") + ordinal(rank)
    }

    private static func recordText(_ values: [String: Double], prefix: String = "") -> String? {
        guard let wins = values.int(prefix + "wins"), let losses = values.int(prefix + "losses")
        else { return nil }
        let ties = values.int(prefix + "ties") ?? 0
        return ties > 0 ? "\(wins)-\(losses)-\(ties)" : "\(wins)-\(losses)"
    }

    private static func oneDecimal(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func signedPerGame(_ value: Double) -> String {
        "\(value > 0 ? "+" : "")\(oneDecimal(value)) / game"
    }

    private static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

extension [String: Double] {
    fileprivate func int(_ key: String) -> Int? {
        self[key].flatMap { Int(exactly: $0.rounded()) }
    }
}
