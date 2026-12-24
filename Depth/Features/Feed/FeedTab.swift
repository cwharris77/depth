import SwiftUI

/// The Feed root tab: what changed on the reader's team since they last looked.
struct FeedTab: View {
    @Environment(\.openGlobalSearch) private var openGlobalSearch
    @Environment(\.teamLook) private var currentLook
    let model: FeedTabModel
    let repository: CachingDepthRepository
    /// Shows a lineup change on the Field tab.
    let onOpenOnField: (TeamEvent) -> Void

    @State private var path: [FeedPlayerRoute] = []
    @State private var isPickingTeam = false
    @State private var showAccount = false

    var body: some View {
        NavigationStack(path: $path) {
            content
                // Beside "‹ SEA" the title would read as "SEA Feed".
                .navigationTitle(backToFavorite == nil ? "Feed" : "")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                .depthGround(textured: true)
                .toolbar {
                    depthTopNavToolbar(
                        teamPill: { if model.shown != nil { teamChip } },
                        onSearchTap: openGlobalSearch?.open,
                        onBackToField: backToFavorite,
                        backTitle: model.favorite?.team?.abbrev ?? "Your team"
                    ) { showAccount = true }
                }
                .navigationDestination(for: FeedPlayerRoute.self) { route in
                    if let player = model.shown?.snapshot?.players.first(where: {
                        $0.id == route.playerId
                    }) {
                        PlayerProfileView(
                            player: player, team: model.shown?.team, repository: repository,
                            event: model.shown?.events.first { $0.id == route.eventId })
                    }
                }
        }
        .environment(\.teamLook, model.look ?? currentLook)
        .tint(tint)
        .onChange(of: model.shown?.teamId) { _, _ in path = [] }
        .onChange(of: model.requestCount) { _, _ in
            path = []
            showAccount = false
            isPickingTeam = false
        }
        .onChange(of: DepthEnvironment.onboarding.activeTab) { _, tab in
            guard tab != .feed else { return }
            showAccount = false
            isPickingTeam = false
        }
        .sheet(isPresented: $showAccount) {
            SettingsView(
                sessionStore: DepthEnvironment.authSessionStore,
                authService: DepthEnvironment.authService,
                events: DepthEnvironment.appEvents,
                onboarding: DepthEnvironment.onboarding,
                settingsStore: DepthEnvironment.userSettingsStore)
        }
        .sheet(isPresented: $isPickingTeam) {
            TeamListPickerSheet(
                repository: repository, title: model.shown == nil ? "Your team" : "Teams",
                selectedTeamId: model.shown?.teamId ?? ""
            ) { teamId in
                if model.shown == nil {
                    DepthEnvironment.userSettingsStore.selectTeam(teamId)
                } else {
                    model.show(teamId)
                }
            }
            .modifier(UITestingDynamicTypeOverride())
        }
    }

    /// The root tint follows the Field tab's team, which can differ from the one shown here.
    private var tint: Color? {
        guard let colors = model.shown?.team?.colors.jersey else { return nil }
        let mark = TeamSurfaces.mark(colors)
        return Color(hex: model.look?.headerGlyph(mark) ?? mark)
    }

    /// Nil unless another team is showing over a favorite.
    private var backToFavorite: (() -> Void)? {
        guard model.peeked != nil, model.favorite != nil else { return nil }
        return { model.returnToFavorite() }
    }

    @ViewBuilder private var content: some View {
        if let feed = model.shown {
            FeedPage(feed: feed, request: model.requestCount, onSelect: { open($0, in: feed) })
                .id("\(feed.teamId)-\(feed.isFavorite)")
        } else {
            VStack(spacing: DesignTokens.Spacing.md) {
                Text("Which team is yours?").font(.title2.weight(.bold))
                Text("Their starter changes, injuries and trades show up here.")
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Pick your team") { isPickingTeam = true }
                    .depthStateButton()
                    .accessibilityIdentifier("feed-pick-team")
            }
            .padding(DesignTokens.Spacing.screenMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var teamChip: some View {
        Button {
            isPickingTeam = true
        } label: {
            HStack(spacing: DesignTokens.Spacing.xs) {
                Text(model.shown?.team?.abbrev ?? "Team")
                    .font(.headline.weight(.bold).width(.condensed))
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
            .frame(minHeight: 34)
            .background(.white.opacity(0.14), in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(model.shown?.team?.name ?? "Team"), look at another team")
        .accessibilityIdentifier("feed-team-picker")
    }

    private func open(_ event: TeamEvent, in feed: TeamFeed) {
        switch feed.destination(of: event) {
        case .depthChart: onOpenOnField(event)
        case .player(let id): path = [FeedPlayerRoute(playerId: id, eventId: event.id)]
        case .feed: break
        }
    }
}

struct FeedPlayerRoute: Hashable {
    let playerId: String
    let eventId: String
}

extension TeamFeed {
    func destination(of event: TeamEvent) -> TeamEventDestination {
        TeamEventDestination.resolve(
            event, rosterPlayerIds: Set(snapshot?.players.map(\.id) ?? []))
    }
}
