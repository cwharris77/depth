import Foundation
import SwiftData
import Testing
@testable import Depth

// forced-update gate coverage. The gate is the one place the app deliberately
// blocks rather than degrades, so its decision table is pinned here directly: block
// below the minimum, allow at or above it, fail open when the config is unreachable and
// nothing was ever cached, decide from a cached config without waiting on the network, and
// let the live read correct that decision.

/// Counts `appConfig()` calls and can be held open, so a test can observe the gate's
/// state *while* the live read is still in flight.
private actor FakeConfigRepository: DepthRepository {
    var configResult: Result<AppConfig, Error>
    private(set) var appConfigCallCount = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var isHeld = false

    init(configResult: Result<AppConfig, Error>) { self.configResult = configResult }

    /// Makes the next `appConfig()` call suspend until `release()` is called.
    func hold() { isHeld = true }

    func release() {
        isHeld = false
        gate?.resume()
        gate = nil
    }

    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        throw DepthError.notFound
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }

    func appConfig() async throws -> AppConfig {
        appConfigCallCount += 1
        if isHeld {
            await withCheckedContinuation { gate = $0 }
        }
        return try configResult.get()
    }
}

private func inMemoryStore() -> CachedSnapshotStore {
    let schema = Schema(DepthCacheSchema.models)
    let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [configuration])
    return CachedSnapshotStore(modelContainer: container)
}

private func config(minimum: Int, message: String? = nil) -> AppConfig {
    AppConfig(minimumSupportedBuild: minimum, maintenanceMessage: message)
}

@Suite struct UpdateGateTests {
    // MARK: - Decision table

    @Test @MainActor func blocksWhenInstalledBuildIsBelowMinimum() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()

