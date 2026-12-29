import Foundation

/// News about teams the reader doesn't follow, shown apart under each day of the feed.
enum FeedHighlights {
    /// How many a day shows before the reader asks for the rest.
    static let perDay = 3

    /// Only a list that asked for highlights holds news from outside its scope.
    static func isHighlight(_ event: TeamEvent, in scope: FeedScope) -> Bool {
        scope != .all && !scope.includes(event.teamId)
    }

    /// The biggest news first, keeping the order given among equals.
    static func ranked(_ events: [TeamEvent]) -> [TeamEvent] {
        events.enumerated().sorted {
            (rank($0.element), $0.offset) < (rank($1.element), $1.offset)
        }.map(\.element)
    }

    private static func rank(_ event: TeamEvent) -> Int {
        let isStar = event.payload.isStar == true
        let isQuarterback = event.payload.position == "QB"
        return switch event.type {
        case "trade", "signing", "cut": isStar ? 0 : 6
        case "record_chase", "historic_week": 1
        case "starter_change": isQuarterback ? 2 : 5
        case "starter_availability": isStar ? 3 : 4
        default: 7
        }
    }
}
