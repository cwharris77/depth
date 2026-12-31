import SwiftUI

// Native schedule destination. The view owns only its feature-local observable state;
// every public read remains behind DepthRepository. A grid adapts to Dynamic Type and
// screen width instead of relying on fixed card geometry. When `isEmbedded` (round-4
// page switcher), the pushed-destination chrome is suppressed: the shared nav bar keeps
// the team identity, and the view renders as just the content column.
struct ScheduleView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.teamLook) private var look
    @State private var viewModel: ScheduleViewModel
    @State private var showSeasonPicker = false
    /// Non-nil while the league bracket covers the screen.
    @State private var bracket: PlayoffBracketViewModel?
    @State private var playoffs: PlayoffPictureViewModel?
    /// A scroll is dragging or settling; a revalidated schedule waits so it never moves under it.
    @State private var isScrolling = false
    private let isEmbedded: Bool
    /// Schedule fetches no team/uniform data of its own (lightweight read), so it reads the
    /// kit-resolved accent TeamDetailView publishes here instead — same store the tab tint and
    /// Stats read, so a kit pick on the roster page is reflected here without a page reload.
    private let currentTeamStore: CurrentTeamStore
    /// Web parity — tapping a played/upcoming game card opens the compare view
    /// for this team and that game's opponent (the web card's
    /// `Link` into `/compare`). nil is a no-op tap (used by nothing today, but keeps the
    /// callback optional rather than forcing every call site to supply one).
    private let onSelectOpponent: ((Team) -> Void)?

    /// Takes its view model rather than building one so the embedding team page can keep
    /// the selected season and phase alive across page switches.
    init(
        viewModel: ScheduleViewModel,
        currentTeamStore: CurrentTeamStore,
        isEmbedded: Bool = false,
        onSelectOpponent: ((Team) -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.currentTeamStore = currentTeamStore
        self.isEmbedded = isEmbedded
        self.onSelectOpponent = onSelectOpponent
    }

    /// Falls back to the app's own accent before any team has resolved a color this
    /// session, mirroring RootTabView's identical fallback for the same store.
    /// The season-chip row's accent: the ring color — a real kit color, the same
    /// one the field dots and the tab tint use, with legibility deliberately not gated.
    private var teamAccent: Color {
        currentTeamStore.colors.map { Color(hex: TeamSurfaces.mark($0)) }
            ?? DesignTokens.Colors.accent
    }

    private func refreshPlayoffs() async {
        guard DepthEnvironment.isBracketRedesignEnabled, !viewModel.isPastSeason else { return }
        await DepthEnvironment.playoffPicture.refresh(force: true)
    }

    private var isInteracting: Bool { isScrolling || showSeasonPicker }

    var body: some View {
        Group {
            if isEmbedded {
                content
            } else {
                content
                    .navigationTitle("Schedule")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .onAppear { DepthEnvironment.onboarding.pageDidAppear(.schedule) }
        .tracksScreen(.scheduleOpened)
        .task { await viewModel.load() }
        .refreshable {
            async let playoffs: Void = refreshPlayoffs()
            await viewModel.load(forceRefresh: true)
            await playoffs
        }
        .refreshesPlayoffPicture(!viewModel.isPastSeason)
        .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
        .onChange(of: isInteracting, initial: true) { _, held in viewModel.holdRevalidation(held) }
        .fullScreenCover(item: $bracket) { PlayoffBracketScreen(viewModel: $0) }
        .fullScreenCover(item: $playoffs) { PlayoffPictureScreen(viewModel: $0) }
        .sheet(isPresented: $showSeasonPicker) {
            // `defaultSeason != nil` rather than a binding: the value itself is unused here
            // (seasonOptions already derives from it and is empty without it), it is only the
            // gate that a season range exists at all.
            if viewModel.defaultSeason != nil, let selectedSeason = viewModel.selectedSeason {
                SeasonPickerSheet(
                    items: viewModel.seasonOptions.map { SeasonPickerItem(season: $0) },
                    selectedSeason: selectedSeason,
                    accent: teamAccent,
                    identifierPrefix: "schedule"
                ) { season in
                    showSeasonPicker = false
                    Task { await viewModel.selectSeason(season) }
                }
            }
        }
    }

    private var content: some View {
        contentStates.loadStateTransition(viewModel.loadState)
    }

    @ViewBuilder
    private var contentStates: some View {
        switch viewModel.loadState {
        case .loading:
            ProgressView("Loading schedule…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("schedule-loading")

        case .loaded:
            if let schedule = viewModel.schedule {
                scheduleContent(schedule)
            }

        case .empty:
            ContentUnavailableView {
                Label("No Schedule", systemImage: "calendar.badge.exclamationmark")
            } description: {
                Text("No regular-season schedule is available for this season.")
            } actions: {
                if viewModel.showsSeasonPicker {
                    seasonPicker
                }
            }
            .accessibilityIdentifier("schedule-empty")

        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load schedule", systemImage: "wifi.slash")
            } description: {
                Text(error.recoveryDescription)
            } actions: {
                Button("Retry") { Task { await viewModel.load() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("schedule-retry")
                if viewModel.showsSeasonPicker {
                    seasonPicker
                }
            }
            .accessibilityIdentifier("schedule-error")
        }
    }

    private func scheduleContent(_ schedule: TeamSchedule) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.refreshFailed { RefreshFailedBanner() }
                seasonPicker
                // Canvas 1a: phase tabs share the roster page's underline row (not the
                // filled page-switcher pill), so the two levels of navigation read apart.
                DepthTabBar(
                    options: SchedulePhase.allCases.map {
                        DepthSegmentedOption(
                            value: $0, label: look == nil ? $0.title : $0.title.capitalized,
                            identifier: "schedule-phase-\($0.rawValue)")
                    },
                    selection: viewModel.phase,
                    onChange: { viewModel.phase = $0 },
                    activeColor: look.map { Color(hex: $0.underline) } ?? teamAccent,
                    look: look
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .bottom) {
                    Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
                }

                switch viewModel.phase {
                case .preseason:
                    gameGrid(
                        schedule.preseason,
                        emptyMessage: "No preseason games are available for this season.")
                case .regular:
                    // Below the tabs, so they stay put from one phase to the next.
                    if look != nil, !viewModel.isPastSeason,
                        let next = schedule.nextGame(now: Date()), let opponent = next.opponent
                    {
                        nextGameCard(next, opponent: opponent)
                    }
                    gameGrid(
                        schedule.games,
                        emptyMessage: "No regular-season schedule is available for this season.")
                case .playoffs:
                    playoffsContent(schedule)
                }
            }
            .padding()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("schedule-content")
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private func nextGameCard(_ game: ScheduleGame, opponent: Team) -> some View {
        let card = NextGameCard(
            game: game, teamId: viewModel.teamId, teamColors: currentTeamStore.colors,
            dateLabel: ScheduleKickoffFormatter.dateLabel(for: game) ?? "Date unavailable")
        if let onSelectOpponent {
            Button {
                onSelectOpponent(opponent)
            } label: {
                card
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the matchup comparison")
        } else {
            card
        }
    }

    @ViewBuilder
    private func playoffsContent(_ schedule: TeamSchedule) -> some View {
        if viewModel.playoffsState == .notStarted, let picture = playoffCardPicture {
            // Where the team stands today is the whole tab until it has games to show.
            if picture.isProjected {
                Text("The playoffs haven’t started. Here’s where things stand today.")
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            PlayoffEntryCard(
                picture: picture, teamId: viewModel.teamId, identifier: "schedule-playoff-card"
            ) { playoffs = $0 }
        } else {
            if DepthEnvironment.featureFlags.isEnabled(.playoffBracket) {
                bracketButton(season: schedule.season)
            }
            playoffsRun(schedule)
        }
    }

    @ViewBuilder
    private func playoffsRun(_ schedule: TeamSchedule) -> some View {
        switch viewModel.playoffsState {
        case .run(let run):
            PostseasonRunView(
                run: run,
                season: schedule.season,
                standing: [schedule.conference, schedule.regularSeasonRecord].compactMap { $0 }
                    .joined(separator: " · "),
                accent: teamAccent,
                teamId: viewModel.teamId,
                colors: currentTeamStore.colors
            )
        case .missed:
            ContentUnavailableView {
                Label("Missed the playoffs", systemImage: "flag.checkered")
            } description: {
                Text(
                    verbatim:
                        "Finished \(schedule.regularSeasonRecord) in the \(schedule.season) regular season."
                )
            }
            .accessibilityIdentifier("schedule-playoffs-empty")
        case .notStarted:
            ContentUnavailableView {
                Label("Playoffs haven't started", systemImage: "calendar.badge.clock")
            } description: {
                Text(
                    verbatim:
                        "The \(schedule.season) postseason begins after the regular season ends.")
            }
            .accessibilityIdentifier("schedule-playoffs-upcoming")
        case nil:
            EmptyView()
        }
    }

    private var playoffCardPicture: PlayoffPicture? {
        viewModel.isPastSeason ? nil : DepthEnvironment.playoffCardPicture
    }

    private func bracketButton(season: Int) -> some View {
        Button {
            if DepthEnvironment.isBracketRedesignEnabled {
                playoffs = DepthEnvironment.playoffPicture.viewModel(
                    season: season, teamId: viewModel.teamId)
            } else {
                bracket = viewModel.bracketViewModel(season: season)
            }
        } label: {
            HStack {
                Text("LEAGUE BRACKET")
                    .font(.subheadline.weight(.heavy))
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(teamAccent)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                DesignTokens.Colors.surfaceCard,
                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
            )
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("schedule-playoffs-bracket")
    }

    @ViewBuilder
    private func gameGrid(_ games: [ScheduleGame], emptyMessage: String) -> some View {
        if games.isEmpty {
            ContentUnavailableView(emptyMessage, systemImage: "calendar")
        } else {
            let firstTappableGame = games.first {
                !$0.isBye && $0.opponent != nil && !viewModel.isPastSeason
                    && onSelectOpponent != nil
            }?.id
            LazyVGrid(
                columns: dynamicTypeSize.isAccessibilitySize
                    ? [GridItem(.flexible())]
                    : [
                        GridItem(
                            .adaptive(minimum: 144, maximum: 260), spacing: DesignTokens.Spacing.sm)
                    ],
                spacing: DesignTokens.Spacing.sm
            ) {
                ForEach(games) { game in
                    ScheduleGameCard(
                        game: game,
                        teamId: viewModel.teamId,
                        isPastSeason: viewModel.isPastSeason,
                        isTutorialTarget: game.id == firstTappableGame,
                        onSelectOpponent: onSelectOpponent
                    )
                }
            }
        }
    }

    private var seasonPicker: some View {
        SeasonPickerTrigger(
            season: viewModel.selectedSeason,
            identifier: "schedule-season-trigger",
            isHistorical: viewModel.isPastSeason,
            detail: viewModel.schedule?.recordSummary.map {
                .init(text: $0, identifier: "schedule-record")
            },
            onBackToCurrent: {
                guard let defaultSeason = viewModel.defaultSeason else { return }
                Task { await viewModel.selectSeason(defaultSeason) }
            }
        ) {
            showSeasonPicker = true
        }
    }
}

enum SchedulePhase: String, CaseIterable {
    case preseason
    case regular
    case playoffs

    var title: String { rawValue.uppercased() }
}

private struct ScheduleGameCard: View {
    @Environment(\.teamLook) private var look
    let game: ScheduleGame
    let teamId: String
    let isPastSeason: Bool
    let isTutorialTarget: Bool
    /// `nil` (no compare destination available) for bye weeks and — matching
    /// web's TeamScheduleView.tsx guard comment ("Historical seasons have no
    /// compare-page destination yet") — a past season's games, even though
    /// this callback itself is compare-capable; `isTappable` folds both conditions in.
    let onSelectOpponent: ((Team) -> Void)?

    /// Web parity: the card is a `Link` into `/compare` only when there's a resolved
    /// opponent and the season isn't historical (TeamScheduleView.tsx's `!opp ||
    /// isPastSeason` guard flips to render a plain, non-interactive div instead).
    private var isTappable: Bool {
        !game.isBye && game.opponent != nil && !isPastSeason && onSelectOpponent != nil
    }

    var body: some View {
        if isTappable, let opponent = game.opponent {
            Button {
                onSelectOpponent?(opponent)
            } label: {
                cardContent.coachmarkTarget(if: isTutorialTarget, id: .scheduleGame)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the matchup comparison")
        } else {
            cardContent
        }
    }

    @ViewBuilder private var cardContent: some View {
        if look != nil {
            UniformGameCard(
                game: game, teamId: teamId, dateLabel: dateLabel,
                missingResultLabel: game.result == nil ? resultLabel : nil
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityIdentifier("schedule-week-\(game.week)")
        } else {
            classicCardContent
        }
    }

    private var classicCardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Eyebrow + title hierarchy: caption2.bold eyebrow, subheadline .heavy title.
            Text(game.weekTitle.uppercased())
                .font(.caption2.bold())
                .tracking(0.8)
                .foregroundStyle(DesignTokens.Colors.textMuted)

            if game.isBye {
                Text("BYE")
                    .font(.title3.bold())
                    .foregroundStyle(DesignTokens.Colors.textMuted)
            } else {
                HStack(spacing: 6) {
                    if let opponent = game.opponent {
                        TeamIconView(team: opponent)
                    }
                    Text(opponentLabel)
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(game.isHome ? "HOME" : "AWAY")
                    .font(.caption.bold())
                    .foregroundStyle(DesignTokens.Colors.textMuted)

                Text(detailLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(resultColor)
                    .fixedSize(horizontal: false, vertical: true)
                if resultLabel != nil {
                    Text(dateLabel)
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .depthCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("schedule-week-\(game.week)")
    }

    private var opponentLabel: String {
        // ScheduleMapper rejects a non-bye row without an opponent before it reaches
        // feature state, so this only protects locally constructed preview/test data.
        guard let opponent = game.opponent else { return "" }
        return game.isHome ? "vs \(opponent.abbrev)" : "at \(opponent.abbrev)"
    }

    private var resultLabel: String? {
        if let result = game.result, let teamScore = game.teamScore,
            let opponentScore = game.opponentScore
        {
            return "\(result.rawValue) \(teamScore)-\(opponentScore)"
        }
        return isPastSeason ? "No result" : nil
    }

    private var detailLabel: String { resultLabel ?? dateLabel }

    private var dateLabel: String {
        ScheduleKickoffFormatter.dateLabel(for: game) ?? "Date unavailable"
    }

    private var resultColor: Color {
        switch game.result {
        case .win: DesignTokens.Colors.statusWin
        case .loss: DesignTokens.Colors.statusInjured
        case .tie: DesignTokens.Colors.textMuted
        case nil: DesignTokens.Colors.textMuted
        }
    }

    private var accessibilityLabel: String {
        if game.isBye { return "\(game.weekTitle), bye" }
        return [game.weekTitle, opponentLabel, resultLabel, dateLabel].compactMap { $0 }
            .joined(separator: ", ")
    }
}

@MainActor
enum ScheduleKickoffFormatter {
    static func dateLabel(for game: ScheduleGame, now: Date = Date()) -> String? {
        guard let date = game.date else { return nil }
        return dateLabel(
            date: date, kickoffTime: game.kickoffTime, isPlayed: game.result != nil, now: now)
    }

    /// Date and Eastern kickoff while the game is ahead; the date alone once it has started.
    static func dateLabel(
        date: String, kickoffTime: String?, isPlayed: Bool, now: Date = Date()
    ) -> String? {
        if !isPlayed, let kickoff = kickoff(date: date, time: kickoffTime), kickoff > now {
            return kickoffFormatter.string(from: kickoff)
        }
        guard let day = dateParser.date(from: date) else { return nil }
        return day.formatted(dateStyle)
    }

    static func kickoff(date: String, time: String?) -> Date? {
        time.flatMap { kickoffParser.date(from: "\(date) \($0)") }
    }

    private static let kickoffParser = formatter("yyyy-MM-dd HH:mm")
    private static let dateParser = formatter("yyyy-MM-dd")
    private static let kickoffFormatter = formatter("MMM d '·' h:mm a 'ET'", locale: "en_US")
    private static let dateStyle = Date.FormatStyle(timeZone: dateParser.timeZone)
        .month(.abbreviated).day()

    private static func formatter(
        _ dateFormat: String, locale: String = "en_US_POSIX"
    ) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "America/New_York")
        formatter.dateFormat = dateFormat
        return formatter
    }
}

// Canvas 3c's postseason treatment: a fixed four-round ladder with a rail that draws
// itself down to the round where the run ended. The outcome lands on that round — its pip
// grows a halo and a bar sweeps along its card's bottom edge — instead of being spelled
// out in a banner. Unreached rounds stay static and muted; the rail only reports
// source-backed results.
private struct PostseasonRunView: View {
    let run: PostseasonRun
    let season: Int
    /// "NFC · 11-6" — conference (when resolved) and regular-season record.
    let standing: String
    let accent: Color
    let teamId: String
    /// The kit's jersey colors, for the Super Bowl card; nil until a team resolves.
    let colors: JerseyColors?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The season picker above already names the year, so the seed row carries only
            // the seed and the standing that earned it.
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "SEED \(run.seed)")
                    .font(.title.bold())
                Spacer(minLength: DesignTokens.Spacing.sm)
                Text(verbatim: standing)
                    .font(.caption.bold())
                    .foregroundStyle(accent)
            }
            .padding(.bottom, 14)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DesignTokens.Colors.borderInput).frame(height: 1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("schedule-playoffs-seed")
            .padding(.bottom, DesignTokens.Spacing.md)

            PostseasonLadder(
                run: run, season: season, accent: accent, teamId: teamId, colors: colors
            )
            // A new team or season is a new ladder: its celebration state starts over.
            .id("\(teamId):\(season)")
        }
        .accessibilityIdentifier("schedule-playoffs-content")
    }
}

/// Canvas 3c's choreography, derived from its two frames (a Divisional exit and a Super
/// Bowl win): each reached round lands half a second after the one above, and the rail's
/// single eased draw ends just as the terminal round's pip fills and its bar sweeps.
struct PostseasonLadderTiming {
    let terminalIndex: Int?

    static let railDelay = 0.1
    /// The terminal round's bottom bar sweep.
    static let sweepDuration = 0.5
    private let step = 0.5

    var railDuration: Double { 1.3 + 0.25 * Double(terminalIndex ?? 0) }
    private var railEnd: Double { Self.railDelay + railDuration }

    func cardDelay(_ index: Int) -> Double { 0.2 + step * Double(index) }

    func pipDelay(_ index: Int) -> Double {
        index == terminalIndex ? railEnd - 0.2 : 0.35 + step * Double(index)
    }

    var sweepDelay: Double { railEnd - 0.1 }

    /// A won Super Bowl's gradient sweep starts once the bar has finished sweeping.
    var championsDelay: Double { sweepDelay + Self.sweepDuration }

    /// The champions beat (trophy, text, glint, confetti, haptic) lands when that sweep ends.
    var championsBeatDelay: Double { championsDelay + SuperBowlTiming.sweepDuration }
}

private enum PostseasonRoundStage {
    case reached
    case terminal
    case unreached
}

// UI_TESTING_REDUCE_MOTION is the screenshot/accessibility suites' launch-argument
// convention (TeamDetailView and DepthChartFieldView read it the same way). It is not the
// accessibility environment value, so the ladder has to consult it explicitly — otherwise
// its staggered entrance leaves the terminal round at opacity 0 when a capture fires,
// which is exactly what dropped the Super Bowl row from the 2026-09-14 screenshots.
private func settlesMotion(_ environmentValue: Bool) -> Bool {
    environmentValue || ProcessInfo.processInfo.arguments.contains("UI_TESTING_REDUCE_MOTION")
}

private struct PostseasonLadder: View {
    @Environment(\.accessibilityReduceMotion) private var environmentReduceMotion
    let run: PostseasonRun
    let season: Int
    let accent: Color
    let teamId: String
    let colors: JerseyColors?
    /// Flipped on appear, so every staged element animates from its entrance state. Reduce
    /// Motion renders the settled state from the first frame instead.
    @State private var hasPlayed = false
    /// The gradient sweep of a won title's first view has begun.
    @State private var sweepStarted = false
    /// Counts the end of that sweep (trophy rise, text, confetti, pip pulse, haptic). It stays 0
    /// for a loss, a revisit and Reduce Motion, which render settled instead.
    @State private var championsBeat = 0
    /// Counts glint crossings: one at the champions beat, or one for a revisit.
    @State private var glintBeat = 0
    /// Whether this title's celebration already played this launch, read once when the ladder
    /// appears so playing it here does not flip the same view into the revisit.
    @State private var isRevisit: Bool

    init(run: PostseasonRun, season: Int, accent: Color, teamId: String, colors: JerseyColors?) {
        self.run = run
        self.season = season
        self.accent = accent
        self.teamId = teamId
        self.colors = colors
        _isRevisit = State(
            initialValue: SuperBowlCelebrationLedger.shared.hasPlayed(
                teamId: teamId, season: season))
    }

    private var celebrationMode: SuperBowlCelebrationMode {
        if reduceMotion { return .settled }
        return isRevisit ? .revisit : .first
    }

    private var palette: SuperBowlPalette {
        colors.map(SuperBowlPalette.init(colors:)) ?? .neutral
    }

    private var reduceMotion: Bool { settlesMotion(environmentReduceMotion) }
    private var isShown: Bool { hasPlayed || reduceMotion }
    private var timing: PostseasonLadderTiming {
        PostseasonLadderTiming(terminalIndex: run.terminalIndex)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // The rail's column; the rail itself is drawn in the overlay below so its pips
            // can sit on each card's measured center, whatever height Dynamic Type gives it.
            Color.clear.frame(width: 2)
            VStack(spacing: DesignTokens.Spacing.sm) {
                ForEach(Array(run.rounds.enumerated()), id: \.element.id) { index, round in
                    roundCard(round, index: index)
                        // Measured on a background so the card's rise-in offset never drags
                        // its pip along with it.
                        .background {
                            Color.clear.anchorPreference(key: RoundBoundsKey.self, value: .bounds) {
                                [index: $0]
                            }
                        }
                }
            }
        }
        .overlayPreferenceValue(RoundBoundsKey.self) { anchors in
            GeometryReader { proxy in
                rail(centers: anchors.mapValues { proxy[$0].midY })
            }
            .accessibilityHidden(true)
        }
        .onAppear { hasPlayed = true }
        .task(id: isShown) { await playCelebration() }
        .sensoryFeedback(.impact(weight: .medium), trigger: championsBeat)
    }

    @ViewBuilder
    private func roundCard(_ round: PostseasonRound, index: Int) -> some View {
        if round.showsTrophy, let game = round.game {
            SuperBowlResultCard(
                round: round,
                game: game,
                season: season,
                palette: palette,
                terminalColor: terminalColor,
                mode: celebrationMode,
                sweepStarted: sweepStarted,
                beat: championsBeat,
                glintBeat: glintBeat,
                isShown: isShown,
                reduceMotion: reduceMotion,
                barSweepDelay: timing.sweepDelay
            )
            .opacity(!isShown ? 0 : 1)
            .offset(y: !isShown ? 10 : 0)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.35).delay(timing.cardDelay(index)),
                value: isShown
            )
            .accessibilityIdentifier("schedule-playoffs-\(round.kind.rawValue)")
        } else {
            PostseasonRoundCard(
                round: round,
                season: season,
                seed: run.seed,
                stage: stage(index),
                accent: accent,
                terminalColor: terminalColor,
                isShown: isShown,
                timing: timing,
                index: index
            )
        }
    }

    /// A won title's beats. A first view sweeps the gradient, then lands the champions beat; a
    /// revisit takes one glint where the sweep would have run. Reduce Motion plays nothing.
    private func playCelebration() async {
        guard isShown, !reduceMotion, run.rounds.last?.isChampionship == true else { return }
        if isRevisit {
            try? await Task.sleep(for: .seconds(timing.sweepDelay))
            guard !Task.isCancelled else { return }
            glintBeat += 1
            return
        }
        try? await Task.sleep(for: .seconds(timing.championsDelay))
        guard !Task.isCancelled else { return }
        SuperBowlCelebrationLedger.shared.claim(teamId: teamId, season: season)
        sweepStarted = true
        try? await Task.sleep(for: .seconds(SuperBowlTiming.sweepDuration))
        guard !Task.isCancelled else { return }
        championsBeat += 1
        glintBeat += 1
    }

    private func stage(_ index: Int) -> PostseasonRoundStage {
        guard let terminal = run.terminalIndex, index <= terminal else { return .unreached }
        return index == terminal ? .terminal : .reached
    }

    /// The decided round's color: a loss ends the run in the status red; a win (a title,
    /// or the latest win of a run still in progress) stays in the team's own color.
    private var terminalColor: Color {
        guard let index = run.terminalIndex else { return accent }
        switch run.rounds[index].game?.result {
        case .loss: return DesignTokens.Colors.statusInjured
        case .tie: return DesignTokens.Colors.textMuted
        case .win, nil: return accent
        }
    }

    private func rail(centers: [Int: CGFloat]) -> some View {
        ZStack(alignment: .topLeading) {
            // The line ends at the last decided round's pip — it never trails on past the
            // run's final game, so a run that has not reached a decided round draws no line
            // and its rounds show only their unreached pips.
            if let terminal = run.terminalIndex, let end = centers[terminal] {
                // The faint groove the accent fill grows into during the entrance draw.
                Capsule()
                    .fill(DesignTokens.Colors.borderDefault)
                    .frame(width: 2, height: end)
                Capsule()
                    .fill(accent)
                    .frame(width: 2, height: end)
                    .scaleEffect(x: 1, y: isShown ? 1 : 0, anchor: .top)
                    .animation(
                        reduceMotion
                            ? nil
                            : .timingCurve(0.4, 0, 0.2, 1, duration: timing.railDuration)
                                .delay(PostseasonLadderTiming.railDelay),
                        value: isShown
                    )
            }
            ForEach(run.rounds.indices, id: \.self) { index in
                pip(index)
                    .position(x: 1, y: centers[index] ?? 0)
                    .opacity(centers[index] == nil ? 0 : 1)
            }
        }
    }

    @ViewBuilder
    private func pip(_ index: Int) -> some View {
        switch stage(index) {
        case .unreached:
            Circle()
                .fill(DesignTokens.Colors.surfacePlaceholder)
                .frame(width: 8, height: 8)
        case .reached, .terminal:
            let isTerminal = stage(index) == .terminal
            let color = isTerminal ? terminalColor : accent
            Circle()
                .fill(color)
                .frame(width: isTerminal ? 14 : 10, height: isTerminal ? 14 : 10)
                .background {
                    if isTerminal {
                        Circle().fill(color.opacity(0.22)).padding(-3)
                    }
                }
                .scaleEffect(isShown ? 1 : 0.35)
                .opacity(isShown ? 1 : 0)
                .animation(
                    reduceMotion ? nil : .easeOut(duration: 0.3).delay(timing.pipDelay(index)),
                    value: isShown
                )
                .keyframeAnimator(initialValue: 1.0, trigger: championsBeat) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.4, duration: 0.18)
                        SpringKeyframe(1.0, duration: 0.4, spring: .snappy)
                    }
                }
        }
    }
}

