import Foundation

/// When a reader last looked at the feed, and the newest event it held then. What is new
/// is decided by the server's own record times, so a wrong device clock can't hide an event.
struct FeedVisits: Codable, Equatable, Sendable {
    struct Visit: Codable, Equatable, Sendable {
        /// The newest record time the feed held.
        var seenThrough: Date
        var endedAt: Date
    }

    /// Coming back sooner than this carries on the same visit.
    static let resumeWindow: TimeInterval = 30 * 60

    /// The visit before this one: where the "You were here" line goes.
    private(set) var previous: Visit?
    private(set) var current: Visit?

    /// True when this is a new visit rather than the same one carried on.
    @discardableResult
    mutating func begin(now: Date) -> Bool {
        guard let current, abs(now.timeIntervalSince(current.endedAt)) >= Self.resumeWindow
        else { return false }
        previous = current
        self.current = nil
        return true
    }

    /// The feed is on screen and loaded. A visit that never loads anything is not recorded.
    mutating func record(_ events: [TeamEvent], now: Date) {
        let newest = events.map(\.recordTime).max() ?? .distantPast
        current = Visit(
            seenThrough: max(newest, current?.seenThrough ?? previous?.seenThrough ?? .distantPast),
            endedAt: now)
    }

    mutating func end(now: Date) {
        current?.endedAt = now
    }
}

extension TeamEvent {
    var recordTime: Date { recordedAt ?? occurredAt }
}
