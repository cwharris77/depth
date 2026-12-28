import SwiftUI

// The uniform archive tab: a persistent header carrying search and a By team / By era
// switch, a two-column team-card grid or a decade timeline underneath it, a pushed page per
// team and a pushed page per uniform.
//
// The header is page content, not chrome — the shared
// `depthTopNavToolbar` stays global, and search / view mode / Filters sit on the page
// where they belong to this screen. Sort and kind moved into the Filters sheet in v2 so
// the header holds exactly three controls at phone width.
//
// All grouping, filtering, search and label logic is pure and lives in `UniformArchive`
// (Domain/UniformListing.swift); this file is composition.
struct UniformsTab: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.depthChrome) private var chrome
    @Environment(\.openGlobalSearch) private var openGlobalSearch
    @State private var viewModel: UniformArchiveViewModel
    @State private var showAccount = false
    @State private var showFilterSheet = false
    @State private var showAbout = false
    @State private var path = NavigationPath()
    /// The team whose page or uniform is on the stack; stale once `path` is empty.
    @State private var openedTeamId: String?
    /// A scroll is dragging or settling; a revalidated archive waits so it never moves under it.
    @State private var isScrolling = false
    @Namespace private var teamZoom

    /// Jumps to a team's depth chart on the Depth Charts tab — the uniform page's primary
    /// action. Supplied by RootTabView, which owns both the tab selection and the route
    /// store the other tab reads.
    private let onOpenDepthChart: (String, String) -> Void

    private let currentTeamStore: CurrentTeamStore
    /// A uniform picked in global search, opened once the archive has loaded.
    @Binding private var requestedKitID: String?

    init(
        repository: DepthRepository, currentTeamStore: CurrentTeamStore,
        requestedKitID: Binding<String?>,
        onOpenDepthChart: @escaping (String, String) -> Void
    ) {
        self.currentTeamStore = currentTeamStore
        _requestedKitID = requestedKitID
        _viewModel = State(initialValue: UniformArchiveViewModel(repository: repository))
        self.onOpenDepthChart = onOpenDepthChart
    }

    private var isInteracting: Bool {
        isScrolling || showAccount || showFilterSheet || showAbout || !path.isEmpty
    }

    /// A pushed page sits on its own team's color, not the current team's.
    private var openedLook: TeamLook? {
        guard !path.isEmpty, let openedTeamId else { return nil }
        return look(for: openedTeamId)
    }

    private func look(for teamId: String) -> TeamLook? {
        TeamLook.ifEnabled(
            colors: viewModel.lookColors(teamId: teamId), teamId: teamId)
            ?? chrome.look
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .rootTitle(
                    "Uniforms", isHidden: DepthEnvironment.isSettingsRedesignEnabled
                )
                .navigationBarTitleDisplayMode(.inline)
                .depthGround(textured: true)
                // Shared app-wide top nav — see
                // `depthTopNavToolbar`. No team pill on this screen.
                .toolbar {
                    depthTopNavToolbar(
                        teamPill: { EmptyView() }, onSearchTap: openGlobalSearch?.open
                    ) {
                        showAccount = true
                    }
                }
                // Pushed by team id, not by value: the group is re-derived on every
                // render so a filter changed from the team page is reflected there.
                .navigationDestination(for: String.self) { teamId in
                    if let team = viewModel.team(id: teamId) {
                        UniformTeamPageView(
                            team: team,
                            combinationCount: { viewModel.combinationOptions(for: $0).count },
                            onSelectKit: select
                        )
                        .environment(\.teamLook, look(for: teamId))
                        .zoomNavigationTransition(from: teamId, in: teamZoom)
                    } else {
                        // The team's last kit was filtered out from under the pushed
                        // screen — degrade to an explanation, never an empty screen.
                        ContentUnavailableView(
                            "No kits match",
                            systemImage: "tshirt",
                            description: Text(
                                "This team has no kits left under the current filters.")
                        )
                        .depthGround()
                    }
                }
                .navigationDestination(for: UniformKitRoute.self) { route in
                    if let kit = viewModel.kit(id: route.kitId) {
                        UniformKitDetailView(
                            kit: kit, options: viewModel.combinationOptions(for: kit)
                        ) {
                            onOpenDepthChart(kit.teamId, kit.id)
                            // Leave the archive where the page was opened from rather
                            // than on the page.
                            path.removeLast()
                        }
                        .environment(\.teamLook, look(for: kit.teamId))
                        // Another kit picked in search replaces this page in place.
                        .id(route.kitId)
                    } else {
                        ContentUnavailableView(
                            "Uniform unavailable", systemImage: "tshirt",
                            description: Text("This uniform is no longer in the archive.")
                        )
                        .depthGround()
                    }
                }
                .sheet(isPresented: $showAccount) {
                    SettingsView(
                        sessionStore: DepthEnvironment.authSessionStore,
                        authService: DepthEnvironment.authService,
                        events: DepthEnvironment.appEvents,
                        onboarding: DepthEnvironment.onboarding,
                        settingsStore: DepthEnvironment.userSettingsStore
                    )
                }
        }
        .onChange(of: openedLook, initial: true) { _, look in
            currentTeamStore.openedUniformsLook = look
        }
        .onChange(of: requestedKitID, initial: true) { _, _ in openRequestedKit() }
        .onChange(of: viewModel.loadState) { _, _ in openRequestedKit() }
        .environment(\.uniformArtRefreshToken, viewModel.artRefreshToken)
        .task {
            await viewModel.load()
            await viewModel.loadCombinations()
        }
        .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
        .onChange(of: isInteracting, initial: true) { _, held in viewModel.holdRevalidation(held) }
        .onChange(of: DepthEnvironment.onboarding.activeTab) { _, tab in
            guard tab != .uniforms else { return }
            showAccount = false
            showFilterSheet = false
            showAbout = false
        }
        // Live bindings into both sheets, so a change made in either is visible in the
        // archive behind it immediately — no separate apply step.
        .sheet(isPresented: $showFilterSheet) {
            UniformFilterSheet(
                filters: Binding(get: { viewModel.filters }, set: { viewModel.filters = $0 }),
                kindCounts: viewModel.kindCounts,
                applyLabel: viewModel.applyLabel
            )
        }
        .sheet(isPresented: $showAbout) {
            UniformArchiveAboutSheet()
                .modifier(UITestingDynamicTypeOverride())
        }
    }

    private func openRequestedKit() {
        guard let id = requestedKitID, let kit = viewModel.kit(id: id) else { return }
        requestedKitID = nil
        path = NavigationPath()
        select(kit)
    }

    private func select(_ kit: UniformListing) {
        openedTeamId = kit.teamId
        path.append(UniformKitRoute(kitId: kit.id))
    }

    private var content: some View {
        contentStates.loadStateTransition(viewModel.loadState)
    }

    @ViewBuilder
    private var contentStates: some View {
        switch viewModel.loadState {
        case .loading:
            ProgressView("Loading uniforms…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("uniforms-loading")
        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load uniforms", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.recoveryDescription)
            } actions: {
                Button("Retry") { Task { await viewModel.load() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("uniforms-retry")
            }
            .accessibilityIdentifier("uniforms-error")
        case .loaded:
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                        if viewModel.refreshFailed { RefreshFailedBanner() }
                        summaryRow
                        body(for: viewModel.viewMode)
                        attribution
                    }
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.top, DesignTokens.Spacing.sm + 6)
                    .padding(.bottom, DesignTokens.Spacing.lg)
                }
                // `DepthSearchField` is page content, not `.searchable`, so it doesn't
                // get the system's drag-to-dismiss for free — wire the same behavior up
                // manually so the keyboard doesn't get stuck open while browsing.
                .scrollDismissesKeyboard(.immediately)
                .refreshable { await viewModel.load(forceRefresh: true) }
            }
        }
    }

    // MARK: - Header

    /// Search (without global search), the view switch and Filters, pinned above the
    /// scrolling body — the archive
    /// is long enough that scrolling its controls away would strand you mid-list with no
    /// way back to them.
    private var header: some View {
        VStack(spacing: DesignTokens.Spacing.sm + 1) {
            // With global search on, the archive keeps filters only.
            if openGlobalSearch == nil {
                DepthSearchField(
                    text: Binding(get: { viewModel.query }, set: { viewModel.query = $0 }),
                    placeholder: "Team, kit or era",
                    identifier: "uniforms-search"
                )
            }
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
                : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
            layout {
                viewModePicker
                filterButton
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.bottom, DesignTokens.Spacing.sm + 2)
        // Clear in the uniform look, so the page's header texture runs behind the controls.
        .background(chrome.look == nil ? DesignTokens.Colors.bg : .clear)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
        }
    }

    @ViewBuilder private var viewModePicker: some View {
        if let look = chrome.look {
            DepthVisorBar<UniformArchiveViewModel.ViewMode>(
                items: [
                    .init(value: .team, label: "By team", identifier: "uniforms-view-team"),
                    .init(value: .era, label: "By era", identifier: "uniforms-view-era"),
                ],
                selection: viewModel.viewMode, look: look, surfaceOpacity: 0.9,
                onChange: { viewModel.viewMode = $0 }
            )
        } else {
            DepthSegmentedControl(
                options: [
                    DepthSegmentedOption<UniformArchiveViewModel.ViewMode>(
                        value: .team, label: "By team", identifier: "uniforms-view-team"
                    ),
                    DepthSegmentedOption<UniformArchiveViewModel.ViewMode>(
                        value: .era, label: "By era", identifier: "uniforms-view-era"
                    ),
                ],
                selection: viewModel.viewMode,
                onChange: { viewModel.viewMode = $0 },
                fullWidth: true
            )
        }
    }

    /// The single entry point into filtering. A pill matching the app's chip
    /// vocabulary rather than a bare toolbar glyph, since this is page content, not
    /// chrome. The count badge is the only always-visible signal of an active filter, so
    /// it must never silently disappear while one is set.
    private var filterButton: some View {
        let count = viewModel.filters.activeCount
        let isActive = count > 0
        return Button {
            showFilterSheet = true
        } label: {
            HStack(spacing: DesignTokens.Spacing.xs + 1) {
                Image(systemName: "line.3.horizontal.decrease")
                Text("Filters")
                if isActive {
                    Text("\(count)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        // Inverted on the uniform look's solid chip, where the fill would vanish.
                        .foregroundStyle(chrome.look == nil ? chrome.onFill : chrome.fill)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(chrome.look == nil ? chrome.fill : chrome.onFill, in: Circle())
                }
            }
            .font(.caption.weight(isActive ? .semibold : .regular))
            .foregroundStyle(
                isActive ? chrome.chipText : DesignTokens.Colors.textSecondary
            )
            .padding(.horizontal, DesignTokens.Spacing.sm + 4)
            .frame(minHeight: 44)
            .background(
                isActive
                    ? chrome.chipFill
                    : chrome.look.map { Color(hex: $0.surface).opacity(0.9) }
                        ?? DesignTokens.Colors.surfaceChip,
                in: Capsule()
            )
            .overlay {
                Capsule().strokeBorder(
                    isActive ? chrome.chipBorder : .clear,
                    lineWidth: 1
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("uniforms-filter-button")
        .accessibilityLabel(isActive ? "Filters, \(count) active" : "Filters")
    }

    private var summaryRow: some View {
        HStack {
            Text(viewModel.summary)
                .font(.caption)
                .foregroundStyle(chrome.faintText)
            Spacer()
            if viewModel.filters.activeCount > 0 {
                Button("Reset") { viewModel.resetFilters() }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(
                        chrome.look == nil ? chrome.mark : DesignTokens.Colors.textPrimary
                    )
                    .accessibilityIdentifier("uniforms-reset")
            }
        }
        .frame(minHeight: 18)
    }

    // MARK: - Bodies

    @ViewBuilder
    private func body(for mode: UniformArchiveViewModel.ViewMode) -> some View {
        if viewModel.isEmpty {
            emptyState
        } else {
            switch mode {
            case .team: teamGrid
            case .era: eraTimeline
            }
        }
    }

    private var teamGrid: some View {
        let groups = viewModel.groups
        // Cards materialize lazily as the grid scrolls, so each one warms the jerseys of
        // the cards just past it (across division boundaries); the `.task` is cancelled
        // when its card scrolls out, which drops the rest of that window.
        let teams = groups.flatMap(\.teams)
        let jerseyURLs = teams.map { UniformArt.jerseyURL(for: $0.representativeKit.id) }
        let positions = Dictionary(uniqueKeysWithValues: teams.enumerated().map { ($1.id, $0) })
        return VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg - 4) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 3) {
                    Text(group.label)
                        .font(.caption.bold())
                        // Web: tracking-[0.2em] on a ~13pt footnote ≈ 2pt.
                        .tracking(2)
                        .foregroundStyle(chrome.mutedText)
                    LazyVGrid(
                        columns: dynamicTypeSize.isAccessibilitySize
                            ? [GridItem(.flexible())]
                            : [
                                GridItem(.flexible(), spacing: DesignTokens.Spacing.sm + 2),
                                GridItem(.flexible(), spacing: DesignTokens.Spacing.sm + 2),
                            ],
                        spacing: DesignTokens.Spacing.sm + 2
                    ) {
                        ForEach(group.teams) { team in
                            teamCard(team)
                                .task {
                                    guard let index = positions[team.id] else { return }
                                    await UniformArt.prefetch(
                                        UniformArt.upcoming(after: index, in: jerseyURLs))
                                }
                        }
                    }
                }
            }
        }
    }

    /// One team as an abbreviation, its home jersey and a kit count — the grid trades
    /// per-kit detail for seeing a whole division at once; the team page restores it.
    private func teamCard(_ team: UniformArchive.TeamGroup) -> some View {
        // Each card is its own team's art over its color, with a shadow behind the jersey so one
        // in the same color still separates from it.
        let cardLook = TeamLook.ifEnabled(
            colors: viewModel.lookColors(teamId: team.teamId), teamId: team.teamId)
        return Button {
            openedTeamId = team.teamId
            path.append(team.teamId)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(team.teamAbbrev)
                    .font(.title3.weight(.bold).monospaced())
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Spacer(minLength: DesignTokens.Spacing.sm)
                VStack(alignment: .leading, spacing: 1) {
                    Text(team.teamShortName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(
                            cardLook.map { Color(hex: $0.artMutedText) }
                                ?? DesignTokens.Colors.textSecondary
                        )
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    Text(team.kitCountLabel)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(
                            cardLook.map { Color(hex: $0.artMutedText) }
                                ?? DesignTokens.Colors.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DesignTokens.Spacing.sm + 4)
            .padding(.vertical, DesignTokens.Spacing.sm + 3)
            .frame(height: dynamicTypeSize.isAccessibilitySize ? nil : 104)
            .background(alignment: .trailing) {
                // Sits clear of the card's top edge rather than bleeding off it, so the
                // jersey reads as a whole garment instead of a cropped shoulder.
                UniformThumb(
                    url: UniformArt.jerseyURL(for: team.representativeKit.id),
                    size: 80,
                    heightMultiplier: 1
                )
                .padding(.top, DesignTokens.Spacing.lg + 6)
                .padding(.trailing, 2)
                .shadow(color: .black.opacity(cardLook == nil ? 0 : 0.6), radius: 12)
            }
            .background {
                if let cardLook {
                    TeamArtView.card(cardLook)
                } else {
                    LinearGradient(
                        colors: [
                            Color(hex: team.representativeKit.colors.primary).opacity(0.27),
                            DesignTokens.Colors.surfaceCard2,
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                    .strokeBorder(DesignTokens.Colors.borderSubtle, lineWidth: 1)
            }
            .zoomTransitionSource(
                id: team.teamId, in: teamZoom, cornerRadius: DesignTokens.Radius.md
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("uniforms-team-\(team.teamId)")
        .accessibilityLabel("\(team.teamName), \(team.kitCountLabel)")
        .accessibilityAddTraits(.isButton)
    }

    /// The archive read the other way round: every kit by the decade it was introduced,
    /// which is the only view where two teams' kits sit side by side.
    private var eraTimeline: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
            ForEach(viewModel.decades) { decade in
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 2) {
                    let layout =
                        dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(
                            VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm + 2))
                        : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm + 2))
                    layout {
                        Text(decade.label)
                            .font(.largeTitle.weight(.bold).monospacedDigit())
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [DesignTokens.Colors.borderDrawer, .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(height: 1)
                        Text(decade.countLabel)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(chrome.faintestText)
                    }
                    eraRow(decade.kits)
                }
            }
        }
    }

    private func eraRow(_ kits: [UniformListing]) -> some View {
        // A horizontal lazy stack takes its ideal height from its first cell. Measure the
        // tallest label separately so later, longer labels fit without mounting their art.
        ZStack {
            ForEach(kits) { kit in
                eraCellLabel(kit, showsArtwork: false)
            }
        }
        .hidden()
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: DesignTokens.Spacing.sm + 4) {
                    ForEach(kits) { kit in
                        eraCell(kit)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, -DesignTokens.Spacing.screenMargin)
    }

    private func eraCell(_ kit: UniformListing) -> some View {
        Button {
            select(kit)
        } label: {
            eraCellLabel(kit, showsArtwork: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .depthCard(dense: true, padded: false, radius: DesignTokens.Radius.sm)
        .accessibilityIdentifier("uniforms-era-kit-\(kit.id)")
        .accessibilityLabel("\(kit.teamName), \(kit.presentation.accessibilityLabel)")
    }

    private func eraCellLabel(_ kit: UniformListing, showsArtwork: Bool) -> some View {
        let thumbnailSize: CGFloat = 56
        let heightMultiplier: CGFloat = 2.7
        return VStack(spacing: DesignTokens.Spacing.xs + 1) {
            Color.clear
                .frame(width: thumbnailSize, height: thumbnailSize * heightMultiplier)
                .overlay {
                    if showsArtwork {
                        UniformThumb(
                            url: UniformArt.fullURL(for: kit.id), size: thumbnailSize,
                            heightMultiplier: heightMultiplier)
                    }
                }
            Text(kit.teamAbbrev)
                .font(.caption2.weight(.bold).monospaced())
                .foregroundStyle(DesignTokens.Colors.textSecondary)
            Text(kit.presentation.title)
                .font(.caption2)
                .foregroundStyle(chrome.mutedText)
                .fixedSize(horizontal: false, vertical: true)
            Text(kit.presentation.dates)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(kit.presentation.status)
                .font(.caption2)
                .foregroundStyle(chrome.mutedText)
        }
        .padding(.horizontal, DesignTokens.Spacing.xs)
        .padding(.top, DesignTokens.Spacing.sm)
        .padding(.bottom, DesignTokens.Spacing.sm + 2)
        .frame(width: dynamicTypeSize.isAccessibilitySize ? 240 : 104)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var emptyState: some View {
        VStack(spacing: DesignTokens.Spacing.sm + 2) {
            Image(systemName: "tshirt")
                .font(.largeTitle)
                .foregroundStyle(DesignTokens.Colors.borderDrawer)
            Text("Nothing matches")
                .font(.headline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
            Text(
                openGlobalSearch == nil
                    ? "Try a team name, a kit name like Creamsicle, or a decade like 1970s."
                    : "No uniform fits these filters."
            )
            .font(.footnote)
            .foregroundStyle(chrome.faintText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 250)
            Button {
                viewModel.resetAll()
            } label: {
                Text(openGlobalSearch == nil ? "Clear search and filters" : "Clear filters")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .padding(.horizontal, DesignTokens.Spacing.md + 2)
                    .frame(minHeight: 44)
                    .background(DesignTokens.Colors.surfaceChip, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, DesignTokens.Spacing.xs + 2)
            .accessibilityIdentifier("uniforms-clear-all")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignTokens.Spacing.xl + 20)
        .accessibilityIdentifier("uniforms-empty")
    }

    /// The archive's credits and scope live one tap away in a sheet, so the foot of a long
    /// list is a single row rather than paragraphs of small print.
    private var attribution: some View {
        Button {
            showAbout = true
        } label: {
            HStack {
                Text("About this archive")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(chrome.faintestText)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(chrome.mark(classic: DesignTokens.Colors.accentSoft))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, DesignTokens.Spacing.sm)
        .overlay(alignment: .top) {
            Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
        }
        .accessibilityIdentifier("uniforms-about")
    }
}

/// What the archive's artwork is, whose template it follows and where to find a complete
/// record of every uniform.
struct UniformArchiveAboutSheet: View {
    @Environment(\.depthChrome) private var chrome
    var body: some View {
        DepthSheet(
            title: "About this archive", sizing: .medium, closeIdentifier: "uniforms-about-close"
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    section("THE ARTWORK") {
                        Text(
                            "Every uniform is original artwork drawn for this app, not an official NFL image. Team marks are reproduced for identification only."
                        )
                    }
                    section("CREDITS") {
                        Text(
                            "Proportions modeled on the NFL uniform template by JohnnySeoul, used under CC BY 3.0 (modified)."
                        )
                        Text("For a complete record of every uniform, see Gridiron Uniforms.")
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.lg)
                .padding(.top, DesignTokens.Spacing.md)
                .padding(.bottom, DesignTokens.Spacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityIdentifier("uniforms-about-sheet")
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(chrome.mutedText)
            content()
                .font(.subheadline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension EnvironmentValues {
    @Entry var uniformArtRefreshToken = 0
}

/// A uniform page on the archive's navigation stack, pushed by id so the page reads the
/// archive's current copy of the kit.
struct UniformKitRoute: Hashable {
    let kitId: String
}

enum UniformArtworkRetryPolicy {
    static func shouldRetry(after failures: Int) -> Bool {
        failures < 1
    }
}

/// Reserves a transparent slot for the full figure or jersey crop so rows stay stable as art loads.
struct UniformThumb: View {
    let url: URL?
    let size: CGFloat
    var heightMultiplier: CGFloat = 2.7
    @State private var failureCount = 0
    @State private var image: UIImage?
    @Environment(\.uniformArtRefreshToken) private var refreshToken

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .task(id: "\(url?.absoluteString ?? "none")-\(refreshToken)") {
            image = nil
            failureCount = 0
            guard let url else { return }
            while !Task.isCancelled {
                do {
                    let data = try await UniformArtworkLoader.shared.load(url)
                    guard !Task.isCancelled else { return }
                    guard let decoded = UIImage(data: data) else {
                        throw URLError(.cannotDecodeContentData)
                    }
                    image = decoded
                    return
                } catch {
                    guard !Task.isCancelled,
                        UniformArtworkRetryPolicy.shouldRetry(after: failureCount)
                    else { return }
                    failureCount += 1
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
        }
        .frame(width: size, height: size * heightMultiplier)
        .accessibilityHidden(true)
    }
}
