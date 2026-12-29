import Foundation

/// News about teams the reader doesn't follow, shown apart under each day of the feed.
enum FeedHighlights {
    static let perDay = 3

    /// Only a list that asked for highlights holds news from outside its scope.
    static func isHighlight(_ event: TeamEvent, in scope: FeedScope) -> Bool {
        scope != .all && !scope.includes(event.teamId)
    }

    /// Keeps the first few highlights recorded on each day, in the order given.
    static func capped(_ events: [TeamEvent], in scope: FeedScope, calendar: Calendar = .current)
        -> [TeamEvent]
    {
        var counts: [Date: Int] = [:]
        return events.filter { event in
            guard isHighlight(event, in: scope) else { return true }
            let day = calendar.startOfDay(for: event.recordTime)
            counts[day, default: 0] += 1
            return counts[day, default: 0] <= perDay
        }
    }
}
