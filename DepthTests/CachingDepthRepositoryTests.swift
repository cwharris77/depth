import Foundation
import SwiftData
import Testing
@testable import Depth

// Cache-layer coverage: cache hit/miss, deduplicated refresh, retained last-good data
// on a failed background refresh, and the app-config network-first/cache-fallback split.

private actor FakeDepthRepository: DepthRepository {
    var teamsResult: Result<[Team], Error>
    var snapshotResults: [String: Result<TeamSnapshot, Error>]
    var seasonResults: [Int: Result<TeamSnapshot, Error>]
    var statsResults: [String: Result<TeamStatsPage, Error>]
    var scheduleResults: [String: Result<TeamSchedule, Error>]
    var recentParticipationResult: RecentParticipation?
    var appConfigResult: Result<AppConfig, Error>
    var uniformsResult: Result<[UniformListing], Error>
    private(set) var teamSnapshotCallCount: [String: Int] = [:]
    private(set) var teamsCallCount = 0
    private(set) var seasonCallCount = 0
    private(set) var teamStatsCallCount: [String: Int] = [:]
    private(set) var scheduleCallCount: [String: Int] = [:]
    private(set) var recentParticipationCallCount = 0
    private(set) var uniformsCallCount = 0

    init(
        teamsResult: Result<[Team], Error> = .success([]),
        snapshotResults: [String: Result<TeamSnapshot, Error>] = [:],
        seasonResults: [Int: Result<TeamSnapshot, Error>] = [:],
        statsResults: [String: Result<TeamStatsPage, Error>] = [:],
        scheduleResults: [String: Result<TeamSchedule, Error>] = [:],
        recentParticipationResult: RecentParticipation? = nil,
        appConfigResult: Result<AppConfig, Error> = .success(
            AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)),
        uniformsResult: Result<[UniformListing], Error> = .success([])
    ) {
        self.teamsResult = teamsResult
        self.snapshotResults = snapshotResults
        self.seasonResults = seasonResults
        self.statsResults = statsResults
        self.scheduleResults = scheduleResults
        self.recentParticipationResult = recentParticipationResult
        self.appConfigResult = appConfigResult
        self.uniformsResult = uniformsResult
    }

    func teams() async throws -> [Team] {
        teamsCallCount += 1
        return try teamsResult.get()
    }

    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        teamSnapshotCallCount[teamId, default: 0] += 1
        guard let result = snapshotResults[teamId] else { throw DepthError.notFound }
        return try result.get()
    }

    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        seasonCallCount += 1
        guard let result = seasonResults[season] else { throw DepthError.notFound }
        return try result.get()
    }

    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        let key = scheduleCacheKey(teamId: teamId, season: season)
        scheduleCallCount[key, default: 0] += 1
        guard let result = scheduleResults[key] else { throw DepthError.notFound }
        return try result.get()
    }

    func teamStats(teamId: String) async throws -> TeamStatsPage {
        teamStatsCallCount[teamId, default: 0] += 1
        guard let result = statsResults[teamId] else { throw DepthError.notFound }
        return try result.get()
    }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }

    func recentParticipation(teamId: String) async throws -> RecentParticipation? {
        recentParticipationCallCount += 1
        return recentParticipationResult
    }

    func injuryReport(teamId: String) async throws -> InjuryReport {
        InjuryReport(
            teamId: teamId, freshness: .stale, season: 2026, week: 12,
            sourceUpdatedAt: "2026-12-06T07:01:07Z", players: [])
    }

    func appConfig() async throws -> AppConfig {
        try appConfigResult.get()
    }

    func listUniforms() async throws -> [UniformListing] {
        uniformsCallCount += 1
        return try uniformsResult.get()
    }

    func setSnapshotResult(_ result: Result<TeamSnapshot, Error>, forTeam teamId: String) {
        snapshotResults[teamId] = result
    }

    func setStatsResult(_ result: Result<TeamStatsPage, Error>, forTeam teamId: String) {
        statsResults[teamId] = result
    }

    func setScheduleResult(_ result: Result<TeamSchedule, Error>, teamId: String, season: Int?) {
        scheduleResults[scheduleCacheKey(teamId: teamId, season: season)] = result
    }

    func setUniformsResult(_ result: Result<[UniformListing], Error>) {
        uniformsResult = result
    }

    func callCount(forTeam teamId: String) -> Int {
        teamSnapshotCallCount[teamId, default: 0]
    }

    func statsCallCount(forTeam teamId: String) -> Int {
        teamStatsCallCount[teamId, default: 0]
    }

    func scheduleCallCount(teamId: String, season: Int?) -> Int {
        scheduleCallCount[scheduleCacheKey(teamId: teamId, season: season), default: 0]
    }

    func historyCallCount() -> Int { seasonCallCount }

    func teamsCalls() -> Int { teamsCallCount }

    func uniformsCallCountValue() -> Int { uniformsCallCount }
}

