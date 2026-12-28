import SwiftData
import SwiftUI

// App entry point. Owns nothing but scene wiring — no Supabase/repository access here
// or in any view; that boundary is DepthEnvironment (Support/) and the DepthRepository
// protocol (Data/); views never query Supabase directly.
@main
struct DepthApp: App {
    @UIApplicationDelegateAdaptor(DepthAppDelegate.self) private var appDelegate

    init() {
        // Opens the "app init → first useful render" signpost interval (Performance
        // Review #5); closed by TeamDetailViewModel.load() on its first successful load.
        DepthSignposts.beginAppLaunch()

        // UI tests launch with this argument so every test starts from the same
        // anonymous, no-restored-team state instead of inheriting whatever a previous
        // run/manual session left in UserDefaults. Depth overrides are part of
        // that clean slate — without clearing them a leftover Bills QB override from an
        // earlier run makes reorder tests non-deterministic.
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_RESET_STATE") {
            DepthEnvironment.preferences.lastTeamId = nil
            DepthEnvironment.preferences.lastUnit = nil
            DepthEnvironment.preferences.favoriteTeamId = nil
            DepthEnvironment.preferences.startOnFavorite = true
            DepthEnvironment.preferences.recentSearches = []
            for teamId in DepthEnvironment.preferences.allOverrides().keys {
                DepthEnvironment.preferences.clearTeamOverride(teamId: teamId)
            }
            // Mark the first-run tutorial already seen so the welcome screen
            // doesn't intercept every other UI test's launch — only
            // UI_TESTING_SHOW_ONBOARDING (below) opts back into seeing it.
            DepthEnvironment.preferences.markOnboardingSeen()
            DepthEnvironment.preferences.markAllTutorialsSeen()
            DepthEnvironment.preferences.markNewLookSeen()
            // A notification choice left by an earlier run would change what the
            // notification control shows first.
            DepthEnvironment.preferences.resetNotificationState()
            UserDefaults.standard.removeObject(forKey: "preferences.teamFeedReadIds")
            UserDefaults.standard.removeObject(forKey: "preferences.teamFeedDismissedIds")
            UserDefaults.standard.removeObject(forKey: "preferences.feedVisits")
            DepthEnvironment.preferences.feedAutoplay = true
            DepthEnvironment.preferences.followedTeamIds = []
            DepthEnvironment.preferences.feedShowsAllTeams = true
            UserDefaults.standard.removeObject(forKey: "uiTesting.teamEventsTimestamp")
        }

        // UI_TESTING_START_TEAM: an optional test launch arg (`UI_TESTING_START_TEAM=bills`)
        // that pins the launch destination to a specific team after the reset above. Every
        // production-backed journey that only needs *a* real team (schedule, page-switcher,
        // stats/schedule season pickers, tab bar reachability) previously spent the same
        // ~20s-plus prologue — cold default-team fetch, then opening the switcher sheet and
        // waiting up to 20s (`selectTeam`'s row wait) just to land on the Bills. With this
        // arg the app launches straight into that team's chart, so those journeys collapse a
        // 5-line `selectTeam` prologue into a single `waitForDepthChart`. It writes
        // `lastTeamId`, the *same* preference `selectTeam` ultimately sets, so the launched
        // state is indistinguishable from a real switch. Must run after the reset block so it
        // wins over the nil-ing above. Only honored while UI_TESTING_RESET_STATE is set, so
        // it can never leak into a manual launch.
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_RESET_STATE"),
            let startTeamArg = ProcessInfo.processInfo.arguments.first(where: {
                $0.hasPrefix("UI_TESTING_START_TEAM=")
            })
        {
            // Trim both the prefix and whitespace so whitespace-separated launch-arg arrays
            // pass the value cleanly.
            let teamName =
                startTeamArg
                .replacingOccurrences(of: "UI_TESTING_START_TEAM=", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !teamName.isEmpty {
                // Resolve-free direct write: StartupTeam.resolve would validate against the
                // live ids, but the list hasn't loaded this early in init. Tests pass a
                // real id, and DepthChartsTab's `.task` already corrects a stale
                // preference once the list arrives, so writing the
                // raw id here is safe.
                DepthEnvironment.preferences.lastTeamId = teamName
            }
        }

        // This onboarding UI-test launch argument puts the app back
        // into its genuine "never seen the tutorial" state, isolated from the blanket
        // "seen" default UI_TESTING_RESET_STATE sets above.
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_SHOW_ONBOARDING") {
            DepthEnvironment.preferences.clearOnboardingSeen()
            DepthEnvironment.preferences.clearTutorialsSeen()
            DepthEnvironment.preferences.clearNewLookSeen()
        }