        #expect(gate.state == .blocked)
        #expect(gate.isBlocked)
    }

    @Test @MainActor func bypassAllowsABuildBelowTheMinimum() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(
            repository: repository, currentBuild: 9, isBypassed: { true })

        await gate.check()

        #expect(gate.state == .allowed)
    }

    @Test @MainActor func allowsWhenInstalledBuildEqualsMinimum() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 10)

        await gate.check()

        #expect(
            gate.state == .allowed, "the minimum is inclusive — a build AT the minimum is supported"
        )
    }

    @Test @MainActor func allowsWhenInstalledBuildIsAboveMinimum() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 99)

        await gate.check()

        #expect(gate.state == .allowed)
    }

    @Test @MainActor func surfacesMaintenanceMessageFromConfig() async {
        let underlying = FakeConfigRepository(
            configResult: .success(config(minimum: 10, message: "Back at 5pm ET.")))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()

        #expect(gate.maintenanceMessage == "Back at 5pm ET.")
    }

    // MARK: - Failure boundary (the bounded exception to "degrade, never throw")

    @Test @MainActor func failsOpenWhenConfigIsUnreachableAndNothingWasEverCached() async {
        let underlying = FakeConfigRepository(configResult: .failure(DepthError.offline))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 1)

        await gate.check()

        #expect(
            gate.state == .allowed,
            "a backend outage must never brick first launch — the gate fails open")
        #expect(
            !gate.isChecking,
            "the gate must always reach a decision, never strand the app on the checking screen")
    }

    @Test @MainActor func blocksFromCacheWhenConfigIsUnreachable() async {
        let store = inMemoryStore()
        try? await store.saveAppConfig(config(minimum: 10), cachedAt: Date())
        let underlying = FakeConfigRepository(configResult: .failure(DepthError.offline))
        let repository = CachingDepthRepository(underlying: underlying, store: store)
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()

        #expect(
            gate.state == .blocked,
            "an offline old build stays blocked — going offline must not be a way around the gate")
    }

    // MARK: - Ordering

    @Test @MainActor func startsInCheckingStateBeforeAnyFetch() {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 99)

        #expect(
            gate.state == .checking,
            "the gate must not default to allowed — that is what let tabs mount and fetch before it resolved"
        )
        #expect(gate.isChecking)
    }

    @Test @MainActor func cachedAllowDecidesBeforeTheLiveReadAnswers() async {
        let store = inMemoryStore()
        try? await store.saveAppConfig(config(minimum: 1), cachedAt: Date())
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        await underlying.hold()
        let repository = CachingDepthRepository(underlying: underlying, store: store)
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()
        #expect(gate.state == .allowed, "a cached allow must not wait on the network")

        while await underlying.appConfigCallCount == 0 {
            await Task.yield()
        }
        await underlying.release()
        while gate.state != .blocked {
            await Task.yield()
        }
    }

    @Test @MainActor func cachedBlockDecidesBeforeTheLiveReadAnswers() async {
        let store = inMemoryStore()
        try? await store.saveAppConfig(config(minimum: 10), cachedAt: Date())
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        await underlying.hold()
        let repository = CachingDepthRepository(underlying: underlying, store: store)
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()

        #expect(gate.state == .blocked)
        await underlying.release()
    }

    @Test @MainActor func liveReadStandsDownACachedBlock() async {
        let store = inMemoryStore()
        try? await store.saveAppConfig(config(minimum: 10), cachedAt: Date())
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        let repository = CachingDepthRepository(underlying: underlying, store: store)
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()
        while gate.state != .allowed {
            await Task.yield()
        }
    }

    @Test @MainActor func preloadsOnlyWhenNothingIsCached() async {
        let store = inMemoryStore()
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        let repository = CachingDepthRepository(underlying: underlying, store: store)
        var preloads = 0

        await UpdateGateViewModel(
            repository: repository, currentBuild: 9, preload: { preloads += 1 }
        ).check()
        #expect(preloads == 1)

        // The first check saved the config.
        await UpdateGateViewModel(
            repository: repository, currentBuild: 9, preload: { preloads += 1 }
        ).check()
        #expect(preloads == 1)
    }

    @Test @MainActor func timeoutWithNothingCachedFailsOpen() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        await underlying.hold()
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(
            repository: repository, currentBuild: 9, liveReadTimeout: .milliseconds(20))

        await gate.check()

        #expect(gate.state == .allowed, "an outage with no cache must never brick the app")
        await underlying.release()
    }

    @Test @MainActor func lateLiveReadStillTightensTheGateAfterATimeout() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 10)))
        await underlying.hold()
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(
            repository: repository, currentBuild: 9, liveReadTimeout: .milliseconds(20))

        await gate.check()
        #expect(gate.state == .allowed)

        await underlying.release()
        while gate.state != .blocked {
            await Task.yield()
        }
        #expect(gate.state == .blocked)
    }

    @Test @MainActor func foregroundRecheckNeverReturnsToChecking() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)
        await gate.check()
        #expect(gate.state == .allowed)

        await underlying.hold()
        let recheck = Task { await gate.check() }
        while await underlying.appConfigCallCount < 2 {
            await Task.yield()
        }
        #expect(gate.state == .allowed, "a re-check must not flash the checking view")

        await underlying.release()
        await recheck.value
        #expect(gate.state == .allowed)
    }

    @Test @MainActor func rechecksPickUpAServerSideFlipOnAlreadyRunningApp() async {
        let underlying = FakeConfigRepository(configResult: .success(config(minimum: 1)))
        let repository = CachingDepthRepository(underlying: underlying, store: inMemoryStore())
        let gate = UpdateGateViewModel(repository: repository, currentBuild: 9)

        await gate.check()
        #expect(gate.state == .allowed)

        // A server-side app_config change while the app is backgrounded is picked up when
        // foregrounding triggers a re-check.
        await underlying.setConfigResult(.success(config(minimum: 10)))
        await gate.check()

        #expect(
            gate.state == .blocked,
            "a foreground re-check must catch a minimum-build flip on an already-running install")
    }
}

@Suite struct UpdateAlertPresenterTests {
    @Test @MainActor func startsPresented() {
        #expect(UpdateAlertPresenter().isPresented)
    }

    @Test @MainActor func isRepresentedAfterEveryDismissal() async {
        let presenter = UpdateAlertPresenter()
        for _ in 0..<3 {
            await presenter.didDismiss()
            #expect(presenter.isPresented, "a dismissed update alert must come straight back")
        }
    }
}

extension FakeConfigRepository {
    func setConfigResult(_ result: Result<AppConfig, Error>) { configResult = result }
}