private func inMemoryContainer() -> ModelContainer {
    let schema = Schema(DepthCacheSchema.models)
    let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try! ModelContainer(for: schema, configurations: [configuration])
}

private func inMemoryStore() -> CachedSnapshotStore {
    CachedSnapshotStore(modelContainer: inMemoryContainer())
}

private func team(id: String = "bills", city: String = "Buffalo") -> Team {
    Team(
        id: id, city: city, name: "Bills", abbrev: "BUF", conference: "AFC", division: "East",
        colors: TeamColors(primary: "#00338d", secondary: "#d50a0a", accent: "#d50a0a"),
        logo: nil, logoDark: nil
    )
}

private func snapshot(teamId: String = "bills") -> TeamSnapshot {
    TeamSnapshot(team: team(id: teamId), players: [], specialTeams: [], uniforms: [])
}

private func statsPage(teamId: String = "bills") -> TeamStatsPage {
    TeamStatsPage(team: team(id: teamId), seasons: [], upcomingSeason: nil, currentSeason: 2026)
}

private func schedule(season: Int = 2026) -> TeamSchedule {
    TeamSchedule(
        season: season,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "2026-09-13", isHome: true,
                opponent: team(id: "jets"), teamScore: 24, opponentScore: 17, result: .win
            )
        ]
    )
}

private func recentParticipation() -> RecentParticipation {
    RecentParticipation(
        teamId: "bills",
        season: 2025,
        windowStartWeek: 15,
        windowEndWeek: 17,
        gameIds: ["g15", "g16", "g17"],
        source: "nflverse / Pro Football Reference",
        updatedAt: "2026-01-05T12:00:00.000Z",
        players: []
    )
}

@Test func teamSnapshotFetchesFromUnderlyingOnCacheMiss() async throws {
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let result = try await repository.teamSnapshot(teamId: "bills")
    #expect(result.team.id == "bills")
    #expect(await underlying.callCount(forTeam: "bills") == 1)
}

@Test func historicalRosterDelegatesWithoutEnteringTheCurrentSnapshotCache() async throws {
    let historical = snapshot(teamId: "bills")
    let underlying = FakeDepthRepository(seasonResults: [2013: .success(historical)])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let first = try await repository.teamSeason(teamId: "bills", season: 2013)
    let second = try await repository.teamSeason(teamId: "bills", season: 2013)

    #expect(first == historical)
    #expect(second == historical)
    #expect(await underlying.historyCallCount() == 2)
}

/// The first screen reads the chart the launch preload fetched, whether it arrives while the
/// fetch is running or after it has finished.
@Test(arguments: [false, true])
func preloadedStartupChartIsFetchedOnce(readsAfterPreload: Bool) async throws {
    let underlying = FakeDepthRepository(
        snapshotResults: ["seahawks": .success(snapshot(teamId: "seahawks"))])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let preload = Task { await repository.preloadStartupChart(teamId: "seahawks") }
    if readsAfterPreload { await preload.value }
    _ = try await repository.teamSnapshot(teamId: "seahawks")
    await preload.value
    _ = await repository.revalidatedTeamSnapshot(teamId: "seahawks")

    #expect(await underlying.callCount(forTeam: "seahawks") == 1)
}

@Suite struct CachingDepthRepositoryTests {
    @Test func teamScheduleCacheWrittenBeforeMarketStillDecodes() throws {
        let data = Data(
            """
            {
              "season": 2026,
              "games": [{
                "week": 1,
                "isBye": false,
                "date": "2026-09-13",
                "isHome": true,
                "opponent": null,
                "teamScore": null,
                "opponentScore": null,
                "result": null
              }]
            }
            """.utf8
        )

        let cached = try JSONDecoder().decode(TeamSchedule.self, from: data)

        #expect(cached.games[0].market == nil)
    }

    @Test func recentParticipationDelegatesDirectlyWithoutEnteringTheCache() async throws {
        let expected = recentParticipation()
        let underlying = FakeDepthRepository(recentParticipationResult: expected)
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

        let result = try await repository.recentParticipation(teamId: "bills")

        #expect(result == expected)
        #expect(await underlying.recentParticipationCallCount == 1)
    }

    @Test func injuryReportDelegatesRatherThanUsingTheUnavailableDefault() async throws {
        let repository = CachingDepthRepository(
            underlying: FakeDepthRepository(), store: inMemoryStore())

        let report = try await repository.injuryReport(teamId: "bills")

        #expect(report.freshness == .stale)
        #expect(report.week == 12)
    }
}

@Test func teamSnapshotReturnsCachedValueWithoutBlockingOnNetwork() async throws {
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamSnapshot(teamId: "bills")  // primes the cache
    let cached = try await repository.teamSnapshot(teamId: "bills")
    #expect(cached.team.id == "bills")
}

