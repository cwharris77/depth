import Foundation

/// The short lines the team wristband prints under its cells.
enum WristbandCopy {
    /// A personnel code in plain words: "11" on offense is "1 back, 1 tight end", "4-2-5" on
    /// defense is "5 defensive backs". Nil for a code in any other shape.
    static func personnel(_ code: String, unit: Unit) -> String? {
        switch unit {
        case .offense:
            let digits = code.compactMap(\.wholeNumberValue)
            guard code.count == 2, digits.count == 2 else { return nil }
            return
                "\(count(digits[0], "back", "backs")), \(count(digits[1], "tight end", "tight ends"))"
        case .defense:
            let parts = code.split(separator: "-").map { Int($0) }
            guard parts.count == 3, let backs = parts[2] else { return nil }
            return count(backs, "defensive back", "defensive backs")
        case .special:
            return nil
        }
    }

    static func formationTitle(_ formation: TeamFormation) -> String {
        formation.unit == .offense
            ? "\(alignmentLabel(formation.chartedAlignment)) \(formation.personnel)"
            : "\(formation.alignment) \(formation.personnel)"
    }

    static func share(_ formation: TeamFormation) -> String {
        formation.pct == 0 ? "<1%" : "\(formation.pct)%"
    }

    /// "vs LAR, Dec 25", or the season when no game is left to play.
    static func schedule(_ schedule: TeamSchedule, now: Date) -> String {
        guard let game = schedule.nextGame(now: now), let opponent = game.opponent else {
            return "\(schedule.season) season"
        }
        let matchup = "\(game.isHome || game.isNeutralSite ? "vs" : "at") \(opponent.abbrev)"
        guard let day = game.date.flatMap(shortDay) else { return matchup }
        return "\(matchup), \(day)"
    }

    /// The record once a game has been played, else the season.
    static func record(_ schedule: TeamSchedule) -> String {
        schedule.recordSummary == nil ? "\(schedule.season) season" : schedule.regularSeasonRecord
    }

    /// "2026-12-25" as "Dec 25", read as a calendar day with no time zone shift.
    private static func shortDay(_ date: String) -> String? {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        let months = [
            "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
        ]
        guard parts.count == 3, months.indices.contains(parts[1] - 1) else { return nil }
        return "\(months[parts[1] - 1]) \(parts[2])"
    }

    private static func count(_ value: Int, _ one: String, _ many: String) -> String {
        switch value {
        case 0: "no \(many)"
        case 1: "1 \(one)"
        default: "\(value) \(many)"
        }
    }
}
