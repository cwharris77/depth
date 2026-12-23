import SwiftData
import Testing

@testable import Depth

#if UITEST_FIXTURES
    @MainActor
    private func loadedSearch(loading: Bool = true) async -> GlobalSearchViewModel {
        let schema = Schema(DepthCacheSchema.models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        let model = GlobalSearchViewModel(
            repository: CachingDepthRepository(
                underlying: FixtureDepthRepository.load(arguments: []),
                store: CachedSnapshotStore(modelContainer: container)))
        if loading { await model.load() }
        return model
    }

    @Test @MainActor func emptyQueryReturnsNoResults() async {
        let model = await loadedSearch()
        await model.search()
        #expect(model.teams.isEmpty)
        #expect(model.players.isEmpty)
        #expect(model.uniforms.isEmpty)
        #expect(!model.hasNoMatches)
    }

    @Test @MainActor func aTeamNameListsItsStartersQuarterbackFirst() async {
        let model = await loadedSearch()
        model.query = "seahawks"
        await model.search()
        #expect(model.players.first?.position == .qb)
        #expect(model.players.count <= SearchRules.playerLimit)
        #expect(model.players.allSatisfy { $0.teamId == "seahawks" })
    }

    @Test @MainActor func startersArriveWhenTheQueryIsTypedBeforeTeamsLoad() async {
        let model = await loadedSearch(loading: false)
        model.query = "seahawks"
        await model.search()
        await model.load()
        #expect(model.players.first?.position == .qb)
    }

    @Test @MainActor func aRecentPlayerFollowsThemToTheirCurrentTeam() async {
        let model = await loadedSearch()
        let stale = RecentSearch(
            selection: .player(id: "ui-departed-player", teamId: "bills"), title: "Departed",
            teamId: "bills")
        let current = await model.current(stale)
        #expect(current.selection == .player(id: "ui-departed-player", teamId: "seahawks"))
        #expect(current.teamId == "seahawks")
    }

    @Test @MainActor func aYearAloneListsNoTeamsOrPlayers() async {
        let model = await loadedSearch()
        model.query = "2005"
        await model.search()
        #expect(model.teams.isEmpty)
        #expect(model.seasons.isEmpty)
        #expect(model.players.isEmpty)
        #expect(model.uniforms.allSatisfy { SearchRules.wasWorn($0, in: 2005) })
    }

    @Test @MainActor func aTeamAndYearOffersThatSeason() async {
        let model = await loadedSearch()
        model.query = "bills 2005"
        await model.search()
        #expect(model.teams.isEmpty)
        #expect(model.seasons.map(\.team.id) == ["bills"])
        #expect(model.seasons.first?.year == 2005)
        #expect(model.players.isEmpty)
    }

    @Test @MainActor func aTeamNameGroupsTheTeamAndItsUniforms() async {
        let model = await loadedSearch()
        model.query = "bills"
        await model.search()
        #expect(model.teams.map(\.id) == ["bills"])
        #expect(!model.uniforms.isEmpty)
        #expect(model.uniforms.allSatisfy { $0.teamId == "bills" })
        #expect(model.uniforms.count <= GlobalSearchViewModel.uniformLimit)
    }

    @Test @MainActor func aQueryNothingMatchesIsReportedOnlyOnceTheSearchReturns() async {
        let model = await loadedSearch()
        model.query = "zzzzqq"
        #expect(!model.hasNoMatches)
        await model.search()
        #expect(model.hasNoMatches)
    }

#endif

@Test @MainActor func teamRouteStoreCarriesAPlayerOnceAndCountsRequests() {
    let store = TeamRouteStore()
    store.request(teamId: "bills", playerId: "p1")
    #expect(store.requestCount == 1)
    #expect(store.consume().playerId == "p1")
    #expect(store.consume().playerId == nil)
    #expect(store.requestCount == 1)
}

@Test func aYearIsReadOutOfTheQuery() {
    #expect(SearchRules.parse("hawks 2005", latest: 2026) == .init(text: "hawks", year: 2005))
    #expect(SearchRules.parse("2005", latest: 2026) == .init(text: "", year: 2005))
    #expect(SearchRules.parse("49ers", latest: 2026) == .init(text: "49ers", year: nil))
    #expect(SearchRules.parse("12", latest: 2026) == .init(text: "12", year: nil))
    #expect(SearchRules.parse("3000", latest: 2026) == .init(text: "3000", year: nil))
}

@Test func startersGoSkillPositionsThenDefenseThenTheLine() {
    let positions: [Position] = [.lt, .cb, .te, .de, .wr, .rb, .qb, .lb, .s, .dt]
    var players = positions.map {
        Player(id: $0.rawValue, position: $0, depthRank: 1, number: 1)
    }
    players.append(Player(id: "backup", position: .qb, depthRank: 2, number: 2))
    let picked = SearchRules.starters(players: players, seats: nil, limit: 9)
    #expect(picked.map(\.position) == [.qb, .rb, .wr, .te, .de, .lb, .cb, .s, .dt])
}

@Test func aRecentSearchMovesToTheFrontOnce() {
    let first = RecentSearch(selection: .team(id: "bills"), title: "Buffalo Bills")
    let second = RecentSearch(selection: .uniform(id: "k"), title: "Bills Home")
    var recents = SearchRules.recording(first, into: [])
    recents = SearchRules.recording(second, into: recents)
    recents = SearchRules.recording(first, into: recents)
    #expect(recents.map(\.title) == ["Buffalo Bills", "Bills Home"])
}

@Test func aPlayerWhoChangedTeamsStaysOneRecentPick() {
    let before = RecentSearch(selection: .player(id: "p", teamId: "bills"), title: "A")
    let after = RecentSearch(selection: .player(id: "p", teamId: "seahawks"), title: "A")
    #expect(SearchRules.recording(after, into: [before]) == [after])
}
