import Foundation

/// The feed's events in the order they were recorded, split at the reader's last visit.
struct FeedDigest: Equatable, Sendable {
    /// With no visit to go by, this much counts as new.
    static let firstVisitWindow: TimeInterval = 7 * 24 * 60 * 60

    let new: [TeamFeedDay]
    let earlier: [TeamFeedDay]
    /// "You were here Tuesday". Nil when there is no visit to mark, and while every event
    /// loaded so far is new, since its place is further down.
    let marker: String?

    static func make(
        events: [TeamEvent], since visit: FeedVisits.Visit?, hasMore: Bool, now: Date,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> FeedDigest {
        // One import records a team's events together, so the biggest goes first among those.
        let ordered = events.enumerated().sorted {
            if $0.element.recordTime != $1.element.recordTime {
                return $0.element.recordTime > $1.element.recordTime
            }
            return ($0.element.feedRank, $0.offset) < ($1.element.feedRank, $1.offset)
        }.map(\.element)
        let new = ordered.filter { event in
            visit.map { event.recordTime > $0.seenThrough } ?? true
        }
        let earlier = Array(ordered.dropFirst(new.count))
        func days(_ events: [TeamEvent]) -> [TeamFeedDay] {
            TeamFeedDay.group(
                events, by: { $0.recordTime }, now: now, calendar: calendar, locale: locale)
        }
        return FeedDigest(
            new: days(new), earlier: days(earlier),
            marker: earlier.isEmpty && hasMore
                ? nil
                : visit.map {
                    "You were here "
                        + when($0.endedAt, now: now, calendar: calendar, locale: locale)
                })
    }

    /// Whether the tab wears its dot. Backup moves alone never light it.
    static func hasNews(_ events: [TeamEvent], since visit: FeedVisits.Visit?, now: Date) -> Bool {
        events.contains { event in
            guard !event.isBackupMove else { return false }
            if let visit { return event.recordTime > visit.seenThrough }
            return now.timeIntervalSince(event.occurredAt) <= firstVisitWindow
        }
    }

    private static func when(_ date: Date, now: Date, calendar: Calendar, locale: Locale)
        -> String
    {
        let days =
            calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
            ).day ?? 0
        var style = Date.FormatStyle(
            locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        switch days {
        case ...0: return "earlier today"
        case 1: return "yesterday"
        case 2...6: style = style.weekday(.wide)
        default: style = style.month(.wide).day()
        }
        return date.formatted(style)
    }
}

extension TeamEvent {
    var isBackupMove: Bool { type == "depth_change" }
    var isLineupChange: Bool { type == "starter_change" || type == "starter_availability" }

    /// The starting spot a lineup change is about. A chart lists three starting receivers at one
    /// position, so theirs is told apart by who held it.
    var lineupSlot: String {
        let position = payload.position ?? id
        guard position.uppercased() == "WR" else { return position }
        return "\(position)-\(payload.starterId ?? payload.previousPlayerId ?? playerId ?? id)"
    }

    /// Types this build doesn't know rank just above backup moves.
    fileprivate var feedRank: Int {
        switch type {
        case "starter_availability", "starter_change": 0
        case "trade": 1
        case "record_chase", "historic_week": 2
        case "injury_change": 3
        case "signing", "cut": 4
        case "good_week": 5
        case "depth_change": 7
        default: 6
        }
    }
}