private struct RoundBoundsKey: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct PostseasonRoundCard: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var environmentReduceMotion
    let round: PostseasonRound
    let season: Int
    let seed: Int
    let stage: PostseasonRoundStage
    let accent: Color
    let terminalColor: Color
    let isShown: Bool
    let timing: PostseasonLadderTiming
    let index: Int

    private var reduceMotion: Bool { settlesMotion(environmentReduceMotion) }

    /// An upcoming Super Bowl carries a stronger fill, border, height and score; a decided one
    /// is drawn by `SuperBowlResultCard`.
    private var isEmphasized: Bool { round.emphasizesResult }

    /// An absent Wild Card game for a bye-earning seed is the bye, not an unreached round.
    private var isBye: Bool {
        round.kind == .wildCard && round.game == nil
            && earnsFirstRoundBye(seed: seed, season: season)
    }

    /// Only rounds with something to land rise in; empty future rounds are already there.
    private var entersWithMotion: Bool { round.game != nil || isBye }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, minHeight: isEmphasized ? 96 : 78, alignment: .leading)
            .padding(.horizontal, 14)
            .background(isEmphasized ? terminalColor.opacity(0.09) : .clear, in: cardShape)
            .background(
                isEmptyRound ? DesignTokens.Colors.surfaceCard2 : DesignTokens.Colors.surfaceCard,
                in: cardShape
            )
            .overlay(alignment: .bottom) {
                if stage == .terminal {
                    Rectangle()
                        .fill(terminalColor)
                        .frame(height: 3)
                        .scaleEffect(x: isShown ? 1 : 0, y: 1, anchor: .leading)
                        .animation(
                            reduceMotion
                                ? nil
                                : .timingCurve(
                                    0.4, 0, 0.2, 1, duration: PostseasonLadderTiming.sweepDuration
                                ).delay(timing.sweepDelay),
                            value: isShown
                        )
                }
            }
            .clipShape(cardShape)
            .overlay {
                if isBye {
                    cardShape.strokeBorder(
                        DesignTokens.Colors.borderInput,
                        style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                } else if isEmphasized {
                    cardShape.strokeBorder(terminalColor, lineWidth: 1.5)
                } else {
                    cardShape.strokeBorder(
                        isEmptyRound
                            ? DesignTokens.Colors.borderSubtle : DesignTokens.Colors.borderDefault,
                        lineWidth: 1
                    )
                }
            }
            .opacity(entersWithMotion && !isShown ? 0 : 1)
            .offset(y: entersWithMotion && !isShown ? 10 : 0)
            .animation(
                reduceMotion || !entersWithMotion
                    ? nil : .easeOut(duration: 0.35).delay(timing.cardDelay(index)),
                value: isShown
            )
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("schedule-playoffs-\(round.kind.rawValue)")
    }

    private var isEmptyRound: Bool { round.game == nil }

    @ViewBuilder
    private var content: some View {
        if isBye {
            HStack {
                roundTitle
                Spacer()
                Text("FIRST-ROUND BYE")
                    .font(.caption2.bold())
                    .foregroundStyle(accent)
            }
        } else if let game = round.game {
            HStack(spacing: DesignTokens.Spacing.sm) {
                matchup(game)
                Spacer()
                score(game, alignment: .trailing)
            }
        } else {
            roundTitle
        }
    }

    private func matchup(_ game: ScheduleGame) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            roundTitle
            if let opponent = game.opponent {
                HStack(spacing: 6) {
                    TeamIconView(team: opponent, size: 22)
                    Text(verbatim: game.opponentLine(for: opponent))
                        .font(.subheadline.weight(.heavy))
                }
            }
        }
    }

    private func score(_ game: ScheduleGame, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: game.scoreSummary)
                .font(isEmphasized ? .title3.bold() : .subheadline.weight(.semibold))
                .foregroundStyle(resultColor(game.result))
            Text(verbatim: postseasonDateLabel(game))
                .font(.caption2.bold())
                .foregroundStyle(DesignTokens.Colors.textFaint)
        }
    }

    private var roundTitle: some View {
        Text(verbatim: round.kind.title(season: season))
            .font(.caption2.bold())
            .tracking(0.8)
            .foregroundStyle(titleColor)
    }

    private var titleColor: Color {
        switch stage {
        case .terminal: terminalColor
        case .reached: chrome.mutedText
        case .unreached:
            isEmptyRound && !isBye
                ? chrome.faintestText : chrome.mutedText
        }
    }

    private func resultColor(_ result: ScheduleResult?) -> Color {
        switch result {
        case .win: DesignTokens.Colors.statusWin
        case .loss: DesignTokens.Colors.statusInjured
        case .tie, nil: DesignTokens.Colors.textMuted
        }
    }
}

@MainActor func postseasonDateLabel(_ game: ScheduleGame) -> String {
    ScheduleKickoffFormatter.dateLabel(for: game)?.uppercased() ?? "DATE TBD"
}