@Test func failedBackgroundRefreshRetainsLastGoodSnapshot() async throws {
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamSnapshot(teamId: "bills")  // primes the cache with a good snapshot
    await underlying.setSnapshotResult(.failure(DepthError.server("boom")), forTeam: "bills")

    // Cache-hit path fires a background refresh; give it a moment to run and fail.
    _ = try await repository.teamSnapshot(teamId: "bills")
    try await Task.sleep(nanoseconds: 200_000_000)

    let stillCached = try await repository.teamSnapshot(teamId: "bills")
    #expect(
        stillCached.team.id == "bills",
        "a failed refresh must not clear the previously cached snapshot")
}

@Test func concurrentTeamSnapshotCallsWithNoCacheDedupToOneUnderlyingFetch() async throws {
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    async let first = repository.teamSnapshot(teamId: "bills")
    async let second = repository.teamSnapshot(teamId: "bills")
    _ = try await (first, second)

    #expect(
        await underlying.callCount(forTeam: "bills") == 1,
        "concurrent refreshes for the same team must be deduplicated")
}

@Test func teamsReturnsCachedListOnCacheHit() async throws {
    let underlying = FakeDepthRepository(teamsResult: .success([team()]))
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let first = try await repository.teams()
    let second = try await repository.teams()
    #expect(first.map(\.id) == ["bills"])
    #expect(second.map(\.id) == ["bills"])
}

@Test func appConfigPrefersFreshNetworkValueOverCache() async throws {
    let store = inMemoryStore()
    try await store.saveAppConfig(
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil), cachedAt: Date())
    let underlying = FakeDepthRepository(
        appConfigResult: .success(AppConfig(minimumSupportedBuild: 5, maintenanceMessage: nil)))
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let config = try await repository.appConfig()
    #expect(
        config.minimumSupportedBuild == 5,
        "app_config must try the network first, never serve a stale cached minimum when the network succeeds"
    )
}

@Test func appConfigFallsBackToCacheWhenNetworkFails() async throws {
    let store = inMemoryStore()
    try await store.saveAppConfig(
        AppConfig(minimumSupportedBuild: 3, maintenanceMessage: nil), cachedAt: Date())
    let underlying = FakeDepthRepository(appConfigResult: .failure(DepthError.offline))
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let config = try await repository.appConfig()
    #expect(config.minimumSupportedBuild == 3)
}

@Test func appConfigThrowsWhenNetworkFailsAndNothingWasEverCached() async throws {
    let underlying = FakeDepthRepository(appConfigResult: .failure(DepthError.offline))
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    await #expect(throws: DepthError.self) {
        _ = try await repository.appConfig()
    }
}

@Test func incompatibleSchemaVersionRowIsDiscardedAsCacheMiss() async throws {
    let container = inMemoryContainer()
    let context = ModelContext(container)
    let payload = try JSONEncoder().encode(snapshot())
    // Write directly with a version this build doesn't recognize — "safe schema
    // discard" means the read path must treat this as no cache at all,
    // not attempt to decode a payload shape that may no longer match.
    context.insert(
        CachedTeamSnapshot(
            teamId: "bills", payload: payload, schemaVersion: depthCacheSchemaVersion + 1,
            cachedAt: Date()))
    try context.save()

    let store = CachedSnapshotStore(modelContainer: container)
    let cached = try await store.teamSnapshot(teamId: "bills")
    #expect(cached == nil)

    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    let result = try await repository.teamSnapshot(teamId: "bills")
    #expect(
        result.team.id == "bills",
        "a discarded incompatible row falls through to a real network fetch")
}

@Test func teamSnapshotCachedAtReturnsNilForARowTeamSnapshotWouldDiscard() async throws {
    let container = inMemoryContainer()
    let context = ModelContext(container)
    let payload = try JSONEncoder().encode(snapshot())
    context.insert(
        CachedTeamSnapshot(
            teamId: "bills", payload: payload, schemaVersion: depthCacheSchemaVersion + 1,
            cachedAt: Date()))
    try context.save()

    let store = CachedSnapshotStore(modelContainer: container)
    let cachedAt = try await store.teamSnapshotCachedAt(teamId: "bills")
    #expect(
        cachedAt == nil,
        "a stale-label caller must never see a cache date for a row teamSnapshot() treats as missing"
    )
}

@Test func incompatibleAppConfigSchemaVersionIsDiscardedAsCacheMiss() async throws {
    let container = inMemoryContainer()
    let context = ModelContext(container)
    context.insert(
        CachedAppConfig(
            config: AppConfig(minimumSupportedBuild: 7, maintenanceMessage: nil),
            schemaVersion: depthCacheSchemaVersion + 1, cachedAt: Date()
        ))
    try context.save()

    let store = CachedSnapshotStore(modelContainer: container)
    let cached = try await store.appConfig()
    #expect(cached == nil)
}

