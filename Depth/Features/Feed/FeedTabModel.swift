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

    private let teamIds: [String]?
    let includesHighlights: Bool
    private let kinds: FeedEventKinds
    private let repository: any FeedReading
    private var isLoadingMore = false

    init(
        scope: FeedScope, topic: FeedTopic = .lineups, kinds: FeedEventKinds? = nil,
        teamIds: [String]?, highlights: Bool = false, repository: any FeedReading
    ) {
        includesHighlights = highlights
        self.scope = scope
        self.topic = topic
        self.kinds = kinds ?? topic.kinds(in: scope)
        self.teamIds = teamIds
        self.repository = repository
    }

    var events: [TeamEvent] {
        if case .loaded(let events) = state { events } else { [] }
    }

    /// Reads the first page. Pages already loaded stay below it when the two meet.
    func refresh() async {
        do {
            let (page, isFull) = try await readTop()
            let ids = Set(page.map(\.id))
            let loaded = events
            if loaded.contains(where: { ids.contains($0.id) }) {
                state = .loaded(page + loaded.filter { !ids.contains($0.id) })
            } else {
                state = .loaded(page)
                hasMore = isFull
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

    /// Pages down to the story the reader came for, which can be weeks old.
    func load(until id: String) async {
        for _ in 0..<5 {
            // The end of the list may be reading a page of its own.
            while isLoadingMore {
                guard (try? await Task.sleep(for: .milliseconds(50))) != nil else { return }
            }
            guard hasMore, !loadMoreFailed, !events.contains(where: { $0.id == id }) else { return }
            await loadMore()
        }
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

    /// The first page, and whether more follow. A page of backup moves alone reads on to the
    /// starter news it goes under, so the list doesn't rearrange once it is on screen.
    private func readTop() async throws -> (events: [TeamEvent], isFull: Bool) {
        var top = try await read(offset: 0)
        var isFull = top.count == Self.pageSize
        for _ in 0..<3
        where isFull
            && top.allSatisfy({
                $0.kind == .depth || isHighlight($0) || FeedRetention.isPracticeSquad($0)
            })
        {
            let page = try await read(offset: top.count)
            let ids = Set(top.map(\.id))
            top += page.filter { !ids.contains($0.id) }
            isFull = page.count == Self.pageSize
        }
        return (top, isFull)
    }

    func isHighlight(_ event: TeamEvent) -> Bool {
        includesHighlights && FeedHighlights.isHighlight(event, in: scope)
    }

    private func read(offset: Int) async throws -> [TeamEvent] {
        try await repository.feedEvents(
            teamIds: teamIds, kinds: kinds, highlights: includesHighlights, offset: offset,
            limit: Self.pageSize)
    }
}

/// One story on the feed's field. A new `run` plays the same one again.
struct FieldCue: Hashable {
    let event: TeamEvent
    var run = 0

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.event.id == rhs.event.id && lhs.run == rhs.run
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(event.id)
        hasher.combine(run)
    }
}

/// Who a story's player page is about.
struct FeedPlayerPage {
    let player: Player
    let team: Team?
    let standing: PlayerRosterStanding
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
    /// Whether the feed keeps a year of news and shows the rows that go with it.
    let isRedesigned: Bool
    private(set) var favoriteId: String?
    private let showsStories: Bool
    private var postgame: [PostgameStory] = []
    /// The teams the reader follows, which every visit starts on. Nil where the feed's own menu
    /// picks the teams, and each new visit starts on every team.
    private(set) var home: FeedScope?
    /// Whether the followed teams' list also holds league highlights.
    private var includesHighlights = false
    private(set) var teams: [String: Team] = [:]
    /// The rosters read so far, which decide where a row leads.
    private(set) var rosters: [String: TeamSnapshot] = [:]
    /// Players on no loaded roster, by id. Nil for one that was looked for and isn't stored.
    private var records: [String: PlayerRecord?] = [:]
    /// Who a move without a player id is about, by event id. Nil for one nobody matched.
    private var namedPlayers: [String: String?] = [:]
    /// The team of the player page open over the feed.
    var openedTeamId: String?
    /// Counts notifications that opened the feed, so whatever covers it can close.
    private(set) var requestCount = 0
    private(set) var visits: FeedVisits
    private(set) var isVisible = false
    /// What a row says beyond its event, by team, read as its rows come into view.
    private var reports: [String: InjuryReport] = [:]
    private var schedules: [DetailKey: TeamSchedule] = [:]
    private var reading: Set<DetailKey> = []
    /// The story the reader came for, which the list scrolls to and the field stays on until
    /// they scroll.
    var focusId: String?
    /// The story to page down to on the next load.
    @ObservationIgnored private var soughtId: String?
    /// The story last tapped or scrolled to. Nil shows the first in the list.
    private var fieldPick: FieldCue?
    /// A tapped story stays on the field until the reader scrolls, or the list re-laying itself
    /// out would hand the field back to its first row in view.
    @ObservationIgnored private var holdsPick = false
    /// Whether the field plays the stories the reader scrolls to.
    private(set) var isAutoplayOn: Bool

    private struct DetailKey: Hashable {
        let teamId: String
        let season: Int?
        let isInjury: Bool
    }

    /// The favorite's own events, which light the tab's dot while the feed is closed.
    private var favoriteList: FeedList?
    private let repository: any FeedReading
    private let preferences: UserPreferences
    private let now: () -> Date

    init(
        repository: any FeedReading, preferences: UserPreferences,
        isRedesigned: Bool = false, showsStories: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        self.isRedesigned = isRedesigned
        self.showsStories = showsStories
        self.repository = repository
        self.preferences = preferences
        self.now = now
        list = FeedList(
            scope: .all, teamIds: nil, repository: repository)
        visits = preferences.feedVisits
        isAutoplayOn = preferences.feedAutoplay
    }

    var scope: FeedScope { list.scope }
    var topic: FeedTopic { list.topic }
    var favorite: Team? { favoriteId.flatMap { teams[$0] } }
    /// One team's news is in its colors. Several teams' is in nobody's.
    var look: TeamLook? {
        if case .team(let id) = scope, let look = look(of: id) { return look }
        return .neutralIfEnabled
    }
    /// The look of the page on screen, for the tab bar under it.
    var openedLook: TeamLook? { openedTeamId.flatMap { look(of: $0) } ?? look }

    func look(of teamId: String) -> TeamLook? {
        TeamLook.ifEnabled(colors: teams[teamId]?.colors.jersey, teamId: teamId)
    }

    var digest: FeedDigest {
        let since = marksVisits ? visits.previous : nil
        return FeedDigest.make(
            events: stories, since: since, hasMore: list.hasMore, now: now(),
            gathersOlder: isRedesigned, isLeague: isHighlight,
            isOwn: { !scope.isOneTeam && $0.teamId == favoriteId }
        ).adding(hasStories ? postgame : [], since: since, hasMore: list.hasMore, now: now())
    }

    /// Stories are league news about games, so they go where that is: the Games tab of the
    /// whole league, or of a list that takes league highlights.
    private var hasStories: Bool {
        showsStories && topic == .games && (scope == .all || list.includesHighlights)
    }

    private func loadStories() async {
        guard hasStories, let loaded = try? await repository.postgameStories() else { return }
        postgame = loaded
    }

    /// The loaded events that have a row.
    private var stories: [TeamEvent] {
        let oldest = FeedRetention.start(days: FeedRetention.shortDays, now: now())
        let events = FeedRetention.current(list.events).filter {
            !FeedRetention.isPracticeSquad($0) || $0.recordTime >= oldest
        }
        return FeedDigest.joiningSwitches(events, recorded: list.events)
    }

    var hasNews: Bool {
        !isVisible
            && FeedDigest.hasNews(
                favoriteList?.events ?? [], since: visits.current ?? visits.previous, now: now())
    }

    /// What the field shows, always a story from the topic that is open.
    var fieldCue: FieldCue? {
        if let fieldPick { return fieldPick }
        // Highlights are drawn under a day's other news, so the top row is the first of that.
        let digest = digest
        guard let day = (digest.new + digest.earlier).first(where: { !$0.events.isEmpty })
        else { return nil }
        let followed = day.events.filter { !isHighlight($0) }
        // A day listed by time opens on its first row, one divided by kind on its biggest.
        let first =
            day.isOlder
            ? followed.first : followed.min { $0.kind.rawValue < $1.kind.rawValue }
        return (first ?? FeedHighlights.ranked(day.events.filter(isHighlight)).first)
            .map { FieldCue(event: $0) }
    }

    /// Whose lineup the field rests on where the open topic has no story for it.
    var restingTeamId: String? {
        switch scope {
        case .team(let id): id
        case .teams(let ids): favoriteId.flatMap { ids.contains($0) ? $0 : nil } ?? ids.first
        case .all, .division: favoriteId
        }
    }

    /// Plays one story, from the start if it is already on the field.
    func play(_ event: TeamEvent) {
        fieldPick = FieldCue(event: event, run: (fieldPick?.run ?? 0) + 1)
    }

    /// Plays a tapped story and keeps it on the field.
    func pick(_ event: TeamEvent) {
        play(event)
        holdsPick = true
    }

    /// The reader scrolled, so the field follows the list again.
    func releasePick() {
        releaseHold()
        focusId = nil
    }

    /// A scroll with no finger on the list, such as to the top, moves the field too. It keeps
    /// `focusId`, which the app's own scroll to a story must not clear.
    func releaseHold() {
        holdsPick = false
    }

    /// Whether the field has this story's player to show. Nil until the team's roster is read.
    func canPlay(_ event: TeamEvent) -> Bool? {
        rosters[event.teamId].map {
            FeedLineup.make(event: event, snapshot: $0, showsAvailability: showsAvailability) != nil
        }
    }

    var showsAvailability: Bool {
        DepthEnvironment.featureFlags.isEnabled(.personalChart)
            && DepthEnvironment.featureFlags.isEnabled(.fieldAvailability)
    }

    /// Whether a row has a player page to open, as far as is known before it is looked up.
    func hasPage(_ event: TeamEvent) -> Bool {
        switch destination(of: event) {
        case .feed: false
        case .depthChart: event.playerId != nil
        case .player, nil: true
        }
    }

    /// Whose page a row opens, reading what it takes to find out. Nil where nobody is stored.
    func pagePlayerId(for event: TeamEvent) async -> String? {
        // A known destination has already been read, and another read would download it again.
        if destination(of: event) == nil { await lookUp(event) }
        switch destination(of: event) {
        case .player(let id): return id
        case .depthChart:
            // A lineup change leads to the chart, but its player has a page of his own.
            guard let id = event.playerId else { return nil }
            if rosters[event.teamId] == nil { await loadRoster(event.teamId) }
            if page(for: id, event: event) == nil {
                do {
                    records[id] = .some(try await repository.playerRecord(id: id))
                } catch {
                    return nil
                }
            }
            return page(for: id, event: event) == nil ? nil : id
        case .feed, nil: return nil
        }
    }

    /// Whether the last look for this row's player failed, which says nothing about him.
    func pageReadFailed(_ event: TeamEvent) -> Bool {
        guard let id = event.playerId, page(for: id, event: event) == nil else { return false }
        return records[id] == nil
    }

    /// Whether the field moves with the list. Only lineup changes are animated, so only they
    /// can be paused.
    var followsList: Bool { isAutoplayOn || topic != .lineups }

    /// Shows the first of the stories in view.
    func follow(_ visible: [TeamEvent]) {
        guard followsList, !holdsPick, let first = visible.first else { return }
        let event = visible.first { $0.id == focusId } ?? first
        if event.id != fieldCue?.event.id { play(event) }
    }

    func toggleAutoplay() {
        isAutoplayOn.toggle()
        preferences.feedAutoplay = isAutoplayOn
    }

    func setFavorite(_ id: String?) {
        guard favoriteId != id else { return }
        favoriteId = id
        favoriteList = id.map {
            FeedList(
                scope: .team($0), kinds: .headlines, teamIds: [$0], repository: repository)
        }
        if case .division = scope { show(home ?? .all) }
    }

    /// The reader changed who they follow. A team opened from a notification stays open.
    func setHome(_ home: FeedScope?) {
        guard home != self.home else { return }
        let wasHome = !isAway
        self.home = home
        if wasHome { show(home ?? .all) }
        matchHighlights()
    }

    func setHighlights(_ on: Bool) {
        guard on != includesHighlights else { return }
        includesHighlights = on
        matchHighlights()
    }

    /// Only the followed teams' own list holds highlights. One made before the home scope or
    /// the setting was known, as for a notification at launch, is read again.
    private func matchHighlights() {
        if list.includesHighlights != wantsHighlights(scope) { reset(scope, topic: topic) }
    }

    private func wantsHighlights(_ scope: FeedScope) -> Bool {
        includesHighlights && scope != .all && scope == home
    }

    /// Whether the reader follows no team, so the feed has only the league's news to show.
    var followsNobody: Bool { scope == .teams([]) }

    /// Whether a story is here as league news, not as a followed team's.
    func isHighlight(_ event: TeamEvent) -> Bool {
        list.isHighlight(event)
    }

    /// Whether the feed is on something other than the teams followed.
    var isAway: Bool { scope != home ?? .all }

    func goHome() { show(home ?? .all) }

    func show(_ scope: FeedScope) { show(scope, topic: topic) }

    func show(_ topic: FeedTopic) { show(scope, topic: topic) }

    private func show(_ scope: FeedScope, topic: FeedTopic) {
        // A new list for the same choice would never load: its page is already on screen.
        guard scope != self.scope || topic != self.topic else { return }
        reset(scope, topic: topic)
    }

    private func reset(_ scope: FeedScope, topic: FeedTopic) {
        fieldPick = nil
        holdsPick = false
        focusId = nil
        soughtId = nil
        list = FeedList(
            scope: scope, topic: topic, teamIds: scope.teamIds(in: Array(teams.values)),
            highlights: wantsHighlights(scope),
            repository: repository)
    }

    /// The rest of the team's news like this.
    func showTeam(of event: TeamEvent) {
        guard home == nil else { return }
        show(.team(event.teamId), topic: FeedTopic(event))
    }

    /// A notification asks for this team's news, on the topic its event is under. It is already
    /// in the feed of a reader who follows the team, but for the types only one team's feed has.
    func request(_ teamId: String, about event: TeamEvent? = nil) {
        // Begun here so that appearing doesn't count as a new visit and go back to `home`.
        visits.begin(now: now())
        let topic = event.map { FeedTopic($0) } ?? .lineups
        let isHome = home.map { home in
            home.includes(teamId) && event.map(topic.kinds(in: home).contains) ?? true
        }
        show(isHome == true ? home ?? .all : .team(teamId), topic: topic)
        focusId = event?.id
        soughtId = home == nil ? nil : event?.id
        holdsPick = false
        if let event { play(event) }
        followJoinedRow()
        requestCount += 1
    }

    /// Each new visit starts on `home`.
    func appear() {
        guard !isVisible else { return }
        isVisible = true
        if visits.begin(now: now()) {
            fieldPick = nil
            holdsPick = false
            show(home ?? .all, topic: .lineups)
        }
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
        async let favorite: Void? = favoriteList?.refresh()
        async let published: Void = loadStories()
        await list.refresh()
        await published
        if let id = soughtId {
            await list.load(until: id)
            // Looked for once, found or not.
            if !Task.isCancelled, soughtId == id { soughtId = nil }
        }
        followJoinedRow()
        _ = await favorite
        if list === self.list { recordVisit() }
    }

    /// The spot a backup left has no row of its own, so a story about it leads to the joined one.
    private func followJoinedRow() {
        guard let id = focusId,
            let joined = stories.first(where: { $0.leftSpot?.eventId == id })
        else { return }
        focusId = joined.id
        // The reader may have picked another story while this one loaded.
        if fieldPick?.event.id == id { play(joined) }
    }

    func refreshFavorite() async {
        await loadTeams()
        await favoriteList?.refresh()
    }

    /// Reads the injury report or result behind a row, once for all of a team's rows. Not tied
    /// to the row, which can scroll away while others wait for the same answer.
    func readDetails(for event: TeamEvent) {
        let isInjury = EventStory.hurtPlayerId(event) != nil
        guard isInjury || EventStory.isAboutOneGame(event) else { return }
        let teamId = event.teamId
        let key = DetailKey(
            teamId: teamId, season: isInjury ? nil : event.payload.season, isInjury: isInjury)
        guard isInjury ? reports[teamId] == nil : schedules[key] == nil,
            reading.insert(key).inserted
        else { return }
        Task {
            defer { reading.remove(key) }
            // A failed read is tried again when a row comes back into view.
            if isInjury {
                reports[teamId] = try? await repository.injuryReport(teamId: teamId)
            } else {
                schedules[key] = try? await repository.teamSchedule(
                    teamId: teamId, season: event.payload.season)
            }
        }
    }

    func details(of event: TeamEvent) -> [String] {
        EventStory.notes(
            event, report: reports[event.teamId],
            schedule: schedules[
                DetailKey(teamId: event.teamId, season: event.payload.season, isInjury: false)],
            snapshot: rosters[event.teamId],
            otherTeam: event.payload.otherTeamId.flatMap { teams[$0] }, showsTenure: isRedesigned)
    }

    /// Where a row leads, or nil when only the team's roster can say.
    func destination(of event: TeamEvent) -> TeamEventDestination? {
        let roster = rosters[event.teamId]
        let rosterIds = Set(roster?.players.map(\.id) ?? [])
        // The field draws starters only, so a backup's move leads to the player.
        if event.type == "depth_change", let playerId = event.playerId {
            if rosterIds.contains(playerId) { return .player(id: playerId) }
            if roster == nil { return nil }
        }
        let destination = TeamEventDestination.resolve(event, rosterPlayerIds: rosterIds)
        guard destination == .feed else { return destination }
        guard let playerId = event.playerId else {
            guard Self.canFindByName(event) else { return .feed }
            guard let match = namedPlayers[event.id] else { return nil }
            return match.map { .player(id: $0) } ?? .feed
        }
        guard roster != nil, let record = records[playerId] else { return nil }
        return record == nil ? .feed : .player(id: playerId)
    }

    /// Reads whatever decides where a row leads.
    func lookUp(_ event: TeamEvent) async {
        await loadRoster(event.teamId)
        guard destination(of: event) == nil else { return }
        do {
            guard let playerId = event.playerId else {
                let hits = try await repository.searchPlayers(query: event.payload.playerName ?? "")
                let match = PlayerSearch.match(for: event, in: hits)
                if let match, records[match.id] == nil {
                    records[match.id] = .some(try await repository.playerRecord(id: match.id))
                }
                namedPlayers[event.id] = .some(match?.id)
                return
            }
            records[playerId] = .some(try await repository.playerRecord(id: playerId))
        } catch {
            // Not remembered, so the next tap tries again.
        }
    }

    /// The server matches names against current rosters, so a player just cut comes without an id.
    private static func canFindByName(_ event: TeamEvent) -> Bool {
        event.playerId == nil && event.payload.playerName != nil && FeedTopic(event) == .moves
    }

    /// The player a story opens, on the event's team or wherever he is now.
    func page(for playerId: String, event: TeamEvent) -> FeedPlayerPage? {
        if let roster = rosters[event.teamId],
            let player = roster.players.first(where: { $0.id == playerId })
        {
            return FeedPlayerPage(player: player, team: roster.team, standing: .charted)
        }
        guard case .some(.some(let record)) = records[playerId] else { return nil }
        return FeedPlayerPage(
            player: record.player, team: teams[record.teamId], standing: record.standing)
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
        if scope == home { return true }
        return switch scope {
        case .all: true
        case .teams(let ids): favoriteId.map(ids.contains) ?? false
        case .team(let id): id == favoriteId
        case .division(let conference, let name):
            favorite?.conference == conference && favorite?.division == name
        }
    }

    private func recordVisit() {
        guard isVisible, marksVisits, case .loaded(let events) = list.state else { return }
        // Opening the feed answers the dot, whichever topic the news behind it is under.
        visits.record(events + (favoriteList?.events ?? []), now: now())
        preferences.feedVisits = visits
    }
}
