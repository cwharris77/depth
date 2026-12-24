import Foundation
import Observation

/// One scope's events, read a page at a time.
@Observable
@MainActor
final class FeedList {
    enum LoadState: Equatable {
        case loading
        case loaded([TeamEvent])
        case failed(DepthError)
    }

    static let pageSize = 50

    let scope: FeedScope
    private(set) var state: LoadState = .loading
    /// The latest read failed while a list was showing. The list stays.
    private(set) var refreshFailed = false
    private(set) var hasMore = false
    private(set) var loadMoreFailed = false
    /// Read apart from the pages, so the field has every one whatever page it falls on.
    private(set) var lineupChanges: [TeamEvent] = []

    private let teamIds: [String]?
    private let repository: any FeedReading
    private var isLoadingMore = false

    init(scope: FeedScope, teamIds: [String]?, repository: any FeedReading) {
        self.scope = scope
        self.teamIds = teamIds
        self.repository = repository
    }

    var events: [TeamEvent] {
        if case .loaded(let events) = state { events } else { [] }
    }

    /// Reads the first page. Pages already loaded stay below it when the two meet.
    func refresh() async {
        do {
            let page = try await read(offset: 0)
            let ids = Set(page.map(\.id))
            let loaded = events
            if loaded.contains(where: { ids.contains($0.id) }) {
                state = .loaded(page + loaded.filter { !ids.contains($0.id) })
            } else {
                state = .loaded(page)
                hasMore = page.count == Self.pageSize
            }
            refreshFailed = false
        } catch {
            guard !(error is CancellationError), !Task.isCancelled else { return }
            if case .loaded = state {
                refreshFailed = true
            } else {
                state = .failed(error as? DepthError ?? .server("\(error)"))
            }
        }
    }

    /// Keeps the changes already read when this fails. The list tells the same news in words.
    func refreshLineupChanges() async {
        guard
            let changes = try? await repository.feedEvents(
                teamIds: teamIds, kinds: .lineupChanges, offset: 0, limit: 200)
        else { return }
        lineupChanges = changes
    }

    func loadMore() async {
        guard hasMore, !isLoadingMore else { return }
        isLoadingMore = true
        loadMoreFailed = false
        defer { isLoadingMore = false }
        do {
            let page = try await read(offset: events.count)
            // Events recorded since the last read push the rest down, so a page can repeat some.
            let ids = Set(events.map(\.id))
            state = .loaded(events + page.filter { !ids.contains($0.id) })
            hasMore = page.count == Self.pageSize
        } catch {
            guard !(error is CancellationError), !Task.isCancelled else { return }
            loadMoreFailed = true
        }
    }

    func retry() async {
        state = .loading
        await refresh()
    }

    private func read(offset: Int) async throws -> [TeamEvent] {
        try await repository.feedEvents(
            teamIds: teamIds, kinds: scope.kinds, offset: offset,
            limit: Self.pageSize)
    }
}

/// What the feed reads. `CachingDepthRepository` in the app.
protocol FeedReading: DepthRepository {
    func revalidatedTeamSnapshot(teamId: String) async -> TeamSnapshot?
}

extension CachingDepthRepository: FeedReading {}

/// The Feed tab: whose events are showing, which team is the reader's, and when they last looked.
@Observable
@MainActor
final class FeedTabModel {
    private(set) var list: FeedList
    private(set) var favoriteId: String?
    private(set) var teams: [String: Team] = [:]
    /// The rosters read so far, which decide where a row leads.
    private(set) var rosters: [String: TeamSnapshot] = [:]
    /// Counts notifications that opened the feed, so whatever covers it can close.
    private(set) var requestCount = 0
    private(set) var visits: FeedVisits
    private(set) var isVisible = false

    /// The favorite's own events, which light the tab's dot while the feed is closed.
    private var favoriteList: FeedList?
    private let repository: any FeedReading
    private let preferences: UserPreferences
    private let now: () -> Date

