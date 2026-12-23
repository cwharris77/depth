import SwiftUI

/// What was picked in global search. The root view routes it once the sheet has closed.
enum GlobalSearchSelection: Codable, Hashable {
    case team(id: String)
    case player(id: String, teamId: String)
    case uniform(id: String)
}

/// Opens global search. Every instance compares equal, because they all open the same sheet
/// and a bare closure in the environment would invalidate its readers on every update.
struct GlobalSearchAction: Equatable {
    let open: @MainActor () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool { true }
}

extension EnvironmentValues {
    /// Nil where the app has no global search, which hides its icon.
    @Entry var openGlobalSearch: GlobalSearchAction?
}

/// Search over teams, uniforms and players, with recent picks before anything is typed.
struct GlobalSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.depthChrome) private var chrome
    @State private var viewModel: GlobalSearchViewModel
    @State private var season: PastTeamRoute?
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = TeamBadge.baseSize

    private let onSelect: (GlobalSearchSelection) -> Void

    init(
        repository: CachingDepthRepository,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        preferences: UserPreferences = UserPreferences(),
        onSelect: @escaping (GlobalSearchSelection) -> Void
    ) {
        _viewModel = State(
            initialValue: GlobalSearchViewModel(
                repository: repository, events: events, preferences: preferences))
        self.onSelect = onSelect
    }

    var body: some View {
        DepthSheet(showClose: false) {
            NavigationStack {
                VStack(spacing: 0) {
                    searchBar
                    ScrollView {
                        content
                            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                            .padding(.bottom, DesignTokens.Spacing.lg)
                    }
                    .scrollDismissesKeyboard(.immediately)
                }
                .background(chrome.ground)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $season) { PastTeamPageView(route: $0) }
            }
            .modifier(UITestingDynamicTypeOverride())
        }
        .accessibilityIdentifier("global-search-sheet")
        .task { await viewModel.load() }
        .task(id: viewModel.query) { await viewModel.search() }
    }

    private var searchBar: some View {
        HStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            DepthSearchField(
                text: $viewModel.query,
                placeholder: "Players, teams, uniforms",
                identifier: "global-search-field",
                focusesOnAppear: true,
                isUnderlined: true
            )
            CloseButton(
                action: { dismiss() }, placement: .overlay, identifier: "global-search-close")
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.top, DesignTokens.Spacing.md)
        .padding(.bottom, DesignTokens.Spacing.sm)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.teamList.loadState {
        case .loading:
            ProgressView("Loading teams…")
                .padding(.top, DesignTokens.Spacing.xl)
        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load teams", systemImage: "wifi.slash")
            } description: {
                Text(error.recoveryDescription)
            } actions: {
                Button("Retry") { Task { await viewModel.load() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("global-search-retry")
            }
        case .loaded:
            if viewModel.trimmedQuery.isEmpty {
                recents
            } else if viewModel.hasNoMatches {
                note("No matches. Try a team, player, uniform or year.")
            } else {
                results
            }
        }
    }

    @ViewBuilder
    private var recents: some View {
        if viewModel.recents.isEmpty {
            note("Find a player, team or uniform.")
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                header("Recent")
                ForEach(viewModel.recents) { recent in
                    plainRow(
                        recent.title, detail: recent.detail,
                        identifier: "search-recent-\(recent.title)",
                        action: {
                            Task { pick(await viewModel.current(recent)) }
                        }
                    ) {
                        icon(for: recent)
                    }
                }
            }
        }
    }

    private var results: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if !viewModel.teams.isEmpty {
                header(viewModel.teams.count == 1 ? "Team" : "Teams")
                ForEach(viewModel.teams, id: \.id) { team in
                    row(
                        RecentSearch(
                            selection: .team(id: team.id), title: "\(team.city) \(team.name)",
                            detail: "Depth chart", teamId: team.id),
                        identifier: "search-team-\(team.id)")
                }
            }
            if !viewModel.seasons.isEmpty {
                header("Season")
                ForEach(viewModel.seasons) { found in
                    plainRow(
                        "\(found.year) \(found.team.city) \(found.team.name)",
                        detail: "That season's depth chart",
                        identifier: "search-season-\(found.id)",
                        action: {
                            season = PastTeamRoute(teamId: found.team.id, season: found.year)
                        }
                    ) {
                        TeamBadge(team: found.team)
                    }
                }
            }
            if !viewModel.uniforms.isEmpty {
                uniformsHeader
                ForEach(viewModel.uniforms) { kit in
                    row(
                        RecentSearch(
                            selection: .uniform(id: kit.id),
                            title: "\(kit.teamShortName) \(kit.presentation.title)",
                            detail: kit.presentation.dates),
                        identifier: "search-uniform-\(kit.id)")
                }
            }
            if !viewModel.players.isEmpty {
                header("Players")
                ForEach(viewModel.players) { player in
                    row(
                        RecentSearch(
                            selection: .player(id: player.id, teamId: player.teamId),
                            title: player.name, detail: player.detail,
                            photoUrl: player.photoUrl, teamId: player.teamId,
                            number: player.number),
                        identifier: "player-hit-\(player.id)")
                }
            }
        }
    }

    private var uniformsHeader: some View {
        HStack {
            header(viewModel.year.map { "Uniforms worn in \(String($0))" } ?? "Uniforms")
            Spacer()
            if viewModel.hasMoreUniforms {
                Button("See all") { viewModel.showsAllUniforms = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(chrome.mark)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("See all uniforms")
                    .accessibilityIdentifier("search-uniforms-see-all")
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(chrome.mutedText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, DesignTokens.Spacing.md)
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(chrome.mutedText)
            .padding(.top, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private func pick(_ recent: RecentSearch) {
        viewModel.record(recent)
        onSelect(recent.selection)
        dismiss()
    }

    /// A result that leaves search, and is remembered as a recent pick.
    private func row(_ recent: RecentSearch, identifier: String) -> some View {
        plainRow(
            recent.title, detail: recent.detail, identifier: identifier,
            action: { pick(recent) }
        ) {
            icon(for: recent)
        }
    }

    @ViewBuilder
    private func icon(for recent: RecentSearch) -> some View {
        switch recent.selection {
        case .team(let id):
            if let team = viewModel.team(id: id) {
                TeamBadge(team: team)
            }
        case .player:
            if let team = recent.teamId.flatMap(viewModel.team(id:)) {
                PlayerAvatar(
                    team: team, photoUrl: recent.photoUrl, number: recent.number ?? 0)
            }
        case .uniform(let id):
            UniformThumb(url: UniformArt.jerseyURL(for: id), size: iconSize, heightMultiplier: 1)
        }
    }

    private func plainRow<Icon: View>(
        _ title: String, detail: String?, identifier: String, action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
                icon()
                    .frame(width: iconSize, height: iconSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    if let detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(chrome.mutedText)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, DesignTokens.Spacing.sm)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}
