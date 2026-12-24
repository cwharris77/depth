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
    previous: String? = nil
) -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.direction = direction
    payload.starterId = starter
    payload.previousPlayerId = previous
    return TeamEvent(
        id: id, type: type, tier: "everything", teamId: "seahawks", playerId: "p-\(id)",
        headline: id, detail: nil, payload: payload, source: "espn_injuries",
        occurredAt: ago(hoursAgo), recordedAt: ago(recordedHoursAgo ?? hoursAgo))
}

private func digest(_ events: [TeamEvent], visitHoursAgo: Double? = 48) -> FeedDigest {
    FeedDigest.make(
        events: events,
        since: visitHoursAgo.map { .init(seenThrough: ago($0), endedAt: ago($0)) },
        now: now, calendar: utc, locale: locale)
}

private func ids(_ days: [FeedDigest.Day]) -> [String] { days.flatMap(\.rows).map(\.id) }

@Test func aLineupChangeLeadsOverABiggerHeadline() {
    let result = digest([
        event("trade", "trade"), event("new", "starter_change", hoursAgo: 5, position: "QB"),
    ])
    #expect(result.lead?.events.map(\.id) == ["new"])
    #expect(ids(result.new) == ["trade"], "the lead is not listed again")
}

@Test func lineupPagesRunOutThenNewThenBack() {
    let result = digest([
        event("back", "starter_availability", position: "C", direction: "back", starter: "a"),
        event("new", "starter_change", hoursAgo: 2, position: "QB"),
        event(
            "older out", "starter_availability", hoursAgo: 6, position: "LT", direction: "out",
            starter: "b"),
        event(
            "newer out", "starter_availability", hoursAgo: 3, position: "RT", direction: "out",
            starter: "c"),
    ])
    #expect(result.lead?.events.map(\.id) == ["newer out", "older out", "new", "back"])
}

@Test func onlyTheLatestChangeAtASpotLeads() {
    let result = digest([
        event("back", "starter_availability", position: "LT", direction: "back", starter: "a"),
        event(
            "out", "starter_availability", hoursAgo: 9, position: "LT", direction: "out",
            starter: "a"),
    ])
    #expect(result.lead?.events.map(\.id) == ["back"])
    #expect(ids(result.new) == ["out"])
}

@Test func twoReceiversAreTwoSpots() {
    let result = digest([
        event("w1", "starter_availability", position: "WR", direction: "out", starter: "a"),
        event("w2", "starter_availability", position: "WR", direction: "out", starter: "b"),
    ])
    #expect(result.lead?.events.count == 2)
}

@Test func theHighestRankedEventLeadsWhenNoStarterChanged() {
    let result = digest([
        event("good", "good_week"), event("record", "record_chase", hoursAgo: 8),
        event("injury", "injury_change", hoursAgo: 2),
    ])
    #expect(result.lead == .headline(event("record", "record_chase", hoursAgo: 8)))
}

@Test func backupMovesFoldAndNeverLead() {
    let result = digest([
        event("m1", "depth_change"), event("m2", "depth_change", hoursAgo: 2),
    ])
    #expect(result.lead == nil)
    #expect(result.new.first?.rows.count == 1)
    #expect(!FeedDigest.hasNews([event("m1", "depth_change")], since: nil, now: now))
    #expect(FeedDigest.hasNews([event("t", "trade")], since: nil, now: now))
}

@Test func aDayIsRankedNotJustNewestFirst() {
    let result = digest(
        [
            event("good", "good_week", hoursAgo: 60), event("move", "depth_change", hoursAgo: 61),
            event("unknown", "something_new", hoursAgo: 62),
            event("cut", "cut", hoursAgo: 62.5), event("starter", "starter_change", hoursAgo: 63),
        ], visitHoursAgo: 1)
    #expect(ids(result.earlier) == ["starter", "cut", "good", "unknown", "backup-move"])
}

@Test func anEventRecordedAfterTheVisitIsNewUnderItsOwnDay() {
    let result = digest(
        [
            event("late trade", "trade", hoursAgo: 24, recordedHoursAgo: 2),
            event("injury", "injury_change", hoursAgo: 23, recordedHoursAgo: 1),
            event("seen", "cut", hoursAgo: 25, recordedHoursAgo: 25),
        ], visitHoursAgo: 20)
    #expect(result.lead?.events.map(\.id) == ["late trade"])
    #expect(result.new.map(\.title) == ["Yesterday"])
    #expect(result.earlier.map(\.title) == ["Yesterday"])
}

@Test func theMarkerSaysWhen() {
    #expect(digest([], visitHoursAgo: 2).marker == "You were here earlier today")
    #expect(digest([], visitHoursAgo: 20).marker == "You were here yesterday")
    #expect(digest([], visitHoursAgo: 72).marker == "You were here Saturday")
    #expect(digest([], visitHoursAgo: 24 * 7).marker == "You were here October 13")
    #expect(digest([], visitHoursAgo: nil).marker == nil)
}

@Test func aFirstVisitTreatsTheLastWeekAsNew() {
    let result = digest(
        [event("week", "trade", hoursAgo: 100), event("old", "cut", hoursAgo: 24 * 8)],
        visitHoursAgo: nil)
    #expect(result.lead?.events.map(\.id) == ["week"])
    #expect(ids(result.earlier) == ["old"])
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
    visits.begin(now: now.addingTimeInterval(3600))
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

/// Every type the server writes today has a place; only an unknown one falls to the end.
@Test(arguments: [
    "starter_change", "starter_availability", "trade", "record_chase", "historic_week",
    "injury_change", "signing", "cut", "good_week",
])
func everyKnownTypeOutranksAnUnknownOne(type: String) {
    let result = digest(
        [event("unknown", "something_new", hoursAgo: 60), event("known", type, hoursAgo: 61)],
        visitHoursAgo: 1)
    #expect(ids(result.earlier) == ["known", "unknown"])
}
