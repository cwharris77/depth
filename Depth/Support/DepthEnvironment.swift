import Foundation
import Supabase
import SwiftData

// Constructs the one shared SupabaseClient from the values baked into Info.plist by the
// active .xcconfig (SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY — see xcconfig/). Only
// the public publishable key ever reaches the app bundle; the secret key is never
// referenced anywhere in the app target.
enum DepthEnvironment {
    static let supabaseClient: SupabaseClient = {
        guard
            let urlString = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
            let url = URL(string: urlString),
            let key = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY")
                as? String
        else {
            fatalError(
                "Missing SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY in Info.plist — check the active .xcconfig"
            )
        }
        return SupabaseClient(
            supabaseURL: url,
            supabaseKey: key,
            // Opt in to emitting the locally stored session immediately as the initial
            // session (supabase-swift #822). The legacy default refreshed the stored
            // session before emitting it, which is the behavior Supabase is warning about
            // here; sessionChanges() filters expired sessions, so an expired stored
            // session is never surfaced as a signed-in user.
            options: SupabaseClientOptions(
                auth: SupabaseClientOptions.AuthOptions(
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }()

    /// The per-player stat files on R2; the base URL comes from the active .xcconfig
    /// (STAT_FILES_BASE_URL), like the Supabase values.
    static let statFilesClient: StatFilesClient = {
        guard let client = StatFilesClient.fromBundle() else {
            fatalError("Missing STAT_FILES_BASE_URL in Info.plist — check the active .xcconfig")
        }
        return client
    }()

    /// This cache is disposable — Supabase is always the source of truth — so a
    /// `ModelContainer` that fails to open (an
    /// incompatible on-disk store from an old build, e.g. after this app's own
    /// SwiftData model changes shape) must not crash-loop the app forever. One retry
    /// against a freshly wiped store directory recovers from that; only a second
    /// failure (a genuinely broken environment — disk full, sandbox issue) is fatal.
    static let modelContainer: ModelContainer = {
        let schema = Schema(DepthCacheSchema.models)
        let storeURL = URL.applicationSupportDirectory.appending(path: "DepthCache.store")
        let configuration = ModelConfiguration(schema: schema, url: storeURL)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // SQLite's WAL sidecar files are named by appending "-wal"/"-shm" to the
            // full store filename, not a `.wal`/`.shm` extension.
            for suffix in ["", "-wal", "-shm"] {
                let sidecarURL = storeURL.deletingLastPathComponent()
                    .appending(path: storeURL.lastPathComponent + suffix)
                try? FileManager.default.removeItem(at: sidecarURL)
            }
            do {
                return try ModelContainer(for: schema, configurations: [configuration])
            } catch {
                fatalError(
                    "Failed to create SwiftData ModelContainer even after clearing the store: \(error)"
                )
            }
        }
    }()

    static let repository: CachingDepthRepository = {
        #if UITEST_FIXTURES
            // UI tests launch with UI_TESTING_FIXTURE_BACKEND to replay a checked-in fixture
            // bundle instead of touching Supabase. UITEST_FIXTURES is set on Debug and
            // Staging (CI builds Staging) and absent from Release, so a shipped binary cannot
            // be redirected by a launch argument.
            if usesFixtureBackend {
                return CachingDepthRepository(
                    underlying: FixtureDepthRepository.load(
                        offersBigMoment: isBigMomentPromptRequested),
                    store: CachedSnapshotStore(modelContainer: ephemeralFixtureContainer())
                )
            }
        #endif
        return CachingDepthRepository(
            underlying: SupabaseDepthRepository(
                client: supabaseClient, statFiles: statFilesClient,
                rosterRolesEnabled: { await featureFlags.isEnabled(.rosterRoles) },
                historicalFormationsEnabled: {
                    await featureFlags.isEnabled(.historicalFormations)
                },
                yearOfFeedEnabled: { await featureFlags.isEnabled(.leagueHighlights) }
            ),
            store: CachedSnapshotStore(modelContainer: modelContainer)
        )
    }()

    #if UITEST_FIXTURES
        private static let usesFixtureBackend = ProcessInfo.processInfo.arguments.contains(
            "UI_TESTING_FIXTURE_BACKEND")

        /// A fresh in-memory cache for fixture mode — never the on-disk store, so a fixture run
        /// can neither read a stale real snapshot from a prior manual run nor leak fixture data
        /// into a later one. The schema-discard retry the on-disk path needs doesn't apply here.
        private static func ephemeralFixtureContainer() -> ModelContainer {
            let schema = Schema(DepthCacheSchema.models)
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [configuration])
            } catch {
                fatalError("Failed to create in-memory fixture ModelContainer: \(error)")
            }
        }
    #endif

