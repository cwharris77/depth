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

/// The backup moves recorded since then go under that day, each saying when it was.
@Test func startersLeadTheBackupMovesRecordedAfterThem() {
    let result = digest(
        [
            event("today", "depth_change", hoursAgo: 1),
            event("yesterday", "depth_change", hoursAgo: 24),
            event("starter", "starter_change", hoursAgo: 48),
            event("that day", "depth_change", hoursAgo: 48),
            event("day before", "depth_change", hoursAgo: 72),
        ], visitHoursAgo: 100)
    #expect(result.first?.id == "starter")
    #expect(result.new.map(\.title) == ["Sunday, Oct 18", "Saturday, Oct 17"])
    let sections = result.new[0].sections
    #expect(
        sections.map { $0.events.map(\.id) } == [["starter"], ["today", "yesterday", "that day"]])
    #expect(result.new[0].otherDays == ["today": "Today", "yesterday": "Yesterday"])
}

@Test func backupMovesStayWhereTheyAreBehindAStarterOnTheSameDay() {
    let result = digest([
        event("starter", "starter_change", hoursAgo: 1), event("old", "depth_change", hoursAgo: 24),
        event("older", "starter_change", hoursAgo: 47),
    ])
    #expect(result.new.map(\.title) == ["Today", "Yesterday", "Sunday, Oct 18"])
}

/// News the reader has seen, or that is over a week old, doesn't go above what is new.
@Test func backupMovesLeadWhenTheStartersAreOldNews() {
    let seen = digest(
        [event("new", "depth_change"), event("seen", "starter_change", hoursAgo: 30)],
        visitHoursAgo: 20)
    #expect(ids(seen.new) == ["new"])
    #expect(ids(seen.earlier) == ["seen"])
    let old = digest(
        [event("new", "depth_change"), event("old", "starter_change", hoursAgo: 24 * 8)],
        visitHoursAgo: nil)
    #expect(old.new.map(\.title) == ["Today", "Monday, Oct 12"])
    let aWeek = digest(
        [event("new", "depth_change"), event("old", "starter_change", hoursAgo: 24 * 7)],
        visitHoursAgo: nil)
    #expect(aWeek.first?.id == "old")
    let onlyBackups = digest([event("a", "depth_change"), event("b", "depth_change", hoursAgo: 24)])
    #expect(onlyBackups.new.map(\.title) == ["Today", "Yesterday"])
}

@Test func whatHasBeenSeenAlsoOpensOnTheStarters() {
    let result = digest(
        [
            event("backup", "depth_change", hoursAgo: 1),
            event("starter", "starter_change", hoursAgo: 24),
        ], visitHoursAgo: 0)
    #expect(result.new.isEmpty)
    #expect(result.first?.id == "starter")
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

private func move(
    _ id: String, at position: String, from old: Int?, to new: Int?, hoursAgo: Double = 1,
    player: String? = "a"
) -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.previousDepthRank = old
    payload.depthRank = new
    return TeamEvent(
        id: id, type: "depth_change", tier: "everything", teamId: "seahawks", playerId: player,
        headline: id, detail: nil, payload: payload, source: "espn_depth",
        occurredAt: ago(hoursAgo), recordedAt: ago(hoursAgo))
}

@Test func aBackupWhoChangesPositionIsOneRow() {
    let moves = [
        move("left", at: "SS", from: 2, to: nil), move("joined", at: "FS", from: nil, to: 3),
        move("other", at: "FS", from: 3, to: 4, player: "b"),
    ]
    let merged = FeedDigest.joiningSwitches(moves, recorded: moves)
    #expect(merged.map(\.id) == ["joined", "other"])
    #expect(merged[0].leftSpot == .init(eventId: "left", position: "SS"))
    #expect(merged[1].leftSpot == nil)
}

@Test func onlyOneSpotForAnotherInOneImportIsASwitch() {
    let apart = [
        move("left", at: "SS", from: 2, to: nil),
        move("joined", at: "FS", from: nil, to: 3, hoursAgo: 5),
    ]
    #expect(FeedDigest.joiningSwitches(apart, recorded: apart) == apart)
    let two = [
        move("left", at: "SS", from: 2, to: nil), move("joined", at: "FS", from: nil, to: 3),
        move("also", at: "NB", from: nil, to: 2),
    ]
    #expect(FeedDigest.joiningSwitches(two, recorded: two) == two)
    let unnamed = [
        move("left", at: "SS", from: 2, to: nil, player: nil),
        move("joined", at: "FS", from: nil, to: 3, player: nil),
    ]
    #expect(FeedDigest.joiningSwitches(unnamed, recorded: unnamed) == unnamed)
}

@Test func aSwitchIsJoinedOnlyWhileBothHalvesAreCurrent() {
    let left = move("left", at: "SS", from: 2, to: nil)
    let joined = move("joined", at: "FS", from: nil, to: 3)
    let also = move("also", at: "NB", from: nil, to: 2)
    #expect(FeedDigest.joiningSwitches([left], recorded: [left, joined]) == [left])
    #expect(
        FeedDigest.joiningSwitches([left, joined], recorded: [left, joined, also])
            == [left, joined])
}

@Test func aReturnJobIsNotAPosition() {
    for (from, to) in [("PR", "NB"), ("WR", "KR"), ("PR", "KR")] {
        let moves = [
            move("left", at: from, from: 1, to: nil), move("joined", at: to, from: nil, to: 2),
        ]
        #expect(FeedDigest.joiningSwitches(moves, recorded: moves) == moves)
    }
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
    #expect(FeedRetention.keeps(event("t", "trade", hoursAgo: 24 * 31), now: now, keepsYear: true))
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

@Test func olderNewsGathersUnderOneHeading() {
    let result = digest(
        [
            event("recent", "trade", hoursAgo: 24 * 5),
            event("old", "cut", hoursAgo: 24 * 20),
            event("older", "trade", hoursAgo: 24 * 40),
        ], visitHoursAgo: nil)
    #expect(result.new.map(\.title).last == "Earlier this season")
    #expect(result.new.last?.events.map(\.id) == ["old", "older"])
    #expect(result.new.last?.otherDays["old"] == "Sep 30")
}

@Test func oneHeadingCoversOlderNewsOnBothSidesOfTheLine() {
    let result = digest(
        [event("new", "trade", hoursAgo: 24 * 16), event("seen", "cut", hoursAgo: 24 * 30)],
        visitHoursAgo: 24 * 20)
    #expect(result.new.map(\.title) == ["Earlier this season"])
    #expect(result.earlier.map(\.title) != ["Earlier this season"])
}

@Test func leagueNewsKeepsItsOwnDayWhenBackupMovesJoinAnOlderOne() {
    let result = FeedDigest.make(
        events: [
            event("league", "trade", hoursAgo: 1, team: "rams"),
            event("backup", "depth_change", hoursAgo: 2),
            event("starter", "starter_change", hoursAgo: 48),
        ], since: nil, hasMore: false, now: now, calendar: utc, locale: locale,
        isLeague: { $0.teamId == "rams" })
    #expect(result.new.map { $0.events.map(\.id) } == [["league"], ["backup", "starter"]])
}

@Test func theReadersTeamLeadsEachDay() {
    let events = [
        event("a", "trade", hoursAgo: 1, team: "bills"), event("b", "trade", hoursAgo: 2),
    ]
    let result = FeedDigest.make(
        events: events, since: nil, hasMore: false, now: now, calendar: utc, locale: locale,
        isOwn: { $0.teamId == "seahawks" })
    #expect(ids(result.new) == ["b", "a"])
}
