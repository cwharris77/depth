import SwiftUI

// Team depth chart — offense/defense/special-teams sections over one cached/refreshed
// `TeamSnapshot`. Restores the last-viewed section via
// `UserPreferences.lastUnit` and persists it on change, same pattern as the last-team
// restoration in DepthChartsTab. The header's ROSTER/SCHEDULE/STATS page switcher
// the page switcher turns the pushed Schedule destination into a third tab and hosts
// the Stats page; Schedule's pushed-destination chrome is suppressed
// through `isEmbedded`.
struct TeamDetailView: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.openGlobalSearch) private var openGlobalSearch
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel: TeamDetailViewModel
    @State private var unit: Unit
    @State private var page: TeamPage = .roster
    /// The player whose profile is pushed (2026-09-11 merge spec) — a field tap outside edit
    /// mode, or a cross-team search pick. Setting it back to nil pops to the field.
    @State private var selectedPlayer: Player?
    /// A search pick the depth chart doesn't seat, read on its own and pushed over it.
    @State private var unchartedPlayer: PlayerRecord?
    /// The app-level edit-mode toggle (web's `globalEditMode`). When on, a field tap
    /// opens that position's PositionReorderSheet instead of the profile. Lives in the
    /// overflow menu; disabled (not hidden) while viewing a historical season.
    @State private var editMode = DepthChartEditMode()
    /// The player tapped while edit mode is on; drives the reorder sheet for its position.
    @State private var reorderPlayer: Player?
    /// `.task` re-runs every time this stack root reappears — including popping back from a
    /// pushed player profile — so the initial load and sign-in merge run once per team
    /// identity. DepthChartsTab's `.id(teamId)` resets this on a team switch; pull-to-refresh
    /// and the requested-player/uniform `onChange` handlers pick up later changes.
    /// Latched after the roster and overrides resolve, before navigation can hide this
    /// root and cancel its task. An interrupted load retries on the next appearance.
    @State private var didInitialLoad = false
    /// A scroll is dragging or settling; a revalidated snapshot waits so it never moves under it.
    @State private var isScrolling = false
    /// The name-presentation style chosen in Settings. Shared with SettingsView
    /// through the same defaults key.
    @AppStorage(FieldNameMode.storageKey) private var fieldNameMode: FieldNameMode = .callouts
    @State private var showHistory = false
    @State private var showFeed = false
    @State private var feedViewModel: TeamFeedViewModel
    /// The event whose player is lit on the field, and the unit he is in.
    @State private var chartEvent: TeamEvent?
    @State private var chartEventUnit: Unit?
    @State private var profileEvent: TeamEvent?
    @State private var pendingFeedSelection: TeamEvent?
    @State private var pendingNotificationRoute: TeamEventRoute?
    @State private var pendingLiveEvent: (event: TeamEvent, onField: Bool)?
    @Binding var requestedEventRoute: TeamEventRoute?
    @State private var showUniformPicker = false
    @State private var showFormations = false
    /// The wristband lies over the page in a clear cover. What was tapped on it waits here
    /// until the cover is gone, so a sheet it opens has nothing in front of it.
    @State private var showWristband = false
    @Environment(\.hasVerticalBar) private var hasVerticalBar
    @State private var pendingWristbandAction: WristbandAction?
    /// The current season's schedule, for the wristband's next game and record. Separate from
    /// `scheduleViewModel`, which follows whichever season was picked on the Schedule page.
    @State private var wristbandSchedule: TeamSchedule?
    /// Turn 2 of the field-scale design: the offense's true-scale mode, a full-screen
    /// cover opened from the field's corner expand button.
    @State private var showTrueScale = false
    /// The one-line tip under the field retires itself — "Got it", or opening true scale.
    @AppStorage("trueScaleTipDismissed") private var trueScaleTipDismissed = false
    @AppStorage("movedUpKeyDismissed") private var movedUpKeyDismissed = false
    /// Account is shown in the nav-bar trailing slot rather than as a content section.
    @State private var showAccount = false
    @State private var selectedUniformID: String?
    /// The kit currently being live-previewed while the picker is open (follow-
    /// up): swiping the carousel recolors the field via this, not `selectedUniformID`,
    /// so browsing kits never touches the persisted pick. Committed into
    /// `selectedUniformID` (and `UserPreferences`) only when the sheet's `onDismiss`
    /// fires — the bug this avoids is web's UniformSheet, which persists on every drag
    /// settle instead of on close.
    @State private var previewUniformID: String?
    /// Per-unit formation pick (web's `activeFormation`). Keyed by Unit so switching
    /// between offense / defence tabs retains the last-picked formation for each side.
    /// nil for a given unit means "use the unit's top formation as the default".
    @State private var selectedFormations: [Unit: TeamFormation] = [:]
    @State private var myChart = false
    @State private var confirmedOrders: [Position: [String]] = [:]
    /// The reset action lives in the ••• menu, so it needs its
    /// own confirmation — a menu tap has no visible "undo everything" cost the way the
    /// chip did.
    @State private var showResetConfirmation = false
    /// The content's bottom safe-area inset — the tab bar's footprint — handed to
    /// RootTabView so the edit bar covers exactly that region.
    @State private var tabBarBottomInset: CGFloat = 0

    private let preferences: UserPreferences
    private let repository: CachingDepthRepository
    private let sessionStore: AuthSessionStore
    private let events: any AppEventsRecording
    /// A player to open once this team's snapshot resolves — set by DepthChartsTab when
    /// a player is picked from the switcher's cross-team search. Cleared after present.
    @Binding var requestedPlayerID: String?
    /// The uniform the user was viewing when they tapped "Open depth
    /// chart" from the uniform page — applied once on appear so the
    /// depth chart shows the originating kit, not whatever was last persisted.
    @Binding var requestedUniformId: String?
    /// Opens the team switcher. Required, not optional: `DepthChartsTab` is the only
    /// place this view is constructed now that it is a tab's stack root rather than a
    /// pushed destination, so an unset case would be dead code.
    private let onOpenTeamSwitcher: () -> Void
    /// Pushed over a player's profile, where the system back button leads and there is no
    /// search.
    private let isPushed: Bool
    /// Bubbles a schedule-card tap up through DepthChartsTab to RootTabView,
    /// which owns the tab selection — it routes the matchup to CompareRouteStore and
    /// switches to the Compare tab (the pushed destination is gone; the
    /// tab switch is its replacement). Carries this team's id and the tapped game's
    /// opponent id, matching web's `?a=<teamId>&b=<opponentId>` compare-link params.
    private let onOpenCompare: (String, String) -> Void
    @State private var historyViewModel: HistoryViewModel
    /// Owned here rather than by the pages, which `.id(page)` rebuilds on every switch, so
    /// Schedule's season and phase and Stats' season survive a trip to another page. A team
    /// switch rebuilds this view (DepthChartsTab's `.id(teamId)`), resetting them.
    @State private var scheduleViewModel: ScheduleViewModel
    @State private var statsViewModel: TeamStatsViewModel
    /// Refined with the resolved kit color (`resolvedUiAccentHex`)
    /// whenever it changes, so Stats/Schedule (which read this same store) follow a
    /// picked kit the way the roster field and tab tint already do.
    private let currentTeamStore: CurrentTeamStore
    /// A past season to open on instead of the current one. Applied once, on first load.
    private let initialSeason: Int?
    @State private var didApplyInitialSeason = false

    init(
        viewModel: TeamDetailViewModel,
        repository: CachingDepthRepository,
        preferences: UserPreferences,
        sessionStore: AuthSessionStore,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        requestedPlayerID: Binding<String?> = .constant(nil),
        requestedUniformId: Binding<String?> = .constant(nil),
        requestedEventRoute: Binding<TeamEventRoute?> = .constant(nil),
        initialSeason: Int? = nil,
        currentTeamStore: CurrentTeamStore,
        onOpenTeamSwitcher: @escaping () -> Void,
        isPushed: Bool = false,
        onOpenCompare: @escaping (String, String) -> Void = { _, _ in }
    ) {
        _viewModel = State(initialValue: viewModel)
        self.repository = repository
        self.preferences = preferences
        self.sessionStore = sessionStore
        self.events = events
        self._requestedPlayerID = requestedPlayerID
        self._requestedUniformId = requestedUniformId
        self._requestedEventRoute = requestedEventRoute
        _feedViewModel = State(
            initialValue: TeamFeedViewModel(
                teamId: viewModel.teamId, repository: repository, preferences: preferences))
        self.initialSeason = initialSeason
        self.currentTeamStore = currentTeamStore
        self.onOpenTeamSwitcher = onOpenTeamSwitcher
        self.isPushed = isPushed
        self.onOpenCompare = onOpenCompare
        _unit = State(initialValue: preferences.lastUnit ?? .offense)
        _selectedUniformID = State(
            initialValue: preferences.uniformSelection(for: viewModel.teamId))
        _historyViewModel = State(
            initialValue: HistoryViewModel(teamId: viewModel.teamId, repository: repository))
        _scheduleViewModel = State(
            initialValue: ScheduleViewModel(teamId: viewModel.teamId, repository: repository))
        _statsViewModel = State(
            initialValue: TeamStatsViewModel(teamId: viewModel.teamId, repository: repository))
    }

    private var navigationTitleText: String {
        viewModel.snapshot.map { "\($0.team.city) \($0.team.name)" } ?? "Team"
    }

    /// The selected uniform's palette recolors the field dots (web's kit selection);
    /// nil keeps the team's own colors. Prefers the live-previewed kit (while the picker
    /// is open) over the committed/persisted one, so swiping the carousel recolors the
    /// field immediately without touching the saved pick.
    private var fieldColors: TeamColors? {
        guard let id = previewUniformID ?? selectedUniformID,
            let uniform = displayedSnapshot?.uniforms.first(where: { $0.id == id })
        else {
            return nil
        }
        return uniform.colors
    }

    /// The active unit's real formations from the displayed snapshot (empty for special
    /// teams and every historical season).
    private var currentUnitFormations: [TeamFormation] {
        if historyViewModel.isHistorical,
            !DepthEnvironment.featureFlags.isEnabled(.historicalFormations)
        {
            return []
        }
        return displayedSnapshot?.formations.filter { $0.unit == unit } ?? []
    }

    /// The unit's top (lowest-rank) formation from the displayed snapshot — the default
    /// pick, mirroring web's `topFormationFor`.
    private func defaultFormation(for unit: Unit) -> TeamFormation? {
        topFormation(for: unit, formations: currentUnitFormations)
    }

    /// The formation currently rendering on the field: the user's pick when one is set,
    /// otherwise the unit's top formation (web's `activeFormation`). nil for special
    /// teams / no data / historical, which render the generic layout.
    private var activeFormation: TeamFormation? {
        if let selected = selectedFormations[unit], currentUnitFormations.contains(selected) {
            return selected
        }
        return defaultFormation(for: unit)
    }

    /// The overflow menu's "Formations" row shows the current pick inline (web's
    /// `formationsMeta`): offense reads "Shotgun 11", defense "Nickel (4-2-5)". nil when
    /// the unit has no formation to pick (so the row is omitted, like Choose Uniform when
    /// there are no uniforms).
    private var formationsMeta: String? {
        guard let f = activeFormation else { return nil }
        switch unit {
        case .offense: return "\(alignmentLabel(f.chartedAlignment)) \(f.personnel)"
        case .defense: return "\(f.alignment) (\(f.personnel))"
        case .special: return nil
        }
    }

    /// The user is scrolling, reordering, or has a sheet or pushed screen open.
    private var isInteracting: Bool {
        isScrolling || editMode.isActive || selectedPlayer != nil || reorderPlayer != nil
            || showAccount || showFeed || showHistory || showUniformPicker || showFormations
            || showTrueScale || showResetConfirmation || showWristband
    }

    // The chain is cut into parts, each behind a `DeferredView`, to keep its stack use down.
    var body: some View {
        DeferredView { pageWithSheets }
            .fullScreenCover(
                isPresented: $showTrueScale, onDismiss: presentNotificationAfterDismissal
            ) { trueScale }
    }

    private var pageWithLoading: some View {
        DeferredView { content }
            // The team identity lives in the switcher pill (full "City Name"),
            // so the centered inline title would be a redundant second copy of the same
            // text. The bar keeps the inline layout for its toolbar items.
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            // Compare and Uniforms both set this explicitly (CompareView.swift,
            // UniformsTab.swift) — this screen (DepthChartsTab's root, the app's actual
            // launch screen) never did, so it fell through to the system default
            // (plain black in dark mode) instead of the app's dark-navy bg token.
            .background(DesignTokens.Colors.bg)
            .task {
                guard !didInitialLoad else { return }
                if !didApplyInitialSeason {
                    didApplyInitialSeason = true
                    if let initialSeason, initialSeason < historyViewModel.currentSeason {
                        historyViewModel.selectImmediately(.past(initialSeason))
                    }
                }
                await viewModel.load()
                // Leaving the tab mid-load cancels this task, and `load()` reports the
                // cancellation as a failed state. Returning without latching lets the next
                // appearance re-run the whole sequence instead of stranding that error.
                guard !Task.isCancelled else { return }
                // Show the local chart before retrying sync for the signed-in account.
                await loadOverrides()
                await syncOverrides()
                guard !Task.isCancelled else { return }
                didInitialLoad = true
                // A cross-team search pick arrives with the snapshot not yet loaded
                // (the view is recreated via `.id(teamId)`); present once it resolves.
                presentRequestedPlayer(requestedPlayerID)
                // Apply the uniform the user was viewing on its uniform page,
                // so the depth chart shows the originating kit, not whatever was
                // last persisted for this team.
                presentRequestedUniform(requestedUniformId)
                await presentRequestedEvent(requestedEventRoute)
                if case .idle = feedViewModel.state { await feedViewModel.load() }
            }
            .task(id: usesWristband) {
                guard usesWristband, wristbandSchedule == nil else { return }
                wristbandSchedule = try? await repository.teamSchedule(
                    teamId: viewModel.teamId, season: nil)
            }
            .onChange(of: requestedPlayerID) { _, id in
                // Also covers picking a player on the already-current team, where
                // `.id(teamId)` doesn't change and `.task` won't re-run.
                presentRequestedPlayer(id)
            }
            .onChange(of: DepthEnvironment.feedTab.requestCount) { _, _ in
                closeSheets()
                selectedPlayer = nil
            }
            .onChange(of: requestedEventRoute) { _, route in
                guard didInitialLoad else { return }
                Task { await presentRequestedEvent(route) }
            }
            .onChange(of: requestedUniformId) { _, id in
                presentRequestedUniform(id)
            }
            // Publish the resolved accent (kit pick, or the team's
            // own once the snapshot loads) so Stats/Schedule — which read this same
            // store — follow a kit switch the same render pass the field does.
            // `initial: true` covers the very first resolution, not just later changes.
            .onChange(of: activeJerseyColors, initial: true) { _, colors in
                if let colors {
                    currentTeamStore.refine(colors: colors)
                }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task { await feedViewModel.load() }
                Task { await syncOverrides() }
            }
            .onChange(of: DepthEnvironment.overrideSync.revision) { _, _ in
                confirmedOrders = preferences.teamOverride(for: viewModel.teamId)
            }
    }

    private var pageWithState: some View {
        DeferredView { pageWithLoading }
            .fullScreenCover(isPresented: $showWristband, onDismiss: performWristbandAction) {
                TeamWristband(
                    content: wristbandContent,
                    bottomInset: tabBarBottomInset,
                    onSelectUniform: commitUniform,
                    onSelectChart: selectChart,
                    onboarding: DepthEnvironment.onboarding
                ) { action in
                    pendingWristbandAction = action
                    setWristband(open: false)
                }
                .presentationBackground(.clear)
            }
            .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
            .onChange(of: isInteracting, initial: true) { _, held in
                viewModel.holdRevalidation(held)
            }
            .onChange(of: unit) { _, newValue in
                preferences.lastUnit = newValue
                if chartEventUnit != newValue { chartEvent = nil }
                editMode.exitForContextChange()
            }
            .onChange(of: page) { _, _ in
                editMode.exitForContextChange()
            }
            .onChange(of: DepthEnvironment.onboarding.teamPageRouteToken, initial: true) { _, _ in
                switch DepthEnvironment.onboarding.consumeTeamPageRequest() {
                case .roster:
                    page = .roster
                    // Special teams has no formations for the walkthrough to point at.
                    if DepthEnvironment.onboarding.isWalkthrough { unit = .offense }
                case .schedule: page = .schedule
                case nil: break
                }
            }
            // Back in the walkthrough can return to a step on the band.
            .onChange(of: DepthEnvironment.onboarding.currentStep?.needsWristband == true) {
                _, isNeeded in
                if isNeeded { setWristband(open: true) }
            }
            .onChange(of: showWristband) { _, isShown in
                if !isShown { DepthEnvironment.onboarding.wristbandDidClose() }
            }
            .onChange(of: historyViewModel.selectedSeason) { _, _ in
                myChart = false
                chartEvent = nil
                profileEvent = nil
                // Merge spec (2026-09-11): a season change pops the pushed profile, whose depth
                // context belongs to the season that pushed it. The spec's other half — a team
                // change pops it too — needs no code here: DepthChartsTab's `.id(teamId)`
                // rebuilds this whole subtree, stack root included, when the switcher picks a
                // different team.
                selectedPlayer = nil
                unchartedPlayer = nil
                editMode.exitForContextChange()
                if let pending = pendingLiveEvent {
                    pendingLiveEvent = nil
                    open(pending.event, onField: pending.onField)
                }
            }
            .publishesGround()
            .onDisappear {
                editMode.exitForContextChange()
                // Cleared directly, not through `onChange(of: editMode.isActive)`: a team
                // switch rebuilds this view via `.id(teamId)`, and the torn-down view never
                // delivers that change, which would strand the bar over the tab bar.
                currentTeamStore.showEditBar(nil)
            }
    }

    private var pageWithNavigation: some View {
        DeferredView { pageWithState }
            // The shared app-wide top nav —
            // see `depthTopNavToolbar` for why this isn't hand-rolled per screen anymore.
            // The team pill is this screen's contribution to the "conditional" half.
            .toolbarBackground(uniformLook == nil ? .automatic : .hidden, for: .navigationBar)
            .toolbar {
                depthTopNavToolbar(
                    teamPill: {
                        if usesWristband {
                            teamChip
                        } else if !dynamicTypeSize.isAccessibilitySize {
                            teamSwitcherPill
                        }
                    },
                    onFeedTap: usesWristband || DepthEnvironment.isFeedTabEnabled
                        ? nil : { showFeed = true },
                    feedHasUnread: feedHasUnread,
                    onSearchTap: searchTap,
                    onBackToField: backToField
                ) {
                    showAccount = true
                }
            }
            // Merge spec (2026-09-11): the player card sheet is gone — a tap pushes the full
            // profile onto DepthChartsTab's stack. The depth context is per-position, so a
            // depth-row swap inside the profile never needs this closure to re-run.
            .navigationDestination(item: $selectedPlayer) { selected in
                let player = profileListing(for: selected)
                PlayerProfileView(
                    player: player,
                    team: displayedSnapshot?.team,
                    kitColors: activeJerseyColors,
                    repository: repository,
                    depthContext: PlayerDepthContext(
                        jobs: { profileJobs(for: $0) },
                        customPositions: showingCustomOrder ? Set(confirmedOrders.keys) : [],
                        showsAvailability: showsAvailability,
                        nextUp: movedUpPlayers
                    ),
                    isHistorical: historyViewModel.isHistorical,
                    highlightedSeason: historyViewModel.isHistorical
                        ? historyViewModel.selectedSeason.year : profileEvent?.payload.season,
                    event: profileEvent?.playerId == player.id
                        ? profileEvent : nil,
                    onOpenInFeed: feedLink(for: player),
                    listing: { profileListing(for: $0) }
                )
                .pastTeamChrome(isPushed ? currentTeamStore : nil)
            }
            .navigationDestination(item: $unchartedPlayer) {
                unchartedProfile($0).pastTeamChrome(isPushed ? currentTeamStore : nil)
            }
    }

    private var pageWithSheets: some View {
        DeferredView { pageWithNavigation }
            // Reorder is handled in edit mode: a field tap
            // here. Edit mode is disabled for historical seasons, so this is live-roster only.
            .sheet(item: $reorderPlayer, onDismiss: presentNotificationAfterDismissal) { player in
                let position = player.position
                PositionReorderSheet(
                    position: position,
                    players: players(for: position),
                    defaultOrder: defaultPlayers(for: position),
                    isCustom: confirmedOrders[position] != nil,
                    highlightedPlayerID: player.id,
                    accent: teamAccentColor,
                    onReorder: { ids in reorderPosition(position, ids) },
                    onReset: { resetPosition(position) }
                )
                // `.sheet()` content gets a fresh UITraitCollection rather than inheriting
                // ContentView's UI_TESTING_DYNAMIC_TYPE override — see that modifier's doc
                // comment. Re-applied so the reorder sheet reflows in UI tests too.
                .modifier(UITestingDynamicTypeOverride())
            }
            .sheet(isPresented: $showAccount, onDismiss: presentNotificationAfterDismissal) {
                // SettingsView's content is unchanged from its old tab-bar
                // home (AccountTab) — it just stops being always-reachable and becomes
                // a sheet again, opened from the nav-bar icon instead. `onboarding` reads
                // the same shared instance ContentView owns (the "Take the Tour"
                // row needs it to replay the coachmark sequence) — TeamDetailView has no
                // reason to receive its own copy threaded down through RootTabView when
                // every other screen-level singleton here (`authService`, `events`) is
                // already read straight from `DepthEnvironment`.
                SettingsView(
                    sessionStore: sessionStore,
                    authService: DepthEnvironment.authService,
                    events: events,
                    onboarding: DepthEnvironment.onboarding,
                    settingsStore: DepthEnvironment.userSettingsStore
                )
                .neutralChrome()
                .modifier(UITestingDynamicTypeOverride())
            }
            .sheet(isPresented: $showFeed, onDismiss: presentFeedSelection) {
                TeamFeedSheet(
                    viewModel: feedViewModel,
                    teamName: viewModel.snapshot?.team.name ?? "team",
                    accent: teamAccentColor, rosterPlayerIds: rosterPlayerIds
                ) { event in
                    pendingFeedSelection = event
                    showFeed = false
                }
                .modifier(UITestingDynamicTypeOverride())
            }
            .sheet(isPresented: $showHistory, onDismiss: presentNotificationAfterDismissal) {
                HistorySeasonSheet(
                    seasons: historyViewModel.seasons,
                    selectedSeason: historyViewModel.selectedSeason
                ) { season in
                    showHistory = false
                    historyViewModel.selectImmediately(season)
                }
            }
            .sheet(
                isPresented: $showUniformPicker,
                onDismiss: {
                    // Commit exactly once, however the sheet closed (X button or
                    // swipe-down) — see `previewUniformID`'s doc comment.
                    if let previewUniformID { commitUniform(previewUniformID) }
                    previewUniformID = nil
                    presentNotificationAfterDismissal()
                }
            ) {
                UniformPickerSheet(
                    uniforms: displayedSnapshot?.uniforms ?? [],
                    teamName: displayedSnapshot.map { "\($0.team.city) \($0.team.name)" } ?? "",
                    selectedID: selectedUniformID
                ) { uniformID in
                    previewUniformID = uniformID
                }
                // Jersey-only cards are short — DepthSheet's `.medium` sizing keeps the
                // picker compact like FormationsSheetView; still draggable up to `.large`
                // for a11y text-size growth.
            }
            .sheet(isPresented: $showFormations, onDismiss: presentNotificationAfterDismissal) {
                FormationsSheetView(
                    unit: unit,
                    formations: currentUnitFormations,
                    activeFormation: activeFormation,
                    accent: teamAccentColor,
                    onSelect: selectFormation,
                    onClose: { showFormations = false }
                )
            }
    }

    @ViewBuilder private var trueScale: some View {
        if let snapshot = displayedSnapshot {
            TrueScaleFieldView(
                slots: DepthChartFieldView.resolvedSlots(
                    snapshot: snapshot,
                    unit: unit,
                    formation: activeFormation, showsAvailability: showsAvailability
                ),
                unit: unit,
                colors: fieldColors ?? snapshot.team.colors,
                formation: activeFormation,
                formations: currentUnitFormations,
                onSelectFormation: selectFormation,
                nameMode: fieldNameMode,
                ownPositions: ownPositions,
                teamName: snapshot.team.name,
                teamId: snapshot.team.id
            )
            // A new formation is a new picture: reopen framed on the ball with
            // nothing selected rather than keeping a stale pan/selection.
            .id(activeFormation)
        }
    }

    /// True scale is a secondary action on offense and defense, the two units
    /// with a real alignment table. Special teams has no formation data at all, positioned
    /// dots don't exist at accessibility text sizes, and edit mode's taps belong
    /// to reordering.
    private var showsTrueScaleEntry: Bool {
        unit != .special && !editMode.isActive && !dynamicTypeSize.isAccessibilitySize
    }

    // A plain VStack sizes each child to its "ideal" height rather than
    // expanding it to fill available space, so the Stats page's own ScrollView (nested
    // two levels down) was getting clipped instead of scrolling. maxHeight: .infinity
    // here propagates the real available height down to it.
    //
    // The ROSTER/SCHEDULE/STATS switcher is content-level sub-navigation, so it
    // now lives here — pinned above the page content, switching between all three pages
    // (web's TeamPageHeader PAGE_TABS stays sticky while content scrolls under it). It no
    // longer shares the nav bar with the team pill, which frees the trailing slot for the
    // account affordance and room for the pill's full team name.
    private var content: some View {
        VStack(spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                teamSwitcherPill
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            }
            if !usesWristband {
                pageSwitcher
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.top, 8)
                    .padding(.bottom, uniformLook == nil ? 4 : 8)
            }
            DeferredView { pageContent }
                // Room to scroll the last row clear of the wristband's tab.
                .safeAreaPadding(
                    .bottom,
                    usesWristband && page != .roster
                        ? WristbandTab.height + DesignTokens.Spacing.md : 0
                )
                .frame(maxHeight: .infinity)
                .id(page)
                .transition(.opacity)
            // With a vertical tab bar there is nothing along the bottom to cover, so the
            // page makes room for the edit bar itself.
            if hasVerticalBar, editMode.isActive {
                DepthChartEditBar(
                    colors: currentTeamStore.colors,
                    isMotionReduced: isMotionReduced,
                    onReset: editBarReset,
                    onDone: { editMode.exitForContextChange() }
                )
                .padding(.vertical, DesignTokens.Spacing.xs)
            }
        }
        .frame(maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            if usesWristband, !editMode.isActive { wristbandTab }
        }
        .background {
            // The team's ground runs from under the nav bar down behind the whole page, so the
            // picker, the unit tabs and the field all sit on one surface.
            if let look = uniformLook {
                UniformTextureView(
                    look: look, bandHeight: page == .stats ? 240 : 400, art: .header
                )
                .ignoresSafeArea()
            }
        }
        // 1C §3: while editing, the edit bar replaces the tab bar for the session. It is
        // drawn by RootTabView *over* the tab bar rather than by hiding the tab bar here:
        // `.toolbar(.hidden, for: .tabBar)` makes UIKit re-lay-out the whole tab page on its
        // own animation, which SwiftUI cannot join. Measured at 60fps,
        // the page dropped ~50pt in one frame and then animated back up — a bounce no
        // transaction or inset arithmetic here could remove, because SwiftUI's own layout
        // never changed. Covering the tab bar leaves the page's layout untouched, so the
        // field and the FTN attribution never move.
        //
        // The bottom inset is the tab bar's footprint (it is never hidden now), which is
        // exactly the region the edit bar has to cover.
        .onGeometryChange(for: CGFloat.self) {
            $0.safeAreaInsets.bottom
        } action: { inset in
            tabBarBottomInset = inset
        }
        .onChange(of: editMode.isActive) { _, isActive in
            if !isActive && confirmedOrders.isEmpty { myChart = false }
            publishEditBar(isActive: isActive)
        }
        // The inset settles after the bars turn, as a foldable is opened or closed.
        .onChange(of: tabBarBottomInset) {
            if editMode.isActive { publishEditBar(isActive: true) }
        }
        .onChange(of: confirmedOrders) { _, orders in
            if orders.isEmpty && !editMode.isActive { myChart = false }
            if editMode.isActive { publishEditBar(isActive: true) }
        }
        .sheet(isPresented: $showingLineupReport, onDismiss: presentNotificationAfterDismissal) {
            if let team = displayedSnapshot?.team {
                FeedbackForm(
                    title: "Report a Lineup Issue",
                    context: [
                        "category": "Lineup",
                        "team": "\(team.city) \(team.name)",
                        "season": String(historyViewModel.selectedSeason.year),
                    ])
            }
        }
        // An alert, not a confirmationDialog. A confirmationDialog raised from the ••• menu
        // presents as a source-anchored popover here, and UIKit deliberately omits the
        // cancel action from a popover-presented action sheet ("tap outside" is the cancel)
        // — so the first build shipped a Reset-only bubble with no visible way back.
        // Moving the modifier off the Menu onto `content` did not change that; the
        // presentation style is the cause, not the anchor. An alert always renders every
        // button it is given, which is the requirement for a destructive confirmation.
        .alert(
            "Reset custom order?",
            isPresented: $showResetConfirmation
        ) {
            Button("Reset", role: .destructive, action: resetAllOverrides)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "All \(confirmedOrders.count) edited position\(confirmedOrders.count == 1 ? "" : "s") \(confirmedOrders.count == 1 ? "goes" : "go") back to \(displayedSnapshot?.team.city ?? "the team")'s published depth chart."
            )
        }
    }

    /// The pill's content: the team name and a chevron, or only the team logo when the
    /// pill sits in a vertical system bar, whose column is too narrow for any text.
    @ViewBuilder private func teamSwitcherLabel(textColor: Color) -> some View {
        // At accessibility text sizes the pill is in the page, where the name has room.
        if #available(iOS 27.1, *), !dynamicTypeSize.isAccessibilitySize,
            let team = viewModel.snapshot?.team
        {
            VerticalBarReader { inVerticalBar in
                if inVerticalBar {
                    TeamIconView(team: team, size: 24)
                        .padding(.horizontal, DesignTokens.Spacing.xs)
                        .padding(.vertical, 6)
                } else {
                    teamSwitcherNameLabel(textColor: textColor)
                }
            }
        } else {
            teamSwitcherNameLabel(textColor: textColor)
        }
    }

    private func teamSwitcherNameLabel(textColor: Color) -> some View {
        HStack(spacing: 4) {
            Text(navigationTitleText)
                .font(.headline)
                .foregroundStyle(textColor)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.bold))
                .foregroundStyle(textColor)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
    }

    /// A team-fill switcher with the full city and name.
    private var teamSwitcherPill: some View {
        let colors = viewModel.snapshot?.team.colors
        // The uniform look sets the name straight on the textured header, with no pill.
        let fill =
            uniformLook != nil
            ? .clear : (colors?.primary).map(Color.init(hex:)) ?? DesignTokens.Colors.surfaceChip
        let ring =
            uniformLook != nil
            ? .clear : (colors?.secondary).map(Color.init(hex:)) ?? DesignTokens.Colors.accent
        let textColor =
            uniformLook != nil
            ? .white
            : (colors?.primary).map { Color(hex: readableTextOn($0)) }
                ?? DesignTokens.Colors.textPrimary
        return Button(action: onOpenTeamSwitcher) {
            teamSwitcherLabel(textColor: textColor)
                .background {
                    if dynamicTypeSize.isAccessibilitySize {
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.lg).fill(fill)
                    } else {
                        Capsule().fill(fill)
                    }
                }
                .overlay {
                    if dynamicTypeSize.isAccessibilitySize {
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                            .strokeBorder(ring, lineWidth: 1)
                    } else {
                        Capsule().strokeBorder(ring, lineWidth: 1)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("team-switcher-button")
        .accessibilityLabel("\(navigationTitleText), change team")
        .accessibilityHint("Opens the team switcher")
    }

    /// The team logo alone in a vertical system bar, as on `teamSwitcherLabel`.
    @ViewBuilder private var teamChipLabel: some View {
        if #available(iOS 27.1, *), let team = viewModel.snapshot?.team {
            VerticalBarReader { inVerticalBar in
                if inVerticalBar {
                    TeamIconView(team: team, size: 24)
                        .frame(minWidth: 34, minHeight: 34)
                        .depthQuietCapsule()
                        .frame(minWidth: 44)
                } else {
                    teamChipNameLabel
                }
            }
        } else {
            teamChipNameLabel
        }
    }

    private var teamChipNameLabel: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Text(viewModel.snapshot?.team.abbrev ?? "Team")
                .font(.headline.weight(.bold).width(.condensed))
            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
        .frame(minHeight: 34)
        .depthQuietCapsule()
    }

    /// The uniform look's team picker: the abbreviation and a chevron.
    private var teamChip: some View {
        Button(action: onOpenTeamSwitcher) {
            teamChipLabel
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("team-switcher-button")
        .accessibilityLabel("\(navigationTitleText), change team")
        .accessibilityHint("Opens the team switcher")
    }

    /// Web parity (PAGE_TABS): the ROSTER/SCHEDULE/STATS
    /// switcher. It lives in the page body (`content`) as a
    /// full-width bar — content-level sub-navigation rendered as a distinct layer between
    /// the nav bar and the page, so it can't be mistaken for a second picker beside the
    /// unit tabs (web's `SegmentedControl size="sm"` sits in the header row; native has no
    /// row to spare, so the bar carries `fullWidth`).
    /// The team's look, or nil with `uniformLook` off.
    private var uniformLook: TeamLook? {
        guard DepthEnvironment.featureFlags.isEnabled(.uniformLook) else { return nil }
        return activeJerseyColors.map {
            TeamLook(colors: $0, teamId: viewModel.snapshot?.team.id)
        }
    }

    @ViewBuilder private var pageSwitcher: some View {
        if let look = uniformLook {
            DepthVisorBar(
                items: TeamPage.allCases.map {
                    .init(
                        value: $0, label: $0.rawValue.capitalized,
                        identifier: "page-switcher-\($0.rawValue)")
                },
                selection: page, look: look, surfaceOpacity: 0.9, onChange: { page = $0 }
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("page-switcher")
        } else {
            classicPageSwitcher
        }
    }

    private var classicPageSwitcher: some View {
        DepthSegmentedControl(
            options: TeamPage.allCases.map {
                DepthSegmentedOption(
                    value: $0, label: $0.label, identifier: "page-switcher-\($0.rawValue)")
            },
            selection: page,
            onChange: { page = $0 },
            activeColor: teamFillColor,
            // Plain black/white against the fill rather than textOnFill's prefer-the-kit's-
            // own-contrast-color rule, and always derived from that same fill.
            activeTextColor:
                activeJerseyColors
                .map { Color(hex: readableTextOn(TeamSurfaces.fill($0))) }
                ?? DesignTokens.Colors.onAccent,
            fullWidth: true
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("page-switcher")
    }

    private var isMotionReduced: Bool {
        reduceMotion || ProcessInfo.processInfo.arguments.contains("UI_TESTING_REDUCE_MOTION")
    }

    private var editBarReset: (@MainActor () -> Void)? {
        guard usesWristband, !confirmedOrders.isEmpty else { return nil }
        return { showResetConfirmation = true }
    }

    /// Hands the edit bar to RootTabView (see the `content` comment on why it is drawn
    /// there). `nil` removes it.
    private func publishEditBar(isActive: Bool) {
        guard isActive else {
            currentTeamStore.showEditBar(nil)
            return
        }
        currentTeamStore.showEditBar(
            DepthChartEditBarRequest(
                tabBarInset: tabBarBottomInset,
                isMotionReduced: isMotionReduced,
                onReset: editBarReset,
                onDone: { editMode.exitForContextChange() }
            )
        )
    }

    /// Web parity: actions beyond the page switcher's
    /// tabs live behind a single ••• overflow menu. This used to
    /// live in the nav-bar toolbar, a different row than the unit tabs it belongs
    /// beside — web puts both in the same `justify-between` row directly above the
    /// field. Schedule is not a menu item because it is a page-switcher tab.
    @State private var showingLineupReport = false

    private var overflowMenu: some View {
        Menu {
            if displayedSnapshot != nil {
                Button("Report a Lineup Issue") { showingLineupReport = true }
            }
            // The app-level edit-mode toggle is folded into the overflow menu instead of
            // its own row (web's FieldHeaderMenu.tsx single checked "Edit depth chart"
            // item). While on, a field tap opens that position's PositionReorderSheet instead
            // of the player profile; off returns taps to the profile. Disabled (not omitted)
            // while viewing a past season, matching web's disabled + disabledReason.
            // Previously this was a per-position submenu opening OverrideEditorSheet —
            // Reorder is handled in the player card, and the current layout keeps
            // it again into PositionReorderSheet when the card was deleted.
            Button {
                toggleEditing()
            } label: {
                // 1C (`edit-status-redesign-spec.md` §2a): the label now renames to "Done
                // Editing" alongside the glyph flip — a checkmark alone is ambiguous in a
                // menu that already uses checkmarks for picks (Formations), and the label
                // is the only thing VoiceOver reads. While a past season is selected the
                // row is disabled (not hidden), and a muted second line states *why* — the
                // iOS equivalent of web's `disabledReason` tooltip, which would otherwise
                // be silent on a bare disabled item.
                HStack(spacing: 8) {
                    Image(systemName: editMode.isActive ? "checkmark" : "pencil")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(editMode.isActive ? "Done Editing" : editTitle)
                            .font(.body)
                        if historyViewModel.isHistorical {
                            Text("Historical seasons are read-only")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
            }
            .disabled(historyViewModel.isHistorical)
            .accessibilityIdentifier("edit-depth-order")

            if separatesCharts && !historyViewModel.isHistorical && !confirmedOrders.isEmpty {
                Picker(
                    "Depth chart",
                    selection: Binding(get: { myChart }, set: { selectChart(mine: $0) })
                ) {
                    Text("Team").tag(false)
                    Text("My Chart").tag(true)
                }
            }

            if !injuryRows.isEmpty {
                Menu {
                    ForEach(injuryRows, id: \.key) { row in
                        Button(
                            "\(row.spot) #\(row.listed.number) \(formatLastName(row.listed.name)), \(row.listed.statusLabel)"
                        ) { openListed(row.listed) }
                        if let next = row.movedUp {
                            Button(
                                "Moved up: #\(next.number) \(formatLastName(next.name))"
                            ) { openListed(next) }
                        }
                    }
                } label: {
                    Label("Injuries: \(injurySummary(injuryRows))", systemImage: "cross.case.fill")
                }
                .accessibilityIdentifier("injury-report-menu")
            }

            // 1C §2b: the app-level reset action, moved out of the status chip and into
            // this row directly under Edit Depth Chart — same subject, same group. Shown
            // only under the exact condition that gated the old chip.
            if showingCustomOrder && !confirmedOrders.isEmpty {
                Button {
                    showResetConfirmation = true
                } label: {
                    // The count is in the title, not a trailing `Text`. A SwiftUI Menu row
                    // renders as a UIKit `UIAction`, which carries only title + image — an
                    // `HStack { Label; Spacer; Text }` is flattened to the Label and the
                    // trailing text is silently dropped (it never rendered in the first
                    // build; the Formations row below had the same bug).
                    Label(
                        "Reset \(confirmedOrders.count) Custom Position\(confirmedOrders.count == 1 ? "" : "s")",
                        systemImage: "arrow.counterclockwise"
                    )
                }
                .accessibilityIdentifier("reset-custom-order")
            }

            // Live snapshot only — historical rosters carry no uniforms
            // (SupabaseDepthRepository.teamSeason returns uniforms: []).
            if !(displayedSnapshot?.uniforms.isEmpty ?? true) {
                Button {
                    showUniformPicker = true
                } label: {
                    Label("Choose Uniform", systemImage: "tshirt.fill")
                }
                .accessibilityIdentifier("choose-uniform")
            }

            // Web parity (FieldHeaderMenu's "Formations" row): opens the Formations sheet
            // for the active unit and shows the current pick inline. Omitted (like Choose
            // Uniform when there are no uniforms) whenever the active unit has no real
            // formation data — special teams, a unit the ingest judged insufficient, and
            // every historical season (whose formations array is always empty).
            if let formationsMeta {
                Button {
                    showFormations = true
                } label: {
                    // Same UIAction flattening as the Reset row above — the current pick
                    // has to be part of the title or it does not render at all.
                    Label("Formations: \(formationsMeta)", systemImage: "square.grid.2x2")
                }
                .accessibilityIdentifier("choose-formation")
            }

            Button("Seasons", systemImage: "clock.arrow.circlepath") {
                showHistory = true
            }
            .accessibilityIdentifier("history-destination")

            // Live snapshot only — historical
            // rosters have no equivalent share-card visual contract yet.
            if !historyViewModel.isHistorical, let snapshot = displayedSnapshot {
                DepthChartShareButton(snapshot: snapshot)
            }
        } label: {
            // Icon-only — a "•••" overflow glyph is self-explanatory; a trailing
            // The "More" label is redundant text.
            Image(systemName: "ellipsis")
                // `.frame(minWidth:minHeight:)` alone pads the *layout* box, not the
                // hit-testable one — a bare icon with no fill only registers taps on
                // its glyph, well under the 44pt minimum (the touch-target bug). This
                // is the same fix PlayerDot already carries for the field dots
                // (DepthChartFieldView's `.frame` + `.contentShape` pair) — apply it
                // here too so every tap inside the 44×44 box, not just the glyph
                // itself, opens the menu.
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                // 1C §2d: with the status row gone, this dot is what carries "this
                // chart is edited" on the field itself — sits inside the existing
                // 44×44 box, so no layout change and no new hit target.
                .overlay(alignment: .topTrailing) {
                    if showingCustomOrder && !confirmedOrders.isEmpty {
                        Circle()
                            .fill(teamAccentColor)
                            .frame(width: 9, height: 9)
                            .overlay { Circle().strokeBorder(DesignTokens.Colors.bg, lineWidth: 2) }
                            .offset(x: -6, y: 6)
                    }
                }
        }
        .accessibilityLabel(
            confirmedOrders.isEmpty || !showingCustomOrder
                ? "More" : "More, custom order active"
        )
        .accessibilityIdentifier("depth-chart-overflow")
        // First-run tutorial's overflow-menu coachmark target.
        .coachmarkAnchor(.overflowMenu)
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .roster:
            // On this page alone, so the other pages and what they present don't inherit it.
            Group {
                if historyViewModel.isHistorical {
                    historicalContent
                } else {
                    currentContent
                }
            }
            .refreshable { await refreshRoster() }
        case .stats:
            TeamStatsView(
                viewModel: statsViewModel, repository: repository,
                currentTeamStore: currentTeamStore, isPastTeam: isPushed
            )
        case .schedule:
            ScheduleView(
                viewModel: scheduleViewModel,
                currentTeamStore: currentTeamStore,
                isEmbedded: true,
                onSelectOpponent: { opponent in
                    onOpenCompare(viewModel.teamId, opponent.id)
                }
            )
        }
    }

    private func refreshRoster() async {
        if historyViewModel.isHistorical {
            await historyViewModel.retry()
        } else {
            await viewModel.load(forceRefresh: true)
            await loadOverrides()
        }
        await feedViewModel.load()
    }

    /// The active kit's jersey colors, or nil before a team resolves.
    private var activeJerseyColors: JerseyColors? {
        (fieldColors ?? displayedSnapshot?.team.colors)?.jersey
    }

    /// The page switcher's active segment is a team-colored *fill*, so it takes the jersey
    /// body and its label is a plain black/white pick against that same fill (see
    /// pageSwitcher) — always derived from the exact color behind it.
    private var teamFillColor: Color {
        activeJerseyColors.map { Color(hex: TeamSurfaces.fill($0)) } ?? DesignTokens.Colors.accent
    }

    /// The accent for everything drawn on the page ground: the outlined chips (a 12%-alpha
    /// wash is not a fill, so their label is effectively on the page), the unit-tab
    /// underline, and the formations sheet. TeamSurfaces.mark, not ring — a ring may borrow
    /// contrast from the fill it encloses, so it can return a hex that vanishes here.
    private var teamAccentColor: Color {
        activeJerseyColors.map { Color(hex: TeamSurfaces.mark($0)) } ?? DesignTokens.Colors.accent
    }

    private var historicalContent: some View {
        historicalContentStates.loadStateTransition(historyViewModel.state)
    }

    @ViewBuilder
    private var historicalContentStates: some View {
        switch historyViewModel.state {
        case .loading:
            VStack {
                ProgressView()
                Text("Loading historical roster…").foregroundStyle(chrome.systemSecondaryText)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("history-loading")
        case .loaded:
            if let snapshot = historyViewModel.snapshot {
                rosterContent(snapshot: snapshot, historical: true)
            } else {
                ContentUnavailableView("No Data", systemImage: "sportscourt")
            }
        case .empty:
            historyUnavailable(
                title: "No roster data",
                description: "This season doesn't have a historical roster yet."
            )
        case .failed(let error):
            historyUnavailable(
                title: "Couldn't load this season", description: error.recoveryDescription,
                retry: true
            )
        case .current:
            EmptyView()
        }
    }

    private var currentContent: some View {
        currentContentStates.loadStateTransition(viewModel.loadState)
    }

    @ViewBuilder
    private var currentContentStates: some View {
        if let snapshot = displayedSnapshot {
            rosterContent(snapshot: snapshot, historical: false)
        } else {
            switch viewModel.loadState {
            case .loading:
                VStack {
                    ProgressView()
                    Text("Loading depth chart…").foregroundStyle(chrome.systemSecondaryText)
                        .padding(.top, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let error):
                ContentUnavailableView {
                    Label("Couldn't load this team", systemImage: "wifi.slash")
                } description: {
                    Text(error.recoveryDescription)
                } actions: {
                    Button("Retry") {
                        Task {
                            await viewModel.load()
                            await presentRequestedEvent(requestedEventRoute)
                            if case .idle = feedViewModel.state {
                                await feedViewModel.load()
                            }
                        }
                    }
                    .depthStateButton()
                }
            case .loaded:
                // loaded with no snapshot shouldn't happen (a successful load always
                // sets one), but fail safe rather than showing a blank screen.
                ContentUnavailableView("No Data", systemImage: "sportscourt")
            }
        }
    }

    @ViewBuilder
    private func rosterContent(snapshot: TeamSnapshot, historical: Bool) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView {
                rosterStack(snapshot: snapshot, historical: historical)
            }
        } else {
            // The field fills the page height exactly (see rosterStack), so it can't sit in a
            // ScrollView that proposes unbounded height. Pinning the stack to the measured
            // height keeps that layout while giving `.refreshable` a scroll view to attach to;
            // `.always` bounce lets the pull start even though the content never overflows.
            GeometryReader { proxy in
                ScrollView {
                    rosterStack(snapshot: snapshot, historical: historical)
                        .frame(height: proxy.size.height)
                        // The bounce is there for pull-to-refresh only. Cancelling its
                        // upward half keeps the field from lifting off the tab bar.
                        .visualEffect { stack, geometry in
                            stack.offset(y: max(0, -geometry.frame(in: .scrollView).minY))
                        }
                }
                .scrollBounceBehavior(.always)
            }
        }
    }

    private func rosterStack(snapshot: TeamSnapshot, historical: Bool) -> some View {
        VStack(spacing: usesWristband ? 0 : 16) {
            if historical {
                // Web parity: rather than the roster's own bare "Back to
                // today" text button, use the same `SeasonPickerTrigger` Stats and
                // Schedule render — a glass capsule showing the picked season with a
                // "Back to current season" escape beside it, reachable without
                // reopening the Seasons sheet. The trigger opens the roster's own
                // HistorySeasonSheet (its current/past distinction), while the
                // escape returns to the live roster the same way the sheet's own
                // back-to-current does.
                SeasonPickerTrigger(
                    season: historyViewModel.selectedSeason.year,
                    identifier: "roster-history-season-trigger",
                    isHistorical: true,
                    onBackToCurrent: {
                        historyViewModel.selectImmediately(.current(historyViewModel.currentSeason))
                    }
                ) {
                    showHistory = true
                }
                .padding(.horizontal)
                .padding(.bottom, usesWristband ? DesignTokens.Spacing.sm : 0)
            }
            // Cache-first reads (CachingDepthRepository.teamSnapshot) already
            // kick off a background refresh on every visit, so a stale cache while
            // online resolves itself silently within moments — telling the user
            // "showing saved data, pull to refresh" in that case just describes an
            // implementation detail they can't act on. The banner only earns its
            // place when there's genuinely no network to refresh from.
            if !historical && viewModel.isStale && DepthEnvironment.networkMonitor.isOffline {
                StaleBanner()
            } else if !historical && viewModel.refreshFailed {
                // A pull-to-refresh failed over a snapshot already on screen: the snapshot
                // stays, and this says the refresh didn't land. The offline banner above
                // already covers the no-network case.
                RefreshFailedBanner().padding(.horizontal)
            }
            // Unit tabs (left) + overflow menu (right) in one row,
            // matching web's FieldHeaderMenu.tsx `justify-between` — previously
            // the overflow menu lived in the nav-bar toolbar, a different row
            // entirely, and the tabs stretched full-width with no trailing
            // element to justify against.
            HStack {
                DepthUnitTabBar(
                    selection: unit,
                    onChange: { unit = $0 },
                    activeColor: uniformLook.map { Color(hex: $0.underline) } ?? teamAccentColor,
                    look: uniformLook,
                    // The end zone and yard lines differ by unit and would slide across.
                    animatesContent: false
                )
                Spacer()
                if !usesWristband { overflowMenu }
            }
            .padding(.horizontal)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
            }

            if uniformLook != nil { trueScaleTip }
            DepthChartFieldView(
                snapshot: snapshot,
                unit: unit,
                colors: fieldColors,
                formation: activeFormation,
                nameMode: fieldNameMode,
                isEditing: editMode.isActive,
                showsAvailability: showsAvailability,
                highlight: !historyViewModel.isHistorical && !editMode.isActive
                    ? visibleChartEvent.flatMap(FieldHighlight.init) : nil,
                onClearHighlight: { withAnimation { chartEvent = nil } },
                ownPositions: ownPositions,
                creditInset: fieldRunsUnderTabBar && activeFormation != nil ? Self.creditHeight : 0
            ) { player in
                if editMode.isActive {
                    reorderPlayer = player
                } else {
                    movedUpKeyDismissed = movedUpKeyDismissed || !replacements.isEmpty
                    // The lit player's page tells the story behind the tag.
                    profileEvent =
                        visibleChartEvent?.playerId == player.id ? visibleChartEvent : nil
                    chartEvent = nil
                    selectedPlayer = player
                }
            }
            .overlay(alignment: .top) { movedUpKey }
            // The field is the screen's primary content, so it fills the
            // available height instead of capping at a fixed ~1.4:1 aspect and
            // leaving a large blank area beneath it. Width still comes
            // from the horizontal padding; only the vertical axis is sized here.
            //
            // `containerRelativeFrame(.vertical)` measured the ScrollView's full
            // viewport height and ignored the unit tabs / chips / attribution that
            // sit above the field — so on tall phones (iPhone 17) the field's
            // bottom rows (special teams, offense backfield) were pushed beneath
            // the tab bar. `frame(maxHeight: .infinity)` makes the field flex to
            // the *remaining* height inside the VStack, so it fills the space
            // between the chrome and the tab bar without ever extending under it.
            //
            // No horizontal padding: the field fills the full safe-area width so
            // it sits as close to the screen edges as possible (the roster chrome
            // above it keeps its own inset, so only the field goes edge-to-edge).
            .frame(maxHeight: .infinity)
            // The bottom-right corner is the emptiest grass in both units — the
            // offense's backfield edge, and the field behind the defense's line —
            // so the control never covers a player. Chrome styling, no label, no
            // accent fill — the chart stays the primary thing on screen.
            .overlay(alignment: .bottomTrailing) {
                if showsTrueScaleEntry {
                    TrueScaleEntryButton {
                        trueScaleTipDismissed = true
                        showTrueScale = true
                    }
                    .padding(6)
                    .padding(
                        .bottom,
                        usesWristband
                            ? wristbandTabInset + WristbandTab.height
                            : DepthChartFieldView.bottomControlInset(
                                unit: unit, isPainted: uniformLook != nil))
                }
            }
            .overlay(alignment: .bottom) {
                if fieldRunsUnderTabBar, let activeFormation {
                    FormationAttributionText(season: activeFormation.season, isOnField: true)
                        .frame(height: Self.creditHeight)
                        .padding(
                            .bottom,
                            DepthChartFieldView.bottomControlInset(unit: unit, isPainted: true)
                        )
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("field-attribution")
                }
            }

            if uniformLook == nil { trueScaleTip }

            if let activeFormation, !fieldRunsUnderTabBar {
                FormationAttributionText(season: activeFormation.season)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .padding(.horizontal)
                    .accessibilityIdentifier("field-attribution")
            }
        }
        .padding(.top, usesWristband ? 0 : nil)
        .padding(.bottom, fieldRunsUnderTabBar ? 0 : nil)
        // Pin the stack to the page's available height (the parent already
        // constrains it to the area above the tab bar) so the field's flexible
        // `frame(maxHeight: .infinity)` resolves to the *remaining* space after
        // the chrome above it. A ScrollView can't do this — it proposes an
        // infinite height on its scroll axis, which collapses a flexible child to
        // zero instead of filling on tall phones.
        .frame(maxHeight: .infinity)
    }

    /// The field runs edge to edge under the tab bar, so nothing sits between the two. Rows
    /// replace the field at accessibility text sizes.
    private var fieldRunsUnderTabBar: Bool {
        uniformLook != nil && !dynamicTypeSize.isAccessibilitySize
    }

    private static let creditHeight: CGFloat = 24

    @ViewBuilder private var trueScaleTip: some View {
        if showsTrueScaleEntry && !trueScaleTipDismissed {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text("Tip: tap the expand icon to walk the formation at true scale.")
                    .font(.caption2)
                    .foregroundStyle(chrome.look == nil ? chrome.faintText : chrome.artMutedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Got it") { trueScaleTipDismissed = true }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(chrome.artMutedText)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("true-scale-tip-dismiss")
            }
            .padding(.horizontal)
        }
    }

    private func historyUnavailable(title: String, description: String, retry: Bool = false)
        -> some View
    {
        ContentUnavailableView {
            Label(title, systemImage: "clock.arrow.circlepath")
        } description: {
            Text(description)
        } actions: {
            if retry {
                Button("Retry") { Task { await historyViewModel.retry() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("history-retry")
            }
            Button("Back to today") {
                historyViewModel.selectImmediately(.current(historyViewModel.currentSeason))
            }
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("history-back-to-today")
        }
    }

    /// The position's pool, seated from the depth chart rather than filtered by each
    /// player's canonical position — an athlete can hold seats at two positions,
    /// and filtering dropped him from every pool but his canonical one.
    private func players(for position: Position) -> [Player] {
        guard let snapshot = displayedSnapshot else { return [] }
        return getPlayers(
            in: roster(of: showsAvailability ? snapshot.listedSnapshot : snapshot), at: position)
    }

    private var showsAvailability: Bool {
        separatesCharts && !historyViewModel.isHistorical
            && DepthEnvironment.featureFlags.isEnabled(.fieldAvailability)
    }

    private var visibleChartEvent: TeamEvent? {
        guard let chartEvent, showsAvailability, chartEvent.type == "starter_availability",
            let snapshot = displayedSnapshot
        else { return chartEvent }
        let slots = snapshot.fieldSlots(
            unit: unit, formation: activeFormation, showsAvailability: true)
        return slots.contains {
            $0.player?.id == chartEvent.playerId && FeedLineup.matches(chartEvent, slot: $0)
        } ? chartEvent : nil
    }

    /// Across every unit, since a profile can be opened from a tab other than the player's.
    private var movedUpPlayers: Set<Player> {
        guard showsAvailability, let snapshot = displayedSnapshot, snapshot.listedRoster != nil
        else { return [] }
        let slots = [Unit.offense, .defense, .special].flatMap { side -> [RenderSlot] in
            let formation =
                side == unit
                ? activeFormation
                : selectedFormations[side]
                    ?? snapshot.formations.filter { $0.unit == side }.min { $0.rank < $1.rank }
            return snapshot.fieldSlots(
                unit: side, formation: side == .special ? nil : formation, showsAvailability: true)
        }
        return Set(slots.filter { $0.replaced != nil }.compactMap(\.player))
    }

    private var injuryRows: [InjuryReportRow] {
        guard showsAvailability, let snapshot = displayedSnapshot else { return [] }
        return injuryReport(
            DepthChartFieldView.resolvedSlots(
                snapshot: snapshot, unit: unit, formation: activeFormation, showsAvailability: true)
        )
    }

    private var replacements: [RenderSlot] {
        guard showsAvailability, let snapshot = displayedSnapshot, snapshot.listedRoster != nil
        else { return [] }
        return DepthChartFieldView.resolvedSlots(
            snapshot: snapshot, unit: unit, formation: activeFormation, showsAvailability: true
        ).filter { $0.replaced != nil }
    }

    /// Explains the field's arrow the first time one is on screen. Accessibility text sizes
    /// draw rows that say it in words, so they need no key.
    @ViewBuilder private var movedUpKey: some View {
        if showsAvailability && !movedUpKeyDismissed && !DepthEnvironment.onboarding.isWalkthrough
            && !dynamicTypeSize.isAccessibilitySize && !replacements.isEmpty
        {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                Text("↑ Moved up").font(WristbandStyle.font(.headline, .heavy))
                Text(
                    "The player listed here is out, so the next on the depth chart is shown. "
                        + "Not a confirmed starter."
                )
                .font(WristbandStyle.font(.subheadline, .medium))
                .fixedSize(horizontal: false, vertical: true)
                Button {
                    movedUpKeyDismissed = true
                } label: {
                    Text("Got it")
                        .font(WristbandStyle.font(.subheadline, .heavy))
                        .padding(.horizontal, DesignTokens.Spacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Color(hex: WristbandStyle.highlight),
                            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("moved-up-key-dismiss")
            }
            .foregroundStyle(Color(hex: WristbandStyle.ink))
            .padding(DesignTokens.Spacing.md)
            .frame(maxWidth: 270, alignment: .leading)
            .background(
                Color(hex: WristbandStyle.card),
                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
            )
            .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
            .padding(.top, 96)
        }
    }

    private var showsRosterRoles: Bool {
        DepthEnvironment.featureFlags.isEnabled(.rosterRoles)
    }

    /// One list per job the chart gives the player. With roster roles off, the single list at
    /// the position the profile opened at.
    private func profileJobs(for player: Player) -> [DepthJob] {
        guard showsRosterRoles, let snapshot = displayedSnapshot else {
            return [DepthJob(position: player.position, players: players(for: player.position))]
        }
        return depthJobs(
            for: player.id, in: roster(of: showsAvailability ? snapshot.listedSnapshot : snapshot))
    }

    /// Each loaded player's own position, by id, for the field views' nickel mark. Nil while
    /// roster roles are off, which keeps every slot's own label.
    private var ownPositions: [String: Position]? {
        guard showsRosterRoles else { return nil }
        return Dictionary(
            loadedPlayers.map { ($0.id, $0.position) }, uniquingKeysWith: { a, _ in a })
    }

    /// The roster as loaded, before a saved reorder rewrites the displayed players with
    /// the seats they were moved through. A player's own position is read from here.
    private var loadedPlayers: [Player] {
        let loaded = historyViewModel.isHistorical ? historyViewModel.snapshot : viewModel.snapshot
        return showsAvailability ? loaded?.listedSnapshot.players ?? [] : loaded?.players ?? []
    }

    /// A profile opens at the player's own position, whichever seat he was tapped in.
    private func profileListing(for player: Player) -> Player {
        let player =
            showsAvailability
            ? players(for: player.position).first(where: { $0.id == player.id }) ?? player
            : player
        guard showsRosterRoles else { return player }
        return ownListing(of: player, identities: loadedPlayers)
    }

    private func roster(of snapshot: TeamSnapshot) -> Roster {
        Roster(
            players: snapshot.players, specialTeams: snapshot.specialTeams,
            depthChart: snapshot.depthChart
        )
    }

    /// The position's default roster order, before any user override (web's
    /// `getPlayersByPosition` on the un-overridden roster). Reset restores to this.
    private func defaultPlayers(for position: Position) -> [Player] {
        guard let snapshot = viewModel.snapshot else { return [] }
        return getPlayers(
            in: roster(of: separatesCharts ? snapshot.listedSnapshot : snapshot), at: position)
    }

    private var separatesCharts: Bool {
        DepthEnvironment.featureFlags.isEnabled(.personalChart)
    }

    private var showingCustomOrder: Bool {
        !historyViewModel.isHistorical && (!separatesCharts || myChart)
    }

    private var editTitle: String {
        guard separatesCharts else { return "Edit Depth Chart" }
        return confirmedOrders.isEmpty ? "Create My Chart" : "Edit My Chart"
    }

    private func selectChart(mine: Bool) {
        myChart = mine
        chartEvent = nil
        if !mine { editMode.exitForContextChange() }
    }

    /// Opens a profile from the injury report, leaving no earlier event behind it.
    private func openListed(_ player: Player) {
        movedUpKeyDismissed = true
        profileEvent = nil
        chartEvent = nil
        selectedPlayer = player
    }

    private func toggleEditing() {
        if separatesCharts {
            myChart = true
            chartEvent = nil
        }
        editMode.toggle()
    }

    private var displayedSnapshot: TeamSnapshot? {
        if historyViewModel.isHistorical {
            return historyViewModel.snapshot
        }
        guard let snapshot = viewModel.snapshot, showingCustomOrder else {
            return viewModel.snapshot
        }
        return applyingDepthOverrides(
            to: separatesCharts ? snapshot.listedSnapshot : snapshot, orders: confirmedOrders)
    }

    private func loadOverrides() async {
        confirmedOrders = preferences.teamOverride(for: viewModel.teamId)
    }

    private func syncOverrides() async {
        guard let userId = sessionStore.user?.id else { return }
        await DepthEnvironment.overrideSync.sync(userId: userId)
        confirmedOrders = preferences.teamOverride(for: viewModel.teamId)
    }

    private var rosterPlayerIds: Set<String> { Set(viewModel.snapshot?.players.map(\.id) ?? []) }
    private var feedHasUnread: Bool { feedViewModel.hasUnread(now: Date()) }
    private func presentFeedSelection() {
        presentNotificationAfterDismissal()
        guard let event = pendingFeedSelection else { return }
        pendingFeedSelection = nil
        open(event)
    }
    private func feedLink(for player: Player) -> (() -> Void)? {
        guard let event = profileEvent, event.playerId == player.id,
            DepthEnvironment.isFeedTabEnabled
        else { return nil }
        return { openEventFeed(about: event) }
    }
    /// For an event with no screen of its own: the Feed tab on this team, or the sheet while
    /// there is no tab.
    private func openEventFeed(about event: TeamEvent? = nil) {
        guard DepthEnvironment.isFeedTabEnabled else {
            showFeed = true
            return
        }
        DepthEnvironment.feedTab.request(viewModel.teamId, about: event)
        DepthEnvironment.onboarding.activeTab = .feed
    }

    /// `onField` is for a reader who asked to see the player there, whatever the news is.
    private func open(_ event: TeamEvent, onField: Bool = false) {
        if separatesCharts { myChart = false }
        guard let snapshot = displayedSnapshot else { return }
        if historyViewModel.isHistorical {
            pendingLiveEvent = (event, onField)
            historyViewModel.selectImmediately(.current(historyViewModel.currentSeason))
            return
        }
        feedViewModel.markRead([event.id])
        editMode.exitForContextChange()
        let destination = TeamEventDestination.resolve(
            event, rosterPlayerIds: Set(snapshot.players.map(\.id)))
        let units: [Unit] =
            switch destination {
            case .depthChart(let unit, _): [unit]
            case .player, .feed: onField ? [.offense, .defense, .special] : []
            }
        if let playerId = event.playerId,
            let seat = FeedLineup.seat(
                of: playerId, in: units, snapshot: snapshot, preferring: selectedFormations,
                showsAvailability: showsAvailability, event: event)
        {
            selectedPlayer = nil
            unchartedPlayer = nil
            page = .roster
            if let formation = seat.formation { selectedFormations[seat.unit] = formation }
            unit = seat.unit
            chartEventUnit = seat.unit
            chartEvent = event
        } else if let player = snapshot.players.first(where: { $0.id == event.playerId }) {
            // The field draws starters only.
            profileEvent = event
            selectedPlayer = player
        } else if onField {
            // The reader tapped the field, so the team's field is what opens.
            selectedPlayer = nil
            unchartedPlayer = nil
            page = .roster
        } else {
            openEventFeed(about: event)
        }
    }
    private func presentNotificationAfterDismissal() {
        guard let route = pendingNotificationRoute else { return }
        pendingNotificationRoute = nil
        Task { await presentRequestedEvent(route) }
    }
    private func closeSheets() {
        pendingFeedSelection = nil
        showFeed = false
        showHistory = false
        showAccount = false
        showUniformPicker = false
        showFormations = false
        showTrueScale = false
        showingLineupReport = false
        setWristband(open: false)
        reorderPlayer = nil
    }
    private func presentRequestedEvent(_ route: TeamEventRoute?) async {
        guard let route, requestedEventRoute == route, viewModel.snapshot != nil
        else { return }
        if showFeed || showHistory || showAccount || showUniformPicker || showFormations
            || showTrueScale || showingLineupReport || showWristband || reorderPlayer != nil
        {
            pendingNotificationRoute = route
            closeSheets()
            return
        }
        switch route {
        case .feed: openEventFeed()
        case .known(let event): open(event)
        case .onField(let event): open(event, onField: true)
        case .event(let id):
            let event = await feedViewModel.event(id: id)
            guard !Task.isCancelled, requestedEventRoute == route else { return }
            if let event { open(event) } else { openEventFeed() }
        }
        requestedEventRoute = nil
    }

    // MARK: Wristband

    /// The uniform look keeps the page's destinations and the field's actions on the wristband.
    /// Accessibility text sizes keep the page switcher and the ••• menu, whose rows can grow.
    // Spelled out because Xcode 26.6 can't type-check the ternary over the actor-isolated
    // closure.
    private var searchTap: (() -> Void)? {
        guard !isPushed, let openGlobalSearch else { return nil }
        return { openGlobalSearch.open() }
    }

    private var backToField: (() -> Void)? {
        guard usesWristband, !isPushed, page != .roster else { return nil }
        return { show(.roster) }
    }

    private var usesWristband: Bool {
        uniformLook != nil && !dynamicTypeSize.isAccessibilitySize
    }

    /// Clear of the end zone's lettering and the credit on the field.
    private var wristbandTabInset: CGFloat {
        page == .roster
            ? DepthChartFieldView.bottomControlInset(unit: unit, isPainted: true)
                + Self.creditHeight + DesignTokens.Spacing.xs
            : DesignTokens.Spacing.sm
    }

    private var wristbandTab: some View {
        let isMine = separatesCharts && myChart && page == .roster && !historyViewModel.isHistorical
        return WristbandTab(detail: isMine ? "My Chart" : wristbandDetail, isHighlighted: isMine) {
            setWristband(open: true)
            DepthEnvironment.onboarding.didTap(.overflowMenu)
        }
        .coachmarkAnchor(.overflowMenu)
        .padding(.bottom, wristbandTabInset)
        .opacity(showWristband ? 0 : 1)
    }

    private var wristbandDetail: String {
        switch page {
        case .roster:
            activeFormation.map(WristbandCopy.formationTitle)
                ?? (unit == .special ? "Special teams" : "Field")
        case .schedule: "Schedule"
        case .stats: "Stats"
        }
    }

    private var wristbandContent: WristbandContent {
        let snapshot = displayedSnapshot
        let isHistorical = historyViewModel.isHistorical
        return WristbandContent(
            page: page,
            unit: unit,
            scheduleNote: isHistorical
                ? nil : wristbandSchedule.map { WristbandCopy.schedule($0, now: Date()) },
            recordNote: isHistorical ? nil : wristbandSchedule.map(WristbandCopy.record),
            formations: currentUnitFormations,
            activeFormation: activeFormation,
            uniforms: UniformPickerSheet.ordered(snapshot?.uniforms ?? []),
            uniformTeamName: snapshot.map { "\($0.team.city) \($0.team.name)" } ?? "",
            selectedUniformID: selectedUniformID,
            customPositions: isHistorical ? 0 : confirmedOrders.count,
            showsMyChart: separatesCharts ? myChart && !isHistorical : nil,
            injuries: injuryRows,
            isHistorical: isHistorical,
            shareSnapshot: isHistorical ? nil : snapshot,
            canReport: snapshot != nil
        )
    }

    /// The band slides itself, so the cover that holds it appears and leaves at once.
    private func setWristband(open: Bool) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { showWristband = open }
    }

    private func performWristbandAction() {
        let action = pendingWristbandAction
        pendingWristbandAction = nil
        if pendingNotificationRoute != nil {
            presentNotificationAfterDismissal()
            return
        }
        switch action {
        case .page(let page): show(page)
        case .formation(let formation): selectFormation(formation)
        case .editLineup: toggleEditing()
        case .pastSeasons: showHistory = true
        case .report: showingLineupReport = true
        case .player(let player): openListed(player)
        case nil: break
        }
    }

    private func show(_ page: TeamPage) {
        withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
            self.page = page
        }
    }

    private func commitUniform(_ id: String) {
        selectedUniformID = id
        preferences.setUniformSelection(id, for: viewModel.teamId)
    }

    private func presentRequestedPlayer(_ id: String?) {
        guard let id, let snapshot = displayedSnapshot else { return }
        profileEvent = nil
        if let player = snapshot.players.first(where: { $0.id == id }) {
            selectedPlayer = player
            requestedPlayerID = nil
            return
        }
        Task {
            let record = try? await repository.playerRecord(id: id)
            // A later pick supersedes this one. A pick on another team also reaches the
            // outgoing team's view, which must leave it for the incoming one.
            guard requestedPlayerID == id, record?.teamId == viewModel.teamId else { return }
            requestedPlayerID = nil
            unchartedPlayer = record
        }
    }

    private func unchartedProfile(_ record: PlayerRecord) -> some View {
        PlayerProfileView(
            player: record.player,
            team: displayedSnapshot?.team,
            kitColors: activeJerseyColors,
            repository: repository,
            standing: record.standing
        )
    }

    /// Select the uniform the user was viewing on its uniform page,
    /// so the depth chart shows the originating kit instead of whatever was
    /// last persisted for this team. Cleared after applying so it doesn't
    /// re-apply on subsequent renders (e.g. pull-to-refresh).
    private func presentRequestedUniform(_ id: String?) {
        guard let id else { return }
        selectedUniformID = id
        requestedUniformId = nil
    }

    /// The sheet delegates its state change here to keep the main SwiftUI body small
    /// enough for the compiler while preserving the field's formation-settle animation.
    private func selectFormation(_ formation: TeamFormation) {
        withAnimation(DesignTokens.Motion.formation.respectingReduceMotion(reduceMotion)) {
            selectedFormations[unit] = formation
        }
        showFormations = false
    }

    // No auth gate — reordering is local-first, matching web (which never
    // requires sign-in to enter edit mode; only cross-device sync needs an account).

    private func reorderPosition(_ position: Position, _ orderedIds: [String]) {
        // Returning to the default order clears the custom override.
        guard orderedIds != defaultPlayers(for: position).map(\.id) else {
            resetPosition(position)
            return
        }
        saveSyncedOrder(position, orderedIds)
        events.record(.overrideSaved)
    }

    private func resetPosition(_ position: Position) {
        saveSyncedOrder(position, [])
    }

    /// Record before returning so successive edits keep their order. Empty ids are a reset.
    private func saveSyncedOrder(_ position: Position, _ ids: [String]) {
        DepthEnvironment.overrideSync.record(
            teamId: viewModel.teamId, position: position, ids: ids, userId: sessionStore.user?.id)
        confirmedOrders = preferences.teamOverride(for: viewModel.teamId)
        Task { await syncOverrides() }
    }

    // Each overridden position gets its own dated reset.
    private func resetAllOverrides() {
        for position in Array(confirmedOrders.keys) {
            resetPosition(position)
        }
    }
}

// Only ever shown while genuinely offline (see the call site) — "pull to refresh" would be
// bad advice with no connection to refresh from, so the copy tells the user what will
// actually fix it instead.
private struct StaleBanner: View {
    @Environment(\.depthChrome) private var chrome

    var body: some View {
        Label(
            "You're offline — showing saved data. Reconnect to refresh.", systemImage: "wifi.slash"
        )
        .font(.footnote)
        .foregroundStyle(chrome.systemSecondaryText)
        .padding(.horizontal)
        .accessibilityIdentifier("stale-banner")
    }
}

private struct FormationAttributionText: View {
    @Environment(\.depthChrome) private var chrome
    let season: Int
    /// Set over the painted grass rather than under the field.
    var isOnField = false

    var body: some View {
        Text(
            season < 2023
                ? "Formation data © NFL Next Gen Stats via nflverse (CC-BY-SA 4.0)"
                : "Formation data © FTN Data (CC-BY-SA 4.0)"
        )
        .font(isOnField ? .caption2.weight(.medium) : .caption)
        .foregroundStyle(isOnField ? Color.white : chrome.faintText)
        .shadow(color: .black.opacity(isOnField ? 0.8 : 0), radius: 1, y: 1)
        .frame(maxWidth: .infinity)
    }
}

// Mirrors the retired web app's formations sheet — single-select list of the active unit's real
// formations, opened from the ••• menu's "Formations" row. Rows are grouped by personnel
// code (offense) or front name (defense), groups and rows ordered by share desc; the
// active pick carries a check. Selection writes into the per-unit
// `selectedFormations` dictionary in TeamDetailView (persists across tab switches,
// cleared on app launch).
private struct FormationsSheetView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let unit: Unit
    let formations: [TeamFormation]
    let activeFormation: TeamFormation?
    let accent: Color
    @Environment(\.depthChrome) private var chrome
    let onSelect: (TeamFormation) -> Void
    let onClose: () -> Void

    /// Offense reads "Shotgun 11", defense "Nickel (4-2-5)" — mirrors web's rowTitle.
    private func title(_ f: TeamFormation) -> String {
        unit == .offense
            ? "\(alignmentLabel(f.chartedAlignment)) \(f.personnel)"
            : "\(f.alignment) (\(f.personnel))"
    }

    /// Groups by the dimension the alignment label doesn't already carry (offense: the
    /// RB/TE code, defense: the front name); groups and rows ordered by share desc —
    /// mirrors web's groupedRows.
    private var grouped: [(header: String, rows: [TeamFormation])] {
        var order: [String] = []
        var byKey: [String: [TeamFormation]] = [:]
        for f in formations.sorted(by: { $0.pct > $1.pct }) {
            let key = unit == .offense ? "\(f.personnel) personnel" : f.alignment
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(f)
        }
        return order.map { (header: $0, rows: byKey[$0] ?? []) }
    }

    // A real List, matching UniformPickerSheet/HistorySeasonSheet — the two
    // other picker sheets opened from the same ••• menu — instead of a ScrollView +
    // hand-rolled card-highlight row. Section headers give header/row alignment for
    // free (both siblings rely on the same default List section inset).
    var body: some View {
        DepthSheet(title: "Formations", sizing: .medium, closeAction: onClose) {
            List {
                ForEach(grouped, id: \.header) { group in
                    Section {
                        ForEach(group.rows, id: \.self) { f in
                            row(f)
                                .listRowBackground(chrome.listRow)
                        }
                    } header: {
                        Text(group.header.uppercased())
                            .textCase(nil)
                    }
                }

                // This is the final List row, not viewport chrome: the notice appears
                // underneath every formation and scrolls naturally with the sheet.
                if let season = formations.first?.season {
                    FormationAttributionText(season: season)
                        .padding(.vertical, DesignTokens.Spacing.sm)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .accessibilityIdentifier("formations-attribution")
                }
            }
            .scrollIndicators(.hidden)
            .depthListGround()
        }
    }

    private func row(_ f: TeamFormation) -> some View {
        let accent = chrome.mark(classic: accent)
        let isActive = f == activeFormation
        return Button {
            onSelect(f)
        } label: {
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
                : AnyLayout(HStackLayout())
            layout {
                Text(title(f))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isActive ? accent : DesignTokens.Colors.textPrimary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                VStack(alignment: .trailing, spacing: 0) {
                    // Two lines, not a bare "22%" — without a personnel/utilization
                    // breakdown the number alone doesn't say what it's a share OF.
                    Text(f.pct == 0 ? "<1%" : "\(f.pct)%")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text("of plays")
                        .font(.caption2)
                        .foregroundStyle(chrome.faintText)
                }
                if isActive {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(accent)
                }
            }
            // Without this, the trailing Spacer between the formation name
            // and the pct/checkmark trailing content doesn't register taps.
            .contentShape(Rectangle())
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("formation-row")
        .accessibilityLabel(title(f))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

// The team-detail screen owns one temporary edit session. Keeping the state in
// a small value type makes the entry/exit contract testable without widening it into an
// app-level store; saved player orders continue to live in UserPreferences.
/// 1C (`edit-status-redesign-spec.md` §3): the edit-mode bar that takes over the tab bar
/// for an edit session — the iOS convention for a modal editing state — so the field, the
/// attribution, and the layout above it never move for it, the way the old status row did.
/// `Done` is the same exit action the old editing chip was. Drawn by RootTabView over the
/// tab bar; TeamDetailView publishes it through `CurrentTeamStore.editBar`.
struct DepthChartEditBar: View {
    /// The current kit's colors, from `CurrentTeamStore` — the same colors TeamDetailView
    /// refines there, so the accent matches the field and page switcher.
    let colors: JerseyColors?
    let isMotionReduced: Bool
    /// Puts every custom position back; nil when there is none, or where the ••• menu has it.
    var onReset: (() -> Void)?
    let onDone: () -> Void
    @Environment(\.depthChrome) private var chrome

    private var accentColor: Color {
        if chrome.look != nil { return chrome.fill }
        return colors.map { Color(hex: TeamSurfaces.mark($0)) } ?? DesignTokens.Colors.accent
    }

    /// The Done label on the accent fill — same derivation as the page switcher's
    /// `activeTextColor`, just against the accent instead of the switcher's fill.
    private var doneTextColor: Color {
        if chrome.look != nil { return chrome.onFill }
        return colors.map { Color(hex: readableTextOn(TeamSurfaces.mark($0))) }
            ?? DesignTokens.Colors.onAccent
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(accentColor)
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                Text("Editing depth chart")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text("Tap a player to reorder their position")
                    .font(.caption)
                    .foregroundStyle(chrome.mutedText)
            }
            Spacer()
            if let onReset {
                Button(action: onReset) {
                    Text("Reset")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Reset custom order")
                .accessibilityIdentifier("reset-custom-order")
            }
            Button(action: onDone) {
                Text("Done")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(doneTextColor)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(accentColor))
            }
            .accessibilityIdentifier("depth-chart-editing-active")
            .accessibilityLabel("Done editing depth chart")
            .accessibilityValue(isMotionReduced ? "Motion reduced" : "Player dots moving")
            .accessibilityHint("Exits edit mode without discarding saved changes")
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .fill(chrome.card)
                .overlay {
                    RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                        .strokeBorder(accentColor.opacity(0.4), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.5), radius: 16, x: 0, y: -8)
        )
        .padding(.horizontal)
    }
}

/// The pages of one team. The raw value is part of each page control's identifier.
enum TeamPage: String, CaseIterable {
    case roster
    case schedule
    case stats

    var label: String { rawValue.uppercased() }
}

struct DepthChartEditMode: Equatable {
    private(set) var isActive = false

    mutating func toggle() {
        isActive.toggle()
    }

    mutating func exitForContextChange() {
        isActive = false
    }
}

struct PlayerDotWiggleMotion: Equatable {
    let angle: Double
    let delay: Double
    let duration: Double
}

// A deterministic stagger keeps the dots from moving as one rigid formation.
// Reduce Motion removes the effect entirely while leaving edit state and controls intact.
enum PlayerDotWigglePolicy {
    static func motion(
        isEditing: Bool,
        reduceMotion: Bool,
        index: Int
    ) -> PlayerDotWiggleMotion? {
        guard isEditing, !reduceMotion else { return nil }
        return PlayerDotWiggleMotion(
            angle: index.isMultiple(of: 2) ? 1.35 : -1.35,
            delay: Double(index % 4) * 0.035,
            duration: 0.23
        )
    }
}

/// The field's corner entry into true scale: a 36pt chrome icon button on a faint scrim so
/// it stays legible on grass without becoming the first thing you notice. The 44pt hit
/// area is shaped on the label after its frame.
private struct TrueScaleEntryButton: View {
    @Environment(\.depthChrome) private var chrome
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(chrome.mutedText)
                .frame(width: 36, height: 36)
                .background(Circle().fill(DesignTokens.Colors.surfaceChip))
                .overlay(
                    Circle().strokeBorder(chrome.mark.opacity(0.4), lineWidth: 1)
                )
                .background(Circle().fill(Color.black.opacity(0.45)))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("View at true scale")
        .accessibilityIdentifier("true-scale-open")
    }
}