    static let preferences = UserPreferences()
    @MainActor static let feedTab = FeedTabModel(
        repository: repository, preferences: preferences,
        isRedesigned: featureFlags.isEnabled(.leagueHighlights),
        showsStories: featureFlags.isEnabled(.leagueHighlights)
            && featureFlags.isEnabled(.postgameStories))
    @MainActor static var isFeedTabEnabled: Bool {
        featureFlags.isEnabled(.feedTab) && featureFlags.isEnabled(.uniformLook)
    }
    @MainActor static var isBracketRedesignEnabled: Bool {
        featureFlags.isEnabled(.bracketRedesign) && featureFlags.isEnabled(.uniformLook)
    }
    @MainActor static let playoffPicture = PlayoffPictureStore(
        repository: repository,
        isActive: {
            // Journeys would otherwise meet the card only in the winter. Store captures
            // show what shipped, so they follow the calendar.
            isUITestProcess
                && !ProcessInfo.processInfo.arguments.contains("UI_TESTING_APPSTORE_SCREENSHOTS")
                ? ProcessInfo.processInfo.arguments.contains("UI_TESTING_PLAYOFFS")
                : PostseasonCalendar.isActive(at: $0)
        })
    @MainActor static let followedTeams = FollowedTeamsStore(
        preferences: preferences, followsByDefault: featureFlags.isEnabled(.leagueHighlights))
    @MainActor static var isSettingsRedesignEnabled: Bool {
        // Its followed teams pick what the feed tab shows.
        featureFlags.isEnabled(.settingsRedesign) && isFeedTabEnabled
    }
    /// Whose news the Feed opens on, once its followed scope is known.
    @MainActor static var feedHome: FeedScope? {
        // Keep the followed home configured while it loads, so a routed team stays
        // away from home and can still seek the event that opened it.
        isSettingsRedesignEnabled ? resolvedFeedHome ?? .teams([]) : nil
    }
    @MainActor static var isFeedHomeUnresolved: Bool {
        isSettingsRedesignEnabled && resolvedFeedHome == nil
    }
    @MainActor private static var resolvedFeedHome: FeedScope? {
        followedTeams.scope(
            favorite: userSettingsStore.favoriteTeamId,
            favoriteIsUnresolved: !userSettingsStore.hasResolvedFavorite)
    }
    /// Whether the followed teams' feed also tells the league's biggest news.
    @MainActor static var feedIncludesHighlights: Bool {
        isSettingsRedesignEnabled && featureFlags.isEnabled(.leagueHighlights)
            && followedTeams.highlights
    }
    static let authService: any DepthAuthServicing = {
        #if UITEST_FIXTURES
            if usesFixtureBackend {
                return FixtureAuthService(arguments: ProcessInfo.processInfo.arguments)
            }
        #endif
        return SupabaseDepthAuthService(client: supabaseClient)
    }()
    @MainActor static let overrideSync: OverrideSyncService = {
        var remote: any OverrideSyncRemote = SupabaseOverrideSyncRemote(client: supabaseClient)
        #if UITEST_FIXTURES
            if usesFixtureBackend { remote = UnavailableOverrideSyncRemote() }
        #endif
        return OverrideSyncService(preferences: preferences, remote: remote)
    }()
    static let appEvents: any AppEventsRecording = {
        // UI tests, including screenshot capture against a live backend, are not usage.
        if isUITestProcess { return NoOpAppEventsRecorder() }
        return SessionAppEventsRecorder.supabase(client: supabaseClient)
    }()
    /// True when a UI test launched this process. Nothing in the process environment
    /// tells a UI-test launch apart from an ordinary one, so the signal is the launch
    /// arguments: every UI-test launch passes at least one `UI_TESTING_` argument,
    /// including any that run against a live backend. Always false in Release,
    /// where UITEST_FIXTURES is absent, so a shipped binary cannot be switched by an
    /// argument.
    static let isUITestProcess: Bool = {
        #if UITEST_FIXTURES
            return ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("UI_TESTING_") }
        #else
            return false
        #endif
    }()
    /// True only for a UI-test launch that asks for the notification prompt.
    static let isBigMomentPromptRequested: Bool = {
        #if UITEST_FIXTURES
            return ProcessInfo.processInfo.arguments.contains("UI_TESTING_BIG_MOMENT_PROMPT")
        #else
            return false
        #endif
    }()
    /// The notification prompt stays down in every UI-test process except one
    /// that asks for it, so no other test can meet a sheet it does not expect.
    static let isBigMomentPromptSuppressed = isUITestProcess && !isBigMomentPromptRequested
    static let pushSubscriptionService: any PushSubscriptionServicing = {
        // A UI test must never register a device, whichever backend it runs against.
        if isUITestProcess { return NoOpPushSubscriptionService() }
        return SupabasePushSubscriptionService(client: supabaseClient)
    }()
    static let notificationAuthorizer: any NotificationAuthorizing = {
        // A UI test must never raise the system permission dialog or ask for a token.
        // UI_TESTING_NOTIFICATIONS_AUTHORIZED stands in for a user who already allowed
        // notifications; without it the permission question is unanswered.
        if isUITestProcess {
            let isAuthorized = ProcessInfo.processInfo.arguments.contains(
                "UI_TESTING_NOTIFICATIONS_AUTHORIZED")
            return NoOpNotificationAuthorizer(fixed: isAuthorized ? .authorized : .notDetermined)
        }
        return SystemNotificationAuthorizer()
    }()
    @MainActor static let authSessionStore = AuthSessionStore(service: authService)
    /// Shared favorite/start-on-favorite state. Backed by the user_settings row
    /// (RLS-scoped to auth.uid()) and kept on the device too. The notification team
    /// follows it.
    @MainActor static let userSettingsStore: UserSettingsStore = {
        let remote: (any UserSettingsServicing)?
        #if UITEST_FIXTURES
            remote = usesFixtureBackend ? nil : SupabaseUserSettingsService(client: supabaseClient)
        #else
            remote = SupabaseUserSettingsService(client: supabaseClient)
        #endif
        return UserSettingsStore(
            remote: remote, sessionStore: authSessionStore, preferences: preferences,
            onFavoriteChange: { favorite in
                Task { await notificationSettings.followFavorite(favorite) }
            })
    }()
    /// The current team's accent, published by DepthChartsTab and read by the root tab
    /// bar for its `.tint` — app chrome adopts the team color via TeamSurfaces.ring.
    @MainActor static let currentTeamStore = CurrentTeamStore()
    /// A cross-tab "open this team's depth chart" request — written by the uniform
    /// archive's uniform page, consumed by DepthChartsTab (see TeamRouteStore).
    @MainActor static let teamRouteStore = TeamRouteStore()
    /// A cross-tab "compare these two teams" request — written by the schedule
    /// page's game-card tap (via RootTabView's tab switch), consumed by the Compare tab
    /// (see CompareRouteStore).
    @MainActor static let compareRouteStore = CompareRouteStore()
    /// First-run tutorial state — owns the welcome/coachmark sequence, shared
    /// between ContentView (mounts the overlay + fires the first-launch trigger) and
    /// SettingsView ("Take the tour" row).
    @MainActor static let onboarding = OnboardingController(
        preferences: preferences,
        setup: OnboardingSetup(
            hasFavoriteTeam: { userSettingsStore.favoriteTeamId != nil },
            canAskForNotifications: {
                #if INTERNAL_BUILD
                    if FirstRunReset.showsNotificationStep() { return true }
                #endif
                return notificationSettings.authorization == .notDetermined
            },
            followsTeams: {
                !isUITestProcess
                    && (userSettingsStore.favoriteTeamId != nil
                        || (isSettingsRedesignEnabled && !followedTeams.picked.isEmpty))
            }
        ),
        isNewLook: { featureFlags.isEnabled(.uniformLook) },
        hasFeedTab: { isFeedTabEnabled },
        resetFieldTab: {
            guard let teamId = preferences.lastTeamId else { return }
            teamRouteStore.request(teamId: teamId, resetsField: true)
        })
    /// Live reachability, shared app-wide so the stale-data banner can tell "offline" apart
    /// from "online but just hasn't refreshed yet" (see NetworkMonitor's header comment).
    @MainActor static let networkMonitor = NetworkMonitor()
    /// Compiled-in feature flags plus internal-build overrides (see FeatureFlag).
    @MainActor static let featureFlags = FeatureFlagStore()
    #if INTERNAL_BUILD
        /// Internal-build-only toggles (see DeveloperSettings).
        @MainActor static let developerSettings = DeveloperSettings()
    #endif
    /// The device's team-notification choices. Teams followed beside the favorite count only
    /// where there is a page to follow them on.
    @MainActor static let notificationSettings = NotificationSettingsStore(
        service: pushSubscriptionService,
        authorizer: notificationAuthorizer,
        preferences: preferences,
        bundleId: Bundle.main.bundleIdentifier ?? "",
        environment: PushRegistration.apnsEnvironment(
            isInternalBuild: FeatureFlagStore.isInternalBuild),
        followedTeams: { isSettingsRedesignEnabled ? followedTeams : nil },
        favoriteTeamId: { userSettingsStore.favoriteTeamId }
    )
}
