import SwiftUI

// Root view — the three-tab navigation surface (Depth Charts / Compare / Account),
// gated by the T5 update screen when the installed build is below the server's minimum.
// Composition only: real state lives in RootTabView's tabs and UpdateGateViewModel.
struct ContentView: View {
    /// Drives the foreground re-check below, so a server-side minimum-build flip
    /// reaches already-running installs and not just cold launches.
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var updateGate = UpdateGateViewModel(
        repository: DepthEnvironment.repository,
        isBypassed: ContentView.isUpdateGateBypassed,
        preload: ContentView.preloadStartupChart)
    @State private var authSessionStore = DepthEnvironment.authSessionStore
    @State private var currentTeamStore = DepthEnvironment.currentTeamStore
    /// Owns the first-run welcome/coachmark sequence. Mounted here
    /// (not lower in the tree) because the coachmark overlay has to sit above every
    /// tab's content, and the welcome screen has to cover the whole app, not just one
    /// tab's stack.
    @State private var onboarding = DepthEnvironment.onboarding
    /// Mirrors whether `onboarding.phase` is one of the full-screen steps, synced by the `.onChange` below. A
    /// `Binding` computed directly from an `@Observable` property doesn't reliably
    /// re-trigger `.fullScreenCover`'s presentation (its `get` closure runs outside the
    /// tracked-property access SwiftUI's observation needs to know to re-render this
    /// view when `phase` changes) — a real `@State` bool kept in sync via `.onChange`
    /// is the reliable pattern.
    @State private var isWelcomeShowing = false
    @State private var bigMomentPrompt = BigMomentPromptModel(
        repository: DepthEnvironment.repository,
        authorizer: DepthEnvironment.notificationAuthorizer,
        settings: DepthEnvironment.notificationSettings,
        preferences: DepthEnvironment.preferences,
        isSuppressed: DepthEnvironment.isBigMomentPromptSuppressed,
        isOnboardingIdle: {
            DepthEnvironment.onboarding.hasEvaluatedLaunch && DepthEnvironment.onboarding.isIdle
        })
    /// Mirrors `bigMomentPrompt.event`, synced by the `.onChange` below, for the same
    /// reason `isWelcomeShowing` mirrors the onboarding phase: a binding computed from
    /// an `@Observable` property does not reliably drive a presentation.
    @State private var promptEvent: TeamEvent?

