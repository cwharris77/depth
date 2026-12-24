import Foundation
import Testing

@testable import Depth

private actor FeedReader: FeedReading {
    var events: Result<[TeamEvent], any Error>
    init(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    func set(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    func feedEvents(
        teamIds: [String]?, kinds: FeedEventKinds, days: Int, offset: Int, limit: Int
    ) async throws -> [TeamEvent] {
        let events = try events.get().filter {
            (teamIds?.contains($0.teamId) ?? true) && kinds.contains($0)
        }
        return Array(events.dropFirst(offset).prefix(limit))
    }
    func revalidatedTeamSnapshot(teamId: String) async -> TeamSnapshot? { nil }
    func teams() async throws -> [Team] {
        [("seahawks", "NFC", "West"), ("rams", "NFC", "West"), ("bills", "AFC", "East")].map {
            Team(
                id: $0.0, city: "", name: $0.0, abbrev: "", conference: $0.1, division: $0.2,
                colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#69BE28"),
                logo: nil, logoDark: nil)
        }
    }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        throw DepthError.notFound
    }
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }
    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }
    func appConfig() async throws -> AppConfig { throw DepthError.notFound }
}

private func event(
    _ id: String, at time: TimeInterval, team: String = "seahawks", type: String = "trade",
    playerId: String? = nil
) -> TeamEvent {
    TeamEvent(
        id: id, type: type, tier: "big_moments", teamId: team, playerId: playerId, headline: id,
        detail: nil, source: "espn_transactions", occurredAt: Date(timeIntervalSince1970: time),
        recordedAt: Date(timeIntervalSince1970: time))
}

@MainActor
private final class Harness {
    var time: TimeInterval = 1_000_000
    let preferences = UserPreferences(
        defaults: UserDefaults(suiteName: "TeamFeedTests-\(UUID().uuidString)") ?? .standard)
    let reader: FeedReader
    init(_ events: Result<[TeamEvent], any Error>) { reader = FeedReader(events) }
    func model(favorite: String? = "seahawks") -> FeedTabModel {
        let model = FeedTabModel(
            repository: reader, preferences: preferences,
            now: { Date(timeIntervalSince1970: self.time) })
        model.setFavorite(favorite)
        return model
    }
}

@MainActor private func ids(_ model: FeedTabModel) -> [String] { model.list.events.map(\.id) }

@MainActor @Test func onlyYourTeamLightsTheDotAndOpeningClearsIt() async {
    let harness = Harness(.success([event("bills", at: 999_500, team: "bills")]))
    let model = harness.model()
    await model.refreshFavorite()
    #expect(!model.hasNews)
    await harness.reader.set(.success([event("a", at: 999_000)]))
    await model.refreshFavorite()
    #expect(model.hasNews)
    model.appear()
    await model.load()
    model.leave()
    #expect(!model.hasNews)
    await harness.reader.set(.success([event("b", at: 1_000_500), event("a", at: 999_000)]))
    await model.refreshFavorite()
    #expect(model.hasNews)
}

@MainActor @Test func aLaterVisitDrawsTheLineAfterRelaunch() async {
    let harness = Harness(.success([event("a", at: 999_000)]))
    let first = harness.model()
    first.appear()
    await first.load()
    first.leave()
    harness.time += 7200
    await harness.reader.set(.success([event("b", at: 1_003_000), event("a", at: 999_000)]))
    let second = harness.model()
    second.appear()
    await second.load()
    #expect(second.digest.marker != nil)
    #expect(second.digest.new.flatMap(\.events).map(\.id) == ["b"])
    #expect(second.digest.earlier.flatMap(\.events).map(\.id) == ["a"])
}

@MainActor @Test func aFailedRefreshKeepsTheListAndAFailedVisitIsNotAVisit() async {
    let harness = Harness(.failure(DepthError.offline))
    let model = harness.model()
    model.appear()
    await model.load()
    #expect(model.list.state == .failed(.offline))
    model.leave()
    #expect(harness.preferences.feedVisits == FeedVisits())
    await harness.reader.set(.success([event("a", at: 999_000)]))
    await model.load()
    await harness.reader.set(.failure(DepthError.offline))
    await model.load()
    #expect(model.list.refreshFailed)
    #expect(ids(model) == ["a"])
}

@MainActor @Test func filtersNarrowTheFeedAndOnlyOneTeamListsBackupMoves() async {
    let harness = Harness(
        .success([
            event("sea move", at: 999_400, type: "depth_change"),
            event("bills", at: 999_300, team: "bills"),
            event("rams", at: 999_200, team: "rams"), event("sea", at: 999_100),
        ]))
    let model = harness.model()
    await model.load()
    #expect(ids(model) == ["bills", "rams", "sea"])
    model.show(.division(conference: "NFC", name: "West"))
    await model.load()
    #expect(ids(model) == ["rams", "sea"])
    model.show(.team("seahawks"))
    await model.load()
    #expect(ids(model) == ["sea move", "sea"])
}

