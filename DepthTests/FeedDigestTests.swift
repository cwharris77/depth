import Foundation
import Testing

@testable import Depth

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}()
private let locale = Locale(identifier: "en_US")
// 2026-10-20 15:00 UTC, a Tuesday.
private let now = Date(timeIntervalSince1970: 1_792_508_400)
private func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }

private func event(
    _ id: String, _ type: String, hoursAgo: Double = 1, recordedHoursAgo: Double? = nil,
    position: String? = nil, direction: String? = nil, starter: String? = nil,
    previous: String? = nil, team: String = "seahawks", player: String? = nil
) -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.direction = direction
    payload.starterId = starter
    payload.previousPlayerId = previous
    return TeamEvent(
        id: id, type: type, tier: "everything", teamId: team, playerId: player ?? "p-\(id)",
        headline: id, detail: nil, payload: payload, source: "espn_injuries",
        occurredAt: ago(hoursAgo), recordedAt: ago(recordedHoursAgo ?? hoursAgo))
}

private func digest(_ events: [TeamEvent], visitHoursAgo: Double? = 48, hasMore: Bool = false)
    -> FeedDigest
{
    FeedDigest.make(
        events: events,
        since: visitHoursAgo.map { .init(seenThrough: ago($0), endedAt: ago($0)) },
        hasMore: hasMore, now: now, calendar: utc, locale: locale)
}

private func ids(_ days: [TeamFeedDay]) -> [String] { days.flatMap(\.events).map(\.id) }

@Test func theFeedRunsInTheOrderThingsWereRecorded() {
    let result = digest(
        [
            event("late trade", "trade", hoursAgo: 60, recordedHoursAgo: 1),
            event("injury", "injury_change", hoursAgo: 2),
            event("seen", "cut", hoursAgo: 30),
        ], visitHoursAgo: 20)
    #expect(ids(result.new) == ["late trade", "injury"])
    #expect(result.new.map(\.title) == ["Today"])
    #expect(ids(result.earlier) == ["seen"])
}

/// Every type the server writes today outranks one this build doesn't know.
@Test func oneImportListsItsBiggestNewsFirst() {
    let types = [
        "depth_change", "something_new", "good_week", "cut", "injury_change", "record_chase",
        "trade", "starter_change",
    ]
    let result = digest(types.map { event($0, $0) })
    #expect(
        ids(result.new) == [
            "starter_change", "trade", "record_chase", "injury_change", "cut", "good_week",
            "something_new", "depth_change",
        ])
}

@Test func aDayIsDividedByKindWithTheBiggestNewsFirst() {
    let day = digest([
        event("hurt", "injury_change", hoursAgo: 1), event("cut", "cut", hoursAgo: 2),
        event("trade", "trade", hoursAgo: 3), event("signed", "signing", hoursAgo: 4),
    ]).new[0]
    #expect(day.sections.map(\.kind) == [.trades, .injuries, .transactions])
    #expect(day.sections.map { $0.events.map(\.id) } == [["trade"], ["hurt"], ["cut", "signed"]])
}

@Test func theMarkerSaysWhen() {
    #expect(digest([], visitHoursAgo: 2).marker == "You were here earlier today")
    #expect(digest([], visitHoursAgo: 20).marker == "You were here yesterday")
    #expect(digest([], visitHoursAgo: 72).marker == "You were here Saturday")
    #expect(digest([], visitHoursAgo: 24 * 7).marker == "You were here October 13")
    #expect(digest([], visitHoursAgo: nil).marker == nil)
}

@Test func theMarkerWaitsForThePageItBelongsOn() {
    let new = event("a", "trade")
    #expect(digest([new], hasMore: true).marker == nil)
    #expect(digest([new], hasMore: false).marker != nil)
    #expect(digest([new, event("b", "trade", hoursAgo: 60)], hasMore: true).marker != nil)
}

private func current(_ events: [TeamEvent]) -> [String] {
    FeedRetention.current(events).map(\.id)
}

@Test func onlyAPlayersLatestStatusStays() {
    let statuses = [
        event("off", "injury_change", hoursAgo: 1, player: "a"),
        event("questionable", "injury_change", hoursAgo: 30, player: "a"),
        event("another", "injury_change", hoursAgo: 40, player: "b"),
        event("up", "depth_change", hoursAgo: 2, position: "LT", player: "a"),
        event("down", "depth_change", hoursAgo: 50, position: "LT", player: "a"),
        event("elsewhere", "depth_change", hoursAgo: 50, position: "RT", player: "a"),
    ]
    #expect(current(statuses) == ["off", "another", "up", "elsewhere"])
}