    var body: some View {
        Group {
            if updateGate.isChecking {
                // Nothing that reads Supabase may mount until the gate has decided. That
                // is immediate with a cached app_config; without one it waits on the
                // live read. The view continues the launch storyboard, so the hold reads
                // as the launch screen persisting rather than as a new screen.
                UpdateGateCheckingView()
                    .transition(.opacity)
            } else if updateGate.isBlocked {
                BlockingUpdateView(
                    maintenanceMessage: updateGate.maintenanceMessage,
                    onBypass: {
                        #if INTERNAL_BUILD
                            DepthEnvironment.developerSettings.bypassUpdateGate = true
                            Task { await updateGate.check() }
                        #endif
                    }
                )
                .transition(.opacity)
            } else {
                RootTabView(
                    sessionStore: authSessionStore, currentTeamStore: currentTeamStore,
                    onboarding: onboarding
                )
                // Mounted at the tab-bar's own level (not further up, past
                // `.preferredColorScheme`/`.task` below) so `.coachmarkAnchor` tags
                // registered anywhere inside any tab's content still resolve —
                // SwiftUI preferences only bubble up through the view tree they're
                // attached to, and BlockingUpdateView's branch above never mounts
                // any tagged view anyway.
                .coachmarkOverlay { anchors, proxy in
                    CoachmarkOverlayView(controller: onboarding, anchors: anchors, proxy: proxy)
                }
                .transition(.opacity)
            }
        }
        // Crossfade out of the checking view; no animation under Reduce Motion.
        .animation(
            gateTransitionDisabled ? nil : .easeInOut(duration: 0.25), value: updateGate.state
        )
        .fullScreenCover(isPresented: $isWelcomeShowing) {
            Group {
                switch onboarding.phase {
                case .pickTeam:
                    PickTeamStepView(
                        controller: onboarding, repository: DepthEnvironment.repository,
                        settingsStore: DepthEnvironment.userSettingsStore,
                        teamRouteStore: DepthEnvironment.teamRouteStore)
                case .notifications:
                    NotificationStepView(
                        controller: onboarding, repository: DepthEnvironment.repository,
                        favoriteTeamId: DepthEnvironment.userSettingsStore.favoriteTeamId,
                        store: DepthEnvironment.notificationSettings
                    )
                    .onAppear { onboarding.notificationStepDidAppear() }
                default:
                    WelcomeView(
                        controller: onboarding, repository: DepthEnvironment.repository)
                }
            }
            .modifier(UITestingDynamicTypeOverride())
        }
        .onChange(of: onboarding.phase, initial: true) { previous, phase in
            isWelcomeShowing = phase.isFullScreen && !updateGate.isBlocked
            if case .coachmark = previous, phase == .hidden, updateGate.state == .allowed {
                Task { await evaluateBigMomentPrompt() }
            }
        }
        // A live read can block after the app has mounted. The cover and the prompt sheet
        // hang off this view, so they would otherwise stay over the block screen.
        .onChange(of: updateGate.isBlocked) { _, isBlocked in
            isWelcomeShowing = !isBlocked && onboarding.phase.isFullScreen
            if isBlocked { promptEvent = nil }
        }
        .onChange(of: bigMomentPrompt.event) { _, event in
            promptEvent = updateGate.isBlocked ? nil : event
        }
        // `onDismiss` covers the close button and a swipe down, which end the sheet
        // without calling either of its actions.
        .sheet(
            item: $promptEvent,
            // Closed by the block screen is not an answer.
            onDismiss: { if !updateGate.isBlocked { bigMomentPrompt.decline() } }
        ) { event in
            BigMomentPromptSheet(
                event: event,
                onAccept: {
                    Task {
                        await bigMomentPrompt.accept()
                        // Notifications are about the favorite team, so the team the
                        // prompt was about becomes it when there is none yet.
                        let settings = DepthEnvironment.userSettingsStore
                        if settings.favoriteTeamId == nil, settings.canHoldFavorite {
                            settings.selectTeam(event.teamId)
                        }
                    }
                },
                onDecline: { bigMomentPrompt.decline() }
            )
            .modifier(UITestingDynamicTypeOverride())
            // Tells the model the sheet really appeared; a presentation attempted while
            // another sheet is open never gets here.
            .onAppear { bigMomentPrompt.didPresent() }
        }
        // The app is always dark, matching the website. Keeping the scheme at the app level
        // the app level keeps the interface dark. Flipping the scheme here at
        // the root is the load-bearing piece the per-screen token styling shipped on top
        // of: without it, semantic .primary/.secondary text inside the dark-styled
        // screens resolves against the light scheme and renders dark-on-dark (the
        // unreadable player-detail sheet). The preference
        // propagates into sheet presentations and turns every system surface (nav bars,
        // tab bar, List backgrounds) dark, so the app reads as one dark theme matching
        // the website instead of a light app with dark islands.
        .preferredColorScheme(.dark)
        .task {
            DepthEnvironment.appEvents.record(.appLaunch)
            // The gate runs FIRST — ahead of the auth refresh and ahead of any
            // tab mounting (the `isChecking` branch above holds the tree). The gate
            // reads only `app_config`, whose shape is frozen precisely so this check
            // cannot itself be broken by the migration it's protecting against.
            await updateGate.check()
        }
        // Everything that depends on the gate having ALLOWED the app. Keyed on the gate
        // state rather than living in the launch `.task` above so it also runs on a
        // blocked → allowed transition: if the gate is stood down server-side while a
        // user sits on BlockingUpdateView, the foreground re-check unblocks them and this
        // work still has to happen. A plain `.task` would have already completed by then,
        // leaving the app rendered with the auth session never started.
        .task(id: updateGate.state) {
            guard updateGate.state == .allowed else { return }

            authSessionStore.start()
            await authSessionStore.refresh()
            // Screenshot capture needs a deterministic signed-out start regardless of
            // whatever real session a prior manual run left in this simulator's
            // Keychain — sign out unconditionally after the normal restore above runs,
            // rather than skipping restore, so this behaves the same as a real
            // freshly-installed, never-signed-in app (see task-9d-screenshots-brief.md).
            if ProcessInfo.processInfo.arguments.contains("UI_TESTING_APPSTORE_SCREENSHOTS") {
                try? await authSessionStore.signOut()
            }
            let settings = DepthEnvironment.userSettingsStore
            if settings.isLoading { await settings.load() }
            await DepthEnvironment.notificationSettings.refresh()
            guard !Task.isCancelled else { return }
            // Fires only once the update gate has allowed the app, so a blocked
            // build never shows the welcome screen underneath/behind BlockingUpdateView
            // — the `guard` at the top of this task is what enforces that now. No-op on
            // every launch after the first (or once the tutorial's been skipped or
            // finished) — see OnboardingController.startIfNeeded.
            onboarding.startIfNeeded()
            await evaluateBigMomentPrompt()
        }
        // Re-gate on foreground. A server-side minimum-build flip has to reach
        // apps that are already running, not just cold launches — without this, a
        // long-lived install that never fully terminates stays un-gated indefinitely and
        // keeps reading a schema it may be too old for. `check()` is cheap (one singleton
        // row) and can only ever move the gate toward blocked.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                DepthEnvironment.preferences.hasFinishedFirstSession = true
                DepthEnvironment.appEvents.enteredBackground()
            }
            guard phase == .active else { return }
            DepthEnvironment.appEvents.becameActive()
            Task {
                await updateGate.check()
                guard updateGate.state == .allowed else { return }
                // The system permission and the APNs token can both change while the app
                // is in the background.
                await DepthEnvironment.notificationSettings.refresh()
                await evaluateBigMomentPrompt(refreshSettings: true)
            }
        }
        .modifier(UITestingDynamicTypeOverride())
        // Outermost, so the onboarding cover, the prompt sheet and the coachmarks get it too.
        .environment(\.teamLook, currentTeamStore.look)
    }

    @MainActor private static func isUpdateGateBypassed() -> Bool {
        #if INTERNAL_BUILD
            // The UI-test launch argument that forces the gate must still reach it.
            return DepthEnvironment.developerSettings.bypassUpdateGate
                && !ProcessInfo.processInfo.arguments.contains("UI_TESTING_FORCE_UPDATE_GATE")
        #else
            return false
        #endif
    }

    /// Starts the reads behind the first chart while a launch with no cached config waits
    /// on the gate. The screens that need them join the same in-flight fetches.
    @MainActor private static func preloadStartupChart() {
        let repository = DepthEnvironment.repository
        let settings = DepthEnvironment.userSettingsStore
        let teamId = StartupTeam.resolve(
            favoriteTeamId: settings.favoriteTeamId,
            startOnFavorite: settings.startOnFavorite,
            lastTeamId: DepthEnvironment.preferences.lastTeamId,
            // Set by a notification tap that started the app.
            routedTeamId: DepthEnvironment.teamRouteStore.requestedTeamId)
        Task { await repository.preloadStartupChart(teamId: teamId) }
    }

    private var gateTransitionDisabled: Bool {
        reduceMotion
            || ProcessInfo.processInfo.arguments.contains("UI_TESTING_REDUCE_MOTION")
    }

    private func evaluateBigMomentPrompt(refreshSettings: Bool = false) async {
        // Checked first so a launch that could not show the prompt does no extra work.
        // An event that was published but never appeared still has to be re-evaluated.
        guard bigMomentPrompt.isEligible || bigMomentPrompt.hasUnpresentedEvent else { return }
        // The favorite comes from the server; wait for it so a signed-in user is asked
        // about their favorite team, not the last one they happened to view.
        let settings = DepthEnvironment.userSettingsStore
        if refreshSettings || settings.isLoading { await settings.load() }
        await bigMomentPrompt.evaluate(
            candidateTeamId: settings.favoriteTeamId
                ?? DepthEnvironment.preferences.lastTeamId)
    }
}

