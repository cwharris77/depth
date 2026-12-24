import SwiftUI

// Tab 1 of the app's root TabView (2026-08-15 navigation-parity spec). Owns the two
// things the old TeamListView root owned implicitly: which team is current, and when it
// is persisted. It renders TeamDetailView as the stack *root* rather than a pushed
// destination — that is the whole point of the spec ("launch straight into a team's
// depth chart"), and it removes the visible list-then-push transition the old
// `TeamListView.restoreLastTeamIfNeeded()` produced on relaunch.
struct DepthChartsTab: View {
    /// Resolved before first render from the user settings (favorite, if opted in) and
    /// `UserPreferences.lastTeamId` — optimistically, without waiting on the team list,
    /// so the snapshot fetch starts immediately. The `.task` below re-resolves once the
    /// live ids are known and corrects a stale preference. Stale input degrades without
    /// throwing.
    @State private var teamId: String
    @State private var isSwitcherPresented = false
    /// A player picked from the switcher's cross-team search. Setting it alongside
    /// `teamId` lets the (recreated) TeamDetailView open that player's profile once its
    /// snapshot resolves.
    @State private var pendingPlayerID: String?
    @State private var pendingEventRoute: TeamEventRoute?
    @State private var deferredTeamRequest:
        (
            teamId: String, uniformId: String?, event: TeamEventRoute?, playerId: String?,
            resetsField: Bool
        )?
    /// Bumped to rebuild the current team's page from its field.
    @State private var fieldResets = 0

    private let repository: CachingDepthRepository
    private let preferences: UserPreferences
    private let sessionStore: AuthSessionStore
    private let events: any AppEventsRecording
    /// Receives the current team's accent so the app chrome tints with it.
    private let currentTeamStore: CurrentTeamStore
    /// Favorite/start-on-favorite state read at launch for the favorite tier.
    private let userSettingsStore: UserSettingsStore
    /// Cross-tab "open this team" requests (today: the archive's uniform page).
    private let teamRouteStore: TeamRouteStore
    /// Bubbles a schedule-card tap (up through TeamDetailView) to RootTabView,
    /// which owns the tab selection — it writes the matchup to CompareRouteStore and
    /// switches to the Compare tab. Required, not optional: the schedule→compare jump
    /// is the only behavior this tab's onOpenCompare plumbing exists for.
    private let onOpenCompare: (String, String) -> Void
    /// Global search is over this tab, including while its sheet is still closing.
    private let isCovered: Bool
    /// The uniform the user was viewing when they tapped "Open depth
    /// chart" from the uniform page — applied once on appear so the
    /// depth chart shows the originating kit, not whatever was last persisted.
    @State private var requestedUniformId: String?
    /// The team the user last asked for, in the switcher or by a route request. The re-resolve
    /// below runs on every return to this tab, and must not put the favorite in its place.
    @State private var chosenTeamId: String?

    init(
        repository: CachingDepthRepository,
        preferences: UserPreferences,
        sessionStore: AuthSessionStore,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        currentTeamStore: CurrentTeamStore,
        userSettingsStore: UserSettingsStore,
        teamRouteStore: TeamRouteStore,
        isCovered: Bool,
        onOpenCompare: @escaping (String, String) -> Void
    ) {
        self.repository = repository
        self.preferences = preferences
        self.sessionStore = sessionStore
        self.events = events
        self.currentTeamStore = currentTeamStore
        self.userSettingsStore = userSettingsStore
        self.teamRouteStore = teamRouteStore
        self.isCovered = isCovered
        self.onOpenCompare = onOpenCompare
        _teamId = State(
            initialValue: StartupTeam.resolve(
                favoriteTeamId: userSettingsStore.favoriteTeamId,
                startOnFavorite: userSettingsStore.startOnFavorite,
                lastTeamId: preferences.lastTeamId
            ))
    }

