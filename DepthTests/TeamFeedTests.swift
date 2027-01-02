import Foundation
import Testing

@testable import Depth

private actor FeedReader: FeedReading {
    var events: Result<[TeamEvent], any Error>
    init(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    func set(_ events: Result<[TeamEvent], any Error>) { self.events = events }
    private(set) var reads: [Int] = []
    func feedEvents(
        teamIds: [String]?, kinds: FeedEventKinds, highlights: Bool, offset: Int, limit: Int
    ) async throws -> [TeamEvent] {
        reads.append(offset)
        let events = try events.get().filter {
            (highlights || (teamIds?.contains($0.teamId) ?? true)) && kinds.contains($0)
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
    private var records: Result<PlayerRecord?, any Error> = .success(nil)
    private var hasRosters = false
    private var players: [Player] = []
    private(set) var rosterReads = 0
    func set(players: [Player]) {
        self.players = players
        hasRosters = true
    }
    func set(records: Result<PlayerRecord?, any Error>) {
        self.records = records
        hasRosters = true
    }
    func playerRecord(id: String) async throws -> PlayerRecord? { try records.get() }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        rosterReads += 1
        guard hasRosters, let team = try await teams().first(where: { $0.id == teamId }) else {
            throw DepthError.notFound
        }
        return TeamSnapshot(
            team: team, players: players, specialTeams: [], uniforms: [], formations: [])
    }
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
    _ id: String, at time: TimeInterval, team: String = "seahawks", type: String = "starter_change",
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
    func model(favorite: String? = "seahawks", isRedesigned: Bool = true) -> FeedTabModel {
        let model = FeedTabModel(
            repository: reader, preferences: preferences, isRedesigned: isRedesigned,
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
            event("bills", at: 999_300, team: "bills", type: "starter_change"),
            event("rams", at: 999_200, team: "rams", type: "starter_change"),
            event("sea", at: 999_100, type: "starter_change"),
        ]))
    let model = harness.model()
    model.show(.lineups)
    await model.load()
    #expect(ids(model) == ["bills", "rams", "sea"])
    model.show(.division(conference: "NFC", name: "West"))
    await model.load()
    #expect(ids(model) == ["rams", "sea"])
    model.show(.team("seahawks"))
    await model.load()
    #expect(ids(model) == ["sea move", "sea"])
}

@MainActor @Test func theTopicStaysAcrossScopesAndANotificationOpensItsOwn() {
    let model = Harness(.success([])).model()
    #expect(model.topic == .lineups)
    model.show(.injuries)
    model.show(.team("bills"))
    #expect(model.topic == .injuries)
    model.request("rams", about: event("t", at: 0, type: "trade"))
    #expect(model.scope == .team("rams") && model.topic == .moves)
}

/// The dot can be lit by news under any topic, so opening the feed has to answer all of it.
@MainActor @Test func openingOneTopicClearsADotLitByAnother() async {
    let model = Harness(.success([event("t", at: 999_000, type: "trade")])).model()
    await model.refreshFavorite()
    #expect(model.hasNews)
    model.appear()
    await model.load()
    #expect(ids(model).isEmpty)
    model.leave()
    #expect(!model.hasNews)
}

@MainActor @Test func theFieldPlaysTheFirstStoryInViewUntilPaused() async {
    let first = event("a", at: 999_500, team: "bills", type: "starter_change")
    let second = event("b", at: 999_000, team: "bills", type: "starter_change")
    let harness = Harness(.success([first, second]))
    let model = harness.model()
    await model.load()
    #expect(model.fieldCue?.event.id == "a", "it starts on the top story")
    model.follow([second])
    let playing = model.fieldCue
    #expect(playing?.event.id == "b")
    model.follow([second])
    #expect(model.fieldCue == playing, "coming to rest on it again doesn't restart it")
    model.toggleAutoplay()
    model.follow([first])
    #expect(model.fieldCue == playing)
    model.play(first)
    #expect(model.fieldCue?.event.id == "a", "a tap still plays")
    #expect(!harness.model().isAutoplayOn, "it stays off")
}

@MainActor @Test func theFieldOnlyShowsStoriesFromTheOpenTopic() async {
    let change = event("a", at: 999_500, type: "starter_change")
    // Nobody the roster knows, which used to leave the last lineup change playing.
    let signing = event("t", at: 999_000, type: "signing")
    let model = Harness(.success([change, signing])).model()
    await model.load()
    model.play(change)
    model.show(.moves)
    #expect(model.fieldCue == nil, "nothing plays while the topic loads")
    await model.load()
    #expect(model.fieldCue?.event.id == "t")
    model.toggleAutoplay()
    model.follow([signing])
    #expect(model.fieldCue?.event.id == "t", "the pause is for the animation in Lineups")
}

@MainActor @Test func aStoryTheReaderAskedForHoldsTheField() async {
    let first = event("a", at: 999_500, type: "trade")
    let asked = event("b", at: 999_000, type: "trade")
    let model = Harness(.success([first, asked])).model()
    model.request("seahawks", about: asked)
    await model.load()
    #expect(model.focusId == "b" && model.fieldCue?.event.id == "b")
    model.follow([first, asked])
    #expect(model.fieldCue?.event.id == "b")
    model.focusId = nil
    model.follow([first, asked])
    #expect(model.fieldCue?.event.id == "a")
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
        scope: .all, teamIds: nil, repository: harness.reader)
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

@MainActor @Test func aPlayerWhoLeftOpensHisOwnPage() async {
    let harness = Harness(.success([]))
    let model = harness.model()
    let trade = event("t", at: 0, type: "trade", playerId: "p")
    await harness.reader.set(records: .failure(DepthError.notFound))
    await model.lookUp(trade)
    #expect(model.destination(of: trade) == nil, "a failed read can be tried again")
    let record = PlayerRecord(
        player: Player(id: "p", name: "Pat Vale", position: .wr, depthRank: 1, number: 1),
        teamId: "bills", isOffRoster: false)
    await harness.reader.set(records: .success(record))
    await model.lookUp(trade)
    #expect(model.destination(of: trade) == .player(id: "p"))
    #expect(model.page(for: "p", event: trade)?.player.name == "Pat Vale")
    let unknown = event("u", at: 0, type: "cut", playerId: "nobody")
    await harness.reader.set(records: .success(nil))
    await model.lookUp(unknown)
    #expect(model.destination(of: unknown) == .feed)
}

@Test func aNameMatchesOnePlayerOrNobody() {
    func hit(_ id: String, _ position: Position, team: String) -> PlayerHit {
        PlayerHit(
            id: id, name: "Josh Allen", number: 1, position: position, college: nil, photoUrl: nil,
            team: Team(
                id: team, city: "", name: team, abbrev: "", conference: "", division: "",
                colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#69BE28"),
                logo: nil, logoDark: nil))
    }
    var payload = TeamEventPayload()
    payload.playerName = "Josh Allen"
    payload.position = "DB"
    let cut = TeamEvent(
        id: "c", type: "cut", tier: "everything", teamId: "rams", headline: "", detail: nil,
        payload: payload, source: "espn_transactions", occurredAt: .now)
    let quarterback = hit("qb", .qb, team: "bills")
    let corner = hit("cb", .cb, team: "jets")
    #expect(PlayerSearch.match(for: cut, in: [quarterback]) == nil, "not a defensive back")
    #expect(PlayerSearch.match(for: cut, in: [quarterback, corner])?.id == "cb")
    let safety = hit("s", .s, team: "rams")
    #expect(PlayerSearch.match(for: cut, in: [corner, safety])?.id == "s", "his own team's")
    #expect(PlayerSearch.match(for: cut, in: [corner, hit("s", .s, team: "bears")]) == nil)
}

@MainActor @Test func theFeedIsNeutralUntilItIsAboutOneTeam() async {
    let model = Harness(.success([])).model()
    await model.load()
    #expect(model.look == .neutralIfEnabled)
    model.show(.team("bills"))
    #expect(model.look == model.look(of: "bills"))
    model.show(FeedScope.all)
    model.openedTeamId = "rams"
    #expect(model.openedLook == model.look(of: "rams") ?? model.look)
}

@MainActor @Test func theFeedStartsEveryVisitOnTheTeamsFollowed() async {
    let harness = Harness(
        .success([
            event("rams", at: 999_200, team: "rams"), event("bills", at: 999_100, team: "bills"),
        ]))
    let model = harness.model()
    model.setHome(.teams(["rams", "seahawks"]))
    model.appear()
    await model.load()
    #expect(ids(model) == ["rams"])
    model.request("rams", about: event("t", at: 0, team: "rams", type: "trade"))
    #expect(!model.isAway && model.topic == .moves, "a followed team's news is already in it")
    model.request("bills")
    #expect(model.scope == .team("bills") && model.isAway)
    model.goHome()
    #expect(model.scope == .teams(["rams", "seahawks"]))
    model.setHome(.all)
    #expect(model.scope == .all)
}

@MainActor @Test func anOldStoryIsPagedDownTo() async {
    let all = (0..<180).map { event("\($0)", at: 999_000 - Double($0)) }
    let model = Harness(.success(all)).model()
    model.setHome(.all)
    model.request("seahawks", about: all[120])
    await model.load()
    #expect(model.focusId == "120" && ids(model).contains("120"))
    #expect(ids(model).count == 150, "no further than it has to")
}

@MainActor @Test func aBackupsMoveOpensTheTeamsOwnFeed() {
    let model = Harness(.success([])).model()
    model.setHome(.all)
    // Lineups across several teams leaves backups out.
    model.request("rams", about: event("d", at: 0, team: "rams", type: "depth_change"))
    #expect(model.scope == .team("rams") && model.isAway)
    model.setHome(.team("rams"))
    #expect(model.scope == .team("rams") && !model.isAway)
}

@MainActor @Test func aStoryThatIsGoneIsLookedForOnce() async {
    let harness = Harness(.success((0..<900).map { event("\($0)", at: 999_000 - Double($0)) }))
    let model = harness.model(favorite: nil)
    model.setHome(.all)
    model.request("seahawks", about: event("gone", at: 0))
    await model.load()
    #expect(await harness.reader.reads == [0, 50, 100, 150, 200, 250])
    await model.load()
    #expect(await harness.reader.reads.count == 7, "the next load reads the first page alone")
}

@MainActor @Test func theOldFeedReadsNoFurtherForAStory() async {
    let harness = Harness(.success((0..<180).map { event("\($0)", at: 999_000 - Double($0)) }))
    let model = harness.model(favorite: nil)
    model.request("seahawks", about: event("120", at: 0))
    await model.load()
    #expect(await harness.reader.reads == [0])
}

private func move(
    _ id: String, _ position: String, from old: Int?, to new: Int?, at time: TimeInterval = 999_000
) -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.previousDepthRank = old
    payload.depthRank = new
    return TeamEvent(
        id: id, type: "depth_change", tier: "everything", teamId: "seahawks", playerId: "a",
        headline: id, detail: nil, payload: payload, source: "espn_depth_chart",
        occurredAt: Date(timeIntervalSince1970: time), recordedAt: Date(timeIntervalSince1970: time)
    )
}

