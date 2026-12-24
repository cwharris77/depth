import SwiftUI

/// The Feed root tab: what changed around the league, with the reader's team standing out.
struct FeedTab: View {
    private enum TeamPick: Identifiable {
        case favorite, scope
        var id: Self { self }
    }

    @Environment(\.openGlobalSearch) private var openGlobalSearch
    @Environment(\.teamLook) private var currentLook
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let model: FeedTabModel
    let repository: CachingDepthRepository
    /// Shows a lineup change on the Field tab.
    let onOpenOnField: (TeamEvent) -> Void

    @State private var path: [FeedPlayerRoute] = []
    @State private var teamPick: TeamPick?
    @State private var showAccount = false
    /// The row whose team's roster is being read to find out where it leads.
    @State private var openingId: String?

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                // Above the list rather than in it, so it stays while the list scrolls. A phone
                // on its side has no height to spare for that.
                if !isShort {
                    FeedField(
                        model: model, followsList: playsOnField, onOpenOnField: onOpenOnField)
                }
                FeedTopicBar(model: model)
                FeedPage(
                    model: model, openingId: openingId, hasField: isShort,
                    playsOnField: playsOnField, onSelect: open, onOpenOnField: onOpenOnField,
                    onPickFavorite: { teamPick = .favorite }
                )
                .id(ObjectIdentifier(model.list))
            }
            .navigationTitle("Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .depthGround(textured: true)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    FeedScopeMenu(model: model) { teamPick = .scope }
                }
                depthTopNavToolbar(
                    teamPill: { EmptyView() }, onSearchTap: openGlobalSearch?.open
                ) { showAccount = true }
            }
            .navigationDestination(for: FeedPlayerRoute.self) { route in
                if let roster = model.rosters[route.event.teamId],
                    let player = roster.players.first(where: { $0.id == route.playerId })
                {
                    PlayerProfileView(
                        player: player, team: roster.team, repository: repository,
                        event: route.event)
                }
            }
        }
        .environment(\.teamLook, model.look ?? currentLook)
        .tint(tint)
        .onChange(of: ObjectIdentifier(model.list)) { _, _ in openingId = nil }
        .onChange(of: model.requestCount) { _, _ in
            path = []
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
                settingsStore: DepthEnvironment.userSettingsStore)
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
            .modifier(UITestingDynamicTypeOverride())
        }
    }

    private var isShort: Bool { verticalSizeClass == .compact }

    /// Whether the field is in view to play a story, and the reader can see it.
    private var playsOnField: Bool {
        !isShort && !dynamicTypeSize.isAccessibilitySize && !voiceOver
    }

    private var selectedTeamId: String {
        if case .team(let id) = model.scope { id } else { "" }
    }

    /// The root tint follows the Field tab's team, which can differ from the reader's own.
    private var tint: Color? {
        guard let colors = model.favorite?.colors.jersey else { return nil }
        let mark = TeamSurfaces.mark(colors)
        return Color(hex: model.look?.headerGlyph(mark) ?? mark)
    }

    private func closeCovers() {
        showAccount = false
        teamPick = nil
        openingId = nil
    }

    private func open(_ event: TeamEvent) {
        openingId = nil
        switch model.destination(of: event) {
        case .depthChart:
            if playsOnField, event.isLineupChange {
                model.play(event)
            } else {
                onOpenOnField(event)
            }
        case .player(let id): path = [FeedPlayerRoute(playerId: id, event: event)]
        case .feed: break
        case nil:
            openingId = event.id
            Task {
                await model.loadRoster(event.teamId)
                // The reader tapped something else, changed the filter or left meanwhile.
                guard openingId == event.id else { return }
                openingId = nil
                if case .player(let id) = model.destination(of: event) {
                    path = [FeedPlayerRoute(playerId: id, event: event)]
                } else {
                    // He is off the roster, or it couldn't be read: the rest of his team's news.
                    model.showTeam(of: event)
                }
            }
        }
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