    var body: some View {
        NavigationStack {
            TeamDetailView(
                viewModel: TeamDetailViewModel(
                    teamId: teamId, repository: repository, events: events),
                repository: repository,
                preferences: preferences,
                sessionStore: sessionStore,
                events: events,
                requestedPlayerID: request($pendingPlayerID, for: pageId),
                requestedUniformId: request($requestedUniformId, for: pageId),
                requestedEventRoute: request($pendingEventRoute, for: pageId),
                currentTeamStore: currentTeamStore,
                onOpenTeamSwitcher: { isSwitcherPresented = true },
                onOpenCompare: { teamAId, teamBId in
                    onOpenCompare(teamAId, teamBId)
                }
            )
            // Rebuilds the whole team-detail subtree (view model, unit picker, history,
            // overrides) when the switcher picks a different team — the SwiftUI
            // key-reset idiom, rather than mutating a view model in place.
            .id(pageId)
        }
        .sheet(isPresented: $isSwitcherPresented, onDismiss: applyDeferredTeamRequest) {
            TeamSwitcherSheet(
                repository: repository,
                events: events,
                selectedTeamId: teamId
            ) { selected in
                choose(selected)
            } onSelectPlayer: { hit in
                // Switch to the hit's team and hand its player to TeamDetailView (web's
                // NavSwitcher does the same: jumping to the team and opening the card).
                choose(hit.team.id)
                pendingPlayerID = hit.id
            }
            // `.sheet()` content gets a fresh UITraitCollection rather than inheriting
            // ContentView's UI_TESTING_DYNAMIC_TYPE override — see that modifier's doc
            // comment. Re-applied here so the switcher's team-row scaling (TeamBadge's
            // @ScaledMetric) actually reflects the accessibility size in real use and in
            // AccessibilityUITests.
            .modifier(UITestingDynamicTypeOverride())
        }
        .task {
            // A stale `lastTeamId`/favorite (team removed or renamed between releases)
            // would otherwise strand the user on a permanently failing chart. Correcting
            // it here — after the cached/refreshed list arrives — is the only place the
            // live ids are known, and it is a no-op in the overwhelmingly common case.
            // The favorite tier applies once the settings row has resolved
            // (load() is a no-op while signed out, so favorites only win when one exists).
            //
            // The two reads run *concurrently*, not in sequence: `load()` parks on
            // `sessionStore.isRestoring` until the Supabase session restore settles
            // (~300ms signed out, a full token-refresh round trip signed in), and
            // awaiting it first delayed the launch team-list read — the one that warms
            // the cache the team switcher reads — by exactly that long. Opening the
            // switcher inside that window then paid a cold network read of its own
            // (behind the same auth refresh when signed in), showing the loading
            // skeleton for over a second. Starting the list read up front costs
            // nothing — the resolve below still waits on both.
            async let teamsResult = repository.teams()
            await userSettingsStore.load()
            guard let teams = try? await teamsResult else { return }
            teamId = StartupTeam.resolve(
                favoriteTeamId: userSettingsStore.favoriteTeamId,
                startOnFavorite: userSettingsStore.startOnFavorite,
                lastTeamId: teamId,
                routedTeamId: chosenTeamId == teamId ? chosenTeamId : nil,
                validIds: teams.map(\.id)
            )
        }
        // Consumed (not just read) so a re-render for an unrelated reason can't re-apply
        // a request the user has since navigated away from — see TeamRouteStore.
        // `initial: true` because a request can be made before this view exists: a
        // notification tap that cold-starts the app is delivered while the tree is still
        // being built, and a change handler alone would never see a value already set.
        .onChange(of: teamRouteStore.requestedTeamId, initial: true) { _, _ in
            let (teamId, uniformId, event, playerId, resetsField) = teamRouteStore.consume()

            if let teamId {
                deferredTeamRequest = (teamId, uniformId, event, playerId, resetsField)
                if isSwitcherPresented {
                    isSwitcherPresented = false
                } else if !isCovered {
                    applyDeferredTeamRequest()
                }
            }
        }
        .onChange(of: DepthEnvironment.feedTab.requestCount) { _, _ in
            isSwitcherPresented = false
        }
        .onChange(of: isCovered) { _, covered in
            if !covered { applyDeferredTeamRequest() }
        }
        .onChange(of: teamId, initial: true) { _, newValue in
            preferences.lastTeamId = newValue
            // Publish the accent for the root chrome tint. Fires on first render
            // (initial: true) and on every switch, so it also covers the stale-id
            // correction in `.task` above. teams() is cached after the first load.
            Task {
                let teams = (try? await repository.teams()) ?? []
                currentTeamStore.apply(teamId: newValue, from: teams)
            }
        }
    }

    /// Identifies the current page: a new team or a field reset rebuilds it.
    private var pageId: String { "\(teamId)-\(fieldResets)" }

    /// The page being replaced must not take what was meant for its replacement: it still sees
    /// the request on its way out, and would open or clear it where nobody sees.
    private func request<Value>(
        _ value: Binding<Value?>, for page: String
    ) -> Binding<Value?> {
        Binding(
            get: { page == pageId ? value.wrappedValue : nil },
            set: { if page == pageId { value.wrappedValue = $0 } })
    }

    private func choose(_ id: String) {
        teamId = id
        chosenTeamId = id
    }

    private func applyDeferredTeamRequest() {
        guard let request = deferredTeamRequest else { return }
        deferredTeamRequest = nil
        // A new team rebuilds the page anyway.
        if request.resetsField, teamId == request.teamId { fieldResets += 1 }
        choose(request.teamId)
        requestedUniformId = request.uniformId
        pendingEventRoute = request.event
        pendingPlayerID = request.playerId
    }
}