@MainActor @Test func aStoryAboutTheSpotABackupLeftLeadsToTheJoinedRow() async {
    let left = move("left", "SS", from: 2, to: nil)
    let model = Harness(.success([left, move("joined", "FS", from: nil, to: 3)])).model()
    model.request("seahawks", about: left)
    await model.load()
    #expect(model.focusId == "joined" && model.fieldCue?.event.id == "joined")
    #expect(model.digest.first?.id == "joined")
}

@MainActor @Test func aStoryWithItsOwnRowKeepsIt() async {
    let left = move("left", "SS", from: 2, to: nil)
    let events = [
        move("newer", "FS", from: 3, to: 2, at: 999_500), left,
        move("joined", "FS", from: nil, to: 3),
    ]
    let model = Harness(.success(events)).model()
    model.request("seahawks", about: left)
    await model.load()
    #expect(model.focusId == "left" && model.fieldCue?.event.id == "left")
}

@MainActor @Test func aStoryPickedMeanwhileStaysOnTheField() async {
    let left = move("left", "SS", from: 2, to: nil)
    let other = event("other", at: 998_000)
    let model = Harness(.success([left, move("joined", "FS", from: nil, to: 3), other])).model()
    model.request("seahawks", about: left)
    model.play(other)
    await model.load()
    #expect(model.fieldCue?.event.id == "other")
}

