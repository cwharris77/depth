import SwiftData
import Testing

@testable import Depth

#if UITEST_FIXTURES
    @MainActor
    private func loadedSearch() async -> GlobalSearchViewModel {
        let schema = Schema(DepthCacheSchema.models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        let model = GlobalSearchViewModel(
            repository: CachingDepthRepository(
                underlying: FixtureDepthRepository.load(arguments: []),
                store: CachedSnapshotStore(modelContainer: container)))
        await model.load()
        return model
    }

    @Test @MainActor func emptyQueryBrowsesAllTeamsAndReturnsNoResults() async {
        let model = await loadedSearch()
        await model.search()
        #expect(model.conferences.map(\.name) == ["AFC", "NFC"])
        #expect(model.conferences.flatMap(\.teams).count == 32)
        #expect(model.teams.isEmpty)
        #expect(model.players.isEmpty)
        #expect(model.uniforms.isEmpty)
        #expect(!model.hasNoMatches)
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