// MARK: - Team stats cache

@Test func teamStatsFetchesFromUnderlyingOnCacheMiss() async throws {
    let underlying = FakeDepthRepository(statsResults: ["bills": .success(statsPage())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let page = try await repository.teamStats(teamId: "bills")
    #expect(page.team.id == "bills")
    #expect(await underlying.statsCallCount(forTeam: "bills") == 1)
}

@Test func teamStatsReturnsCachedPageWithoutBlockingOnNetwork() async throws {
    let underlying = FakeDepthRepository(statsResults: ["bills": .success(statsPage())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamStats(teamId: "bills")  // primes the cache

    // The underlying goes dark after priming. `teamStats` is cache-first + background
    // refresh, so the warm read must be served from the store and must not block on — or
    // fail with — the underlying; the refresh it kicks off is fire-and-forget and swallows
    // this error. Asserting the value served, not the call count, is the real invariant:
    // that background Task legitimately makes a second call, so the contract is the value
    // served rather than a call count.
    await underlying.setStatsResult(.failure(DepthError.server("boom")), forTeam: "bills")
    let cached = try await repository.teamStats(teamId: "bills")
    #expect(
        cached.team.id == "bills",
        "a warm cache must serve the last good page without blocking on the network")
}

@Test func failedStatsBackgroundRefreshRetainsLastGoodPage() async throws {
    let underlying = FakeDepthRepository(statsResults: ["bills": .success(statsPage())])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamStats(teamId: "bills")  // primes the cache with a good page
    await underlying.setStatsResult(.failure(DepthError.server("boom")), forTeam: "bills")

    // Cache-hit path fires a background refresh; give it a moment to run and fail.
    _ = try await repository.teamStats(teamId: "bills")
    try await Task.sleep(nanoseconds: 200_000_000)

    let stillCached = try await repository.teamStats(teamId: "bills")
    #expect(
        stillCached.team.id == "bills",
        "a failed refresh must not clear the previously cached stats page")
}

@Test func incompatibleStatsSchemaVersionRowIsDiscardedAsCacheMiss() async throws {
    let container = inMemoryContainer()
    let context = ModelContext(container)
    let payload = try JSONEncoder().encode(statsPage())
    context.insert(
        CachedTeamStats(
            teamId: "bills", payload: payload, schemaVersion: depthCacheSchemaVersion + 1,
            cachedAt: Date()))
    try context.save()

    let store = CachedSnapshotStore(modelContainer: container)
    let cached = try await store.teamStats(teamId: "bills")
    #expect(cached == nil)

    let underlying = FakeDepthRepository(statsResults: ["bills": .success(statsPage())])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    let result = try await repository.teamStats(teamId: "bills")
    #expect(
        result.team.id == "bills",
        "a discarded incompatible row falls through to a real network fetch")
}

// Regression coverage for stale team records: a team's W-L record/PF/PA can change between
// app launches with no indication that either
// reading was stale, because teamStats originally served a cached page of any age
// (same pattern as teamSnapshot). These three tests mirror the teamSchedule TTL tests
// above exactly — teamStats now gets the identical TTL-bounded treatment, since a
// team's record is score data with the same "finalizes on a different cadence than
// rosters" staleness problem as a schedule.
@Test func expiredTeamStatsTTLGoesNetworkFirst() async throws {
    let store = inMemoryStore()
    try await store.saveTeamStats(
        statsPage(), teamId: "bills",
        cachedAt: Date().addingTimeInterval(-CachingDepthRepository.statsTTL - 1))
    let underlying = FakeDepthRepository(statsResults: ["bills": .success(statsPage())])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let result = try await repository.teamStats(teamId: "bills")
    #expect(result.team.id == "bills")
    #expect(
        await underlying.statsCallCount(forTeam: "bills") == 1,
        "an expired stats page must refresh from the network, not serve the stale record")
}

@Test func expiredTeamStatsFallsBackToCacheWhenNetworkFails() async throws {
    let store = inMemoryStore()
    try await store.saveTeamStats(
        statsPage(), teamId: "bills",
        cachedAt: Date().addingTimeInterval(-CachingDepthRepository.statsTTL - 1))
    let underlying = FakeDepthRepository(statsResults: ["bills": .failure(DepthError.offline)])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let result = try await repository.teamStats(teamId: "bills")
    #expect(
        result.team.id == "bills",
        "an expired page whose refresh fails must still fall back to the last good cached page")
}

// MARK: - Team schedule cache

@Test func teamScheduleFetchesFromUnderlyingOnCacheMiss() async throws {
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: nil): .success(schedule())
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let result = try await repository.teamSchedule(teamId: "bills", season: nil)
    #expect(result.season == 2026)
    #expect(await underlying.scheduleCallCount(teamId: "bills", season: nil) == 1)
}

