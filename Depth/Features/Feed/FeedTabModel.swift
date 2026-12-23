import Foundation
import Observation

/// One team's feed: its events, its roster, and, for the favorite, when it was last read.
@Observable
@MainActor
final class TeamFeed {
    enum LoadState: Equatable {
        case loading
        case loaded([TeamEvent])
        case failed(DepthError)
    }

    let teamId: String
    /// Only the favorite's visits are kept, so only it has a line and a dot.
    let isFavorite: Bool
    private(set) var state: LoadState = .loading
    /// The latest read failed while a list was showing. The list stays.
    private(set) var refreshFailed = false
    private(set) var snapshot: TeamSnapshot?
    private(set) var isRosterLoading = true
    private(set) var team: Team?
    private(set) var isVisible = false
    private(set) var visits: FeedVisits

    private let repository: any FeedReading
    private let preferences: UserPreferences
    private let now: () -> Date

    init(
        teamId: String, isFavorite: Bool, repository: any FeedReading,
        preferences: UserPreferences, now: @escaping () -> Date = Date.init
    ) {
        self.teamId = teamId
        self.isFavorite = isFavorite
        self.repository = repository
        self.preferences = preferences
        self.now = now
        visits = isFavorite ? preferences.feedVisits(for: teamId) : FeedVisits()
    }

    var events: [TeamEvent] {
        if case .loaded(let events) = state { events } else { [] }
    }

    var digest: FeedDigest {
        FeedDigest.make(events: events, since: isFavorite ? visits.previous : nil, now: now())
    }

    var hasNews: Bool {
        isFavorite && !isVisible
            && FeedDigest.hasNews(events, since: visits.current ?? visits.previous, now: now())
    }

    func appear() {
        guard !isVisible else { return }
        isVisible = true
        visits.begin(now: now())
        recordVisit()
    }

    func leave() {
        guard isVisible else { return }
        isVisible = false
        visits.end(now: now())
        saveVisits()
    }

    func loadEvents() async {
        do {
            let events = try await repository.feedEvents(teamId: teamId)
            state = .loaded(events)
            refreshFailed = false
            recordVisit()
        } catch {
            guard !(error is CancellationError), !Task.isCancelled else { return }
            if case .loaded = state {
                refreshFailed = true
            } else {
                state = .failed(error as? DepthError ?? .server("\(error)"))
            }
        }
    }

    func retry() async {
        state = .loading
        await loadEvents()
    }

    func loadRoster() async {
        if team == nil {
            team = (try? await repository.teams())?.first { $0.id == teamId }
        }
        snapshot = (try? await repository.teamSnapshot(teamId: teamId)) ?? snapshot
        isRosterLoading = false
        // The saved roster can predate the change the feed leads with.
        if let fresh = await repository.revalidatedTeamSnapshot(teamId: teamId) { snapshot = fresh }
    }

    /// "214 snaps in 2026", from his latest regular season. Nil when no snaps are on file.
    func snapFact(playerId: String) async -> String? {
        let seasons = try? await repository.playerStats(playerId: playerId, teamId: teamId)
        guard
            let latest = seasons?.filter({ $0.seasonType == .regular })
                .max(by: { $0.season < $1.season })
        else { return nil }
        let snaps = (latest.offenseSnaps ?? 0) + (latest.defenseSnaps ?? 0)
        guard snaps > 0 else { return nil }
        return "\(snaps.formatted()) \(snaps == 1 ? "snap" : "snaps") in \(String(latest.season))."
    }

    private func recordVisit() {
        guard isVisible, case .loaded(let events) = state else { return }
        visits.record(events, now: now())
        saveVisits()
    }

    private func saveVisits() {
        if isFavorite { preferences.setFeedVisits(visits, for: teamId) }
    }
}

/// What the feed reads. `CachingDepthRepository` in the app.
protocol FeedReading: DepthRepository {
    func revalidatedTeamSnapshot(teamId: String) async -> TeamSnapshot?
}

extension CachingDepthRepository: FeedReading {}

/// The Feed tab's teams: the favorite, and another one while the reader looks at it.
@Observable
@MainActor
final class FeedTabModel {
    private(set) var favorite: TeamFeed?
    private(set) var peeked: TeamFeed?
    /// Counts notifications that opened the feed, so whatever covers it can close.
    private(set) var requestCount = 0

    private let repository: any FeedReading
    private let preferences: UserPreferences

    init(repository: any FeedReading, preferences: UserPreferences) {
        self.repository = repository
        self.preferences = preferences
    }

    var shown: TeamFeed? { peeked ?? favorite }
    var hasNews: Bool { favorite?.hasNews ?? false }
    /// The shown team's look, for the tab bar's backing.
    var look: TeamLook? {
        guard let shown else { return nil }
        return TeamLook.ifEnabled(colors: shown.team?.colors.jersey, teamId: shown.teamId)
    }

    func setFavorite(_ id: String?) {
        guard favorite?.teamId != id else { return }
        favorite?.leave()
        favorite = id.map { feed($0, isFavorite: true) }
        if peeked?.teamId == id { peeked = nil }
    }

    func show(_ teamId: String) {
        // A new feed for the same team would never load: its page is already on screen.
        guard teamId != shown?.teamId else { return }
        peeked = teamId == favorite?.teamId ? nil : feed(teamId, isFavorite: false)
        if peeked != nil { favorite?.leave() }
    }

    /// A notification asks for this team's feed.
    func request(_ teamId: String) {
        show(teamId)
        requestCount += 1
    }

    func returnToFavorite() { peeked = nil }

    /// The reader went to another tab.
    func leave() {
        favorite?.leave()
        peeked = nil
    }

    func refreshFavorite() async { await favorite?.loadEvents() }

    private func feed(_ teamId: String, isFavorite: Bool) -> TeamFeed {
        TeamFeed(
            teamId: teamId, isFavorite: isFavorite, repository: repository,
            preferences: preferences)
    }
}
