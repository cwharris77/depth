import Foundation
import Observation

// The update gate reads `app_config` and blocks builds below
// build below `app_config.minimum_supported_build` blocks with `BlockingUpdateView`;
// every other outcome — equal/newer build, or the config being entirely unreachable with
// nothing ever cached — lets the app proceed, since migrations stay additive ("do not
// brick first launch during a config outage").
//
// The gate reads only `app_config`, a singleton table whose shape is frozen by
// gate: the gate reads only `app_config`, a singleton table whose shape is frozen by
// contract. A gate that had to decode the schema it protects would fail in exactly the
// situation it exists for — an old client against a backend that dropped a column it
// still names in its selects.
@Observable
@MainActor
final class UpdateGateViewModel {
    /// Three states, not a bare `isBlocked` bool. The distinction that matters is
    /// `.checking` vs `.allowed`: nothing may mount before the gate has decided (the
    /// only read ahead of it is the preload on a launch with nothing cached), and a two-state bool can't express "not yet decided" — it
    /// defaults to allowed, which would let the app mount every tab and
    /// start fetching against a schema it might be too old to read.
    enum State: Equatable {
        case checking
        case allowed
        case blocked
    }

    private(set) var state: State = .checking
    private(set) var maintenanceMessage: String?

    private let repository: CachingDepthRepository
    private let currentBuild: Int
    private let liveReadTimeout: Duration
    private let isBypassed: @MainActor () -> Bool
    private let preload: @MainActor () -> Void
    private var launchCheck: Task<Void, Never>?
    private var recheck: Task<Void, Never>?

    var isBlocked: Bool { state == .blocked }

    /// True only until the gate has made its first decision. ContentView holds first
    /// render on the checking view until then.
    var isChecking: Bool { state == .checking }

    init(
        repository: CachingDepthRepository,
        currentBuild: Int = UpdateGateViewModel.installedBuildNumber(),
        liveReadTimeout: Duration = .seconds(2),
        isBypassed: @escaping @MainActor () -> Bool = { false },
        preload: @escaping @MainActor () -> Void = {}
    ) {
        self.preload = preload
        self.isBypassed = isBypassed
        self.repository = repository
        self.currentBuild = currentBuild
        self.liveReadTimeout = liveReadTimeout
    }

    /// Resolves the gate. With a cached config, the first call (cold launch) decides from it
    /// at once and reads the live `app_config` behind it; that answer replaces the cached
    /// one, so a build the server has only just blocked can show the app until it lands.
    /// With nothing cached the gate holds on `.checking` for the live read, bounded by
    /// `liveReadTimeout`, and fails open rather than brick the app during a backend outage.
    /// Later calls (foreground re-checks) never return to `.checking`: they only apply a
    /// live answer.
    func check() async {
        guard state == .checking else {
            await applyLiveConfig()
            return
        }
        // A scene-phase change at launch can call in again while the first check is
        // still running; share it rather than start a second race.
        let task = launchCheck ?? Task { await self.resolveLaunch() }
        launchCheck = task
        await task.value
    }

    private func resolveLaunch() async {
        let signpost = DepthSignposts.signposter.beginInterval(DepthSignposts.updateGate)
        defer { DepthSignposts.signposter.endInterval(DepthSignposts.updateGate, signpost) }

        if let cached = await repository.cachedAppConfig() {
            apply(cached)
            Task { await applyLiveConfig() }
            return
        }

        preload()
        // Raced through a stream rather than a task group: a group would wait for the
        // still-running read after the timer wins, defeating the timeout.
        let (answers, deliver) = AsyncStream<AppConfig?>.makeStream()
        let live = Task { [repository] in
            let config = try? await repository.appConfig()
            deliver.yield(config)
            return config
        }
        let timeout = liveReadTimeout
        let timer = Task {
            try? await Task.sleep(for: timeout)
            deliver.yield(nil)
        }
        var fresh: AppConfig?
        for await answer in answers {
            fresh = answer
            break
        }
        timer.cancel()

        if let fresh {
            apply(fresh)
        } else {
            state = .allowed
            // A read that merely ran long can still answer and tighten the gate.
            Task {
                if let late = await live.value { apply(late) }
            }
        }
    }

    /// Shared, so the launch's background read and a foreground re-check that arrive
    /// together make one request.
    private func applyLiveConfig() async {
        if let recheck { return await recheck.value }
        let task = Task {
            if let fresh = try? await repository.appConfig() { apply(fresh) }
            recheck = nil
        }
        recheck = task
        await task.value
    }

    private func apply(_ config: AppConfig) {
        let tooOld = currentBuild < config.minimumSupportedBuild
        state = tooOld && !isBypassed() ? .blocked : .allowed
        maintenanceMessage = config.maintenanceMessage
    }

    nonisolated static func installedBuildNumber() -> Int {
        #if UITEST_FIXTURES
            // Below any fixture minimum, so a UI test can reach the blocked state.
            if ProcessInfo.processInfo.arguments.contains("UI_TESTING_FORCE_UPDATE_GATE") {
                return 0
            }
        #endif
        guard
            let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
            let build = Int(raw)
        else {
            return Int.max  // Fail open in a dev/test environment with no build number set.
        }
        return build
    }
}
