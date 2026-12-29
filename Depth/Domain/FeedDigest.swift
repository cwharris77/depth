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
    /// "Nothing new since Thursday", once the newest story is a few days old.
    var quiet: String?

    /// The story at the top of the list.
    var first: TeamEvent? { (new.first ?? earlier.first)?.sections.first?.events.first }

    static func make(
        events: [TeamEvent], since visit: FeedVisits.Visit?, hasMore: Bool, now: Date,
        calendar: Calendar = .current, locale: Locale = .current, gathersOlder: Bool = true,
        isLeague: (TeamEvent) -> Bool = { _ in false }
    ) -> FeedDigest {
        // One import records a team's events together, so the biggest goes first among those.
        let ordered = events.enumerated().sorted {
            if $0.element.recordTime != $1.element.recordTime {
                return $0.element.recordTime > $1.element.recordTime
            }
            return ($0.element.kind.rawValue, $0.offset) < ($1.element.kind.rawValue, $1.offset)
        }.map(\.element)
        let new = ordered.filter { event in
            visit.map { event.recordTime > $0.seenThrough } ?? true
        }
        let earlier = Array(ordered.dropFirst(new.count))
        func days(_ events: [TeamEvent]) -> [TeamFeedDay] {
            TeamFeedDay.group(
                events, by: { $0.recordTime }, now: now, calendar: calendar, locale: locale)
        }
        func folded(_ days: [TeamFeedDay]) -> [TeamFeedDay] {
            gathersOlder
                ? foldingOlder(days, now: now, calendar: calendar, locale: locale) : days
        }
        let newDays =
            new.isEmpty
            ? [] : folded(leadingWithStarters(days(new), calendar: calendar, isLeague: isLeague))
        let earlierDays =
            new.isEmpty
            ? leadingWithStarters(days(earlier), calendar: calendar, isLeague: isLeague)
            : days(earlier)
        return FeedDigest(
            new: newDays,
            // One heading for the older news, on whichever side of the line it begins.
            earlier: newDays.contains(where: \.isOlder) ? earlierDays : folded(earlierDays),
            marker: earlier.isEmpty && hasMore
                ? nil
                : visit.map {
                    "You were here "
                        + when($0.endedAt, now: now, calendar: calendar, locale: locale)
                },
            quiet: ordered.first.flatMap {
                quiet(since: $0.recordTime, now: now, calendar: calendar, locale: locale)
            })
    }

    private static func quiet(
        since date: Date, now: Date, calendar: Calendar, locale: Locale
    ) -> String? {
        let age = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day
        guard let age, age >= 3 else { return nil }
        return "No big news since "
            + when(date, now: now, calendar: calendar, locale: locale) + "."
    }

    /// Days past the fresh ones become one, each of its rows saying its own date.
    private static func foldingOlder(
        _ days: [TeamFeedDay], now: Date, calendar: Calendar, locale: Locale
    ) -> [TeamFeedDay] {
        let cutoff = calendar.startOfDay(
            for: FeedRetention.start(days: FeedRetention.freshDays, now: now))
        guard let first = days.firstIndex(where: { $0.id < cutoff }) else { return days }
        let old = days[first...]
        let style = Date.FormatStyle(
            locale: locale, calendar: calendar, timeZone: calendar.timeZone
        ).month(.abbreviated).day()
        let dates = old.flatMap { day in
            day.events.map { ($0.id, $0.recordTime.formatted(style)) }
        }
        // A season runs into the next winter, so it is told apart from March.
        func season(_ date: Date) -> Int {
            let parts = calendar.dateComponents([.year, .month], from: date)
            return (parts.year ?? 0) - ((parts.month ?? 0) < 3 ? 1 : 0)
        }
        let isThisSeason = old.allSatisfy { season($0.id) == season(now) }
        let joined = TeamFeedDay(
            id: days[first].id, title: isThisSeason ? "Earlier this season" : "Earlier",
            events: old.flatMap(\.events),
            otherDays: Dictionary(dates) { first, _ in first }, isOlder: true)
        return Array(days[..<first]) + [joined]
    }

    /// Where the newest days hold only backup moves, puts those under the next day with bigger
    /// news, so the list opens on that. News over a week older stays below them.
    private static func leadingWithStarters(
        _ days: [TeamFeedDay], calendar: Calendar, isLeague: (TeamEvent) -> Bool
    ) -> [TeamFeedDay] {
        guard
            let lead = days.firstIndex(where: {
                $0.events.contains { $0.kind != .depth && !isLeague($0) }
            }),
            lead > 0,
            let age = calendar.dateComponents([.day], from: days[lead].id, to: days[0].id).day,
            age <= FeedRetention.shortDays
        else { return days }
        let day = days[lead]
        // League news stays on its own day, which is what its daily limit counts by.
        var league: [TeamFeedDay] = []
        var quiet: [TeamFeedDay] = []
        for passed in days[..<lead] {
            for isLeagueNews in [true, false] {
                let events = passed.events.filter { isLeague($0) == isLeagueNews }
                guard !events.isEmpty else { continue }
                let part = TeamFeedDay(id: passed.id, title: passed.title, events: events)
                if isLeagueNews { league.append(part) } else { quiet.append(part) }
            }
        }
        guard !quiet.isEmpty else { return days }
        let titles = quiet.flatMap { day in day.events.map { ($0.id, day.title) } }
        let joined = TeamFeedDay(
            id: day.id, title: day.title, events: quiet.flatMap(\.events) + day.events,
            otherDays: Dictionary(titles) { first, _ in first })
        return league + [joined] + days[(lead + 1)...]
    }

    /// The chart reports a backup's change of position as leaving one spot and joining another.
    /// One import's pair becomes the event for the spot he joined. `recorded` is every event
    /// read, so one that is no longer shown still counts toward what the import said.
    static func joiningSwitches(_ events: [TeamEvent], recorded: [TeamEvent]) -> [TeamEvent] {
        struct Move: Hashable {
            let teamId: String
            let playerId: String
            let recordTime: Date
        }
        func move(_ event: TeamEvent) -> Move? {
            guard event.type == "depth_change", let playerId = event.playerId else { return nil }
            return Move(teamId: event.teamId, playerId: playerId, recordTime: event.recordTime)
        }
        let left = Dictionary(
            grouping: recorded.filter {
                $0.payload.depthRank == nil && $0.payload.previousDepthRank != nil
            }, by: move)
        let joined = Dictionary(
            grouping: recorded.filter {
                $0.payload.depthRank != nil && $0.payload.previousDepthRank == nil
            }, by: move)
        let shown = Set(events.map(\.id))
        var spots: [String: TeamEvent.LeftSpot] = [:]
        for case (let move?, let old) in left {
            guard old.count == 1, let new = joined[move], new.count == 1,
                shown.contains(old[0].id), shown.contains(new[0].id),
                let position = old[0].payload.position,
                // A returner has the job besides his position, so losing it is not a switch.
                let unit = Position(chartKey: position)?.unit, unit != .special,
                new[0].payload.position.flatMap(Position.init(chartKey:))?.unit == unit
            else { continue }
            spots[new[0].id] = .init(eventId: old[0].id, position: position)
        }
        let told = Set(spots.values.map(\.eventId))
        return events.filter { !told.contains($0.id) }.map { event in
            var event = event
            event.leftSpot = spots[event.id]
            return event
        }
    }

    /// Whether the tab wears its dot, which only a headline lights.
    static func hasNews(_ events: [TeamEvent], since visit: FeedVisits.Visit?, now: Date) -> Bool {
        events.contains { event in
            guard FeedEventKinds.headlines.contains(event) else { return false }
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
    var kind: FeedKind { FeedKind(type: type) }
    var isLineupChange: Bool { type == "starter_change" || type == "starter_availability" }

    /// The starting spot a lineup change is about. A chart lists three starting receivers at one
    /// position, so theirs is told apart by who held it.
    var lineupSlot: String {
        let position = payload.position ?? id
        guard position.uppercased() == "WR" else { return position }
        return "\(position)-\(payload.starterId ?? payload.previousPlayerId ?? playerId ?? id)"
    }
}
