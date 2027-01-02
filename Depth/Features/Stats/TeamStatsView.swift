import SwiftUI

// The Stats page overview: season picker, coach, the record hero with its pace against
// last season, one verified season story, the facts behind it (expanded inline), the
// defense's recent form when it stands out, and the lens rows that push the full ledger
// (`TeamStatsReferenceView`). Renders entirely from
// the cached `TeamStatsPage`; season selection is local state with no refetch. Owns a
// feature-local `TeamStatsViewModel` and loads lazily on first visit.
struct TeamStatsView: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewModel: TeamStatsViewModel
    @State private var showSeasonPicker = false
    @State private var evidenceExpanded = false
    @State private var scopeExpanded = false
    @State private var openLens: TeamStatsLens?
    @Environment(\.teamLook) private var look
    @State private var openCoaches: TeamCoachesDestination?
    @State private var profilePlayer: Player?
    @State private var openSeasonDetail: Int?
    @State private var detailPlayer: TeamSeasonPlayerLink?
    /// A scroll is dragging or settling; a revalidated page waits so it never moves under it.
    @State private var isScrolling = false
    private let repository: DepthRepository
    /// Stats fetches no uniform data of its own (lightweight read,
    /// invariant 5), so it reads the kit-resolved accent TeamDetailView publishes here
    /// instead — same store the tab tint and Schedule read.
    private let currentTeamStore: CurrentTeamStore
    private let isPastTeam: Bool

    private var pastTeamStore: CurrentTeamStore? { isPastTeam ? currentTeamStore : nil }

    /// Takes its view model rather than building one so the embedding team page can keep
    /// the selected season alive across page switches.
    init(
        viewModel: TeamStatsViewModel, repository: DepthRepository,
        currentTeamStore: CurrentTeamStore, isPastTeam: Bool
    ) {
        _viewModel = State(initialValue: viewModel)
        self.repository = repository
        self.currentTeamStore = currentTeamStore
        self.isPastTeam = isPastTeam
    }

    private static let rankStoryMethod =
        "Ranks compare NFL teams over the same span; line metrics rank only teams with enough charted plays. Records and points come from ESPN standings; EPA, yards allowed, sacks, takeaways and line metrics come from nflverse play-by-play, with pressure charted by FTN."

    private static let storylineMethod =
        "Regular season only, with per-game ranks across NFL teams. Records and points are counted from final scores in the nflverse schedule, and turnovers and EPA from nflverse team stats; the record's league position comes from ESPN standings."

    private var isInteracting: Bool {
        isScrolling || showSeasonPicker || openLens != nil || openCoaches != nil
            || profilePlayer != nil || openSeasonDetail != nil
    }

    var body: some View {
        content
            // The roster and schedule pages paint no explicit background, so they
            // render on the system dark bg (pure black under the app's forced dark scheme);
            // the stats page must match, or it reads as a slightly-navy island between the
            // other two pages. No explicit background here = the same surface they use.
            .tracksScreen(.statsOpened)
            .task { await viewModel.load() }
            .task(id: viewModel.selectedSeason) { await viewModel.loadSeasonExtras() }
            .task(id: look == nil ? nil : viewModel.selectedSeason) {
                if look != nil { await viewModel.loadLeagueStats() }
            }
            .refreshable { await viewModel.load(forceRefresh: true) }
            .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
            .onChange(of: isInteracting, initial: true) { _, held in
                viewModel.holdRevalidation(held)
            }
            .sheet(isPresented: $showSeasonPicker) {
                if let selectedSeason = viewModel.selectedSeason {
                    SeasonPickerSheet(
                        items: seasonPickerItems,
                        selectedSeason: selectedSeason,
                        accent: teamAccent,
                        identifierPrefix: "stats"
                    ) { season in
                        showSeasonPicker = false
                        viewModel.selectSeason(season)
                    }
                }
            }
            .navigationDestination(item: $openCoaches) { destination in
                TeamCoachesView(destination: destination)
                    .pastTeamChrome(pastTeamStore)
            }
            .navigationDestination(item: $openSeasonDetail) { season in
                if let detail = viewModel.seasonDetail(for: season) {
                    TeamSeasonDetailView(
                        detail: detail,
                        loadPlayers: { await viewModel.detailPlayers(ids: $0) },
                        onSelectPlayer: { detailPlayer = $0 }
                    )
                    // On the pushed page so Back from a profile returns to it.
                    .navigationDestination(item: $detailPlayer) { link in
                        PlayerProfileView(
                            player: link.player,
                            team: link.team,
                            kitColors: link.team.id == viewModel.teamId
                                ? currentTeamStore.colors : nil,
                            repository: repository,
                            standing: link.standing
                        )
                        .pastTeamChrome(pastTeamStore)
                    }
                    .pastTeamChrome(pastTeamStore)
                }
            }
            .navigationDestination(item: $openLens) { lens in
                if let stats = viewModel.selectedSeasonStats {
                    TeamStatsReferenceView(
                        lens: lens,
                        stats: stats,
                        ranks: ranks(for: stats),
                        allowed: viewModel.seasonHistory(stats.season)?.allowed,
                        leaders: viewModel.selectedSeasonLeaders,
                        storyMetricIds: storyMetricIds,
                        accent: uniformTint ?? teamAccent,
                        teamName: viewModel.page?.team.name,
                        teamId: viewModel.teamId,
                        league: viewModel.leagueStatsBySeason[stats.season],
                        onSelectPlayer: { profilePlayer = $0 }
                    )
                    // Declared on the pushed lens, not the overview, so the profile stacks on
                    // top of it and Back returns to the lens rather than replacing it.
                    .navigationDestination(item: $profilePlayer) { player in
                        PlayerProfileView(
                            player: player,
                            team: viewModel.page?.team,
                            kitColors: currentTeamStore.colors,
                            repository: repository
                        )
                        .pastTeamChrome(pastTeamStore)
                    }
                    .pastTeamChrome(pastTeamStore)
                }
            }
    }

    /// Read on each render so a flag flipped in Settings applies without reopening the page.
    private var showsStorylines: Bool {
        DepthEnvironment.featureFlags.isEnabled(.seasonStorylines)
    }

    private var storyline: TeamStoryline? {
        showsStorylines ? viewModel.selectedStoryline : nil
    }

    private var identity: TeamIdentity? {
        showsStorylines ? viewModel.selectedIdentity : nil
    }

    /// Ledger rows the overview's story cites, only when the story is this season's own.
    private var storyMetricIds: Set<String> {
        if let storyline { return storyline.metricIds }
        guard let story = viewModel.selectedStory, !story.isCarryover else { return [] }
        return story.story.metricIds
    }

    private var selectedStoryComparison: TeamSeasonComparison? {
        guard let story = viewModel.selectedStory?.story,
            let current = viewModel.seasons.first(where: { $0.season == story.season }),
            let prior = viewModel.seasons.first(where: { $0.season == story.season - 1 })
        else { return nil }
        return TeamSeasonComparison.compare(current: current, prior: prior)
    }

    private func seasonComparisonSection(_ comparison: TeamSeasonComparison) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text("SCORING PER GAME")
                .font(.caption.bold())
                .tracking(0.8)
                .foregroundStyle(chrome.faintText)
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    Text(String(comparison.currentSeason)).foregroundStyle(teamText)
                    Spacer()
                    Text(String(comparison.priorSeason)).foregroundStyle(
                        chrome.faintText)
                }
                .font(.caption2.bold())
            } else {
                HStack {
                    Spacer(minLength: 0)
                    Text(String(comparison.currentSeason)).foregroundStyle(teamText)
                        .frame(width: 56, alignment: .trailing)
                    Text(String(comparison.priorSeason)).foregroundStyle(
                        chrome.faintText
                    )
                    .frame(width: 56, alignment: .trailing)
                }
                .font(.caption2.bold())
            }
            comparisonRow(
                "Points scored", current: comparison.pointsForPerGame,
                prior: comparison.priorPointsForPerGame, comparison: comparison)
            comparisonRow(
                "Points allowed", current: comparison.pointsAgainstPerGame,
                prior: comparison.priorPointsAgainstPerGame, comparison: comparison)
            Text(
                verbatim:
                    "Through \(comparison.gamesPlayed) games; \(comparison.priorSeason) covered \(comparison.priorGamesPlayed) games."
            )
            .font(.caption2)
            .foregroundStyle(chrome.faintText)
        }
        .padding(DesignTokens.Spacing.md)
        .depthCard()
        .padding(.horizontal, DesignTokens.Spacing.md)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-story-season-comparison")
    }

    private func comparisonRow(
        _ label: String, current: Double, prior: Double, comparison: TeamSeasonComparison
    ) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text(label)
                        .font(.body.weight(.medium))
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                    HStack {
                        Text("\(comparison.currentSeason) · \(perGame(current))")
                            .foregroundStyle(teamText)
                        Spacer(minLength: DesignTokens.Spacing.sm)
                        Text("\(comparison.priorSeason) · \(perGame(prior))")
                            .foregroundStyle(chrome.mutedText)
                    }
                    .font(.body.monospacedDigit())
                }
            } else {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    Text(label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(perGame(current))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(teamText)
                        .frame(width: 56, alignment: .trailing)
                    Text(perGame(prior))
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(chrome.mutedText)
                        .frame(width: 56, alignment: .trailing)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(label). \(comparison.currentSeason): \(perGame(current)) points per game. \(comparison.priorSeason): \(perGame(prior)) points per game."
        )
    }

    private func passingLeaderContext(
        _ leaders: TeamPassingLeaderComparison, comparison: TeamSeasonComparison
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text("TEAM PASSING LEADERS")
                .font(.caption.bold())
                .tracking(0.8)
                .foregroundStyle(chrome.faintText)
            passingLeaderRow(leaders.current, season: comparison.currentSeason, accent: teamText)
            passingLeaderRow(
                leaders.prior, season: comparison.priorSeason, accent: chrome.mutedText
            )
        }
        .padding(DesignTokens.Spacing.md)
        .depthCard()
        .padding(.horizontal, DesignTokens.Spacing.md)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-story-passing-leaders")
    }

    private func passingLeaderRow(_ leader: Leader, season: Int, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: "\(season) · \(leader.name)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
            Text(verbatim: leader.line)
                .font(.caption)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func perGame(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    /// The accent that drives chips, DIFF (positive), and the next-game card border.
    /// `currentTeamStore` carries the kit-resolved color once TeamDetailView publishes
    /// it (web parity: `useKitColors`); falls back to this page's
    /// own team read while that hasn't happened yet (e.g. Stats opened before the
    /// roster page's snapshot has loaded for this team).
    /// The page's team accent, from the actively-picked kit when one is resolved, else this
    /// team's own. The ring color is a real kit color, the same one the field dots
    /// and the tab tint use, with legibility deliberately not gated.
    private var teamAccent: Color {
        if let colors = currentTeamStore.colors {
            return Color(hex: TeamSurfaces.mark(colors))
        }
        guard let page = viewModel.page else { return DesignTokens.Colors.accent }
        return Color(hex: TeamSurfaces.mark(page.team.colors.jersey))
    }

    /// `teamAccent` lightened until it stands out on the team's own ground, where a color such
    /// as the Bills' red sinks. Nil with the uniform look off.
    private var uniformTint: Color? {
        guard let look, let colors = currentTeamStore.colors ?? viewModel.page?.team.colors.jersey
        else { return nil }
        return Color(hex: look.headerGlyph(TeamSurfaces.mark(colors)))
    }

    /// The team's color for small type: `teamAccent` reads at the 3:1 mark bar, text needs 4.5:1.
    private var teamText: Color {
        if let colors = currentTeamStore.colors {
            return Color(hex: TeamSurfaces.text(colors))
        }
        guard let page = viewModel.page else { return DesignTokens.Colors.textPrimary }
        return Color(hex: TeamSurfaces.text(page.team.colors.jersey))
    }

    private var content: some View {
        contentStates.loadStateTransition(viewModel.loadState)
    }

    @ViewBuilder
    private var contentStates: some View {
        switch viewModel.loadState {
        case .loading:
            TeamStatsSkeleton()
                .accessibilityIdentifier("stats-loading")

        case .loaded:
            if let page = viewModel.page {
                statsContent(page)
            }

        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load stats", systemImage: "wifi.slash")
            } description: {
                Text(error.recoveryDescription)
            } actions: {
                Button("Try again") { Task { await viewModel.load() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("stats-retry")
            }
            .accessibilityIdentifier("stats-error")
        }
    }

    @ViewBuilder
    private func statsContent(_ page: TeamStatsPage) -> some View {
        if page.seasons.isEmpty && page.upcomingSeason == nil {
            // Web's "No stats available for this team yet." (lines 227-238) — an unknown
            // team or one with no ingested seasons and no off-season chip.
            ContentUnavailableView {
                Label("No Stats", systemImage: "chart.bar")
            } description: {
                Text("No stats available for this team yet.")
            }
            .accessibilityIdentifier("stats-empty")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    seasonPickerTrigger
                        // The roster and schedule pages start their content 16pt
                        // below the scroll top (`.padding(.vertical)` / `.padding()`);
                        // this page's first element is the trigger row, so it needs the
                        // same 16pt inset or it sits flush against the page switcher above.
                        // The uniform look's plain heading carries its own slack in its target.
                        .padding(.top, look == nil ? 16 : 0)
                    if viewModel.refreshFailed {
                        refreshFailedRow
                    }
                    if let look {
                        uniformOverview(page, look: look)
                    } else {
                        classicOverview(page)
                    }
                }
                .padding(.bottom, DesignTokens.Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("stats-content")
        }
    }

    @ViewBuilder
    private func classicOverview(_ page: TeamStatsPage) -> some View {
        teamNameBlock(
            page.team,
            coach: viewModel.selectedSeasonStats?.coach,
            incomingCoach: viewModel.isViewingCurrentOrUpcomingSeason
                ? page.incomingCoach : nil
        )
        if let active = viewModel.selectedSeasonStats {
            heroRecord(active)
        } else if let upcoming = viewModel.upcomingSeason {
            degradedUpcomingHero(upcoming)
        }
        if let identity {
            identitySection(identity)
        } else if let storyline {
            storylineSection(storyline)
            if !storyline.threads.isEmpty {
                threadEvidenceSection(storyline.threads)
            }
        } else if let overview = viewModel.selectedStory {
            storySection(overview)
            if !showsStorylines, let comparison = selectedStoryComparison {
                seasonComparisonSection(comparison)
                if let passing = viewModel.passingLeaderComparison(
                    for: comparison.currentSeason)
                {
                    passingLeaderContext(passing, comparison: comparison)
                }
            }
            evidenceSection(overview.story)
        }
        if let form = viewModel.selectedRecentForm {
            recentFormRow(form)
        }
        if viewModel.selectedSeasonStats != nil {
            lensRows
        }
    }

    // MARK: Uniform overview

    /// The uniform look's order: coach and record, the headline, scoring against last season
    /// and the four unit blocks on one screen, with everything else below them.
    @ViewBuilder
    private func uniformOverview(_ page: TeamStatsPage, look: TeamLook) -> some View {
        let stats = viewModel.selectedSeasonStats
        let played = stats.map(TeamSeasonStoryBuilder.games) ?? 0
        let leader = uniformLeaderHeadline(page)
        let headline = uniformHeadline(page, leader: leader)
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            uniformHeader(page, record: stats.map(record), look: look)
            if stats == nil, let upcoming = viewModel.upcomingSeason {
                Text(verbatim: "The \(String(upcoming)) season hasn't started.")
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            if let opener = viewModel.selectedSeasonOpener {
                openerLine(opener)
            }
            if let headline {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: headline.text)
                        .font(.title2.weight(.black))
                        .fontWidth(.condensed)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("stats-headline")
                    if let detail = headline.detail {
                        Text(verbatim: detail)
                            .font(.footnote)
                            .foregroundStyle(chrome.artMutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            // The season identity stays visible when a league-leading stat takes the
            // headline slot. When the identity itself is the headline, it is already shown.
            if leader != nil, let identity {
                Text(verbatim: identity.headline)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("stats-identity-supporting")
            }
            if let stats, let comparison = uniformComparison(stats) {
                UniformScoringTable(
                    comparison: comparison, header: Color(hex: look.highlight),
                    tint: uniformTint ?? teamAccent)
            }
            if let stats, played > 0 {
                let showRanks = played >= TeamSeasonStoryBuilder.minimumGamesForRanks
                UniformCallSheet(
                    sheet: StatsSheet(
                        stats: stats, ranks: ranks(for: stats), showRanks: showRanks),
                    headlineLineId: headline?.lineId, showRanks: showRanks,
                    onSeeAll: { openLens = $0 }
                )
                .padding(.top, DesignTokens.Spacing.xs)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        if let form = viewModel.selectedRecentForm {
            recentFormRow(form)
        }
        if let stats {
            uniformMore(stats, conference: page.team.conference)
        }
    }

    private func uniformHeader(
        _ page: TeamStatsPage, record: String?, look: TeamLook
    ) -> some View {
        let coach = viewModel.selectedSeasonStats?.coach
        let incoming =
            coach == nil && viewModel.isViewingCurrentOrUpcomingSeason ? page.incomingCoach : nil
        let detail =
            coach.map { "Head coach, \(ordinal($0.experience)) season" }
            ?? (incoming == nil ? "See who has led the team" : "Incoming head coach")
        return UniformStatsHeader(
            coachName: coach?.name ?? incoming?.name, coachDetail: detail, record: record,
            trim: look.trim,
            onCoaches: incoming != nil
                ? nil
                : {
                    guard let season = viewModel.selectedSeason else { return }
                    openCoaches = TeamCoachesDestination(season: season, coach: coach)
                })
    }

    /// A stat the team leads the league in, when the season has enough games to rank.
    private func uniformLeaderHeadline(_ page: TeamStatsPage) -> StatsHeadline? {
        guard let stats = viewModel.selectedSeasonStats,
            TeamSeasonStoryBuilder.games(stats) >= TeamSeasonStoryBuilder.minimumGamesForRanks
        else { return nil }
        return StatsHeadline.leader(
            stats: stats, prior: page.seasons.first { $0.season == stats.season - 1 },
            ranks: ranks(for: stats), isFinal: stats.season < page.currentSeason)
    }

    /// The leader headline, else the season identity, else the season's own story, else last
    /// season's until this one has enough games to rank.
    private func uniformHeadline(
        _ page: TeamStatsPage, leader: StatsHeadline?
    ) -> StatsHeadline? {
        if let leader {
            return leader
        }
        if let identity {
            return StatsHeadline(text: identity.headline, detail: identity.lastSeason)
        }
        if let storyline {
            return StatsHeadline(text: storyline.lead.headline, detail: storyline.lead.note)
        }
        guard let overview = viewModel.selectedStory else { return nil }
        let story = overview.story
        return StatsHeadline(
            text: story.headline,
            detail: overview.isCarryover
                ? "From \(story.season). New ranks start after two games."
                : "\(ordinal(story.lead.rank)) \(story.lockupLabel)")
    }

    private func uniformComparison(_ stats: TeamSeasonStats) -> TeamSeasonComparison? {
        viewModel.seasons.first { $0.season == stats.season - 1 }
            .flatMap { TeamSeasonComparison.compare(current: stats, prior: $0) }
    }

    /// Below the blocks: how the season compares, then the pages the blocks don't open.
    private func uniformMore(_ stats: TeamSeasonStats, conference: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text("More")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let pace = viewModel.selectedSeasonPace {
                    paceLine(pace)
                }
            }
            .padding(.bottom, DesignTokens.Spacing.sm)
            if showsStorylines, viewModel.seasonDetail(for: stats.season) != nil {
                uniformMoreRow(
                    "What's different from \(stats.season - 1)", identifier: "stats-identity-detail"
                ) { openSeasonDetail = stats.season }
            }
            ForEach([TeamStatsLens.record, .line, .leaders]) { lens in
                uniformMoreRow(
                    lens.title,
                    detail: lens == .record ? standingDetail(stats, conference: conference) : nil,
                    identifier: "stats-lens-row-\(lens.rawValue)"
                ) { openLens = lens }
            }
            scopeNote(
                "How these are measured",
                method: showsStorylines ? Self.storylineMethod : Self.rankStoryMethod)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.lg)
    }

    /// The Record row's note: how a finished season ended, or the current streak.
    private func standingDetail(_ stats: TeamSeasonStats, conference: String) -> String? {
        if let current = viewModel.currentSeason, stats.season < current {
            guard isPlayoffSeed(stats.playoffSeed, season: stats.season),
                let seed = stats.playoffSeed
            else { return "Missed playoffs" }
            return "\(seed) seed, \(conference)"
        }
        return displayStreak(stats.streak)
    }

    private func uniformMoreRow(
        _ title: String, detail: String? = nil, identifier: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text(verbatim: title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: DesignTokens.Spacing.sm)
                if let detail {
                    Text(verbatim: detail)
                        .font(.subheadline)
                        .foregroundStyle(chrome.artMutedText)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(chrome.artMutedText)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderDefault) }
        .accessibilityIdentifier(identifier)
    }

    /// Opens the season-picker sheet. Replaced the old horizontally-scrolling chip row —
    /// that pattern stopped scaling once team_stats ingest landed seasons back to 1999
    /// (~25+ entries no longer fit a swipeable strip).
    private var seasonPickerTrigger: some View {
        SeasonPickerTrigger(
            season: viewModel.selectedSeason,
            identifier: "stats-season-trigger",
            isHistorical: viewModel.isViewingPastSeason,
            onBackToCurrent: viewModel.backToCurrentSeason
        ) {
            showSeasonPicker = true
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
    }

    private var seasonPickerItems: [SeasonPickerItem] {
        var items: [SeasonPickerItem] = []
        if viewModel.hasUpcomingChip, let upcoming = viewModel.upcomingSeason {
            items.append(SeasonPickerItem(season: upcoming, isUpcoming: true))
        }
        items += viewModel.seasons.map { stats in
            SeasonPickerItem(
                season: stats.season,
                isUpcoming: viewModel.upcomingSeasonHasRealRow
                    && stats.season == viewModel.upcomingSeason
            )
        }
        return items
    }

    /// Web parity: the eyebrow and the season-scoped coach are one block above the hero
    /// record, not a labelled section further down the page.
    private func teamNameBlock(
        _ team: Team, coach: TeamSeasonCoach?, incomingCoach: TeamIncomingCoach?
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            StatsEyebrow(text: "\(team.city.uppercased()) \(team.name.uppercased())")
            if let coach {
                coachTrigger(coach)
            } else if let incomingCoach {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: incomingCoach.name)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text("HEAD COACH · INCOMING")
                        .font(.caption.bold())
                        .tracking(0.6)
                        .foregroundStyle(teamText)
                }
                .padding(.top, 11)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("stats-coach")
            } else {
                Button {
                    guard let season = viewModel.selectedSeason else { return }
                    openCoaches = TeamCoachesDestination(season: season, coach: nil)
                } label: {
                    HStack {
                        Text("COACHES")
                            .font(.caption.bold())
                            .tracking(0.6)
                            .foregroundStyle(teamText)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(chrome.artFaintText)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows coaches")
                .accessibilityIdentifier("stats-coaches-empty-trigger")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.md)
    }

    private func coachTrigger(_ coach: TeamSeasonCoach) -> some View {
        Button {
            guard let season = viewModel.selectedSeason else { return }
            openCoaches = TeamCoachesDestination(season: season, coach: coach)
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: coach.name)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text(verbatim: "HEAD COACH · \(ordinal(coach.experience).uppercased()) SEASON")
                        .font(.caption.bold())
                        .tracking(0.6)
                        .foregroundStyle(teamText)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: DesignTokens.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(chrome.artFaintText)
            }
            .padding(.top, 11)
            .padding(.bottom, DesignTokens.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows coaches")
        .accessibilityIdentifier("stats-coach")
    }

    /// Shared "hero section" container: horizontal inset + bottom hairline +
    /// fixed bottom spacing, used by both `heroRecord` and `degradedUpcomingHero` — they
    /// used to repeat this chrome and had drifted (bottom padding 18 vs 22, borderInput
    /// vs a wider inset). One container, one value, applied to both.
    private func heroSection(@ViewBuilder content: () -> some View) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.lg)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(DesignTokens.Colors.borderInput)
                    .frame(height: 1)
                    .padding(.horizontal, DesignTokens.Spacing.md)
            }
    }

    /// Web's hero record: the record at display size with streak, league rank, and
    /// playoff seed stacked to its right. The playoff line is suppressed for a season
    /// that has not finished — `playoffSeed` is 0 for a team that missed, so rendering it
    /// mid-season would falsely claim they already had.
    private func heroRecord(_ stats: TeamSeasonStats) -> some View {
        heroSection {
            let layout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                layout {
                    Text(verbatim: record(stats))
                        .font(.largeTitle.weight(.black))
                        .rollingValue(record(stats))
                        .accessibilityIdentifier("stats-record")
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: DesignTokens.Spacing.md)
                    }
                    VStack(alignment: .trailing, spacing: 1) {
                        if let streak = displayStreak(stats.streak) {
                            Text(verbatim: streak)
                                .font(.footnote.bold())
                                .foregroundStyle(teamText)
                        }
                        if let caption = teamStatsRankLabel(
                            ranks(for: stats)?.winPercent, lastRank: leagueSize,
                            qualifier: .overall,
                            tied: ranks(for: stats)?.tiedMetrics.contains("winPercent") ?? false
                        ) {
                            Text(verbatim: caption)
                                .font(.caption.bold())
                                .foregroundStyle(chrome.artMutedText)
                        }
                        if let current = viewModel.currentSeason, stats.season < current,
                            let team = viewModel.page?.team
                        {
                            Text(verbatim: playoffLine(stats, conference: team.conference))
                                .font(.caption)
                                .foregroundStyle(chrome.artFaintText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("stats-hero-meta")
                }
                if let pace = viewModel.selectedSeasonPace {
                    paceLine(pace)
                }
                if let opener = viewModel.selectedSeasonOpener {
                    openerLine(opener)
                }
            }
            .padding(.top, DesignTokens.Spacing.sm)
        }
    }

    /// "+2 wins on 2025 through 11 games (6-5)", the signed lead in the win/loss color.
    private func paceLine(_ pace: TeamSeasonPace) -> some View {
        let leadColor =
            pace.winDelta > 0 ? chrome.artWin : chrome.artInjured
        let lead = pace.lead.map {
            Text(verbatim: "\($0) ").bold().foregroundStyle(leadColor)
        }
        return ((lead ?? Text(verbatim: "")) + Text(verbatim: pace.detail))
            .font(.subheadline)
            .foregroundStyle(DesignTokens.Colors.textSecondary)
            .accessibilityIdentifier("stats-pace")
    }

    private func openerLine(_ opener: TeamSeasonOpener) -> some View {
        Text(verbatim: opener.summary)
            .font(.subheadline)
            .foregroundStyle(DesignTokens.Colors.textSecondary)
            .accessibilityIdentifier("stats-opener")
    }

    private func playoffLine(_ stats: TeamSeasonStats, conference: String) -> String {
        guard isPlayoffSeed(stats.playoffSeed, season: stats.season),
            let seed = stats.playoffSeed
        else {
            return "MISSED PLAYOFFS · \(conference)"
        }
        return "SEED \(seed) · \(conference)"
    }

    /// This team's ranks for a season. Absent until that season's slim stat file
    /// resolves, and absent for a season with no games played — a rank off an empty
    /// record is noise.
    private func ranks(for stats: TeamSeasonStats) -> TeamStatsRanks? {
        let played = stats.overallWins + stats.overallLosses + stats.overallTies
        guard played > 0 else { return nil }
        return viewModel.ranks(for: stats.season)
    }

    /// League size, so a last-place rank reads "Last in NFL" rather than "32nd most".
    /// Web passes `teams.length` here; this page never loads the full team list, and the
    /// NFL has been 32 teams since 2002 — the earliest season team_stats carries.
    private var leagueSize: Int { 32 }

    // MARK: Refresh failure

    /// A failed refresh over stats already on screen: keep them, say so, offer a retry.
    private var refreshFailedRow: some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            Text("Showing saved stats. Couldn't refresh.")
                .font(.footnote)
                .foregroundStyle(chrome.artMutedText)
            Spacer(minLength: 0)
            Button {
                Task { await viewModel.load() }
            } label: {
                Text("Retry")
                    .font(.footnote.bold())
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("stats-refresh-retry")
        }
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderDefault) }
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderDefault) }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.sm)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-refresh-failed")
    }

    // MARK: Story

    /// The overview's one verified story: overline, headline, the rank that earns it, and
    /// a scope line that opens how it is measured.
    private func storySection(_ overview: TeamStatsOverviewStory) -> some View {
        let story = overview.story
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: overview.isCarryover ? carryoverOverline(story) : "SEASON IDENTITY")
                .font(.caption.bold())
                .tracking(1.0)
                .foregroundStyle(
                    overview.isCarryover ? chrome.artFaintText : teamText)
            Text(verbatim: story.headline)
                .font(.title2.weight(.black))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DesignTokens.Spacing.sm)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("stats-story-headline")
            lockup(story)
                .padding(.top, DesignTokens.Spacing.md)
            if overview.isCarryover, let selected = viewModel.selectedSeason {
                Text(verbatim: "\(selected) ranks start after two games.")
                    .font(.footnote)
                    .foregroundStyle(chrome.artMutedText)
                    .padding(.top, DesignTokens.Spacing.md)
            }
            scopeNote(story.scope, method: Self.rankStoryMethod)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DesignTokens.Spacing.lg)
        .padding(.bottom, DesignTokens.Spacing.xs)
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderInput) }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-story")
    }

    private func carryoverOverline(_ story: TeamSeasonStory) -> String {
        "LAST SEASON · \(story.season)\(story.isFinal ? " FINAL" : "")"
    }

    private func lockup(_ story: TeamSeasonStory) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DesignTokens.Spacing.md))
        return layout {
            Text(verbatim: ordinal(story.lead.rank))
                .font(.title.weight(.black))
                .monospacedDigit()
                .rollingValue(story.lead.rank)
                .foregroundStyle(teamText)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: story.lockupLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                if let context = story.leadContext {
                    Text(verbatim: context)
                        .font(.caption)
                        .foregroundStyle(chrome.artFaintText)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("stats-story-lockup")
    }

    /// The sample and comparison group, opening how they are measured.
    @ViewBuilder
    private func scopeNote(_ scope: String, method: String) -> some View {
        scopeButton(scope)
        if scopeExpanded {
            Text(verbatim: method)
                .font(.caption)
                .foregroundStyle(chrome.artMutedText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, DesignTokens.Spacing.sm)
                .accessibilityIdentifier("stats-story-method")
        }
    }

    private func scopeButton(_ scope: String) -> some View {
        Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                scopeExpanded.toggle()
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "info.circle")
                Text(verbatim: scope)
                    .multilineTextAlignment(.leading)
            }
            .font(.caption)
            .foregroundStyle(chrome.artFaintText)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, DesignTokens.Spacing.xs)
        .accessibilityHint(
            scopeExpanded ? "Hides how this is measured" : "Shows how this is measured"
        )
        .accessibilityIdentifier("stats-story-scope")
    }

    // MARK: Identity

    /// Season Identity as the whole team: the identity sentence, one rank row per notable
    /// unit, the record, and one footnote for the other storylines and the sample.
    private func identitySection(_ identity: TeamIdentity) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("SEASON IDENTITY")
                    .font(.caption.bold())
                    .tracking(1.0)
                    .foregroundStyle(teamText)
                Text(verbatim: identity.headline)
                    .font(.title2.weight(.black))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("stats-identity-headline")
                if let lastSeason = identity.lastSeason {
                    Text(verbatim: lastSeason)
                        .font(.subheadline)
                        .foregroundStyle(chrome.artMutedText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, DesignTokens.Spacing.xs)
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.md)
            ForEach(Array(identity.rows.enumerated()), id: \.offset) { index, row in
                identityRow(row)
                    .accessibilityIdentifier("stats-identity-row-\(index)")
            }
            if let stats = viewModel.selectedSeasonStats {
                identityRecordRow(record(stats))
                    .accessibilityIdentifier("stats-identity-record")
            }
            if let season = viewModel.selectedSeason {
                identityDetailLink(season)
            }
            VStack(alignment: .leading, spacing: 0) {
                scopeNote(viewModel.identityFootnote(identity), method: Self.storylineMethod)
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DesignTokens.Spacing.lg)
        .padding(.bottom, DesignTokens.Spacing.xs)
        .overlay(alignment: .bottom) {
            hairline(DesignTokens.Colors.borderInput)
                .padding(.horizontal, DesignTokens.Spacing.md)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-identity")
    }

    private func identityRow(_ row: TeamIdentityRow) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: row.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                Text(verbatim: row.perGame)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(chrome.artFaintText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RankTrack(rank: row.rank, tint: DesignTokens.Colors.textPrimary, showsMidpoint: true)
                .frame(width: 120)
            Text(verbatim: row.rankText)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .frame(minWidth: stacked ? 0 : 56, alignment: .trailing)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderStrong) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label), \(row.perGame), \(row.rankText)")
    }

    private func identityRecordRow(_ record: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
            Text("Record")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: record)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(DesignTokens.Colors.textPrimary)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderStrong) }
        .accessibilityElement(children: .combine)
    }

    private func identityDetailLink(_ season: Int) -> some View {
        Button {
            openSeasonDetail = season
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text(verbatim: "What's different from \(season - 1)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(chrome.artFaintText)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.vertical, DesignTokens.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderStrong) }
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderStrong) }
        .accessibilityIdentifier("stats-identity-detail")
    }

    // MARK: Storyline

    /// Season Identity from the stat file's signals: the lead sentence, its numbers as
    /// hairline rows, one line per thread, and the sample they cover.
    private func storylineSection(_ storyline: TeamStoryline) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("SEASON IDENTITY")
                    .font(.caption.bold())
                    .tracking(1.0)
                    .foregroundStyle(teamText)
                Text(verbatim: storyline.lead.headline)
                    .font(.title2.weight(.black))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .padding(.bottom, DesignTokens.Spacing.sm)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("stats-story-headline")
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            ForEach(Array(storyline.lead.rows.enumerated()), id: \.offset) { index, row in
                storylineRow(row)
                    .accessibilityIdentifier("stats-storyline-row-\(index)")
            }
            VStack(alignment: .leading, spacing: 0) {
                if let note = storyline.lead.note {
                    Text(verbatim: note)
                        .font(.caption)
                        .foregroundStyle(chrome.artMutedText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, DesignTokens.Spacing.sm)
                        .accessibilityIdentifier("stats-storyline-note")
                }
                ForEach(Array(storyline.threads.enumerated()), id: \.offset) { index, thread in
                    threadButton(thread)
                        .accessibilityIdentifier("stats-storyline-thread-\(index)")
                }
                scopeNote(storyline.scope, method: Self.storylineMethod)
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DesignTokens.Spacing.lg)
        .padding(.bottom, DesignTokens.Spacing.xs)
        .overlay(alignment: .bottom) {
            hairline(DesignTokens.Colors.borderInput)
                .padding(.horizontal, DesignTokens.Spacing.md)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-story")
    }

    /// Full bleed: the divider and the row run edge to edge, with only the text inset.
    private func storylineRow(_ row: TeamStorylineRow) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm))
        return layout {
            Text(verbatim: row.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: row.value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            Text(verbatim: row.rank ?? "")
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(teamText)
                .frame(minWidth: stacked ? 0 : 56, alignment: .trailing)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderStrong) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [row.label, row.value, row.rank].compactMap { $0 }.joined(separator: ", "))
    }

    private func threadButton(_ thread: TeamStorylinePhrase) -> some View {
        Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                evidenceExpanded = true
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
                Circle()
                    .fill(teamAccent)
                    .frame(width: 6, height: 6)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 2 }
                Text(verbatim: thread.line)
                    .font(.body.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the numbers behind it")
    }

    /// "Behind the story" for a storyline: each thread's own numbers.
    private func threadEvidenceSection(_ threads: [TeamStorylinePhrase]) -> some View {
        let count = threads.reduce(0) { $0 + $1.rows.count }
        return VStack(alignment: .leading, spacing: 0) {
            evidenceToggle(count: count)
                .padding(.horizontal, DesignTokens.Spacing.md)
            if evidenceExpanded {
                ForEach(Array(threads.enumerated()), id: \.offset) { _, thread in
                    Text(verbatim: thread.line)
                        .font(.caption.bold())
                        .foregroundStyle(chrome.artFaintText)
                        .padding(.horizontal, DesignTokens.Spacing.md)
                        .padding(.top, DesignTokens.Spacing.md)
                        .padding(.bottom, DesignTokens.Spacing.sm)
                    ForEach(Array(thread.rows.enumerated()), id: \.offset) { _, row in
                        storylineRow(row)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-evidence")
    }

    // MARK: Evidence

    /// "Behind the story": the facts that earn the headline, expanded in place.
    private func evidenceSection(_ story: TeamSeasonStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            evidenceToggle(count: story.evidence.count)
            if evidenceExpanded {
                rankLegend(story)
                ForEach(story.evidence) { fact in
                    evidenceRow(fact)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-evidence")
    }

    private func evidenceToggle(count: Int) -> some View {
        Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                evidenceExpanded.toggle()
            }
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text("Behind the story")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Spacer(minLength: DesignTokens.Spacing.sm)
                Text(verbatim: "\(count) \(count == 1 ? "STAT" : "STATS")")
                    .font(.caption.bold())
                    .tracking(0.6)
                    .foregroundStyle(chrome.artFaintText)
                Image(systemName: evidenceExpanded ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(chrome.artFaintText)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderSubtle) }
        .accessibilityValue(evidenceExpanded ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("stats-evidence-toggle")
    }

    private func rankLegend(_ story: TeamSeasonStory) -> some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            HStack(spacing: 6) {
                Circle().fill(teamAccent).frame(width: 8, height: 8)
                Text(verbatim: String(story.season))
            }
            if story.evidence.contains(where: { $0.priorRank != nil }) {
                HStack(spacing: 6) {
                    Circle().strokeBorder(chrome.artFaintText, lineWidth: 1)
                        .frame(width: 8, height: 8)
                    Text(verbatim: String(story.season - 1))
                }
            }
            Spacer(minLength: 0)
            Text("1st ← NFL rank → last")
        }
        .font(.caption2)
        .foregroundStyle(chrome.artFaintText)
        .padding(.top, DesignTokens.Spacing.sm)
        .accessibilityHidden(true)
    }

    private func evidenceRow(_ fact: TeamStoryFact) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm))
        let rankText =
            ordinal(fact.rank) + (fact.priorRank.map { " · was \(ordinal($0))" } ?? "")
        return VStack(alignment: .leading, spacing: 6) {
            layout {
                Text(verbatim: fact.label)
                    .font(.body.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: DesignTokens.Spacing.sm)
                }
                Text(verbatim: fact.display)
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }
            RankTrack(
                rank: fact.rank, priorRank: fact.priorRank, population: fact.population,
                tint: teamAccent)
            layout {
                Text(verbatim: fact.blurb)
                    .font(.caption)
                    .foregroundStyle(chrome.artFaintText)
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: DesignTokens.Spacing.sm)
                }
                Text(verbatim: rankText)
                    .font(.caption.bold())
                    .foregroundStyle(teamText)
            }
        }
        .padding(.vertical, DesignTokens.Spacing.md)
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderSubtle) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(fact.label), \(fact.display), \(ordinal(fact.rank)) of \(fact.population)"
                + (fact.priorRank.map { ", \(ordinal($0)) last season" } ?? "")
        )
        .accessibilityIdentifier("stats-evidence-\(fact.id)")
    }

    // MARK: Recent form

    /// The defense over its most recent games, only when that window ranks top or bottom
    /// five.
    private func recentFormRow(_ form: TeamRecentForm) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: form.overline)
                .font(.caption.bold())
                .tracking(1.0)
                .foregroundStyle(chrome.artFaintText)
            Text(verbatim: form.headline)
                .font(.body.weight(.semibold))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: form.detail)
                .font(.caption)
                .foregroundStyle(chrome.artMutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DesignTokens.Spacing.md)
        .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderSubtle) }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("stats-recent-form")
    }

    // MARK: Lens rows

    /// The reference layer's entry points: one row per lens, each pushing the ledger.
    private var lensRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SEASON STATS")
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(chrome.artFaintText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, DesignTokens.Spacing.sm)
                .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderDefault) }
            ForEach(TeamStatsLens.visible(uniformLook: false)) { lens in
                Button {
                    openLens = lens
                } label: {
                    HStack(spacing: DesignTokens.Spacing.sm) {
                        Text(lens.title)
                            .font(.body.weight(.medium))
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                        Spacer(minLength: DesignTokens.Spacing.sm)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(chrome.artFaintText)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderSubtle) }
                .accessibilityIdentifier("stats-lens-row-\(lens.rawValue)")
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.lg)
    }

    private func hairline(_ color: Color) -> some View {
        Rectangle().fill(color).frame(height: 1)
    }

    private func degradedUpcomingHero(_ upcoming: Int) -> some View {
        heroSection {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "\(upcoming) season upcoming")
                    .font(.title.bold())
                    .padding(.top, DesignTokens.Spacing.sm)
                    .padding(.bottom, DesignTokens.Spacing.xs)
                Text("No games played yet this season")
                    .font(.caption)
                    .foregroundStyle(chrome.artFaintText)
                if let opener = viewModel.selectedSeasonOpener {
                    openerLine(opener)
                        .padding(.top, DesignTokens.Spacing.sm)
                }
                Text(verbatim: "\(upcoming) SEASON · NOT YET STARTED")
                    .font(.caption2)
                    .tracking(0.6)
                    .foregroundStyle(chrome.faintestText)
                    .padding(.top, DesignTokens.Spacing.md)
            }
        }
    }

    private func record(_ stats: TeamSeasonStats) -> String {
        if stats.overallTies != 0 {
            return "\(stats.overallWins)-\(stats.overallLosses)-\(stats.overallTies)"
        }
        return "\(stats.overallWins)-\(stats.overallLosses)"
    }

}

