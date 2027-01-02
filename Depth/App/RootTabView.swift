import SwiftUI

// The three root tabs, in TabView order. Named rather than left as bare
// `Tab { }` closures with no selection binding) so OnboardingController can drive the
// TabView's `selection` — Settings' "Take the tour" row needs to jump back to Depth
// Charts before the coachmark sequence starts, since every current coachmark target
// lives there. No `.account` case because it is not a tab — see
// below) since nothing needs to select or target it as a tab anymore.
enum RootTab: Hashable {
    case depthCharts
    case feed
    case compare
    case uniforms
}

// The app's root navigation surface. The web's global nav is a left hamburger drawer;
// native uses a bottom tab
// bar instead — same function, fewer taps, and hidden navigation is discouraged on iOS.
// Three tabs: Depth Charts, Compare, Uniforms. The uniform archive was deliberately
// absent while the native archive and its data read were unavailable; it is included here
// now that the native archive tab and repository read exist.
// ships the all-32-kits archive with no per-team snapshot dependency.
//
// Account is outside the tab bar — it's a personal affordance, not
// a content section, so it no longer belongs beside content tabs. It now opens as a
// sheet from a trailing nav-bar icon on the team page (`TeamDetailView`), the slot
// the content-level switcher.
//
// Each tab owns its own NavigationStack (inside its tab view) so per-tab navigation
// state survives tab switches — standard SwiftUI practice.
struct RootTabView: View {
    let sessionStore: AuthSessionStore
    /// Published by DepthChartsTab; the team accent the chrome tints with.
    let currentTeamStore: CurrentTeamStore
    /// Two-way bound to the TabView's `selection` below so Settings' "Take the
    /// tour" row can jump to Depth Charts before starting the coachmark sequence.
    @Bindable var onboarding: OnboardingController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The system tab bar's footprint, measured from a tab's bottom safe-area inset. The
    /// uniform look's visor bar is drawn over exactly this region (see the overlay below),
    /// the same way the edit bar covers the tab bar, so no page layout changes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var tabBarFootprint: CGFloat = 0
    /// A vertical system tab bar leaves no bottom region for the visor bar to replace.
    @State private var hasVerticalBar = false
    @State private var isSearching = false
    /// Stays true until the search sheet has finished closing.
    @State private var isSearchCovering = false
    /// Held until the search sheet has closed, so the page it opens isn't pushed under it.
    @State private var searchSelection: GlobalSearchSelection?
    @State private var requestedKitID: String?

    private var measureTabBar: some ViewModifier {
        TabBarFootprintModifier(footprint: $tabBarFootprint)
    }

    /// What shows behind the tab bar and the edit bar: the rest of the depth chart's field, or
    /// the ground of the page above them.
    @ViewBuilder private var barBacking: some View {
        if onboarding.activeTab == .depthCharts, let field = currentTeamStore.fieldUnderTabBar {
            GeometryReader { proxy in
                field.markings.continued(below: field.height, by: proxy.size.height)
            }
        } else {
            barColor
        }
    }

    private var barColor: Color {
        guard let look = currentTeamStore.look else { return DesignTokens.Colors.bg }
        switch onboarding.activeTab {
        case .depthCharts:
            return Color(hex: (currentTeamStore.visiblePageLook ?? look).page)
        case .feed:
            return Color(hex: (DepthEnvironment.feedTab.openedLook ?? look).page)
        case .compare:
            return UniformCompare.ground
        case .uniforms:
            return Color(hex: (currentTeamStore.openedUniformsLook ?? .neutral).page)
        }
    }

    /// Nil with `uniformLook` off, where the team picker and the archive search themselves.
    private var openGlobalSearch: GlobalSearchAction? {
        guard DepthEnvironment.featureFlags.isEnabled(.uniformLook) else { return nil }
        return GlobalSearchAction {
            isSearchCovering = true
            isSearching = true
        }
    }

