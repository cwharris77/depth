import SwiftUI

/// The Feed root tab: what changed around the league, with the reader's team standing out.
struct FeedTab: View {
    private enum TeamPick: Identifiable {
        case favorite, scope
        var id: Self { self }
    }

    @Environment(\.openGlobalSearch) private var openGlobalSearch
    @Environment(\.teamLook) private var currentLook
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let model: FeedTabModel
    let repository: CachingDepthRepository
    /// Shows a lineup change on the Field tab.
    let onOpenOnField: (TeamEvent) -> Void

    @State private var path = NavigationPath()
    /// The player pages on the path, which is what tints the tab bar.
    @State private var openedPlayer: FeedPlayerRoute?
    @State private var teamPick: TeamPick?
    @State private var showAccount = false
    /// The row whose team's roster is being read to find out where it leads.
    @State private var openingId: String?
    /// The latest tap's reads. A newer tap cancels them, even one on the same row.
    @State private var openTask: Task<Void, Never>?
    /// The teams have been loading long enough to suggest the connection is the problem.
    @State private var isLoadingSlow = false

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                // Above the list rather than in it, so it stays while the list scrolls. A phone
                // on its side has no height to spare for that.
                if !isShort {
                    FeedField(model: model, followsList: playsOnField, onOpenPage: openPage)
                }
                FeedTopicBar(model: model)
                if isWaitingForHome {
                    unresolvedHome
                } else {
                    FeedPage(
                        model: model, openingId: openingId, hasField: isShort,
                        playsOnField: playsOnField, onSelect: open, onOpenPage: openPage,
                        onReadStory: { path.append($0) }, onOpenOnField: onOpenOnField,
                        onPickFavorite: { teamPick = .favorite },
                        onChangeTeams: { showAccount = true }
                    )
                    .id(ObjectIdentifier(model.list))
                }
            }
            .rootTitle("Feed", isHidden: model.home != nil)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .depthGround(textured: true)
            .toolbar {
                if model.home == nil, !isWaitingForHome {
                    ToolbarItem(placement: .principal) {
                        FeedScopeMenu(model: model) { teamPick = .scope }
                    }
                }
                depthTopNavToolbar(
                    teamPill: { EmptyView() }, onSearchTap: openGlobalSearch?.open
                ) { showAccount = true }
            }
            .navigationDestination(for: PostgameStory.self) { story in
                PostgameStoryView(story: story, teams: model.teams)
            }
            .navigationDestination(for: FeedPlayerRoute.self) { route in
                if let page = model.page(for: route.playerId, event: route.event) {
                    PlayerProfileView(
                        player: page.player, team: page.team, repository: repository,
                        event: route.event, standing: page.standing
                    )
                    .environment(
                        \.teamLook, page.team.flatMap { model.look(of: $0.id) } ?? model.look)
                }
            }
        }
        .environment(\.teamLook, model.look ?? currentLook)
        .tint(tint)
        .onChange(of: path) { _, path in
            if path.isEmpty { openedPlayer = nil }
        }
        .onChange(of: openedPlayer) { _, route in
            model.openedTeamId = route.flatMap {
                model.page(for: $0.playerId, event: $0.event)?.team?.id
            }
        }
        .onChange(of: ObjectIdentifier(model.list)) { _, _ in openingId = nil }
        .onChange(of: model.requestCount) { _, _ in
            path = NavigationPath()
            closeCovers()
        }
        .onChange(of: DepthEnvironment.onboarding.activeTab) { _, tab in
            if tab != .feed { closeCovers() }
        }
        .sheet(isPresented: $showAccount) {
            SettingsView(
                sessionStore: DepthEnvironment.authSessionStore,
                authService: DepthEnvironment.authService,
                events: DepthEnvironment.appEvents,
                onboarding: DepthEnvironment.onboarding,
                settingsStore: DepthEnvironment.userSettingsStore
            )
            .neutralChrome()
        }
        .sheet(item: $teamPick) { pick in
            TeamListPickerSheet(
                repository: repository, title: pick == .favorite ? "Your team" : "Teams",
                selectedTeamId: selectedTeamId
            ) { teamId in
                switch pick {
                case .favorite: DepthEnvironment.userSettingsStore.selectTeam(teamId)
                case .scope: model.show(.team(teamId))
                }
            }
            .neutralChrome()
            .modifier(UITestingDynamicTypeOverride())
        }
    }

    private var isWaitingForHome: Bool {
        guard !model.isAway, let home = DepthEnvironment.feedHome else { return false }
        return DepthEnvironment.isFeedHomeUnresolved || model.home != home
    }

    private var unresolvedHome: some View {
        let settings = DepthEnvironment.userSettingsStore
        // A ZStack, not a Group, so the triggers below belong to one view across both states.
        return ZStack {
            if !DepthEnvironment.isFeedHomeUnresolved || (settings.isLoading && !isLoadingSlow) {
                ProgressView().accessibilityLabel("Loading your teams")
                    .task {
                        try? await Task.sleep(for: .seconds(10))
                        if !Task.isCancelled { isLoadingSlow = true }
                    }
            } else {
                VStack(spacing: DesignTokens.Spacing.md) {
                    if isDisconnected {
                        Text("Disconnected").font(.headline)
                        Text("Reconnect to the internet to load your teams.")
                            .multilineTextAlignment(.center)
                    } else {
                        Text("Couldn’t load your teams").font(.headline)
                    }
                    Button("Try again") { retryHome() }
                        .depthStateButton()
                }
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: DepthEnvironment.networkMonitor.isOffline) { _, isOffline in
            if !isOffline { retryHome() }
        }
        .onChange(of: DepthEnvironment.authSessionStore.isAwaitingRefresh) { _, isAwaiting in
            if !isAwaiting { retryHome() }
        }
        // The connection can have come back before this page was first opened.
        .onAppear {
            if DepthEnvironment.isFeedHomeUnresolved, !settings.isLoading { retryHome() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { retryHome() }
        }
    }

    private var isDisconnected: Bool {
        isLoadingSlow || DepthEnvironment.networkMonitor.isOffline
            || DepthEnvironment.authSessionStore.isAwaitingRefresh
    }

    private func retryHome() {
        isLoadingSlow = false
        Task { await DepthEnvironment.userSettingsStore.retry() }
    }

    private var isShort: Bool { verticalSizeClass == .compact }

    /// Whether the field is in view to play a story, and the reader can see it.
    private var playsOnField: Bool {
        !isShort && !dynamicTypeSize.isAccessibilitySize && !voiceOver
    }

    private var selectedTeamId: String {
        if case .team(let id) = model.scope { id } else { "" }
    }

    /// The root tint follows the Field tab's team.
    private var tint: Color? { model.look.map { Color(hex: $0.brightMark) } }

    private func closeCovers() {
        showAccount = false
        teamPick = nil
        openingId = nil
    }

    /// A row plays on the field. One with nothing to play, or with no field in view, opens.
    private func open(_ event: TeamEvent) {
        openTask?.cancel()
        openingId = nil
        guard playsOnField else {
            if case .depthChart = model.destination(of: event) {
                onOpenOnField(event)
            } else {
                openPage(event)
            }
            return
        }
        let canPlay = model.canPlay(event)
        if canPlay == true {
            model.pick(event)
            return
        }
        // Only a lineup change can be newer than a roster already read.
        if canPlay == false, !event.isLineupChange {
            openPage(event)
            return
        }
        openingId = event.id
        openTask = Task {
            await model.loadFieldRoster(event.teamId)
            // The reader tapped something else, changed the filter or left meanwhile.
            guard !Task.isCancelled, openingId == event.id else { return }
            if model.canPlay(event) == true {
                openingId = nil
                model.pick(event)
            } else {
                openPage(event)
            }
        }
    }

    private func openPage(_ event: TeamEvent) {
        openTask?.cancel()
        openingId = event.id
        openTask = Task {
            let playerId = await model.pagePlayerId(for: event)
            guard !Task.isCancelled, openingId == event.id else { return }
            openingId = nil
            if let playerId {
                show(FeedPlayerRoute(playerId: playerId, event: event.about(playerId)))
            } else if case .depthChart = model.destination(of: event) {
                // A failed read leaves the reader here to tap again.
                if !model.pageReadFailed(event) { onOpenOnField(event) }
            } else {
                // Nobody by that id is stored, or the read failed: the rest of the team's news.
                model.showTeam(of: event)
            }
        }
    }

    private func show(_ route: FeedPlayerRoute) {
        path = NavigationPath([route])
        openedPlayer = route
    }
}

struct FeedPlayerRoute: Hashable {
    let playerId: String
    let event: TeamEvent

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.playerId == rhs.playerId && lhs.event.id == rhs.event.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(playerId)
        hasher.combine(event.id)
    }
}
