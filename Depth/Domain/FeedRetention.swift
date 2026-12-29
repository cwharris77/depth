import Foundation

/// How long the feed keeps an event, and which events a later one has made untrue.
enum FeedRetention {
    /// News worth reading weeks later. Everything else, including types this build doesn't
    /// know, stays only for `shortDays`.
    static let lastingTypes = ["starter_change", "trade", "record_chase", "historic_week"]
    /// Also lasting where the feed keeps a year of news.
    static let rosterTypes = ["signing", "cut"]
    static let shortDays = 7
    static let longDays = 30
    static let yearDays = 365
    /// How long news about a team the reader doesn't follow is shown.
    static let highlightDays = 14
    /// News older than this is listed together rather than by day.
    static let freshDays = 14

    static func start(days: Int, now: Date) -> Date {
        now.addingTimeInterval(-Double(days) * 24 * 60 * 60)
    }

    static func keptTypes(keepsYear: Bool) -> [String] {
        keepsYear ? lastingTypes + rosterTypes : lastingTypes
    }

    static func keptDays(keepsYear: Bool) -> Int { keepsYear ? yearDays : longDays }

    static func keeps(_ event: TeamEvent, now: Date, keepsYear: Bool = false) -> Bool {
        let days =
            keptTypes(keepsYear: keepsYear).contains(event.type)
            ? keptDays(keepsYear: keepsYear) : shortDays
        return event.recordTime >= start(days: days, now: now)
    }

    /// Practice squad moves are signings and cuts that aren't lasting news. A player signed off
    /// a practice squad to the roster isn't one, so the scope's first word matters.
    static func isPracticeSquad(_ event: TeamEvent) -> Bool {
        guard let scope = event.payload.scope?.lowercased(), scope.contains("practice squad")
        else { return false }
        return scope.hasPrefix(event.type == "cut" ? "from " : "to ")
    }

    /// Leaves out what a newer event says is over: a player's old injury status, a backup's old
    /// rank, and a starter's absence once he is back or replaced for good. A spot whose
    /// newer event names the same player loses the older one, which tells the same news.
    static func current(_ events: [TeamEvent]) -> [TeamEvent] {
        let newestFirst = events.enumerated().sorted {
            ($1.element.recordTime, $0.offset) < ($0.element.recordTime, $1.offset)
        }.map(\.element)
        var told: [String: String?] = [:]
        var outdated: Set<String> = []
        for event in newestFirst {
            guard let subject = subject(of: event) else { continue }
            if let newer = told[subject],
                !lastingTypes.contains(event.type)
                    || (event.playerId != nil && newer == event.playerId)
            {
                outdated.insert(event.id)
            }
            told[subject] = .some(event.playerId)
        }
        return events.filter { !outdated.contains($0.id) }
    }

    /// What the event reports the state of. Nil when it stays true whatever happens next.
    private static func subject(of event: TeamEvent) -> String? {
        switch event.type {
        case "starter_change", "starter_availability":
            return "lineup-\(event.teamId)-\(event.lineupSlot)"
        case "injury_change":
            return event.playerId.map { "injury-\($0)" }
        case "depth_change":
            return event.playerId.map { "depth-\($0)-\(event.payload.position ?? "")" }
        default: return nil
        }
    }
}