    init(
        repository: any FeedReading, preferences: UserPreferences,
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.preferences = preferences
        self.now = now
        list = FeedList(scope: .all, teamIds: nil, repository: repository)
        visits = preferences.feedVisits
    }

    var scope: FeedScope { list.scope }
    var favorite: Team? { favoriteId.flatMap { teams[$0] } }
    /// The tab wears the reader's own team's look, whoever's events are showing.
    var look: TeamLook? {
        TeamLook.ifEnabled(colors: favorite?.colors.jersey, teamId: favoriteId)
    }

    var digest: FeedDigest {
        FeedDigest.make(
            events: list.events, since: marksVisits ? visits.previous : nil, hasMore: list.hasMore,
            now: now())
    }

    var hasNews: Bool {
        !isVisible
            && FeedDigest.hasNews(
                favoriteList?.events ?? [], since: visits.current ?? visits.previous, now: now())
    }

    /// The lineup changes the field plays, for whichever teams the feed is showing.
    var replay: FeedReplay {
        FeedReplay.make(
            changes: list.lineupChanges, since: visits.previous, favoriteId: favoriteId,
            now: now())
    }

    func setFavorite(_ id: String?) {
        guard favoriteId != id else { return }
        favoriteId = id
        favoriteList = id.map {
            FeedList(scope: .team($0), teamIds: [$0], repository: repository)
        }
        if case .division = scope { show(.all) }
    }

    func show(_ scope: FeedScope) {
        // A new list for the same scope would never load: its page is already on screen.
        guard scope != self.scope else { return }
        list = FeedList(
            scope: scope, teamIds: scope.teamIds(in: Array(teams.values)), repository: repository)
    }

    /// A notification asks for this team's feed.
    func request(_ teamId: String) {
        // Begun here so that appearing doesn't count as a new visit and go back to every team.
        visits.begin(now: now())
        show(.team(teamId))
        requestCount += 1
    }

    /// Each new visit starts on every team.
    func appear() {
        guard !isVisible else { return }
        isVisible = true
        if visits.begin(now: now()) { show(.all) }
        recordVisit()
    }

    func leave() {
        guard isVisible else { return }
        isVisible = false
        visits.end(now: now())
        preferences.feedVisits = visits
    }

    func load() async {
        await loadTeams()
        let list = list
        async let lineupChanges: Void = list.refreshLineupChanges()
        await list.refresh()
        if list === self.list { recordVisit() }
        await lineupChanges
    }

    func refreshFavorite() async {
        await loadTeams()
        await favoriteList?.refresh()
    }

    /// Where a row leads, or nil when only the team's roster can say.
    func destination(of event: TeamEvent) -> TeamEventDestination? {
        let roster = rosters[event.teamId]
        let destination = TeamEventDestination.resolve(
            event, rosterPlayerIds: Set(roster?.players.map(\.id) ?? []))
        if destination == .feed, roster == nil, event.playerId != nil { return nil }
        return destination
    }

    @discardableResult
    func loadRoster(_ teamId: String) async -> TeamSnapshot? {
        if let snapshot = try? await repository.teamSnapshot(teamId: teamId) {
            rosters[teamId] = snapshot
        }
        return rosters[teamId]
    }

    func loadFieldRoster(_ teamId: String) async {
        await loadRoster(teamId)
        // The saved roster can predate the change the field plays.
        if let fresh = await repository.revalidatedTeamSnapshot(teamId: teamId) {
            rosters[teamId] = fresh
        }
    }

    private func loadTeams() async {
        guard teams.isEmpty, let loaded = try? await repository.teams() else { return }
        teams = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Looking only at another team says nothing about what the reader has seen of their own.
    private var marksVisits: Bool {
        switch scope {
        case .all: true
        case .team(let id): id == favoriteId
        case .division(let conference, let name):
            favorite?.conference == conference && favorite?.division == name
        }
    }

    private func recordVisit() {
        guard isVisible, marksVisits, case .loaded(let events) = list.state else { return }
        visits.record(events, now: now())
        preferences.feedVisits = visits
    }
}