@MainActor @Test func aPageOfBackupMovesReadsOnToTheStarters() async {
    let backups = (0..<70).map { event("\($0)", at: 999_000 - Double($0), type: "depth_change") }
    let harness = Harness(.success(backups + [event("starter", at: 990_000)]))
    let model = harness.model()
    model.show(.team("seahawks"))
    await model.load()
    #expect(model.digest.first?.id == "starter")
    #expect(!model.list.hasMore)
}

@Test func leagueNewsRunsBiggestFirst() {
    func event(_ id: String, _ type: String, position: String? = nil, isStar: Bool? = nil)
        -> TeamEvent
    {
        var payload = TeamEventPayload()
        payload.position = position
        payload.isStar = isStar
        return TeamEvent(
            id: id, type: type, tier: "everything", teamId: "rams", headline: id, detail: nil,
            payload: payload, source: "espn_transactions", occurredAt: .now)
    }
    let ranked = FeedHighlights.ranked([
        event("trade", "trade"), event("qb out", "starter_availability", position: "QB"),
        event("new qb", "starter_change", position: "QB"), event("record", "record_chase"),
        event("star cut", "cut", isStar: true),
    ])
    #expect(ranked.map(\.id) == ["star cut", "record", "new qb", "qb out", "trade"])
}

@MainActor @Test func theFeedFollowsByDefaultAndStartsEmptyWithNobodyFollowed() throws {
    let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
    let preferences = UserPreferences(defaults: defaults)
    let store = FollowedTeamsStore(preferences: preferences, followsByDefault: true)

    #expect(store.scope(favorite: nil) == .teams([]))
    #expect(store.scope(favorite: "seahawks") == .team("seahawks"))
    store.toggle("rams", favorite: nil)
    store.toggle("rams", favorite: nil)
    #expect(store.scope(favorite: nil) == .teams([]))
    store.setShowsAll(true)
    #expect(store.scope(favorite: nil) == .all)
}

