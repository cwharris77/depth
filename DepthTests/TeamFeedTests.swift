import Foundation
import Testing

@testable import Depth

private actor FeedReader: FeedReading {
    var events: Result<[TeamEvent], any Error>
    init(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    func set(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    func teamEvents(teamId: String) async throws -> [TeamEvent] { try events.get() }
    func revalidatedTeamSnapshot(teamId: String) async -> TeamSnapshot? { nil }
    func teams() async throws -> [Team] { [] }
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

private func trade(_ id: String, at time: TimeInterval) -> TeamEvent {
    TeamEvent(
        id: id, type: "trade", tier: "big_moments", teamId: "seahawks", headline: id, detail: nil,
        source: "espn_transactions", occurredAt: Date(timeIntervalSince1970: time),
        recordedAt: Date(timeIntervalSince1970: time))
}

@MainActor
private final class Harness {
    var time: TimeInterval = 1_000_000
    let preferences = UserPreferences(
        defaults: UserDefaults(suiteName: "TeamFeedTests-\(UUID().uuidString)") ?? .standard)
    let reader: FeedReader
    init(_ events: Result<[TeamEvent], any Error>) { reader = FeedReader(events) }
    func feed(isFavorite: Bool = true) -> TeamFeed {
        TeamFeed(
            teamId: "seahawks", isFavorite: isFavorite, repository: reader,
            preferences: preferences, now: { Date(timeIntervalSince1970: self.time) })
    }
}

@MainActor @Test func openingTheFeedClearsTheDotAndANewEventLightsIt() async {
    let harness = Harness(.success([trade("a", at: 999_000)]))
    let feed = harness.feed()
    await feed.loadEvents()
    #expect(feed.hasNews)
    feed.appear()
    feed.leave()
    #expect(!feed.hasNews)
    await harness.reader.set(.success([trade("b", at: 1_000_500), trade("a", at: 999_000)]))
    await feed.loadEvents()
    #expect(feed.hasNews)
}

@MainActor @Test func aLaterVisitDrawsTheLineAfterRelaunch() async {
    let harness = Harness(.success([trade("a", at: 999_000)]))
    let first = harness.feed()
    first.appear()
    await first.loadEvents()
    first.leave()
    harness.time += 7200
    await harness.reader.set(.success([trade("b", at: 1_003_000), trade("a", at: 999_000)]))
    let second = harness.feed()
    second.appear()
    await second.loadEvents()
    #expect(second.digest.lead == .headline(trade("b", at: 1_003_000)))
    #expect(second.digest.marker != nil)
    #expect(second.digest.earlier.flatMap(\.rows) == [.event(trade("a", at: 999_000))])
}

@MainActor @Test func aFailedRefreshKeepsTheListAndAFailedVisitIsNotAVisit() async {
    let harness = Harness(.failure(DepthError.offline))
    let feed = harness.feed()
    feed.appear()
    await feed.loadEvents()
    #expect(feed.state == .failed(.offline))
    feed.leave()
    #expect(harness.preferences.feedVisits(for: "seahawks") == FeedVisits())
    await harness.reader.set(.success([trade("a", at: 999_000)]))
    await feed.loadEvents()
    await harness.reader.set(.failure(DepthError.offline))
    await feed.loadEvents()
    #expect(feed.refreshFailed)
    #expect(feed.events.count == 1)
}

@MainActor @Test func lookingAtAnotherTeamLeavesNoTrace() async {
    let harness = Harness(.success([trade("a", at: 999_000)]))
    let feed = harness.feed(isFavorite: false)
    feed.appear()
    await feed.loadEvents()
    feed.leave()
    #expect(!feed.hasNews)
    #expect(feed.digest.marker == nil)
    #expect(harness.preferences.feedVisits(for: "seahawks") == FeedVisits())
}

@MainActor @Test func leavingTheTabReturnsToTheFavorite() {
    let harness = Harness(.success([]))
    let model = FeedTabModel(repository: harness.reader, preferences: harness.preferences)
    model.show("bills")
    #expect(model.shown?.teamId == "bills", "a notification can open a team with no favorite set")
    model.setFavorite("seahawks")
    #expect(model.shown?.teamId == "bills")
    model.leave()
    #expect(model.shown?.teamId == "seahawks")
    model.show("seahawks")
    #expect(model.peeked == nil)
}

@MainActor @Test func choosingTheTeamOnScreenKeepsItsFeed() async {
    let harness = Harness(.success([trade("a", at: 999_000)]))
    let model = FeedTabModel(repository: harness.reader, preferences: harness.preferences)
    model.show("bills")
    await model.shown?.loadEvents()
    model.show("bills")
    #expect(model.shown?.events.count == 1, "its page is already up and won't load it again")
}

@MainActor @Test func returningTheNextMorningIsANewVisit() async {
    let harness = Harness(.success([trade("a", at: 999_000)]))
    let feed = harness.feed()
    feed.appear()
    await feed.loadEvents()
    feed.leave()  // what the page does when the app goes to the background
    harness.time += 8 * 3600
    await harness.reader.set(.success([trade("b", at: 1_020_000), trade("a", at: 999_000)]))
    feed.appear()
    await feed.loadEvents()
    #expect(feed.digest.lead == .headline(trade("b", at: 1_020_000)))
    #expect(feed.digest.marker != nil)
}