    private func routeSearchSelection() {
        isSearchCovering = false
        guard let selection = searchSelection else { return }
        searchSelection = nil
        switch selection {
        case .team(let id):
            DepthEnvironment.teamRouteStore.request(teamId: id, resetsField: true)
            onboarding.activeTab = .depthCharts
        case .player(let id, let teamId):
            DepthEnvironment.teamRouteStore.request(teamId: teamId, playerId: id, resetsField: true)
            onboarding.activeTab = .depthCharts
        case .uniform(let id):
            requestedKitID = id
            onboarding.activeTab = .uniforms
        }
    }

    private var feedRefresh: String {
        "\(scenePhase)-\(DepthEnvironment.userSettingsStore.favoriteTeamId ?? "")"
    }

    private var depthChartsLabel: String {
        currentTeamStore.look == nil ? "Depth Charts" : "Field"
    }

    /// The bar matches the page over it, which only the Field tab ties to the current team.
    private var barLook: TeamLook? {
        guard let look = currentTeamStore.look else { return nil }
        return switch onboarding.activeTab {
        case .depthCharts: currentTeamStore.visiblePageLook ?? look
        case .feed: DepthEnvironment.feedTab.openedLook ?? look
        case .compare: .neutral
        case .uniforms: currentTeamStore.openedUniformsLook ?? .neutral
        }
    }

    /// The current kit's mark, or a past team's bright mark while its page is the visible one.
    private var rootTint: Color {
        if onboarding.activeTab == .depthCharts, let page = currentTeamStore.visiblePageLook,
            page.teamId != nil, page != currentTeamStore.look
        {
            return Color(hex: page.brightMark)
        }
        return currentTeamStore.colors.map {
            let mark = TeamSurfaces.mark($0)
            return Color(hex: currentTeamStore.look?.artGlyph(mark) ?? mark)
        } ?? DesignTokens.Colors.accent
    }

    private var visorItems: [DepthVisorBar<RootTab>.Item] {
        var items: [DepthVisorBar<RootTab>.Item] = [
            .init(
                value: .depthCharts, label: depthChartsLabel, systemImage: "football.fill",
                identifier: "root-tab-depth-charts")
        ]
        if DepthEnvironment.isFeedTabEnabled {
            items.append(
                .init(
                    value: .feed, label: "Feed", systemImage: "newspaper.fill",
                    identifier: "root-tab-feed", hasNews: DepthEnvironment.feedTab.hasNews,
                    coachmarkID: .feedTab))
        }
        return items + [
            .init(
                value: .compare, label: "Compare", systemImage: "rectangle.split.2x1",
                identifier: "root-tab-compare"),
            .init(
                value: .uniforms, label: "Uniforms", systemImage: "tshirt",
                identifier: "root-tab-uniforms"),
        ]
    }