@Test func aStarRuledOutOnAnotherTeamLeadsWithHisSpot() {
    var payload = TeamEventPayload()
    payload.playerName = "Darius Webb"
    payload.position = "CB"
    payload.designation = "out"
    payload.injury = "knee"
    payload.honor = "4× Pro Bowl"
    let event = TeamEvent(
        id: "a", type: "starter_availability", tier: "big_moments", teamId: "browns",
        headline: "x", detail: nil, payload: payload, source: "espn_depth_chart",
        occurredAt: .now)

    let line = FeedLine(event, teamName: "Browns", isHighlight: true)

    #expect(line.text == "Cornerback Darius Webb is out")
    #expect(line.note == "Knee")
}

@MainActor
@Test func allTeamsTurnedOnByFollowingNobodyIsNotTakenAsAChoice() throws {
    let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
    let preferences = UserPreferences(defaults: defaults)
    preferences.feedShowsAllTeams = true

    let store = FollowedTeamsStore(preferences: preferences, followsByDefault: true)
    #expect(store.scope(favorite: nil) == .teams([]))

    store.setShowsAll(true)
    let again = FollowedTeamsStore(preferences: preferences, followsByDefault: true)
    #expect(again.scope(favorite: nil) == .all)
}

@MainActor
@Test func aListMadeBeforeTheHomeScopeWasKnownGainsItsHighlights() throws {
    let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
    let model = FeedTabModel(
        repository: FeedReader(.success([])), preferences: UserPreferences(defaults: defaults))

    model.request("seahawks")
    model.setHighlights(true)
    model.setHome(.team("seahawks"))

    #expect(model.list.includesHighlights)
}

