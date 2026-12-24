import Foundation

/// A team's events arranged for the feed: what leads, what is new since the last visit, and
/// what came before it.
struct FeedDigest: Equatable, Sendable {
    enum Lead: Equatable, Sendable {
        /// Lineup changes, one per slot, in the order they page.
        case lineup([TeamEvent])
        case headline(TeamEvent)

        var events: [TeamEvent] {
            switch self {
            case .lineup(let events): events
            case .headline(let event): [event]
            }
        }
    }

    enum Row: Equatable, Identifiable, Sendable {
        case event(TeamEvent)
        case backupMoves([TeamEvent])

        var id: String {
            switch self {
            case .event(let event): event.id
            case .backupMoves(let events): "backup-\(events.first?.id ?? "")"
            }
        }
    }

    struct Day: Equatable, Identifiable, Sendable {
        let id: Date
        let title: String
        let rows: [Row]
    }

    /// With no visit to go by, this much counts as new.
    static let firstVisitWindow: TimeInterval = 7 * 24 * 60 * 60

    let lead: Lead?
    let new: [Day]
    let earlier: [Day]
    /// "You were here Tuesday". Nil on a first visit and for a team that isn't the favorite.
    let marker: String?

    static func make(
        events: [TeamEvent], since visit: FeedVisits.Visit?, now: Date,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> FeedDigest {
        let new = events.filter { isNew($0, since: visit, now: now) }
        let newIds = Set(new.map(\.id))
        let lead = lead(from: new)
        let leadIds = Set(lead?.events.map(\.id) ?? [])
        func days(_ events: [TeamEvent]) -> [Day] {
            TeamFeedDay.group(
                events.sorted { $0.occurredAt > $1.occurredAt }, now: now, calendar: calendar,
                locale: locale
            ).map { Day(id: $0.id, title: $0.title, rows: rows($0.events)) }
        }
        return FeedDigest(
            lead: lead,
            new: days(new.filter { !leadIds.contains($0.id) }),
            earlier: days(events.filter { !newIds.contains($0.id) }),
            marker: visit.map {
                "You were here "
                    + when($0.endedAt, now: now, calendar: calendar, locale: locale)
            })
    }

    /// Whether the tab wears its dot. Backup moves alone never light it.
    static func hasNews(_ events: [TeamEvent], since visit: FeedVisits.Visit?, now: Date) -> Bool {
        events.contains { !$0.isBackupMove && isNew($0, since: visit, now: now) }
    }

    private static func isNew(_ event: TeamEvent, since visit: FeedVisits.Visit?, now: Date)
        -> Bool
    {
        if let visit { return event.recordTime > visit.seenThrough }
        return now.timeIntervalSince(event.occurredAt) <= firstVisitWindow
    }

    private static func lead(from new: [TeamEvent]) -> Lead? {
        let newestFirst = new.sorted {
            ($0.occurredAt, $0.recordTime) > ($1.occurredAt, $1.recordTime)
        }
        var slots: Set<String> = []
        let lineup =
            newestFirst
            .filter { $0.isLineupChange && slots.insert($0.lineupSlot).inserted }
        if !lineup.isEmpty {
            return .lineup(stableSorted(lineup, by: \.lineupOrder))
        }
        return stableSorted(newestFirst.filter { !$0.isBackupMove }, by: \.feedRank).first
            .map(Lead.headline)
    }

    private static func rows(_ events: [TeamEvent]) -> [Row] {
        let backups = events.filter(\.isBackupMove)
        let ranked = stableSorted(events.filter { !$0.isBackupMove }, by: \.feedRank)
        return ranked.map(Row.event) + (backups.isEmpty ? [] : [.backupMoves(backups)])
    }

    private static func stableSorted(_ events: [TeamEvent], by rank: (TeamEvent) -> Int)
        -> [TeamEvent]
    {
        events.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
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
    fileprivate var lineupSlot: String {
        let position = payload.position ?? id
        guard position.uppercased() == "WR" else { return position }
        return "\(position)-\(payload.starterId ?? payload.previousPlayerId ?? playerId ?? id)"
    }

    fileprivate var lineupOrder: Int {
        guard type == "starter_availability" else { return 1 }
        return payload.direction == "back" ? 2 : 0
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
        default: 6
        }
    }
}
