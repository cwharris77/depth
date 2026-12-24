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
    previous: String? = nil, team: String = "seahawks"
) -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.direction = direction
    payload.starterId = starter
    payload.previousPlayerId = previous
    return TeamEvent(
        id: id, type: type, tier: "everything", teamId: team, playerId: "p-\(id)",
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

private func replay(_ changes: [TeamEvent], favorite: String? = "seahawks") -> FeedReplay {
    FeedReplay.make(
        changes: changes, since: .init(seenThrough: ago(48), endedAt: ago(48)),
        favoriteId: favorite, now: now)
}

@Test func theFieldPlaysTheLatestUnseenChangeAtEachSpotInTheOrderTheyCame() {
    let result = replay([
        event("back", "starter_availability", position: "LT", direction: "back", starter: "a"),
        event(
            "out", "starter_availability", hoursAgo: 9, position: "LT", direction: "out",
            starter: "a"),
        event("w1", "starter_availability", hoursAgo: 5, position: "WR", starter: "a"),
        event("w2", "starter_availability", hoursAgo: 6, position: "WR", starter: "b"),
        event("seen", "starter_change", hoursAgo: 60, position: "QB"),
        event("not lineup", "trade"),
    ])
    #expect(result.teams.map { $0.changes.map(\.id) } == [["w2", "w1", "back"]])
    #expect(result.teams.first?.isNew == true)
}

@Test func yourTeamPlaysFirstThenTeamsWithSomethingNew() {
    let changes = [
        event("b", "starter_change", hoursAgo: 1, position: "QB", team: "bills"),
        event("j", "starter_change", hoursAgo: 3, position: "QB", team: "jets"),
        event("s", "starter_change", hoursAgo: 90, position: "QB"),
        event("r", "starter_change", hoursAgo: 70, position: "QB", team: "rams"),
    ]
    let result = replay(changes)
    #expect(result.teams.map(\.id) == ["seahawks", "bills", "jets", "rams"])
    #expect(result.teams.map(\.isNew) == [false, true, true, false])
    #expect(
        replay(changes, favorite: nil).teams.map(\.id) == ["bills", "jets", "rams", "seahawks"])
}

@Test func aSeenTeamKeepsItsLatestChangesToReplay() {
    let result = replay([
        event("a", "starter_change", hoursAgo: 60, position: "QB"),
        event("b", "starter_change", hoursAgo: 60, position: "LT"),
        event("old", "starter_change", hoursAgo: 200, position: "RB"),
    ])
    #expect(Set(result.teams[0].changes.map(\.id)) == ["a", "b"])
}

@Test func nextGoesThroughATeamThenOnToTheNextAndEnds() {
    let result = replay([
        event("s1", "starter_change", hoursAgo: 2, position: "QB"),
        event("s2", "starter_change", hoursAgo: 1, position: "LT"),
        event("b", "starter_change", hoursAgo: 1, position: "QB", team: "bills"),
    ])
    let second = result.step(after: .init(teamId: "seahawks", index: 0))
    #expect(second == .init(teamId: "seahawks", index: 1))
    let third = second.flatMap(result.step(after:))
    #expect(third == .init(teamId: "bills", index: 0))
    #expect(third.flatMap(result.step(after:)) == nil)
}

@Test func onlyATopStoryIsNews() {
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