@Test func teamScheduleReturnsCachedValueWithinTTLWithoutBlocking() async throws {
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: nil): .success(schedule())
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamSchedule(teamId: "bills", season: nil)  // primes the cache

    // Same contract as the uniform-list and teamStats warm reads: the underlying goes dark
    // after priming, and the within-TTL read must be served from the store without blocking
    // on — or failing with — the underlying. The refresh it fires is fire-and-forget and
    // swallows this error; a call-count assertion would race that Task.
    await underlying.setScheduleResult(
        .failure(DepthError.server("boom")), teamId: "bills", season: nil)
    let cached = try await repository.teamSchedule(teamId: "bills", season: nil)
    #expect(
        cached.season == 2026,
        "a warm cache within TTL must serve the last good schedule without blocking on the network")
}

@Test func expiredTeamScheduleTTLGoesNetworkFirst() async throws {
    let store = inMemoryStore()
    try await store.saveTeamSchedule(
        schedule(), teamId: "bills", season: nil,
        cachedAt: Date().addingTimeInterval(-CachingDepthRepository.scheduleTTL - 1))
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: nil): .success(schedule(season: 2026))
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let result = try await repository.teamSchedule(teamId: "bills", season: nil)
    #expect(result.season == 2026)
    #expect(
        await underlying.scheduleCallCount(teamId: "bills", season: nil) == 1,
        "an expired schedule must refresh from the network, not serve the stale week")
}

@Test func expiredTeamScheduleFallsBackToCacheWhenNetworkFails() async throws {
    let store = inMemoryStore()
    try await store.saveTeamSchedule(
        schedule(), teamId: "bills", season: nil,
        cachedAt: Date().addingTimeInterval(-CachingDepthRepository.scheduleTTL - 1))
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: nil): .failure(DepthError.offline)
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    let result = try await repository.teamSchedule(teamId: "bills", season: nil)
    #expect(result.season == 2026, "a failed refresh must retain the last good schedule")
}

@Test func defaultSeasonFetchPrimesConcreteSeasonRow() async throws {
    let season = currentRosterSeason()
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: nil): .success(schedule(season: season))
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.teamSchedule(teamId: "bills", season: nil)  // primes default + 2026
    let concrete = try await repository.teamSchedule(teamId: "bills", season: season)
    #expect(concrete.season == season)
    // The cache hit starts a background refresh; wait for it so the count is settled. A miss
    // would have thrown above, since the fake has no result for a concrete season.
    _ = await repository.revalidatedTeamSchedule(teamId: "bills", season: season)
    #expect(
        await underlying.scheduleCallCount(teamId: "bills", season: season) == 1,
        "the resolved concrete season should be warm after a nil-season fetch")
}

// The season rolls over before its last game is played, so the one just ended is still changing.
@Test func justEndedSeasonScheduleStillRevalidates() async throws {
    let season = currentRosterSeason() - 1
    let store = inMemoryStore()
    try await store.saveTeamSchedule(
        schedule(season: season), teamId: "bills", season: season, cachedAt: Date())
    let underlying = FakeDepthRepository(scheduleResults: [
        scheduleCacheKey(teamId: "bills", season: season): .success(schedule(season: season))
    ])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    _ = try await repository.teamSchedule(teamId: "bills", season: season)
    _ = await repository.revalidatedTeamSchedule(teamId: "bills", season: season)

    #expect(await underlying.scheduleCallCount(teamId: "bills", season: season) == 1)
}

@Test func olderSeasonScheduleIsServedWithoutRevalidating() async throws {
    let season = currentRosterSeason() - 2
    let store = inMemoryStore()
    try await store.saveTeamSchedule(
        schedule(season: season), teamId: "bills", season: season, cachedAt: Date())
    let underlying = FakeDepthRepository(scheduleResults: [:])
    let repository = CachingDepthRepository(underlying: underlying, store: store)

    _ = try await repository.teamSchedule(teamId: "bills", season: season)
    _ = await repository.revalidatedTeamSchedule(teamId: "bills", season: season)

    #expect(await underlying.scheduleCallCount(teamId: "bills", season: season) == 0)
}

// MARK: - Uniform archive list cache

private func uniformListing(id: String = "bills-home") -> UniformListing {
    UniformListing(
        id: id, teamId: "bills", teamName: "Buffalo Bills", teamAbbrev: "BUF",
        teamShortName: "Bills", conference: "AFC",
        division: "East", kind: .home, name: "Home", yearStart: 2025, yearEnd: nil,
        isCurrent: true,
        colors: TeamColors(
            primary: "#00338D", secondary: "#C60C30", accent: "#D50A0A"
        ),
        imagePath: "/uniforms/bills-home.webp"
    )
}

