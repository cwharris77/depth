import Foundation
import Observation

/// One scope's events on one topic, read a page at a time.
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
    let topic: FeedTopic
    private(set) var state: LoadState = .loading
    /// The latest read failed while a list was showing. The list stays.
    private(set) var refreshFailed = false
    private(set) var hasMore = false
    private(set) var loadMoreFailed = false
    /// Read apart from the pages, so the field has every one whatever page it falls on.
    private(set) var lineupChanges: [TeamEvent]

    private let teamIds: [String]?
    private let repository: any FeedReading
    private var isLoadingMore = false

    init(
        scope: FeedScope, topic: FeedTopic, teamIds: [String]?, lineupChanges: [TeamEvent] = [],
        repository: any FeedReading
    ) {
        self.scope = scope
        self.topic = topic
        self.lineupChanges = lineupChanges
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
                teamIds: teamIds, kinds: .lineupChanges, days: scope.days, offset: 0, limit: 100)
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
            teamIds: teamIds, kinds: topic.kinds(in: scope), days: scope.days, offset: offset,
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
        list = FeedList(
            scope: .all, topic: FeedScope.all.firstTopic, teamIds: nil, repository: repository)
        visits = preferences.feedVisits
    }

    var scope: FeedScope { list.scope }
    var topic: FeedTopic { list.topic }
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
            FeedList(scope: .team($0), topic: .top, teamIds: [$0], repository: repository)
        }
        if case .division = scope { show(.all) }
    }

    /// Keeps a topic the reader picked, and otherwise opens the scope on its first one.
    func show(_ scope: FeedScope) {
        let isPicked = topic != self.scope.firstTopic && scope.topics.contains(topic)
        show(scope, topic: isPicked ? topic : scope.firstTopic)
    }

    func show(_ topic: FeedTopic) { show(scope, topic: topic) }

    private func show(_ scope: FeedScope, topic: FeedTopic) {
        // A new list for the same choice would never load: its page is already on screen.
        guard scope != self.scope || topic != self.topic else { return }
        list = FeedList(
            scope: scope, topic: topic, teamIds: scope.teamIds(in: Array(teams.values)),
            // The field shows the scope's changes whatever the topic.
            lineupChanges: scope == self.scope ? list.lineupChanges : [],
            repository: repository)
    }

    /// Everything about one team, for a reader sent there by a particular event.
    func showEverything(from teamId: String) { show(.team(teamId), topic: .everything) }

    /// A notification asks for this team's feed.
    func request(_ teamId: String) {
        // Begun here so that appearing doesn't count as a new visit and go back to every team.
        visits.begin(now: now())
        showEverything(from: teamId)
        requestCount += 1
    }

    /// Each new visit starts on every team.
    func appear() {
        guard !isVisible else { return }
        isVisible = true
        if visits.begin(now: now()) { show(.all, topic: FeedScope.all.firstTopic) }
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

    /// Looking only at another team, or at one topic, says nothing about what the reader has
    /// seen of their own team's news.
    private var marksVisits: Bool {
        guard topic.coversTopStories else { return false }
        return switch scope {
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