/// The coach values captured when the Stats coach block is tapped, so a season change or
/// refresh underneath cannot alter an open Coaches screen.
private struct TeamCoachesDestination: Hashable {
    let season: Int
    let coach: TeamSeasonCoach?

    func hash(into hasher: inout Hasher) {
        hasher.combine(season)
        hasher.combine(coach?.name)
        hasher.combine(coach?.experience)
    }
}

/// One season's coaching staff, listed by role.
private struct TeamCoachesView: View {
    @Environment(\.depthChrome) private var chrome
    let destination: TeamCoachesDestination

    private struct Entry: Identifiable {
        let id: String
        let role: String
        let name: String
        let experience: Int?
    }

    private var entries: [Entry] {
        guard let coach = destination.coach else { return [] }
        return [
            Entry(
                id: "head-coach", role: "Head coach", name: coach.name,
                experience: coach.experience)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StatsEyebrow(text: "\(destination.season) SEASON")
                .padding(DesignTokens.Spacing.md)
                .accessibilityIdentifier("coaches-season")
            if entries.isEmpty {
                ContentUnavailableView(
                    "No Coaches", systemImage: "person.2",
                    description: Text("No coaches listed for this season.")
                )
                .accessibilityIdentifier("coaches-empty")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(entries) { entry in
                            row(entry)
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .padding(.bottom, DesignTokens.Spacing.xl)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .depthGround()
        .publishesGround()
        .navigationTitle("Coaches")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: entry.role.uppercased())
                .font(.caption.bold())
                .tracking(0.6)
                .foregroundStyle(chrome.faintText)
            Text(verbatim: entry.name)
                .font(.title3.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            if let experience = entry.experience {
                Text(verbatim: "\(ordinal(experience)) season")
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DesignTokens.Spacing.md)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("coaches-entry-\(entry.id)")
    }
}

#Preview("Coaches") {
    NavigationStack {
        TeamCoachesView(
            destination: TeamCoachesDestination(
                season: 2025, coach: TeamSeasonCoach(name: "Sample Coach", experience: 2)))
    }
    .preferredColorScheme(.dark)
}

#Preview("Coaches, empty") {
    NavigationStack {
        TeamCoachesView(destination: TeamCoachesDestination(season: 2025, coach: nil))
    }
    .preferredColorScheme(.dark)
}

/// The one eyebrow style shared by the team-name block and the footer ticker —
/// caption2.bold, tracking 0.8, textMuted.
private struct StatsEyebrow: View {
    @Environment(\.depthChrome) private var chrome
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.caption2.bold())
            .tracking(0.8)
            .foregroundStyle(chrome.mutedText)
    }
}

/// Placeholder bars sized to the overview's real layout, so content does not jump in.
private struct TeamStatsSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            bar(120, 32)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                bar(140, 10)
                bar(160, 20)
                bar(180, 10)
            }
            .padding(.top, DesignTokens.Spacing.lg)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                bar(128, 40)
                bar(220, 12)
            }
            .padding(.vertical, DesignTokens.Spacing.lg)
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                bar(110, 10)
                bar(nil, 22)
                bar(240, 22)
                bar(180, 28).padding(.top, DesignTokens.Spacing.sm)
            }
            .padding(.vertical, DesignTokens.Spacing.lg)
            ForEach(0..<4, id: \.self) { _ in
                bar(120, 14).frame(minHeight: 52)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading stats")
    }

    private func bar(_ width: CGFloat?, _ height: CGFloat) -> some View {
        Capsule()
            .fill(DesignTokens.Colors.surfacePlaceholder)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}
