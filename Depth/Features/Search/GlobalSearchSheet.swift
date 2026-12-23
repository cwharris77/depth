import SwiftUI

/// What was picked in global search. The root view routes it once the sheet has closed.
enum GlobalSearchSelection: Equatable {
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

/// Search over teams, players and uniforms, with every team listed before anything is typed.
struct GlobalSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel: GlobalSearchViewModel
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 36

    private let onSelect: (GlobalSearchSelection) -> Void

    init(
        repository: CachingDepthRepository,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        onSelect: @escaping (GlobalSearchSelection) -> Void
    ) {
        _viewModel = State(
            initialValue: GlobalSearchViewModel(repository: repository, events: events))
        self.onSelect = onSelect
    }

    var body: some View {
        DepthSheet(title: "Search", closeIdentifier: "global-search-close") {
            VStack(spacing: 0) {
                DepthSearchField(
                    text: $viewModel.query,
                    placeholder: "Teams, players, uniforms",
                    identifier: "global-search-field",
                    focusesOnAppear: true
                )
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.vertical, DesignTokens.Spacing.sm)

                ScrollView {
                    content
                        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                        .padding(.bottom, DesignTokens.Spacing.lg)
                }
                .scrollDismissesKeyboard(.immediately)
            }
            .background(chrome.ground)
            .modifier(UITestingDynamicTypeOverride())
        }
        .accessibilityIdentifier("global-search-sheet")
        .task { await viewModel.load() }
        .task(id: viewModel.query) { await viewModel.search() }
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
                browse
            } else if viewModel.hasNoMatches {
                Text("No matches. Try a team, player or uniform.")
                    .font(.subheadline)
                    .foregroundStyle(chrome.mutedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, DesignTokens.Spacing.md)
            } else {
                results
            }
        }
    }

    private var browse: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: DesignTokens.Spacing.sm),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : 4)
        return LazyVStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            header("Teams")
            ForEach(viewModel.conferences, id: \.name) { conference in
                Text(conference.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(chrome.mutedText)
                LazyVGrid(columns: columns, spacing: DesignTokens.Spacing.sm) {
                    ForEach(conference.teams, id: \.id) { team in
                        teamTile(team)
                    }
                }
            }
        }
    }

    private func teamTile(_ team: Team) -> some View {
        Button {
            select(.team(id: team.id))
        } label: {
            VStack(spacing: DesignTokens.Spacing.xs) {
                TeamHelmetView(teamId: team.id)
                    .frame(width: iconSize * 1.5, height: iconSize * 1.25)
                Text(team.abbrev)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(team.city) \(team.name)")
        .accessibilityIdentifier("search-team-\(team.id)")
    }

    private var results: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if !viewModel.teams.isEmpty {
                header("Teams")
                ForEach(viewModel.teams, id: \.id) { team in
                    row(
                        "\(team.city) \(team.name)",
                        identifier: "search-team-\(team.id)", selection: .team(id: team.id)
                    ) {
                        TeamHelmetView(teamId: team.id)
                    }
                }
            }
            if !viewModel.players.isEmpty {
                header("Players")
                ForEach(viewModel.players) { hit in
                    row(
                        hit.name, detail: detail(for: hit),
                        identifier: "player-hit-\(hit.id)",
                        selection: .player(id: hit.id, teamId: hit.team.id)
                    ) {
                        TeamHelmetView(teamId: hit.team.id)
                    }
                }
            }
            if !viewModel.uniforms.isEmpty {
                header("Uniforms")
                ForEach(viewModel.uniforms) { kit in
                    row(
                        "\(kit.teamShortName) \(kit.presentation.title)",
                        detail: kit.presentation.dates,
                        identifier: "search-uniform-\(kit.id)", selection: .uniform(id: kit.id)
                    ) {
                        UniformThumb(
                            url: UniformArt.jerseyURL(for: kit.id), size: iconSize,
                            heightMultiplier: 1)
                    }
                }
            }
        }
    }

    private func detail(for hit: PlayerHit) -> String {
        hit.isOffRoster
            ? "\(hit.position.rawValue) · No team · Last: \(hit.team.name)"
            : "\(hit.position.rawValue) · No. \(hit.number) · \(hit.team.name)"
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(chrome.mutedText)
            .padding(.top, DesignTokens.Spacing.md)
            .accessibilityAddTraits(.isHeader)
    }

    private func row<Icon: View>(
        _ title: String, detail: String? = nil, identifier: String,
        selection: GlobalSearchSelection, @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button {
            select(selection)
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
                icon()
                    .frame(width: iconSize, height: iconSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline)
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

    private func select(_ selection: GlobalSearchSelection) {
        onSelect(selection)
        dismiss()
    }
}