@Test func uniformListFetchesFromUnderlyingOnCacheMiss() async throws {
    let underlying = FakeDepthRepository(uniformsResult: .success([uniformListing()]))
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    let result = try await repository.listUniforms()
    #expect(result.count == 1)
    #expect(await underlying.uniformsCallCount == 1)
}

@Test func uniformListReturnsCachedValueWithoutRefetch() async throws {
    let underlying = FakeDepthRepository(uniformsResult: .success([uniformListing()]))
    let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

    _ = try await repository.listUniforms()  // primes the cache

    // The underlying goes dark after priming. `listUniforms` is cache-first + background
    // refresh (CachingDepthRepository's header), so the warm read must be served from the
    // store and must not block on — or fail with — the underlying; the refresh it kicks
    // off is fire-and-forget and swallows this error.
    //
    // The background Task may make a second call, so the contract is the value served rather
    // than a call count.
    await underlying.setUniformsResult(.failure(DepthError.notFound))
    let cached = try await repository.listUniforms()
    #expect(cached.count == 1)
}

// MARK: - User-initiated refresh (network-first, bypasses the cache window)

@Suite struct CachingDepthRepositoryForcedRefreshTests {
    private static func staleSnapshot() -> TeamSnapshot { snapshot(teamId: "bills") }

    private static func changedSnapshot() -> TeamSnapshot {
        TeamSnapshot(
            team: team(id: "bills", city: "Orchard Park"), players: [], specialTeams: [],
            uniforms: [])
    }

    @Test func freshTeamSnapshotBypassesAFreshCacheRowAndStoresTheResult() async throws {
        let store = inMemoryStore()
        try await store.saveTeamSnapshot(Self.staleSnapshot(), teamId: "bills", cachedAt: Date())
        let underlying = FakeDepthRepository(
            snapshotResults: ["bills": .success(Self.changedSnapshot())])
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        let result = try await repository.freshTeamSnapshot(teamId: "bills")

        #expect(result.team.city == "Orchard Park")
        #expect(await underlying.callCount(forTeam: "bills") == 1)
        #expect(try await store.teamSnapshot(teamId: "bills")?.team.city == "Orchard Park")
    }