@Test func aPromotionOffAPracticeSquadIsNotASquadMove() {
    var payload = TeamEventPayload()
    payload.scope = "to the practice squad"
    let squad = TeamEvent(
        id: "p", type: "signing", tier: "everything", teamId: "seahawks", headline: "p",
        detail: nil, payload: payload, source: "espn_transactions", occurredAt: .now)
    #expect(FeedRetention.isPracticeSquad(squad))
    payload.scope = "from the practice squad to the active roster"
    let promotion = TeamEvent(
        id: "q", type: "signing", tier: "everything", teamId: "seahawks", headline: "q",
        detail: nil, payload: payload, source: "espn_transactions", occurredAt: .now)
    #expect(!FeedRetention.isPracticeSquad(promotion))
}

@MainActor @Test func theFavoritesNewsLeadsAListOfSeveralTeams() async {
    let other = event("a", at: 999_500, team: "bills", type: "starter_change")
    let own = event("b", at: 999_000, type: "starter_change")
    let model = Harness(.success([other, own])).model()
    await model.load()
    #expect(model.digest.first?.id == "b")
    #expect(model.fieldCue?.event.id == "b")
}

@MainActor @Test func aTappedStoryStaysOnTheFieldUntilTheReaderScrolls() async {
    let first = event("a", at: 999_500, team: "bills")
    let lower = event("b", at: 999_000, team: "bills")
    let model = Harness(.success([first, lower])).model()
    await model.load()
    model.pick(lower)
    let playing = model.fieldCue
    #expect(playing?.event.id == "b")
    // The list coming to rest without a scroll, as when a row's details arrive.
    model.follow([first, lower])
    #expect(model.fieldCue == playing)
    model.pick(lower)
    #expect(model.fieldCue != playing, "a second tap plays it again")
    model.releasePick()
    model.follow([first, lower])
    #expect(model.fieldCue?.event.id == "a")
}

@MainActor @Test func aLineupChangeLeadsToItsPlayersPageFromTheButton() async {
    let harness = Harness(.success([]))
    let model = harness.model()
    var payload = TeamEventPayload()
    payload.position = "QB"
    let change = TeamEvent(
        id: "s", type: "starter_change", tier: "big_moments", teamId: "bills", playerId: "p",
        headline: "s", detail: nil, payload: payload, source: "espn_depth_chart",
        occurredAt: .now)
    let nobody = event("n", at: 0, type: "trade")
    #expect(model.hasPage(change))
    #expect(!model.hasPage(nobody))
    #expect(model.canPlay(change) == nil, "unknown until the roster is read")
    await harness.reader.set(
        records: .success(
            PlayerRecord(
                player: Player(id: "p", name: "Pat Vale", position: .qb, depthRank: 2, number: 1),
                teamId: "bills", isOffRoster: false)))
    #expect(await model.pagePlayerId(for: change) == "p")
    #expect(model.canPlay(change) == false, "nobody by that id is on the field")
}

@MainActor @Test func aPlayerOnTheReadRosterPlaysAndOpensWithoutReadingItAgain() async {
    let harness = Harness(.success([]))
    let model = harness.model()
    await harness.reader.set(players: [
        Player(id: "p", name: "Pat Vale", position: .qb, depthRank: 1, number: 1)
    ])
    await model.loadRoster("bills")
    let news = event("g", at: 0, team: "bills", type: "historic_week", playerId: "p")
    #expect(model.canPlay(news) == true)
    #expect(await model.pagePlayerId(for: news) == "p")
    #expect(await harness.reader.rosterReads == 1)
}