// UI-testing override for Dynamic Type. `-UIPreferredContentSizeCategoryName` as an
// XCUIApplication launch argument is silently inert on this iOS version (measured:
// identical element frames at `L` and at Accessibility XXXL), which would make every
// large-text check in a UI test a vacuous pass. The
// app therefore applies the size itself, through the same environment value the real
// system setting drives — same launch-argument convention as `UI_TESTING_RESET_STATE`.
// Absent the argument this is inert and the real system setting applies.
//
// Not `private`: a `.sheet()` presentation gets a fresh `UITraitCollection` from the
// system rather than inheriting a `.dynamicTypeSize()` override set on the presenting
// view (measured directly: identical inside a switcher-sheet team row across "large"
// and "accessibility5" launches, while the same override reaches non-sheet tab content
// correctly). Every `.sheet()` whose content has an accessibility-size
// design requirement (2026-08-15 nav-parity's `TeamSwitcherSheet`, `PositionReorderSheet`
// in TeamDetailView) re-applies this modifier at its own presentation point rather than
// relying on inheritance through the sheet boundary.
struct UITestingDynamicTypeOverride: ViewModifier {
    func body(content: Content) -> some View {
        if let size = Self.launchArgumentSize {
            content.dynamicTypeSize(size)
        } else {
            content
        }
    }

    /// Only the sizes worth checking by hand or in a UI test; an unrecognised name leaves the
    /// app on the real system setting rather than guessing one.
    private static var launchArgumentSize: DynamicTypeSize? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "UI_TESTING_DYNAMIC_TYPE"),
            arguments.indices.contains(index + 1)
        else { return nil }
        return switch arguments[index + 1] {
        case "large": .large
        case "accessibility1": .accessibility1
        case "accessibility3": .accessibility3
        case "accessibility5": .accessibility5
        default: nil
        }
    }
}

#Preview {
    ContentView()
}