    @Test func freshTeamSnapshotFailureLeavesTheLastGoodRowInPlace() async throws {
        let store = inMemoryStore()
        try await store.saveTeamSnapshot(Self.staleSnapshot(), teamId: "bills", cachedAt: Date())
        let underlying = FakeDepthRepository(
            snapshotResults: ["bills": .failure(DepthError.notFound)])
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        await #expect(throws: DepthError.self) {
            _ = try await repository.freshTeamSnapshot(teamId: "bills")
        }
        #expect(try await store.teamSnapshot(teamId: "bills")?.team.city == "Buffalo")
    }

    @Test func freshTeamStatsBypassesTheTTLWindowAndStoresTheResult() async throws {
        let store = inMemoryStore()
        try await store.saveTeamStats(statsPage(), teamId: "bills", cachedAt: Date())
        let changed = TeamStatsPage(
            team: team(id: "bills"), seasons: [], upcomingSeason: nil, currentSeason: 2027)
        let underlying = FakeDepthRepository(statsResults: ["bills": .success(changed)])
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        let result = try await repository.freshTeamStats(teamId: "bills")

        #expect(result.currentSeason == 2027)
        #expect(await underlying.statsCallCount(forTeam: "bills") == 1)
        #expect(try await store.teamStats(teamId: "bills")?.currentSeason == 2027)
    }

    @Test func freshTeamScheduleBypassesTheTTLWindowAndStoresTheResult() async throws {
        let store = inMemoryStore()
        try await store.saveTeamSchedule(
            schedule(season: 2026), teamId: "bills", season: 2026, cachedAt: Date())
        let changed = TeamSchedule(
            season: 2026,
            games: [
                ScheduleGame(
                    week: 1, isBye: false, date: "2026-09-13", isHome: true,
                    opponent: team(id: "jets"), teamScore: 31, opponentScore: 17, result: .win
                )
            ])
        let underlying = FakeDepthRepository(
            scheduleResults: [scheduleCacheKey(teamId: "bills", season: 2026): .success(changed)])
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        let result = try await repository.freshTeamSchedule(teamId: "bills", season: 2026)

        #expect(result.games[0].teamScore == 31)
        #expect(await underlying.scheduleCallCount(teamId: "bills", season: 2026) == 1)
    }

    @Test func freshTeamsBypassesTheCachedListAndStoresTheResult() async throws {
        let store = inMemoryStore()
        try await store.saveTeamList([team(id: "bills")], cachedAt: Date())
        let underlying = FakeDepthRepository(
            teamsResult: .success([team(id: "bills"), team(id: "jets")]))
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        let result = try await repository.freshTeams()

        #expect(result.map(\.id) == ["bills", "jets"])
        #expect(await underlying.teamsCalls() == 1)
        #expect(try await store.teamList()?.teams.count == 2)
    }

    @Test func freshUniformsBypassesTheCachedListAndStoresTheResult() async throws {
        let store = inMemoryStore()
        let underlying = FakeDepthRepository(uniformsResult: .success([]))
        let repository = CachingDepthRepository(underlying: underlying, store: store)

        let result = try await repository.freshUniforms()

        #expect(result.isEmpty)
        #expect(await underlying.uniformsCallCountValue() == 1)
    }

    private static func warmingFake() -> FakeDepthRepository {
        FakeDepthRepository(
            teamsResult: .success([team(id: "bills")]),
            snapshotResults: ["bills": .success(snapshot())],
            statsResults: ["bills": .success(statsPage())],
            scheduleResults: [scheduleCacheKey(teamId: "bills", season: nil): .success(schedule())],
            uniformsResult: .success([]))
    }

    @Test func refreshRelatedInBackgroundWarmsEveryReadButTheOneJustRefreshed() async throws {
        let underlying = Self.warmingFake()
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

        await repository.refreshRelatedInBackground(teamId: "bills", after: .snapshot)

        // The warm-up is fire-and-forget, so wait (bounded) for the underlying reads to land.
        var warmed = false
        for _ in 0..<60 where !warmed {
            let teams = await underlying.teamsCalls()
            let uniforms = await underlying.uniformsCallCountValue()
            let stats = await underlying.statsCallCount(forTeam: "bills")
            let schedules = await underlying.scheduleCallCount(teamId: "bills", season: nil)
            warmed = teams >= 1 && uniforms >= 1 && stats >= 1 && schedules >= 1
            if !warmed { try await Task.sleep(for: .milliseconds(50)) }
        }
        #expect(await underlying.teamsCalls() == 1, "team list")
        #expect(await underlying.uniformsCallCountValue() == 1, "uniform list")
        #expect(await underlying.statsCallCount(forTeam: "bills") == 1, "stats")
        #expect(await underlying.scheduleCallCount(teamId: "bills", season: nil) == 1, "schedule")
        #expect(await underlying.callCount(forTeam: "bills") == 0, "snapshot was just refreshed")
    }

    @Test func refreshRelatedInBackgroundWithoutATeamWarmsOnlyTheOtherList() async throws {
        let underlying = Self.warmingFake()
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())

        await repository.refreshRelatedInBackground(teamId: nil, after: .uniforms)

        for _ in 0..<60 where await underlying.teamsCalls() < 1 {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(await underlying.teamsCalls() == 1)
        #expect(await underlying.uniformsCallCountValue() == 0)
        #expect(await underlying.callCount(forTeam: "bills") == 0)
    }

    @Test func freshReadsReachTheCachingImplementationThroughTheProtocolType() async throws {
        let store = inMemoryStore()
        try await store.saveTeamStats(statsPage(), teamId: "bills", cachedAt: Date())
        let changed = TeamStatsPage(
            team: team(id: "bills"), seasons: [], upcomingSeason: nil, currentSeason: 2027)
        let underlying = FakeDepthRepository(
            statsResults: ["bills": .success(changed)], uniformsResult: .success([]))
        let repository: any DepthRepository = CachingDepthRepository(
            underlying: underlying, store: store)

        let page = try await repository.freshTeamStats(teamId: "bills")
        _ = try await repository.freshUniforms()
        await repository.refreshRelatedInBackground(teamId: nil, after: .uniforms)

        #expect(page.currentSeason == 2027)
        #expect(await underlying.statsCallCount(forTeam: "bills") == 1)
        #expect(await underlying.uniformsCallCountValue() >= 1)
    }
}

@Test func savingCacheEvictsOldPayloadsAcrossKinds() async throws {
    let container = inMemoryContainer()
    let context = ModelContext(container)
    context.insert(
        CachedTeamSchedule(
            cacheKey: "old|2020", payload: Data(repeating: 0, count: 32 * 1024 * 1024),
            schemaVersion: depthCacheSchemaVersion, cachedAt: .distantPast))
    try context.save()
    let store = CachedSnapshotStore(modelContainer: container)
    try await store.saveTeamSnapshot(snapshot(), teamId: "bills", cachedAt: Date())
    #expect(try ModelContext(container).fetchCount(FetchDescriptor<CachedTeamSchedule>()) == 0)
    #expect(try await store.teamSnapshot(teamId: "bills") != nil)
}

@Test func oversizedSnapshotIsNotRetainedButLiveReadStillSucceeds() async throws {
    let store = inMemoryStore()
    let large = TeamSnapshot(
        team: team(city: String(repeating: "x", count: 33 * 1024 * 1024)), players: [],
        specialTeams: [], uniforms: [])
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(large)])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    let live = try await repository.teamSnapshot(teamId: "bills")
    #expect(live.team.city.count == large.team.city.count)
    #expect(try await store.teamSnapshot(teamId: "bills") == nil)
}

