import SwiftUI

// The uniform archive tab. v2 (2026-08-27 archive redesign) replaces the flat
// conference → division → team → thumbnail list with a browsable archive: a persistent
// header carrying search and a By team / By era switch, a two-column team-card grid or a
// decade timeline underneath it, a per-team drill-in, and a detail sheet per kit.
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
    @State private var viewModel: UniformArchiveViewModel
    @State private var showAccount = false
    @State private var showFilterSheet = false
    @State private var showAbout = false
    @State private var selectedKit: UniformListing?
    @State private var path = NavigationPath()
    /// A scroll is dragging or settling; a revalidated archive waits so it never moves under it.
    @State private var isScrolling = false
    @Namespace private var teamZoom

    /// Jumps to a team's depth chart on the Depth Charts tab — the kit sheet's primary
    /// action. Supplied by RootTabView, which owns both the tab selection and the route
    /// store the other tab reads.
    private let onOpenDepthChart: (String, String) -> Void

    /// The redesigned team page and the pushed uniform page, in place of the kit list
    /// and the kit sheet.
    private var isRedesigned: Bool {
        DepthEnvironment.featureFlags.isEnabled(.uniformArchiveRedesign)
    }

    init(repository: DepthRepository, onOpenDepthChart: @escaping (String, String) -> Void) {
        _viewModel = State(initialValue: UniformArchiveViewModel(repository: repository))
        self.onOpenDepthChart = onOpenDepthChart
    }

    private var isInteracting: Bool {
        isScrolling || showAccount || showFilterSheet || showAbout || selectedKit != nil
            || !path.isEmpty
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("Uniforms")
                .navigationBarTitleDisplayMode(.inline)
                .background(DesignTokens.Colors.bg)
                // Shared app-wide top nav — see
                // `depthTopNavToolbar`. No team pill on this screen.
                .toolbar {
                    depthTopNavToolbar(teamPill: { EmptyView() }) {
                        showAccount = true
                    }
                }
                // Pushed by team id, not by value: the group is re-derived on every
                // render so a filter changed from the drill-in is reflected there.
                .navigationDestination(for: String.self) { teamId in
                    if let team = viewModel.team(id: teamId) {
                        Group {
                            if isRedesigned {
                                UniformTeamPageView(
                                    team: team,
                                    combinationCount: {
                                        viewModel.combinationOptions(for: $0).count
                                    },
                                    onSelectKit: select)
                            } else {
                                UniformTeamDetailView(team: team, onSelectKit: select)
                            }
                        }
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
                        .background(DesignTokens.Colors.bg)
                    }
                }
                .navigationDestination(for: UniformKitRoute.self) { route in
                    if let kit = viewModel.kit(id: route.kitId) {
                        UniformKitDetailView(
                            kit: kit, options: viewModel.combinationOptions(for: kit)
                        ) {
                            onOpenDepthChart(kit.teamId, kit.id)
                            // The sheet this replaces closed itself; leave the archive where
                            // the page was opened from rather than on the page.
                            path.removeLast()
                        }
                    } else {
                        ContentUnavailableView(
                            "Uniform unavailable", systemImage: "tshirt",
                            description: Text("This uniform is no longer in the archive.")
                        )
                        .background(DesignTokens.Colors.bg)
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
        .environment(\.uniformArtRefreshToken, viewModel.artRefreshToken)
        .task {
            await viewModel.load()
            if isRedesigned { await viewModel.loadCombinations() }
        }
        .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
        .onChange(of: isInteracting, initial: true) { _, held in viewModel.holdRevalidation(held) }
        .onChange(of: DepthEnvironment.onboarding.activeTab) { _, tab in
            guard tab != .uniforms else { return }
            showAccount = false
            showFilterSheet = false
            showAbout = false
            selectedKit = nil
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
        .sheet(item: $selectedKit) { kit in
            UniformKitSheet(kit: kit) { onOpenDepthChart(kit.teamId, kit.id) }
                // A `.sheet()` gets a fresh UITraitCollection rather than inheriting the
                // presenter's Dynamic Type override — see UITestingDynamicTypeOverride.
                .modifier(UITestingDynamicTypeOverride())
        }
    }

    /// Opens a uniform: its pushed page in the redesign, otherwise the kit sheet.
    private func select(_ kit: UniformListing) {
        if isRedesigned {
            path.append(UniformKitRoute(kitId: kit.id))
        } else {
            selectedKit = kit
        }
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

    /// Search, the view switch and Filters, pinned above the scrolling body — the archive
    /// is long enough that scrolling its controls away would strand you mid-list with no
    /// way back to them.
    private var header: some View {
        VStack(spacing: DesignTokens.Spacing.sm + 1) {
            DepthSearchField(
                text: Binding(get: { viewModel.query }, set: { viewModel.query = $0 }),
                placeholder: "Team, kit or era",
                identifier: "uniforms-search"
            )
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
                : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
            layout {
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
                filterButton
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.bottom, DesignTokens.Spacing.sm + 2)
        .background(DesignTokens.Colors.bg)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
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
                        .foregroundStyle(DesignTokens.Colors.onAccent)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(DesignTokens.Colors.accent, in: Circle())
                }
            }
            .font(.caption.weight(isActive ? .semibold : .regular))
            .foregroundStyle(
                isActive ? DesignTokens.Colors.accentSoft : DesignTokens.Colors.textSecondary
            )
            .padding(.horizontal, DesignTokens.Spacing.sm + 4)
            .frame(minHeight: 44)
            .background(
                isActive
                    ? DesignTokens.Colors.accent.opacity(0.16) : DesignTokens.Colors.surfaceChip,
                in: Capsule()
            )
            .overlay {
                Capsule().strokeBorder(
                    isActive ? DesignTokens.Colors.accent.opacity(0.66) : .clear,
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
                .foregroundStyle(DesignTokens.Colors.textFaint)
            Spacer()
            if viewModel.filters.activeCount > 0 {
                Button("Reset") { viewModel.resetFilters() }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.accent)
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
                        .foregroundStyle(DesignTokens.Colors.textMuted)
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
    /// per-kit detail for seeing a whole division at once; the drill-in restores it.
    private func teamCard(_ team: UniformArchive.TeamGroup) -> some View {
        Button {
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
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    Text(team.kitCountLabel)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(DesignTokens.Colors.textMuted)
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
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(hex: team.representativeKit.colors.primary).opacity(0.27),
                        DesignTokens.Colors.surfaceCard2,
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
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
                            .foregroundStyle(DesignTokens.Colors.textFaintest)
                    }
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm + 4) {
                            ForEach(decade.kits) { kit in
                                eraCell(kit)
                            }
                        }
                        // The row scrolls under the page's own margin, so its cells stop
                        // at the same edge the grid's cards do rather than at the screen.
                        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.horizontal, -DesignTokens.Spacing.screenMargin)
                }
            }
        }
    }

    private func eraCell(_ kit: UniformListing) -> some View {
        Button {
            select(kit)
        } label: {
            VStack(spacing: DesignTokens.Spacing.xs + 1) {
                UniformThumb(url: UniformArt.fullURL(for: kit.id), size: 56)
                Text(kit.teamAbbrev)
                    .font(.caption2.weight(.bold).monospaced())
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                Text(kit.presentation.title)
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(kit.presentation.dates)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(kit.presentation.status)
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            }
            .padding(.horizontal, DesignTokens.Spacing.xs)
            .padding(.top, DesignTokens.Spacing.sm)
            .padding(.bottom, DesignTokens.Spacing.sm + 2)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? 240 : 104)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .depthCard(dense: true, padded: false, radius: DesignTokens.Radius.sm)
        .accessibilityIdentifier("uniforms-era-kit-\(kit.id)")
        .accessibilityLabel("\(kit.teamName), \(kit.presentation.accessibilityLabel)")
    }

    private var emptyState: some View {
        VStack(spacing: DesignTokens.Spacing.sm + 2) {
            Image(systemName: "tshirt")
                .font(.largeTitle)
                .foregroundStyle(DesignTokens.Colors.borderDrawer)
            Text("Nothing matches")
                .font(.headline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
            Text("Try a team name, a kit name like Creamsicle, or a decade like 1970s.")
                .font(.footnote)
                .foregroundStyle(DesignTokens.Colors.textFaint)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 250)
            Button {
                viewModel.resetAll()
            } label: {
                Text("Clear search and filters")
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
                    .foregroundStyle(DesignTokens.Colors.textFaintest)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(DesignTokens.Colors.accentSoft)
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
                .foregroundStyle(DesignTokens.Colors.textMuted)
            content()
                .font(.subheadline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A uniform-art thumbnail (either the full mannequin or the plain jersey crop), kept
/// with a surfaced slot so rows don't shift while loading. The two
/// rasters have different aspect ratios (mannequin ~2.7:1 tall, jersey crop ~0.81:1 —
/// see web/lib/uniforms/art.tsx's `jersey`/`full` viewBoxes), so `heightMultiplier` picks
/// the right frame for whichever URL variant the caller passed; object-fit scaled-to-fit
/// keeps the whole figure visible either way. Internal (not private): UniformPickerSheet reuses
/// this same component in its carousel for drop-in parity with the
/// archive, rather than re-implementing jersey rendering there.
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
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .fill(DesignTokens.Colors.surfacePlaceholder)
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
