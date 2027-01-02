import Foundation

/// Whole days, hours and minutes until a kickoff.
struct KickoffCountdown: Equatable, Sendable {
    let days: Int
    let hours: Int
    let minutes: Int

    /// Nil once the kickoff has arrived.
    init?(until kickoff: Date, now: Date) {
        let seconds = Int(kickoff.timeIntervalSince(now))
        guard seconds > 0 else { return nil }
        days = seconds / 86_400
        hours = seconds % 86_400 / 3_600
        minutes = seconds % 3_600 / 60
    }

    var dayUnit: String { days == 1 ? "day" : "days" }
    var hourUnit: String { hours == 1 ? "hour" : "hours" }

    /// "2 days, 6 hours, 34 minutes", leaving out a leading zero unit.
    var spoken: String {
        var parts: [String] = []
        if days > 0 { parts.append(days == 1 ? "1 day" : "\(days) days") }
        if days > 0 || hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        parts.append(minutes == 1 ? "1 minute" : "\(minutes) minutes")
        return parts.joined(separator: ", ")
    }
}

extension ScheduleGame {
    fileprivate static let easternCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return calendar
    }()

    /// The kickoff instant: `date` plus the scheduled Eastern clock time. Nil when either is
    /// missing or malformed, because a day alone cannot support a countdown.
    var kickoff: Date? {
        guard let date, let kickoffTime else { return nil }
        let day = date.split(separator: "-").compactMap { Int($0) }
        let clock = kickoffTime.split(separator: ":").compactMap { Int($0) }
        guard day.count == 3, clock.count >= 2 else { return nil }
        return Self.easternCalendar.date(
            from: DateComponents(
                year: day[0], month: day[1], day: day[2], hour: clock[0], minute: clock[1]))
    }
}

extension ScheduleGame {
    /// Whole Eastern calendar days until the game's date, for a game with no kickoff time yet.
    /// Nil once the day has passed.
    func daysUntil(now: Date) -> Int? {
        let calendar = Self.easternCalendar
        let day = (date ?? "").split(separator: "-").compactMap { Int($0) }
        guard day.count == 3,
            let start = calendar.date(
                from: DateComponents(year: day[0], month: day[1], day: day[2])),
            let days = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: now), to: start
            ).day, days >= 0
        else { return nil }
        return days
    }
}

extension TeamSchedule {
    /// The first regular-season game still to be played: opponent known, no result, and not
    /// yet kicked off (a game with only a date counts until that Eastern day is over).
    func nextGame(now: Date) -> ScheduleGame? {
        games.first { game in
            guard !game.isBye, game.opponent != nil, game.result == nil else { return false }
            if let kickoff = game.kickoff { return kickoff > now }
            guard let date = game.date else { return false }
            let day = date.split(separator: "-").compactMap { Int($0) }
            guard day.count == 3,
                let start = ScheduleGame.easternCalendar.date(
                    from: DateComponents(year: day[0], month: day[1], day: day[2])),
                let end = ScheduleGame.easternCalendar.date(byAdding: .day, value: 1, to: start)
            else { return false }
            return end > now
        }
    }
}
