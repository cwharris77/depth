import Foundation
import Testing
@testable import Depth

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
    return calendar
}()
private let now = Date(timeIntervalSince1970: 1_798_560_000)  // 2026-12-29 16:00 UTC
private let day: TimeInterval = 86_400

private func story(_ id: String, daysAgo: Double, week: Int = 16) -> PostgameStory {
    PostgameStory(
        id: id, week: week, teamId: "jets", away: .init(teamId: "patriots", score: 0),
        home: .init(teamId: "jets", score: 34), headline: "H", body: "B", card: nil,
        sourceLine: "S", publishedAt: now.addingTimeInterval(-daysAgo * day))
}

private let empty = FeedDigest(new: [], earlier: [], marker: nil)

@Test func storiesMakeTheirOwnDaysNewestFirst() {
    let digest = empty.adding(
        [story("old", daysAgo: 2), story("new", daysAgo: 0)], since: nil, hasMore: false,
        now: now, calendar: utc)
    #expect(digest.new.map(\.title).first == "Today")
    #expect(digest.new.flatMap(\.stories).map(\.id) == ["new", "old"])
    #expect(digest.first == nil)
}

@Test func storiesOlderThanTheLoadedNewsWaitForIt() {
    let loaded = FeedDigest(
        new: [TeamFeedDay(id: utc.startOfDay(for: now), title: "Today", events: [])],
        earlier: [], marker: nil)
    let digest = loaded.adding(
        [story("today", daysAgo: 0), story("old", daysAgo: 3)], since: nil, hasMore: true,
        now: now, calendar: utc)
    #expect(digest.new.flatMap(\.stories).map(\.id) == ["today"])
}

@Test func storyResultNamesTheWinnerFirst() {
    #expect(story("a", daysAgo: 0).result { $0 } == "jets 34, patriots 0")
}

@Test func storyNamesThePlayoffRound() {
    let labels = [18, 19, 20, 21, 22].map { story("a", daysAgo: 0, week: $0).weekLabel }
    #expect(
        labels == [
            "Week 18", "Wild Card round", "Divisional round", "Conference championship",
            "Super Bowl",
        ])
}

@Test func storyDecodesWithoutAReadableCard() throws {
    let json = """
        {"game_id":"g","week":16,"team_id":"jets","away_team_id":"patriots",
        "home_team_id":"jets","away_score":0,"home_score":34,"headline":"H","body":"B",
        "card":{"unexpected":true},"source_line":"S",
        "published_at":"2026-12-29T16:00:00.123456+00:00"}
        """
    let dto = try JSONDecoder().decode(PostgameStoryDTO.self, from: Data(json.utf8))
    let story = try #require(dto.toDomain())
    #expect(story.card == nil)
    #expect(story.home.score == 34)
}
