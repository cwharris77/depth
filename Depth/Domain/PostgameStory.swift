import Foundation

/// A short published story about one finished game.
struct PostgameStory: Hashable, Identifiable, Sendable {
    /// How long a story stays in the feed, the same as league news.
    static let keptDays = 14

    struct Side: Hashable, Sendable {
        let teamId: String
        let score: Int
    }

    struct Card: Hashable, Sendable {
        struct Row: Hashable, Sendable {
            let label: String
            let value: String
            let highlight: Bool
        }

        let title: String
        let rows: [Row]
    }

    /// The game's id; a game has one story.
    let id: String
    let week: Int
    /// The team the headline is about.
    let teamId: String
    let away: Side
    let home: Side
    let headline: String
    let body: String
    let card: Card?
    let sourceLine: String
    let publishedAt: Date

    /// "Week 16", or the playoff round, which is stored as the weeks after the 18th.
    var weekLabel: String {
        switch week {
        case 19: "Wild Card round"
        case 20: "Divisional round"
        case 21: "Conference championship"
        case 22: "Super Bowl"
        default: "Week \(week)"
        }
    }

    /// "Jets 34, Patriots 0", the winner first.
    func result(name: (String) -> String) -> String {
        let sides = away.score > home.score ? [away, home] : [home, away]
        return sides.map { "\(name($0.teamId)) \($0.score)" }.joined(separator: ", ")
    }
}

extension FeedDigest {
    /// Puts each story under the day it was published, adding a day that has no other news.
    /// Days older than everything loaded wait until the pages above them are read.
    func adding(
        _ stories: [PostgameStory], since visit: FeedVisits.Visit?, hasMore: Bool, now: Date,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> FeedDigest {
        var new = self.new
        var earlier = self.earlier
        let oldest = (new + earlier).map(\.id).min()
        for story in stories.sorted(by: { $0.publishedAt > $1.publishedAt }) {
            let start = calendar.startOfDay(for: story.publishedAt)
            let isNew = visit.map { story.publishedAt > $0.seenThrough } ?? true
            var side = isNew ? new : earlier
            if let index = side.firstIndex(where: { $0.id == start }) {
                side[index].stories.append(story)
            } else if let index = side.firstIndex(where: { $0.isOlder && start <= $0.id }) {
                side[index].stories.append(story)
            } else {
                if hasMore, let oldest, start < oldest { continue }
                let title = TeamFeedDay.title(
                    for: start, now: now, calendar: calendar, locale: locale)
                let day = TeamFeedDay(id: start, title: title, events: [], stories: [story])
                side.insert(day, at: side.firstIndex { $0.id < start } ?? side.endIndex)
            }
            if isNew { new = side } else { earlier = side }
        }
        return FeedDigest(new: new, earlier: earlier, marker: marker)
    }
}
