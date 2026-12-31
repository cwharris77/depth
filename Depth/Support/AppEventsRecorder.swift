import Foundation
import Supabase
import Synchronization

// Native-app usage counters. `app_events` (backend/supabase/migrations) stores a fixed event
// name, non-sensitive error category, marketing version, and a random per-install ID. The ID
// is generated on device, is not IDFA or IDFV, and is never tied to an account. No payload
// carries team, player, search text, or any other free-form value, and the Settings opt-out
// stops every event.
enum AppEvent: Hashable {
    case appLaunch
    case depthChartReached
    case authStarted
    case authCompleted
    case notificationOpened
    case overrideSaved
    case feedOpened
    case compareOpened
    case uniformsOpened
    case scheduleOpened
    case bracketOpened
    case searchOpened
    case playerProfileOpened
    case statsOpened
    case shareCompleted
    /// `category` must be one of `DepthError`/`DepthAuthError`'s `telemetryCategory`
    /// values — the DB CHECK constraint rejects anything else.
    case error(category: String)

    var name: String {
        switch self {
        case .appLaunch: "app_launch"
        case .depthChartReached: "depth_chart_reached"
        case .authStarted: "auth_started"
        case .authCompleted: "auth_completed"
        case .notificationOpened: "notification_opened"
        case .overrideSaved: "override_saved"
        case .feedOpened: "feed_opened"
        case .compareOpened: "compare_opened"
        case .uniformsOpened: "uniforms_opened"
        case .scheduleOpened: "schedule_opened"
        case .bracketOpened: "bracket_opened"
        case .searchOpened: "search_opened"
        case .playerProfileOpened: "player_profile_opened"
        case .statsOpened: "stats_opened"
        case .shareCompleted: "share_completed"
        case .error: "error"
        }
    }

    var errorCategory: String? {
        if case .error(let category) = self { category } else { nil }
    }

    /// Feature-use events count whether a session used a feature, not how often.
    var isOncePerSession: Bool {
        switch self {
        case .feedOpened, .compareOpened, .uniformsOpened, .scheduleOpened, .bracketOpened,
            .searchOpened, .playerProfileOpened, .statsOpened, .shareCompleted:
            true
        case .appLaunch, .depthChartReached, .authStarted, .authCompleted, .notificationOpened,
            .overrideSaved, .error:
            false
        }
    }
}

protocol AppEventsRecording: Sendable {
    /// Fire-and-forget from the caller's perspective — never throws, never blocks the
    /// calling code, and never retries or queues on failure (unlike roster reads,
    /// there is nothing to show a user for a dropped usage event).
    func record(_ event: AppEvent)
    /// Records `event` and keeps it as showing, so a session that starts while the screen
    /// is still up counts it again.
    func screenAppeared(_ event: AppEvent)
    func screenDisappeared(_ event: AppEvent)
    func enteredBackground()
    func becameActive()
}

extension AppEventsRecording {
    func screenAppeared(_ event: AppEvent) { record(event) }
    func screenDisappeared(_: AppEvent) {}
    func enteredBackground() {}
    func becameActive() {}
}

/// The stored opt-out and install ID. Both live in UserDefaults, so deleting the app
/// removes them.
enum AnalyticsPreference {
    static let enabledKey = "analytics.shareUsage"
    static let installIDKey = "analytics.installID"
}

/// Applies the opt-out, the per-session limit and the install ID ahead of `send`.
///
/// A session starts at launch and again on a return after `sessionTimeout` in the
/// background. iOS keeps a suspended app for days, so without the second rule a returning
/// user would send no new `app_launch`.
final class SessionAppEventsRecorder: AppEventsRecording {
    static let sessionTimeout: TimeInterval = 30 * 60

    private struct State {
        var sent: Set<AppEvent> = []
        var backgroundedAt: Date?
        /// How many screens are showing under each event.
        var showing: [AppEvent: Int] = [:]
    }

    private let state = Mutex(State())
    // UserDefaults is documented as thread-safe but the SDK does not declare it Sendable.
    private nonisolated(unsafe) let defaults: UserDefaults
    private let now: @Sendable () -> Date
    private let send: @Sendable (AppEvent, UUID) -> Void

    init(
        defaults: UserDefaults = .standard,
        now: @escaping @Sendable () -> Date = { Date() },
        send: @escaping @Sendable (AppEvent, UUID) -> Void
    ) {
        self.defaults = defaults
        self.now = now
        self.send = send
    }

    func record(_ event: AppEvent) {
        guard defaults.object(forKey: AnalyticsPreference.enabledKey) as? Bool ?? true else {
            return
        }
        // The ID is read or created inside the lock so two first events can't mint two.
        let installID: UUID? = state.withLock { state in
            if event.isOncePerSession, !state.sent.insert(event).inserted { return nil }
            let stored = defaults.string(forKey: AnalyticsPreference.installIDKey)
            if let id = stored.flatMap(UUID.init(uuidString:)) { return id }
            let id = UUID()
            defaults.set(id.uuidString, forKey: AnalyticsPreference.installIDKey)
            return id
        }
        if let installID { send(event, installID) }
    }

    func screenAppeared(_ event: AppEvent) {
        state.withLock { $0.showing[event, default: 0] += 1 }
        record(event)
    }

    func screenDisappeared(_ event: AppEvent) {
        state.withLock { state in
            let count = state.showing[event, default: 0] - 1
            state.showing[event] = count > 0 ? count : nil
        }
    }

    func enteredBackground() {
        let time = now()
        state.withLock { $0.backgroundedAt = time }
    }

    func becameActive() {
        let time = now()
        let showing: [AppEvent]? = state.withLock { state in
            defer { state.backgroundedAt = nil }
            guard let left = state.backgroundedAt,
                time.timeIntervalSince(left) >= Self.sessionTimeout
            else { return nil }
            state.sent = []
            return Array(state.showing.keys)
        }
        guard let showing else { return }
        record(.appLaunch)
        showing.forEach(record)
    }
}

// The wire payload admits only a numeric marketing version, never the
// Settings diagnostic string (which includes the build). Missing metadata is omitted
// so telemetry still works in bundles without a version, just like older clients.
struct AppEventPayload: Encodable, Sendable {
    let eventName: String
    let errorCategory: String?
    let appVersion: String?
    let installID: UUID

    init(event: AppEvent, appVersion: String?, installID: UUID) {
        eventName = event.name
        errorCategory = event.errorCategory
        self.installID = installID
        if let appVersion, appVersion.utf8.count <= 32,
            appVersion.range(of: #"^[0-9]+(\.[0-9]+){0,2}\z"#, options: .regularExpression) != nil
        {
            self.appVersion = appVersion
        } else {
            self.appVersion = nil
        }
    }

    enum CodingKeys: String, CodingKey {
        case eventName = "event_name"
        case errorCategory = "error_category"
        case appVersion = "app_version"
        case installID = "install_id"
    }
}

extension SessionAppEventsRecorder {
    /// The production recorder: one background insert per event.
    static func supabase(
        client: SupabaseClient,
        appVersion: String? = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    ) -> SessionAppEventsRecorder {
        SessionAppEventsRecorder { event, installID in
            let payload = AppEventPayload(
                event: event, appVersion: appVersion, installID: installID)
            Task.detached(priority: .background) {
                _ = try? await client.from("app_events").insert(payload).execute()
            }
        }
    }
}

/// Test/preview double — records nothing, makes no network call.
struct NoOpAppEventsRecorder: AppEventsRecording {
    func record(_ event: AppEvent) {}
}