@Test func aStartersReturnReplacesHisAbsenceButNewStartersStay() {
    let changes = [
        event("back", "starter_availability", hoursAgo: 1, position: "LT", player: "a"),
        event("out", "starter_availability", hoursAgo: 9, position: "LT", player: "b"),
        event("second", "starter_change", hoursAgo: 3, position: "QB", player: "c"),
        event("first", "starter_change", hoursAgo: 90, position: "QB", player: "d"),
        event("elsewhere", "starter_availability", hoursAgo: 9, position: "LT", team: "bills"),
    ]
    #expect(current(changes) == ["back", "second", "first", "elsewhere"])
}

@Test func oneNewStarterIsToldOnce() {
    let changes = [
        event("fills in", "starter_availability", hoursAgo: 1, position: "QB", player: "a"),
        event("named", "starter_change", hoursAgo: 9, position: "QB", player: "a"),
        event("trade", "trade", hoursAgo: 9, player: "a"),
        event("other trade", "trade", hoursAgo: 10, player: "a"),
    ]
    #expect(current(changes) == ["fills in", "trade", "other trade"])
}

@Test func bigNewsOutlastsTheRest() {
    let old = 24.0 * 10
    #expect(FeedRetention.keeps(event("t", "trade", hoursAgo: old), now: now))
    #expect(!FeedRetention.keeps(event("i", "injury_change", hoursAgo: old), now: now))
    #expect(!FeedRetention.keeps(event("n", "something_new", hoursAgo: old), now: now))
    #expect(!FeedRetention.keeps(event("t", "trade", hoursAgo: 24 * 31), now: now))
}

/// No tab repeats another's news, and every type has one.
@Test func everyTypeIsUnderExactlyOneTopic() {
    let types = [
        "starter_change", "starter_availability", "depth_change", "trade", "signing", "cut",
        "injury_change", "record_chase", "historic_week", "good_week", "something_new",
    ]
    for type in types {
        let event = event("e", type)
        let topics = FeedTopic.allCases.filter {
            $0.kinds(in: .team("seahawks")).contains(event)
        }
        #expect(topics == [FeedTopic(event)], "\(type)")
    }
}

@Test func onlyAHeadlineIsNews() {
    #expect(!FeedDigest.hasNews([event("i", "injury_change")], since: nil, now: now))
    #expect(!FeedDigest.hasNews([event("m1", "depth_change")], since: nil, now: now))
    #expect(FeedDigest.hasNews([event("t", "trade")], since: nil, now: now))
    #expect(!FeedDigest.hasNews([event("t", "trade", hoursAgo: 24 * 8)], since: nil, now: now))
}

@Test func aQuickReturnKeepsTheLineWhereItWas() {
    var visits = FeedVisits()
    visits.begin(now: ago(48))
    visits.record([event("a", "trade", hoursAgo: 50)], now: ago(48))
    visits.begin(now: ago(1))
    visits.record([event("b", "trade", hoursAgo: 2)], now: ago(1))
    #expect(visits.previous?.seenThrough == ago(50))
    visits.end(now: ago(0.9))
    visits.begin(now: ago(0.6))
    #expect(visits.previous?.seenThrough == ago(50))
    let isNewVisit = visits.begin(now: now.addingTimeInterval(3600))
    #expect(isNewVisit)
    #expect(visits.previous?.seenThrough == ago(2))
}

@Test func aVisitThatNeverLoadedDoesNotMoveTheLine() {
    var visits = FeedVisits()
    visits.begin(now: ago(48))
    visits.record([event("a", "trade", hoursAgo: 50)], now: ago(48))
    visits.begin(now: ago(5))
    visits.end(now: ago(5))
    visits.begin(now: now)
    #expect(visits.previous?.seenThrough == ago(50))
}

@Test func aDeviceClockSetAheadHidesNothing() {
    var visits = FeedVisits()
    let wrong = now.addingTimeInterval(86_400 * 3)
    visits.begin(now: wrong)
    visits.record([event("a", "trade", hoursAgo: 2)], now: wrong)
    visits.begin(now: now)
    let fresh = event("b", "trade", hoursAgo: 1)
    #expect(FeedDigest.hasNews([fresh], since: visits.previous, now: now))
}