        #if UITEST_FIXTURES
            // XCUITest waits for the app to go idle before every query and gesture, so
            // transitions add their full duration to each step of a UI test.
            if ProcessInfo.processInfo.arguments.contains("UI_TESTING_DISABLE_ANIMATIONS") {
                UIView.setAnimationsEnabled(false)
            }

            // The notification prompt never appears in a first session; the journey
            // that covers it starts as a returning user.
            if DepthEnvironment.isBigMomentPromptRequested {
                DepthEnvironment.preferences.hasFinishedFirstSession = true
            }

            // UI_TESTING_FAVORITE_TEAM=<id> starts with a favorite team already on the
            // device, as if it had been picked in an earlier session.
            if let favoriteArgument = ProcessInfo.processInfo.arguments.first(where: {
                $0.hasPrefix("UI_TESTING_FAVORITE_TEAM=")
            }) {
                DepthEnvironment.preferences.favoriteTeamId = String(
                    favoriteArgument.dropFirst("UI_TESTING_FAVORITE_TEAM=".count))
            }

            // UI_TESTING_ROUTE_TEAM=<id> asks for a team's depth chart here, before any
            // view exists, which is when a notification tap that cold-starts the app
            // makes its request.
            if let routeArgument = ProcessInfo.processInfo.arguments.first(where: {
                $0.hasPrefix("UI_TESTING_ROUTE_TEAM=")
            }) {
                DepthEnvironment.teamRouteStore.request(
                    teamId: routeArgument.replacingOccurrences(
                        of: "UI_TESTING_ROUTE_TEAM=", with: ""),
                    event: ProcessInfo.processInfo.arguments.first(where: {
                        $0.hasPrefix("UI_TESTING_ROUTE_EVENT=")
                    }).map { .event(id: String($0.dropFirst("UI_TESTING_ROUTE_EVENT=".count))) }
                        ?? (ProcessInfo.processInfo.arguments.contains("UI_TESTING_ROUTE_FEED")
                            ? .feed : nil))
            }
        #endif

        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_LEGACY_ONBOARDING") {
            DepthEnvironment.preferences.markOnboardingSeen()
            DepthEnvironment.preferences.clearTutorialsSeen()
            // A user from before the uniform look; the what-changed walkthrough has its own
            // argument.
            DepthEnvironment.preferences.markNewLookSeen()
        }

        // A user who finished first run before the uniform look and has not been shown
        // what changed.
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_WHAT_CHANGED") {
            DepthEnvironment.preferences.markOnboardingSeen()
            DepthEnvironment.preferences.clearNewLookSeen()
        }

        // App Store screenshot capture (task-9d-screenshots-brief.md) needs the same
        // clean-slate starting state as UI_TESTING_RESET_STATE: with no restored team,
        // the Depth Charts tab opens on StartupTeam.defaultTeamId, so a screenshot run
        // always starts from the same chart regardless of what a prior manual session
        // left behind. AppStoreScreenshotsUITests then opens the team switcher and picks
        // Buffalo Bills itself; that selection persists for the rest of the one launch.
        // The signed-out half of "deterministic, signed-out state" is enforced in
        // ContentView's `.task` (after session restore has a chance to run).
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING_APPSTORE_SCREENSHOTS") {
            DepthEnvironment.preferences.lastTeamId = nil
            DepthEnvironment.preferences.lastUnit = nil
            // Without this, the welcome screen and its tour sit on top of the app on a
            // genuinely first launch and swallow the test's taps, so the
            // search field the test waits on next never appears. UI_TESTING_RESET_STATE
            // already avoids this (line ~30); this block needs the same call.
            DepthEnvironment.preferences.markOnboardingSeen()
            DepthEnvironment.preferences.markAllTutorialsSeen()
            DepthEnvironment.preferences.markNewLookSeen()
        }
    }

    var body: some Scene {
        WindowGroup {
            #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("UI_TESTING_RESET_STATE"),
                    ProcessInfo.processInfo.arguments.contains("UI_TESTING_DELETE_TAP_TARGET")
                {
                    TapTargetAuditFixture()
                } else {
                    ContentView()
                }
            #else
                ContentView()
            #endif
        }
        .modelContainer(DepthEnvironment.modelContainer)
    }
}