@Test func lowStorageEvictsDisposableDataButRetainsUpdateGate() async throws {
    let store = inMemoryStore()
    try await store.saveTeamList([team()], cachedAt: Date())
    try await store.saveTeamSnapshot(snapshot(), teamId: "bills", cachedAt: Date())
    try await store.saveAppConfig(
        AppConfig(minimumSupportedBuild: 42, maintenanceMessage: nil), cachedAt: Date())
    try await store.saveCacheChanges(availableCapacity: 0)
    #expect(try await store.teamSnapshot(teamId: "bills") == nil)
    #expect(try await store.teamList() == nil)
    #expect(try await store.appConfig()?.minimumSupportedBuild == 42)
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    #expect(try await repository.teamSnapshot(teamId: "bills").team.id == "bills")
    #expect(await underlying.callCount(forTeam: "bills") == 1)
}

@Test func cacheBudgetKeepsTheNewestPayloadAndCacheFirstReads() async throws {
    let store = inMemoryStore()
    try await store.saveTeamSnapshot(snapshot(teamId: "old"), teamId: "old", cachedAt: .distantPast)
    try await store.saveTeamSnapshot(snapshot(), teamId: "bills", cachedAt: Date())
    let budget = try JSONEncoder().encode(snapshot()).count
    try await store.saveCacheChanges(maxPayloadBytes: budget)
    #expect(try await store.teamSnapshot(teamId: "old") == nil)
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .failure(DepthError.offline)])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    #expect(try await repository.teamSnapshot(teamId: "bills").team.id == "bills")
}

@Test func failedCacheSaveRollsBackUnsavedSnapshot() async throws {
    let schema = Schema(DepthCacheSchema.models)
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent("cache.store")
    do {
        let writer = try ModelContainer(
            for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        let context = ModelContext(writer)
        context.insert(
            CachedAppConfig(
                config: AppConfig(minimumSupportedBuild: 7, maintenanceMessage: nil),
                schemaVersion: depthCacheSchemaVersion, cachedAt: Date()))
        try context.save()
    }
    let configuration = ModelConfiguration(schema: schema, url: url, allowsSave: false)
    let container = try ModelContainer(for: schema, configurations: [configuration])
    let store = CachedSnapshotStore(modelContainer: container)
    await #expect(throws: (any Error).self) {
        try await store.saveTeamSnapshot(snapshot(), teamId: "bills", cachedAt: Date())
    }
    #expect(try await store.teamSnapshot(teamId: "bills") == nil)
    #expect(try await store.appConfig()?.minimumSupportedBuild == 7)
    let underlying = FakeDepthRepository(snapshotResults: ["bills": .success(snapshot())])
    let repository = CachingDepthRepository(underlying: underlying, store: store)
    #expect(try await repository.teamSnapshot(teamId: "bills").team.id == "bills")
}

#if UITEST_FIXTURES
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEPTH_LIVE_ART_CACHE_CHECK"] == "1"))
    func measuredFixtureCacheDiskFootprint() async throws {
        let url = try #require(
            Bundle.main.url(forResource: "UITestFixtures", withExtension: "json"))
        let fixture = try JSONDecoder().decode(
            UITestFixtureBundle.self, from: Data(contentsOf: url))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let schema = Schema(DepthCacheSchema.models)
        let config = ModelConfiguration(
            schema: schema, url: directory.appendingPathComponent("cache.store"))
        let container = try ModelContainer(for: schema, configurations: [config])
        let store = CachedSnapshotStore(modelContainer: container)
        try await store.saveTeamList(fixture.teams, cachedAt: Date())
        for (id, snapshot) in fixture.snapshots {
            try await store.saveTeamSnapshot(snapshot, teamId: id, cachedAt: Date())
        }
        for (id, stats) in fixture.teamStats {
            try await store.saveTeamStats(stats, teamId: id, cachedAt: Date())
        }
        for (key, schedule) in fixture.schedules {
            try await store.saveTeamSchedule(
                schedule, teamId: String(key.split(separator: ":")[0]), season: schedule.season,
                cachedAt: Date())
        }
        try await store.saveUniformList(fixture.uniforms, cachedAt: Date())
        let files = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileSizeKey])
        let bytes = try files.reduce(0) {
            try $0 + ($1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
        }
        print(
            "Fixture cache disk footprint: \(bytes) bytes; \(fixture.teams.count) teams, \(fixture.snapshots.count) snapshots, \(fixture.teamStats.count) stats, \(fixture.schedules.count) schedules, \(fixture.uniforms.count) uniforms"
        )
        #expect(bytes > 0)
    }
#endif
