import Foundation

/// One calendar day of a team's feed: a heading and that day's events in the order given.
struct TeamFeedDay: Equatable, Identifiable {
    /// The start of the day, so the id holds for every event on it.
    let id: Date
    let title: String
    var events: [TeamEvent]
    /// The day each event listed here from another day was recorded, by event id.
    var otherDays: [String: String] = [:]
    /// Gathers the older news, which is listed as one run.
    var isOlder = false
    /// Published stories listed with the day's league news.
    var stories: [PostgameStory] = []

    struct Section: Equatable, Identifiable {
        let kind: FeedKind
        let events: [TeamEvent]
        var id: FeedKind { kind }
    }

    /// The day's events divided by kind, the biggest news first.
    var sections: [Section] {
        let byKind = Dictionary(grouping: events) { FeedKind(type: $0.type) }
        return FeedKind.allCases.compactMap { kind in
            byKind[kind].map { Section(kind: kind, events: $0) }
        }
    }

    /// Splits events, already newest first by `date`, into days in the same order. Today and
    /// yesterday are named; older days carry the weekday and date, and the year only
    /// when it is not the current one.
    static func group(
        _ events: [TeamEvent], by date: (TeamEvent) -> Date = { $0.occurredAt }, now: Date,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> [TeamFeedDay] {
        var days: [(start: Date, events: [TeamEvent])] = []
        for event in events {
            let start = calendar.startOfDay(for: date(event))
            if days.last?.start == start {
                days[days.count - 1].events.append(event)
            } else {
                days.append((start, [event]))
            }
        }
        return days.map {
            TeamFeedDay(
                id: $0.start,
                title: title(for: $0.start, now: now, calendar: calendar, locale: locale),
                events: $0.events)
        }
    }

    static func title(
        for day: Date, now: Date, calendar: Calendar, locale: Locale
    ) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
            calendar.isDate(day, inSameDayAs: yesterday)
        {
            return "Yesterday"
        }
        var style = Date.FormatStyle(
            locale: locale, calendar: calendar, timeZone: calendar.timeZone
        )
        .weekday(.wide).month(.abbreviated).day()
        if calendar.component(.year, from: day) != calendar.component(.year, from: now) {
            style = style.year()
        }
        return day.formatted(style)
    }
}