@MainActor @Test func aPickedTopicStaysAcrossScopesAndAnUnpickedOneDoesNot() {
    let model = Harness(.success([])).model()
    #expect(model.topic == .top)
    model.show(.team("bills"))
    #expect(model.topic == .everything, "one team opens on everything")
    model.show(.all)
    #expect(model.topic == .top)
    model.show(.injuries)
    model.show(.team("bills"))
    #expect(model.topic == .injuries)
    model.request("rams")
    #expect(model.topic == .everything, "a notification may be about anything")
}

@MainActor @Test func severalTeamsKeepRoutineNewsToItsOwnTopic() async {
    let types = [
        "injury_change", "signing", "good_week", "depth_change", "starter_change", "something_new",
    ]
    let model = Harness(.success(types.map { event($0, at: 999_000, type: $0) })).model()
    await model.load()
    #expect(ids(model) == ["starter_change", "something_new"])
    model.show(.injuries)
    await model.load()
    #expect(ids(model) == ["injury_change"])
    model.show(.lineups)
    await model.load()
    #expect(ids(model) == ["starter_change"])
}

@MainActor @Test func readingOneTopicIsNotAVisitAndTheFieldKeepsItsChanges() async {
    let harness = Harness(
        .success([
            event("hurt", at: 999_500, type: "injury_change"),
            event("s", at: 999_000, type: "starter_change"),
        ]))
    let model = harness.model()
    await model.load()
    model.show(.injuries)
    #expect(model.replay.teams.map(\.id) == ["seahawks"])
    model.appear()
    await model.load()
    model.leave()
    #expect(harness.preferences.feedVisits == FeedVisits())
}

@MainActor @Test func lookingAtAnotherTeamLeavesNoTrace() async {
    let harness = Harness(.success([event("a", at: 999_000, team: "bills")]))
    let model = harness.model()
    model.show(.team("bills"))
    model.appear()
    await model.load()
    model.leave()
    #expect(model.digest.marker == nil)
    #expect(harness.preferences.feedVisits == FeedVisits())
}

@MainActor @Test func aNewVisitStartsOnEveryTeamButANotificationKeepsItsOwn() async {
    let harness = Harness(.success([event("a", at: 999_000)]))
    let model = harness.model()
    model.appear()
    await model.load()
    model.show(.team("bills"))
    model.leave()
    harness.time += 60
    model.appear()
    #expect(model.scope == .team("bills"), "a quick return carries on")
    model.leave()
    harness.time += 8 * 3600
    model.appear()
    #expect(model.scope == .all)
    await model.load()
    model.leave()
    harness.time += 8 * 3600
    model.request("bills")
    model.appear()
    #expect(model.scope == .team("bills"))
}

@MainActor @Test func pagesJoinWithoutRepeatsWhenNewsArrivesBetweenThem() async {
    let all = (0..<120).map { event("\($0)", at: 999_000 - Double($0)) }
    let harness = Harness(.success(all))
    let list = FeedList(
        scope: .all, topic: .top, teamIds: nil, repository: harness.reader)
    await list.refresh()
    #expect(list.events.count == 50 && list.hasMore)
    await harness.reader.set(.success([event("new", at: 999_500)] + all))
    await list.loadMore()
    #expect(list.events.count == 99, "the repeat is dropped")
    await list.refresh()
    #expect(list.events.first?.id == "new")
    #expect(list.events.count == 100, "refreshing keeps the pages below")
    await list.loadMore()
    #expect(list.events.count == 121 && !list.hasMore)
    #expect(Set(list.events.map(\.id)).count == 121)
}

@MainActor @Test func aRowOnAnUnreadRosterIsUndecidedUntilItIsRead() {
    let model = Harness(.success([])).model()
    #expect(model.destination(of: event("a", at: 0, playerId: "p")) == nil)
    #expect(model.destination(of: event("a", at: 0)) == .feed)
}

@MainActor @Test func theFieldFollowsTheFilterAndHasChangesFromEveryPage() async {
    let trades = (0..<60).map { event("\($0)", at: 999_900 - Double($0)) }
    let harness = Harness(
        .success(
            trades + [
                event("b", at: 999_000, team: "bills", type: "starter_change"),
                event("s", at: 998_000, type: "starter_change"),
            ]))
    let model = harness.model()
    model.appear()
    await model.load()
    #expect(!ids(model).contains("b"))
    #expect(model.replay.teams.map(\.id) == ["seahawks", "bills"])
    #expect(model.replay.teams.map(\.isNew) == [true, true])
    model.show(.team("bills"))
    await model.load()
    #expect(model.replay.teams.map(\.id) == ["bills"])
}