    var body: some View {
        TabView(selection: $onboarding.activeTab) {
            // `football.fill` keeps the tab icon recognizable at small sizes.
            Tab(depthChartsLabel, systemImage: "football.fill", value: RootTab.depthCharts) {
                DepthChartsTab(
                    repository: DepthEnvironment.repository,
                    preferences: DepthEnvironment.preferences,
                    sessionStore: sessionStore,
                    events: DepthEnvironment.appEvents,
                    currentTeamStore: currentTeamStore,
                    userSettingsStore: DepthEnvironment.userSettingsStore,
                    teamRouteStore: DepthEnvironment.teamRouteStore,
                    isCovered: isSearchCovering,
                    // A schedule-card tap switches to the Compare tab instead of
                    // pushing Compare inside this tab — the "Go to Depth Chart" pattern
                    // (UniformsTab's callback below) applied to the schedule→compare jump.
                    // RootTabView owns both the tab selection and the route store the
                    // Compare tab consumes.
                    onOpenCompare: { teamAId, teamBId in
                        DepthEnvironment.compareRouteStore.request(
                            teamAId: teamAId, teamBId: teamBId)
                        onboarding.activeTab = .compare
                    }
                )
                .modifier(measureTabBar)
            }

            if DepthEnvironment.isFeedTabEnabled {
                Tab("Feed", systemImage: "newspaper.fill", value: RootTab.feed) {
                    FeedTab(
                        model: DepthEnvironment.feedTab, repository: DepthEnvironment.repository,
                        onOpenOnField: { event in
                            DepthEnvironment.teamRouteStore.request(
                                teamId: event.teamId, event: .onField(event))
                            onboarding.activeTab = .depthCharts
                        }
                    )
                    // The walkthrough opens this tab itself.
                    .tracksScreen(.feedOpened, isSuppressed: onboarding.isWalkthrough)
                    .modifier(measureTabBar)
                }
                // The system bar, shown when vertical or at accessibility text sizes, has no plain dot.
                .badge(DepthEnvironment.feedTab.hasNews ? Text("New") : nil)
            }

            Tab("Compare", systemImage: "rectangle.split.2x1", value: RootTab.compare) {
                // The Compare tab's root is route-aware — a schedule-card tap's
                // matchup lands here (pre-loaded, with the "Back to schedule" pill) once
                // the tab is switched to. See CompareRouteStore.
                CompareView(
                    repository: DepthEnvironment.repository,
                    compareRouteStore: DepthEnvironment.compareRouteStore
                )
                .tracksScreen(.compareOpened)
                .neutralChrome()
                .modifier(measureTabBar)
            }

            Tab("Uniforms", systemImage: "tshirt", value: RootTab.uniforms) {
                // The archive's uniform page can send you to that team's depth chart. This
                // view owns the tab selection, so the jump is composed here: park the
                // team id where DepthChartsTab will pick it up, then switch tabs.
                UniformsTab(
                    repository: DepthEnvironment.repository, currentTeamStore: currentTeamStore,
                    requestedKitID: $requestedKitID
                ) { teamId, uniformId in
                    DepthEnvironment.teamRouteStore.request(teamId: teamId, uniformId: uniformId)
                    onboarding.activeTab = .depthCharts
                }
                .tracksScreen(.uniformsOpened)
                .neutralChrome()
                .modifier(measureTabBar)
            }
        }
        .onChange(of: sessionStore.user?.id, initial: true) { _, userId in
            let sync = DepthEnvironment.overrideSync
            sync.signedOut()
            if userId != nil {
                Task {
                    guard let currentUser = sessionStore.user?.id else { return }
                    await sync.sync(userId: currentUser)
                }
            }
        }
        .onChange(of: dynamicTypeSize.isAccessibilitySize, initial: true) { _, isLarge in
            onboarding.isAccessibilitySize = isLarge
        }
        .onChange(of: DepthEnvironment.userSettingsStore.favoriteTeamId, initial: true) { _, id in
            DepthEnvironment.feedTab.setFavorite(id)
        }
        .onChange(of: DepthEnvironment.feedIncludesHighlights, initial: true) { _, on in
            DepthEnvironment.feedTab.setHighlights(on)
        }
        .onChange(of: DepthEnvironment.feedHome, initial: true) { _, home in
            DepthEnvironment.feedTab.setHome(home)
        }
        // Loads the favorite's feed for the tab's dot, at launch and on every return to the app.
        .task(id: feedRefresh) {
            guard scenePhase == .active, DepthEnvironment.isFeedTabEnabled else { return }
            await DepthEnvironment.feedTab.refreshFavorite()
        }
        .onChange(of: onboarding.activeTab) { old, tab in
            if old == .feed { DepthEnvironment.feedTab.leave() }
            if tab == .compare { onboarding.pageDidAppear(.compare) }
        }
        // Selected-tab tint from the current kit's ring color. DepthChartsTab publishes the
        // active kit's colors into CurrentTeamStore, so the nav title, toolbar icons, and
        // tab bar adopt team color. The ring is used so chrome
        // matches the field dots, knowing legibility is explicitly not gated: a ring only
        // has to separate from its fill *or* the ground, and a tint has no fill, so 51 of
        // 105 kits read dim against the bar. That is the 2026-07-03 precedent — a dark
        // accent on a dark surface is a background problem, not a reason to fake the
        // team's color. Before a team resolves the app falls back to its own accent. The unselected
        // tab color is not controllable through SwiftUI's public TabView/Tab API on this
        // iOS version without a UIKit appearance bridge — left at the system default
        // deliberately rather than reaching for private API.
        .tint(rootTint)
        .sheet(isPresented: $isSearching, onDismiss: routeSearchSelection) {
            GlobalSearchSheet(
                repository: DepthEnvironment.repository, events: DepthEnvironment.appEvents,
                preferences: DepthEnvironment.preferences
            ) { searchSelection = $0 }
            .tracksScreen(.searchOpened)
            .neutralChrome()
            // A season opened from search themes itself without publishing to the Field tab.
            .environment(\.tabBarStore, nil)
        }
        // A notification or link that opens a team closes search so it isn't hidden.
        .onChange(of: DepthEnvironment.feedTab.requestCount) { _, _ in isSearching = false }
        .onChange(of: DepthEnvironment.teamRouteStore.requestCount) { _, _ in
            isSearching = false
        }
        .environment(\.openGlobalSearch, openGlobalSearch)
        // The uniform look replaces a horizontal system tab bar with the team's visor bar.
        .environment(\.teamLook, currentTeamStore.look)
        .environment(\.tabBarStore, currentTeamStore)
        .environment(\.hasVerticalBar, hasVerticalBar)
        // The depth-chart edit bar replaces the tab bar for an edit session by
        // covering it, not hiding it — see CurrentTeamStore.editBar. Drawn here because an
        // overlay on the TabView sits above its tab bar; nothing inside a tab can. The solid
        // backing fills the tab bar's whole footprint so no part of the floating bar shows
        // around the card and no tab can be tapped through it.
        .overlay {
            // A full-height stack, not a bottom-aligned overlay: only a view that spans to
            // the screen edge actually extends past the bottom safe area, and the backing
            // has to end at the screen edge for `tabBarInset` to land on the tab bar's top
            // (a hugging container left it 34pt high, over the FTN attribution). The Spacer
            // draws nothing, so the page above stays tappable.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                // At accessibility text sizes the system tab bar is left showing: the visor
                // bar would stack its items and grow past the footprint it replaces.
                if let look = barLook, currentTeamStore.editBar == nil,
                    tabBarFootprint > 0, !dynamicTypeSize.isAccessibilitySize, !hasVerticalBar
                {
                    DepthVisorBar(
                        items: visorItems,
                        selection: onboarding.activeTab, look: look,
                        onChange: {
                            onboarding.activeTab = $0
                            if $0 == .feed { onboarding.didTap(.feedTab) }
                        }
                    )
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.top, DesignTokens.Spacing.xs)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: tabBarFootprint, alignment: .top)
                    .background { barBacking }
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Tab bar")
                    .accessibilitySortPriority(1)
                }
                // A vertical tab bar leaves only the bottom inset below the field, which
                // the visor bar's backing would otherwise have painted.
                if hasVerticalBar, onboarding.activeTab == .depthCharts,
                    currentTeamStore.fieldUnderTabBar != nil, currentTeamStore.editBar == nil
                {
                    barBacking
                        .frame(height: tabBarFootprint)
                        .allowsHitTesting(false)
                }
                // With a vertical tab bar the team page draws the edit bar itself.
                if let editBar = currentTeamStore.editBar, !hasVerticalBar {
                    DepthChartEditBar(
                        colors: currentTeamStore.colors,
                        isMotionReduced: editBar.isMotionReduced,
                        onReset: editBar.onReset,
                        onDone: editBar.onDone
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: editBar.tabBarInset, alignment: .top)
                    .background { barBacking }
                    .contentShape(Rectangle())
                    .transition(
                        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(
                DesignTokens.Motion.formation.respectingReduceMotion(reduceMotion),
                value: currentTeamStore.editBar != nil
            )
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .readsVerticalBar($hasVerticalBar)
    }
}

/// Reports the bottom safe-area inset inside a tab, which is the system tab bar's footprint.
private struct TabBarFootprintModifier: ViewModifier {
    @Binding var footprint: CGFloat

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) {
            $0.safeAreaInsets.bottom
        } action: { inset in
            footprint = inset
        }
    }
}
