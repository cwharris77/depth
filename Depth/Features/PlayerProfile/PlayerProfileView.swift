import SwiftUI

// The one "everything about one player" screen: identity, vitals, the career high the
// player is known for, the position's depth chart, season-by-season stats, and bio. Pushed from the depth-chart field and from
// Compare's PlayerCell — there is no quick-glance card any more, and reordering lives in
// the edit-mode PositionReorderSheet. A NavigationStack push, not a sheet, so it composes
// into whatever stack pushed it rather than owning its own dismiss chrome.
//
// Layout: a kit-colored jersey
// band (surname over the numeral, sleeve stripe beneath), a name row, one hairline vitals
// strip, the KNOWN FOR claim when one exists, then collapsible sections. The
// mock's ghosted city wordmark stands in for a club mark — sports-mark imagery isn't
// cleared for the native app.
//
// Draft history and accolades stay off the screen until their data sources ship.

/// The depth chart as the field rendered it, handed in by TeamDetailView. Nil from Compare,
/// which has no depth chart on screen, so the DEPTH CHART section hides.
struct PlayerDepthContext {
    /// The lists to show for a player, depth-ordered with overrides applied. Asked per
    /// player, because a row tap swaps the player in place.
    let jobs: (Player) -> [DepthJob]
    /// Positions that carry the user's own order (confirmed overrides on a live roster).
    let customPositions: Set<Position>
    var showsAvailability = false
    var nextUp: Set<Player> = []

    func isNext(_ player: Player) -> Bool {
        nextUp.contains { $0.id == player.id && $0.position == player.position }
    }
}

/// One step on the profile's Back history: the player on screen and the team/season
/// context he was opened in. A teammate tap inside DEPTH CHART records the current step
/// before replacing it, so Back unwinds through the players visited.
private struct PlayerProfileStep: Identifiable {
    let id = UUID()
    let player: Player
    let team: Team?
    let kitColors: JerseyColors?
    let depthContext: PlayerDepthContext?
    let isHistorical: Bool
    let highlightedSeason: Int?
    let event: TeamEvent?
    let onOpenInFeed: (() -> Void)?
    let standing: PlayerRosterStanding
}

struct PlayerProfileView: View {
    let team: Team?
    /// The actively-selected kit when opened from the depth chart, else nil and the screen
    /// falls back to `team?.colors.jersey` (Compare has no kit selection).
    let kitColors: JerseyColors?
    let depthContext: PlayerDepthContext?
    let isHistorical: Bool
    /// The historical season the roster is open to, so SEASON STATS highlights that year
    /// rather than the player's latest one. Nil highlights the newest season.
    let highlightedSeason: Int?
    let event: TeamEvent?
    /// Opens the event's story. Nil when the reader came from it.
    let onOpenInFeed: (() -> Void)?
    let standing: PlayerRosterStanding
    /// Maps a player seen from a seat to the player as his roster lists him, so a nickel
    /// slot's holder opens at his own position. Asked per player, because a DEPTH CHART
    /// row tap swaps the player in place.
    let listing: (Player) -> Player
    private let repository: DepthRepository
    @Environment(\.dismiss) private var dismiss

    /// The player on screen and the players visited before him. DEPTH CHART row taps still
    /// replace the player in place, but every distinct teammate records a step here, so
    /// Back returns to the previous profile and then to the field. Revisiting a player is
    /// a new step; tapping the player already on screen adds nothing.
    @State private var current: PlayerProfileStep
    @State private var history: [PlayerProfileStep] = []

    init(
        player: Player,
        team: Team?,
        kitColors: JerseyColors? = nil,
        repository: DepthRepository,
        depthContext: PlayerDepthContext? = nil,
        isHistorical: Bool = false,
        highlightedSeason: Int? = nil,
        event: TeamEvent? = nil,
        onOpenInFeed: (() -> Void)? = nil,
        standing: PlayerRosterStanding = .charted,
        listing: @escaping (Player) -> Player = { $0 }
    ) {
        self.team = team
        self.listing = listing
        self.kitColors = kitColors
        self.repository = repository
        self.depthContext = depthContext
        self.isHistorical = isHistorical
        self.highlightedSeason = highlightedSeason
        self.event = event
        self.onOpenInFeed = onOpenInFeed
        self.standing = standing
        let resolved = listing(player)
        let matchesEvent = event?.playerId == resolved.id
        _current = State(
            initialValue: PlayerProfileStep(
                player: resolved,
                team: team,
                kitColors: kitColors,
                depthContext: depthContext,
                isHistorical: isHistorical,
                highlightedSeason: highlightedSeason,
                event: matchesEvent ? event : nil,
                onOpenInFeed: matchesEvent ? onOpenInFeed : nil,
                standing: standing
            ))
    }

    var body: some View {
        PlayerProfileScreen(
            player: current.player,
            team: current.team,
            kitColors: current.kitColors,
            repository: repository,
            depthContext: current.depthContext,
            isHistorical: current.isHistorical,
            highlightedSeason: current.highlightedSeason,
            event: current.event,
            standing: current.standing,
            onOpenInFeed: current.onOpenInFeed,
            onSelectPlayer: select,
            isNested: !history.isEmpty,
            onBack: goBack,
            onBackToField: { dismiss() }
        )
        // A fresh identity per step resets the stats view model, section open state, and
        // scroll position — the same reset the old card got from `.id(player.id)`.
        .id(current.id)
        .tracksScreen(.playerProfileOpened)
    }

    private func select(_ player: Player) {
        let resolved = listing(player)
        // The currently shown player is not a new destination, and neither is another seat
        // that resolves to him.
        guard resolved.id != current.player.id else { return }
        history.append(current)
        current = step(for: resolved)
    }

    private func goBack() {
        guard let previous = history.popLast() else { return }
        current = previous
    }

    private func step(for player: Player) -> PlayerProfileStep {
        let matchesEvent = event?.playerId == player.id
        return PlayerProfileStep(
            player: player,
            team: team,
            kitColors: kitColors,
            depthContext: depthContext,
            isHistorical: isHistorical,
            highlightedSeason: highlightedSeason,
            event: matchesEvent ? event : nil,
            onOpenInFeed: matchesEvent ? onOpenInFeed : nil,
            standing: standing
        )
    }
}

private struct PlayerProfileScreen: View {
    let player: Player
    let team: Team?
    let kitColors: JerseyColors?
    let depthContext: PlayerDepthContext?
    let isHistorical: Bool
    let highlightedSeason: Int?
    let event: TeamEvent?
    let standing: PlayerRosterStanding
    let onOpenInFeed: (() -> Void)?
    let onSelectPlayer: (Player) -> Void
    let isNested: Bool
    let onBack: () -> Void
    let onBackToField: () -> Void

    @State private var viewModel: PlayerProfileViewModel
    @State private var depthOpen = true
    @State private var statsOpen = true
    @State private var bioOpen = true
    @State private var knownForScopeOpen = false
    @State private var pastTeam: PastTeamRoute?
    @State private var isScrolled = false

    @Environment(\.depthChrome) private var chrome

    @ScaledMetric(relativeTo: .largeTitle) private var scaledNumberSize: CGFloat = 116
    @ScaledMetric(relativeTo: .title) private var scaledPhotoSize: CGFloat = 52
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var numberSize: CGFloat { min(scaledNumberSize, 160) }
    private var photoSize: CGFloat { min(scaledPhotoSize, 80) }
    private var jersey: JerseyColors? { kitColors ?? team?.colors.jersey }
    private var markColor: Color {
        if let lookMark { return lookMark }
        return jersey.map { Color(hex: TeamSurfaces.mark($0)) } ?? DesignTokens.Colors.accent
    }
    /// The kit color for small type on the app ground; `markColor` is for non-text marks.
    private var textColor: Color {
        if let lookMark { return lookMark }
        return jersey.map { Color(hex: TeamSurfaces.text($0)) } ?? DesignTokens.Colors.textPrimary
    }
    /// The uniform look's mark in the player's own team color. The page sits on the current
    /// team's ground, which may be another team's, so it is checked against that one.
    private var lookMark: Color? {
        guard let ground = chrome.look, let jersey else { return nil }
        return Color(hex: ground.readable(TeamLook(colors: jersey, teamId: team?.id).brightMark))
    }
    /// Text painted on the jersey band's fill.
    private var onBandColor: Color {
        jersey.map { Color(hex: TeamSurfaces.textOnFill($0)) } ?? DesignTokens.Colors.accent
    }
    private var displayName: String { player.name.isEmpty ? "#\(player.number)" : player.name }
    /// The trading card replaces the jersey band when the uniform look is on.
    private var usesCard: Bool {
        jersey != nil && DepthEnvironment.featureFlags.isEnabled(.uniformLook)
    }

    init(
        player: Player,
        team: Team?,
        kitColors: JerseyColors?,
        repository: DepthRepository,
        depthContext: PlayerDepthContext?,
        isHistorical: Bool,
        highlightedSeason: Int?,
        event: TeamEvent?,
        standing: PlayerRosterStanding,
        onOpenInFeed: (() -> Void)?,
        onSelectPlayer: @escaping (Player) -> Void,
        isNested: Bool,
        onBack: @escaping () -> Void,
        onBackToField: @escaping () -> Void
    ) {
        self.player = player
        self.team = team
        self.kitColors = kitColors
        self.depthContext = depthContext
        self.isHistorical = isHistorical
        self.highlightedSeason = highlightedSeason
        self.event = event
        self.standing = standing
        self.onOpenInFeed = onOpenInFeed
        self.onSelectPlayer = onSelectPlayer
        self.isNested = isNested
        self.onBack = onBack
        self.onBackToField = onBackToField
        _viewModel = State(
            initialValue: PlayerProfileViewModel(
                playerID: player.id, teamID: team?.id, repository: repository,
                experience: player.experience, isHistorical: isHistorical
            ))
    }

    var body: some View {
        // The scroll view ignores the top safe area so the jersey band can run up behind the
        // back button, as the design draws it; the reader captures the inset first so the
        // band's own content still starts below the bar.
        GeometryReader { proxy in
            scrollContent(topInset: proxy.safeAreaInsets.top, width: proxy.size.width)
        }
        .depthGround()
        .publishesGround()
        // No bar title: the band's surname and the name row already identify the player, and
        // a title over the band competes with the numeral.
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(isNested)
        .toolbar {
            if isNested {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onBack) {
                        HStack(spacing: DesignTokens.Spacing.xs) {
                            Image(systemName: "chevron.left").font(.body.weight(.semibold))
                            Text("Back").font(.headline)
                        }
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("BackButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onBackToField) {
                        Text("Back to Field")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to Field")
                    .accessibilityIdentifier("back-to-field")
                }
            }
        }
        .accessibilityIdentifier("player-profile-full-content")
        .task {
            async let load: Void = viewModel.load()
            if usesCard { await viewModel.loadRosterSeasons(playerName: player.name) }
            await load
        }
        .navigationDestination(item: $pastTeam) { PastTeamPageView(route: $0) }
    }

    private func scrollContent(topInset: CGFloat, width: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if usesCard {
                    PlayerDeckView(
                        cards: deckCards, player: player, careerStats: careerRegularStats,
                        pageWidth: width, onOpenTeam: openTeam
                    )
                    .padding(.top, topInset + DesignTokens.Spacing.sm)
                } else {
                    jerseyBand
                        .padding(.top, topInset)
                        .background { bandBackground }
                }
                Group {
                    if usesCard { uniformSections } else { classicSections }
                }
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.bottom, DesignTokens.Spacing.xl)
            }
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) {
            $0.contentOffset.y + $0.contentInsets.top > 1
        } action: { _, scrolled in
            isScrolled = scrolled
        }
        // The navigation bar has no background, so content scrolled under it needs one.
        .overlay(alignment: .top) {
            (chrome.look == nil ? DesignTokens.Colors.bg : chrome.ground)
                .frame(height: topInset)
                .opacity(isScrolled ? 1 : 0)
                .animation(.easeOut(duration: 0.15), value: isScrolled)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    private var classicSections: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let event {
                TeamEventCard(event: event, accent: markColor)
                    .padding(.top, DesignTokens.Spacing.md)
            }
            identity
                .padding(.top, 14)
            vitals
                .padding(.top, 14)
            // The claim leads when there is one. Then the short depth list answers "where does
            // he sit" before the long ledger, and bio is secondary prose. Known-for, depth and
            // bio carry their own top padding because each can render nothing.
            knownForSection
            depthSection
            statsSection
                .padding(.top, DesignTokens.Spacing.sm)
            bioSection
        }
    }

    /// Under the card: who the player is, this season against the last, where they sit, then
    /// the longer reading, with the season-by-season ledger last because it is the longest.
    private var uniformSections: some View {
        VStack(alignment: .leading, spacing: 0) {
            uniformIdentity
                .padding(.top, DesignTokens.Spacing.md)
            if let onOpenInFeed { feedLink(action: onOpenInFeed) }
            if !facts.isEmpty {
                PlayerFactsRow(facts: facts)
                    .padding(.top, DesignTokens.Spacing.sm + 4)
            }
            hairline
                .padding(.vertical, DesignTokens.Spacing.md)
            seasonSection
            depthSection
            knownForSection
            // The Feed tab tells the story itself.
            if let event, !DepthEnvironment.isFeedTabEnabled {
                TeamEventCard(event: event, accent: markColor)
                    .padding(.top, DesignTokens.Spacing.md)
            }
            bioSection
            statsSection
                .padding(.top, DesignTokens.Spacing.sm)
        }
    }

    // MARK: - Under the card

    private func feedLink(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Image(systemName: "newspaper.fill").foregroundStyle(markColor)
                Text("See the story in the feed").foregroundStyle(DesignTokens.Colors.textPrimary)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold))
                    .foregroundStyle(chrome.mutedText)
            }
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("player-feed-link")
    }

    private var facts: [PlayerFact] {
        PlayerProfileDisplay.facts(
            age: player.age,
            experience: PlayerProfileDisplay.shownExperience(
                player.experience, isHistorical: isHistorical),
            height: player.height, weight: player.weight, college: player.college)
    }

    /// The position and status. The card already prints the name, so it is shown here only at
    /// accessibility sizes, which the card's type does not follow; VoiceOver always gets it as
    /// the page's heading.
    private var uniformIdentity: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Group {
                if isLarge {
                    Text(displayName)
                        .font(.title.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                } else {
                    Color.clear
                        .frame(height: 1)
                        .accessibilityElement()
                        .accessibilityLabel(displayName)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("player-profile-full-name")
            let position = Text(player.position.fullName)
                .font(.title3.weight(.heavy))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityIdentifier("player-profile-full-position")
            // Two tags and a long position name don't fit one line on a narrow phone.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    position
                    uniformTags
                }
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    position
                    uniformTags
                }
            }
            lastTeamLine
        }
        .accessibilityElement(children: .contain)
    }

    private var uniformTags: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            if let roleTag {
                let isStarter = standing == .charted && player.roleLabel == "starter"
                uniformTag(
                    roleTag, text: isStarter ? cardLook.onBright : .white,
                    fill: isStarter ? cardLook.bright : DesignTokens.Colors.surfaceChip
                )
                .accessibilityIdentifier("player-profile-full-status")
            }
            if let injuryTag {
                uniformTag(
                    injuryTag, text: DesignTokens.Colors.onAccent,
                    fill: playerAvailabilityColor(player.availability, chrome: chrome)
                )
                .accessibilityIdentifier("player-profile-full-injury")
            }
        }
    }

    private func uniformTag(_ label: String, text: Color, fill: Color) -> some View {
        Text(label.prefix(1).uppercased() + label.dropFirst())
            .font(.footnote.weight(.bold))
            .foregroundStyle(text)
            .padding(.horizontal, DesignTokens.Spacing.sm + 2)
            .padding(.vertical, 3)
            .background(fill, in: Capsule())
    }

    /// The player's own team's colors, which can differ from the page's.
    private var cardLook: (header: Color, bright: Color, onBright: Color) {
        guard let jersey else {
            return (
                DesignTokens.Colors.surfaceCard2, DesignTokens.Colors.accent,
                DesignTokens.Colors.onAccent
            )
        }
        let look = TeamLook(colors: jersey, teamId: team?.id)
        return (Color(hex: look.highlight), Color(hex: look.bright), Color(hex: look.onBright))
    }

    @ViewBuilder
    private var seasonSection: some View {
        if viewModel.statsState == .loading {
            PlayerStatsLedgerSkeleton()
        } else if let sheet = PlayerSeasonSheet(
            stats: viewModel.stats, position: player.position, pinned: highlightedSeason)
        {
            PlayerSeasonSection(
                sheet: sheet, isInProgress: sheet.season == viewModel.inProgressSeason,
                header: cardLook.header, mark: markColor)
        }
    }

    // MARK: - Jersey band

    private var jerseyBand: some View {
        VStack(spacing: 0) {
            VStack(spacing: DesignTokens.Spacing.xs) {
                if let surname = PlayerProfileDisplay.jerseyName(player.name) {
                    Text(surname)
                        .font(.footnote.weight(.heavy))
                        .tracking(5)
                        // Painted on the jersey fill, not the app ground, so it takes the
                        // fill-judged color: `mark` is Denver's own orange and vanished there.
                        .foregroundStyle(onBandColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityHidden(true)
                }
                jerseyNumeral
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.top, DesignTokens.Spacing.md)
            .padding(.bottom, 26)
            // Dropped so the numeral's top edge crosses the wordmark's middle: the upper half
            // reads above the digits and the lower half sits hidden behind them.
            .background(alignment: .top) {
                cityWordmark.padding(.top, DesignTokens.Spacing.lg + DesignTokens.Spacing.xs)
            }

            sleeveStripe
        }
        .clipped()
    }

    @ViewBuilder
    private var bandBackground: some View {
        if let jersey {
            let body = Color(hex: TeamSurfaces.fill(jersey))
            body.overlay {
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.06), location: 0),
                        .init(color: .clear, location: 0.58),
                        .init(color: .black.opacity(0.25), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
        } else {
            DesignTokens.Colors.surfaceCard
        }
    }

    @ViewBuilder
    private var cityWordmark: some View {
        if let city = team?.city, !city.isEmpty {
            Text(city.uppercased())
                .font(.system(size: 58, weight: .black))
                .tracking(6)
                .foregroundStyle(wordmarkGhost)
                .lineLimit(1)
                // Long cities ("WASHINGTON", "SAN FRANCISCO") shrink to the screen width
                // rather than running off both edges.
                .minimumScaleFactor(0.3)
                .padding(.horizontal, DesignTokens.Spacing.md)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    // A ghost reads by barely separating from the fill, so its tint follows the fill: white
    // on dark bodies (the design's Seattle navy), near-black on light ones. Two fixed alphas
    // (0.14 dark-ink / 0.055 light-ink) used to stand in for "how much alpha reads as a ghost
    // on this fill," which only holds at the near-black/near-white extremes. Mid-luminance,
    // saturated fills fall through it: Tampa Bay's red (#D50A0A) and Atlanta's (#A71930) both
    // picked white ink correctly but rendered it at a contrast ratio against their own fill of
    // ~1.04-1.10 -- indistinguishable from the fill itself. Solving directly
    // for the alpha that hits a fixed target contrast ratio against the *actual* fill fixes this
    // for every kit at once instead of re-bucketing by hand.
    private var wordmarkGhost: Color {
        guard let jersey else { return .white.opacity(0.055) }
        let fill = TeamSurfaces.fill(jersey)
        let ink = readableTextOn(fill)
        return Color(hex: ink).opacity(ghostAlpha(ink: ink, overFill: fill))
    }

    // A ghost only needs to be barely perceptible, not legible -- 1.20 is well under WCAG's
    // 3.0 graphical-object floor, but reliably separates from the fill regardless of the
    // fill's own luminance (verified across all 105 committed kits: alpha lands in 0.059-0.18,
    // no outliers). Contrast ratio isn't linear in alpha, so bisect the real composited color
    // rather than solving a closed form.
    private func ghostAlpha(ink: String, overFill fill: String, targetRatio: Double = 1.20)
        -> Double
    {
        var lo = 0.0
        var hi = 0.6
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            if contrastRatio(blendedHex(ink, over: fill, alpha: mid), fill) >= targetRatio {
                hi = mid
            } else {
                lo = mid
            }
        }
        return hi
    }

    private func blendedHex(_ inkHex: String, over fillHex: String, alpha: Double) -> String {
        func components(_ hex: String) -> (Double, Double, Double) {
            let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(
                of: "#", with: "")
            var value: UInt64 = 0
            Scanner(string: cleaned).scanHexInt64(&value)
            return (Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF))
        }
        let (ir, ig, ib) = components(inkHex)
        let (fr, fg, fb) = components(fillHex)
        let r = ir * alpha + fr * (1 - alpha)
        let g = ig * alpha + fg * (1 - alpha)
        let b = ib * alpha + fb * (1 - alpha)
        return String(format: "#%02X%02X%02X", Int(r.rounded()), Int(g.rounded()), Int(b.rounded()))
    }

    @ViewBuilder
    private var sleeveStripe: some View {
        // The stripe separates the fill from the page, which is exactly `ring`'s job; `mark`
        // matches the fill on kits like Denver's and the stripe disappeared into the band.
        if let jersey {
            Color(hex: TeamSurfaces.ring(jersey))
                .frame(height: 6)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var jerseyNumeral: some View {
        if let colors = jersey {
            let numeral = TeamSurfaces.numeral(colors)
            StrokedText(
                runs: [
                    .init(
                        text: String(player.number),
                        size: numberSize,
                        fill: Color(hex: numeral.fill),
                        stroke: Color(hex: numeral.stroke),
                        strokeWidthPercent: 3
                    )
                ],
                weight: .black,
                tracking: numberSize * -0.05
            )
            .accessibilityLabel("Jersey number \(player.number)")
        } else {
            Text(String(player.number))
                .font(.system(size: numberSize, weight: .black))
                .tracking(numberSize * -0.05)
                .foregroundStyle(DesignTokens.Colors.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel("Jersey number \(player.number)")
        }
    }

    // MARK: - Card and deck

    private var deckCards: [PlayerCardModel] {
        PlayerDeck.cards(
            player: player, team: team, kitColors: kitColors, standing: standing,
            stats: viewModel.stats, teamsByAbbrev: viewModel.teamsByAbbrev,
            rosterSeasons: viewModel.rosterSeasons)
    }

    private var careerRegularStats: [PlayerSeasonStats] {
        PlayerStatLedger.playedSeasons(viewModel.stats, in: .regular)
    }

    private func openTeam(_ card: PlayerCardModel) {
        guard let team = card.team, let stint = card.stint else { return }
        pastTeam = PastTeamRoute(teamId: team.id, season: stint.lastSeason)
    }

    // MARK: - Identity

    private var identity: some View {
        let accent = textColor
        let position = Text(player.position.fullName)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(DesignTokens.Colors.textSecondary)
            .accessibilityIdentifier("player-profile-full-position")
        let status = HStack(alignment: .firstTextBaseline, spacing: 9) {
            if let roleTag {
                identityTag(
                    roleTag,
                    color: standing == .charted
                        ? playerRoleColor(player, accent: accent, chrome: chrome)
                        : DesignTokens.Colors.textSecondary
                )
                .accessibilityIdentifier("player-profile-full-status")
            }
            if let injuryTag {
                identityTag(
                    injuryTag, color: playerAvailabilityColor(player.availability, chrome: chrome)
                )
                .accessibilityIdentifier("player-profile-full-injury")
            }
        }

        return HStack(alignment: .center, spacing: 13) {
            photo
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text(displayName)
                    .font(.title.weight(.heavy))
                    .tracking(-0.7)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityIdentifier("player-profile-full-name")
                // At accessibility sizes the position name alone fills the line.
                if dynamicTypeSize.isAccessibilitySize {
                    position
                    status
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        position
                        status
                    }
                }
                lastTeamLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    private var roleTag: String? {
        // A player outside the depth chart carries a stale starter/backup status.
        switch standing {
        case .charted:
            if let context = depthContext, context.showsAvailability {
                if context.isNext(player) {
                    "Moved up"
                } else if player.depthRank == 1 && context.customPositions.isEmpty {
                    "Listed first"
                } else {
                    player.roleLabel
                }
            } else {
                player.roleLabel
            }
        case .offDepthChart: "Not on depth chart"
        case .noTeam: "No team"
        }
    }

    private var injuryTag: String? {
        standing == .charted ? player.injuryLabel : nil
    }

    private func identityTag(_ label: String, color: Color) -> some View {
        Text(label.uppercased())
            .font(.caption2.weight(.bold))
            .tracking(1)
            .foregroundStyle(color)
    }

    @ViewBuilder
    private var lastTeamLine: some View {
        if standing == .noTeam, let team {
            Text("Last team: \(team.city) \(team.name)")
                .font(.footnote)
                .foregroundStyle(chrome.mutedText)
                .accessibilityIdentifier("player-profile-full-last-team")
        }
    }

    private var photo: some View {
        let ring = jersey.map { Color(hex: TeamSurfaces.ring($0)) } ?? DesignTokens.Colors.accent
        let fill = jersey.map { Color(hex: TeamSurfaces.fill($0)) } ?? DesignTokens.Colors.accent
        let onFill =
            jersey.map { Color(hex: readableTextOn(TeamSurfaces.fill($0))) }
            ?? DesignTokens.Colors.onAccent
        return ZStack {
            Circle().fill(fill)
            if let url = player.photoUrl.flatMap(URL.init(string:)) {
                PlayerAvatarPhoto(url: url) { initials(onFill) }
                    .clipShape(Circle())
            } else {
                initials(onFill)
            }
        }
        .frame(width: photoSize, height: photoSize)
        .overlay { Circle().strokeBorder(ring, lineWidth: 2) }
        .accessibilityHidden(true)
    }

    private func initials(_ color: Color) -> some View {
        Text(PlayerProfileDisplay.initials(player.name) ?? String(player.number))
            .font(.headline.weight(.bold))
            .foregroundStyle(color)
            .minimumScaleFactor(0.6)
    }

    // MARK: - Vitals

    @ViewBuilder
    private var vitals: some View {
        let parts = PlayerProfileDisplay.vitals(
            age: player.age,
            experience: PlayerProfileDisplay.shownExperience(
                player.experience, isHistorical: isHistorical),
            height: player.height,
            weight: player.weight, college: player.college
        )
        if !parts.isEmpty {
            // One line with dot separators; at accessibility sizes that line wraps and strands
            // a separator at the start of a row, so each vital gets its own line instead.
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: DesignTokens.Spacing.xs) {
                        ForEach(parts, id: \.self) { Text($0.text) }
                    }
                } else {
                    HStack(spacing: 0) {
                        ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                            if index > 0 {
                                Text("·")
                                    .foregroundStyle(chrome.faintestText)
                                    .padding(.horizontal, 7)
                            }
                            Text(part.text)
                        }
                    }
                    .lineLimit(1)
                    // College rides in this strip (2026-09-11 merge spec) and real values run
                    // long — a third of the roster's schools exceed 11 characters. 0.6 keeps
                    // the whole line on one row instead of truncating the vitals ahead of it.
                    .minimumScaleFactor(0.6)
                }
            }
            .font(.caption2.weight(.bold))
            .tracking(1.2)
            .monospacedDigit()
            .foregroundStyle(chrome.mutedText)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .overlay(alignment: .top) { hairline }
            .overlay(alignment: .bottom) { hairline }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(parts.map(\.spoken).joined(separator: ", "))
            .accessibilityIdentifier("player-profile-full-vitals")
        }
    }

    private var hairline: some View {
        Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
    }

    // MARK: - Sections

    private var ledgerStats: [PlayerSeasonStats] {
        if DepthEnvironment.featureFlags.isEnabled(.playerPlayoffStats) { return viewModel.stats }
        return PlayerStatLedger.playedSeasons(viewModel.stats, in: .regular)
    }

    private var statsMeta: String {
        let stats = ledgerStats
        guard viewModel.statsState == .loaded, !stats.isEmpty else {
            return PlayerSeasonType.regular.rawValue
        }
        let phases = Set(stats.map(\.seasonType))
        return PlayerStatLedger.seasonCountLabel(
            Set(stats.map(\.season)).count, scope: phases.count == 1 ? phases.first : nil)
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(
                usesCard
                    ? PlayerProfileSection.everySeasonTitle : PlayerProfileSection.seasonStatsTitle,
                meta: statsMeta, isOpen: $statsOpen,
                identifier: "player-profile-full-stats-toggle"
            )
            if statsOpen {
                switch viewModel.statsState {
                case .loading:
                    PlayerStatsLedgerSkeleton()
                case .loaded where !ledgerStats.isEmpty:
                    PlayerStatsLedger(
                        stats: ledgerStats,
                        position: player.position,
                        currentTeamAbbrev: standing == .noTeam ? nil : team?.abbrev,
                        highlightedSeason: highlightedSeason,
                        inProgressSeason: viewModel.inProgressSeason,
                        mark: markColor
                    )
                case .empty, .loaded:
                    ContentUnavailableView("No stats available", systemImage: "chart.bar.xaxis")
                        .frame(maxWidth: .infinity)
                case .failed(let error):
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                        Text(error.recoveryDescription)
                            .foregroundStyle(chrome.mutedText)
                        Button("Retry") { Task { await viewModel.retry() } }
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityIdentifier("player-profile-full-stats-retry")
                    }
                    .padding(.top, DesignTokens.Spacing.sm)
                }
            }
        }
        .loadStateTransition(viewModel.statsState)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player-profile-full-stats")
    }

    // Merge spec: the deleted card's POSITION DEPTH list, read-only here — reordering is
    // the edit-mode PositionReorderSheet's job. Tapping another row swaps this screen to
    // that player in place (onSelectPlayer); it never pushes.
    @ViewBuilder
    private var depthSection: some View {
        let jobs = depthContext?.jobs(player).filter { !$0.players.isEmpty } ?? []
        if !jobs.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionHeader(
                    PlayerProfileSection.depthChartTitle,
                    meta: jobs.count == 1 ? depthJobTitle(jobs[0]) : nil,
                    isOpen: $depthOpen, identifier: "player-profile-full-depth-toggle"
                )
                if depthOpen {
                    ForEach(jobs, id: \.position) { job in
                        depthJobList(job, isTitled: jobs.count > 1)
                    }
                }
            }
            .padding(.top, DesignTokens.Spacing.sm)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("player-profile-full-depth")
        }
    }

    private func depthJobList(_ job: DepthJob, isTitled: Bool) -> some View {
        VStack(spacing: 0) {
            if isTitled {
                Text(depthJobTitle(job))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(chrome.mutedText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(job.players) { p in
                depthRow(p)
                // The filled row stands apart on its own.
                if p.id != job.players.last?.id, !usesCard || p.id != player.id {
                    hairline
                }
            }
            if job.players.count == 1 {
                Text("No backup listed")
                    .font(.footnote)
                    .foregroundStyle(chrome.mutedText)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
    }

    /// "QUARTERBACK", or "QUARTERBACK · CUSTOM" when the user reordered this position, so a
    /// custom order stays legible even though editing moved to the reorder sheet.
    private func depthJobTitle(_ job: DepthJob) -> String {
        let position = job.position.fullName.uppercased()
        return depthContext?.customPositions.contains(job.position) == true
            ? "\(position) · CUSTOM" : position
    }

    // The row for the player already on screen is inert: it is a destination, not a
    // control. Rendering it as a Button with a no-op action would make VoiceOver announce
    // "button, selected" on something that does nothing (.isSelected *adds to* the
    // inherent button trait rather than replacing it), so the current row is a plain view.
    @ViewBuilder
    private func depthRow(_ p: Player) -> some View {
        let isCurrent = p.id == player.id
        if isCurrent {
            depthRowAccessibility(depthRowLabel(p, isCurrent: true), p, traits: [.isSelected])
        } else {
            depthRowAccessibility(
                Button {
                    onSelectPlayer(p)
                } label: {
                    depthRowLabel(p, isCurrent: false)
                }
                .buttonStyle(.plain),
                p, traits: [.isButton]
            )
        }
    }

    private func availabilityNote(_ p: Player) -> String {
        guard let context = depthContext, context.showsAvailability else { return "" }
        return [
            context.isNext(p) ? "Moved up" : nil,
            p.fieldDesignation == nil ? nil : p.injuryLabel,
        ]
        .compactMap { $0 }.joined(separator: " · ")
    }

    private func depthRowLabel(_ p: Player, isCurrent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if usesCard {
                UniformDepthRow(player: p, isCurrent: isCurrent, fill: cardLook.header)
            } else {
                DepthRowContent(player: p, isCurrent: isCurrent, accent: textColor)
                    .padding(.vertical, DesignTokens.Spacing.sm)
                    .frame(minHeight: 44)
            }
            let note = availabilityNote(p)
            if !note.isEmpty {
                Text(note).font(.caption.bold())
                    .foregroundStyle(chrome.mutedText)
                    .padding(.bottom, DesignTokens.Spacing.sm)
            }
        }
        // The whole row accepts the tap, not just its glyphs.
        .contentShape(Rectangle())
    }

    private func depthRowAccessibility<V: View>(
        _ row: V, _ p: Player, traits: AccessibilityTraits
    ) -> some View {
        row
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "\(depthRankLabel(p.depthRank)), #\(p.number), \(p.name.isEmpty ? "#\(p.number)" : p.name)"
            )
            .accessibilityAddTraits(traits)
            .accessibilityValue(availabilityNote(p))
            .accessibilityIdentifier("player-profile-full-depth-row-\(p.id)")
    }

    // Draft origin and bio prose, collapsible like every other section here. Hidden
    // with neither a draft line nor bio prose.
    @ViewBuilder
    private var bioSection: some View {
        let bio = PlayerProfileDisplay.bio(player.bio, isHistorical: isHistorical)
        if bio != nil || viewModel.draftLine != nil {
            VStack(alignment: .leading, spacing: 0) {
                sectionHeader(
                    PlayerProfileSection.bioTitle, meta: nil, isOpen: $bioOpen,
                    identifier: "player-profile-full-bio-toggle"
                )
                if bioOpen, usesCard {
                    uniformBio(bio)
                } else if bioOpen {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                        if let draftLine = viewModel.draftLine {
                            Text(draftLine)
                                .monospacedDigit()
                                .accessibilityIdentifier("player-profile-full-draft")
                        }
                        if let bio {
                            Text(bio)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DesignTokens.Spacing.xs)
                }
            }
            .padding(.top, 10)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("player-profile-full-bio")
        }
    }

    private func uniformBio(_ bio: String?) -> some View {
        let born = PlayerProfileDisplay.birthplace(bio)
        let pick = viewModel.draftPick
        return PlayerBioCard(
            drafted: viewModel.draftLine == nil
                ? nil
                : PlayerProfileDisplay.draftFact(
                    pick, experience: player.experience,
                    teamName: pick?.teamAbbrev.flatMap { viewModel.teamsByAbbrev[$0]?.name }),
            born: born, bio: born == nil ? bio : nil)
    }

    // MARK: - Known for

    /// One verified career high: the claim, the mark itself, how many players have reached
    /// it, and the scope it is ranked over. Absent when no mark is rare enough.
    @ViewBuilder
    private var knownForSection: some View {
        if let claim = viewModel.knownFor {
            VStack(alignment: .leading, spacing: 0) {
                Text(PlayerProfileSection.knownForTitle)
                    .font(.caption2.weight(.heavy))
                    .tracking(1.4)
                    .foregroundStyle(markColor)
                Text(claim.headline)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("player-profile-known-for-headline")
                knownForLockup(claim)
                    .padding(.top, DesignTokens.Spacing.md)
                Text(claim.comparator)
                    .font(.footnote)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DesignTokens.Spacing.sm)
                knownForScopeButton(claim)
                if knownForScopeOpen {
                    Text(
                        "Ranks every player’s best regular-season mark from nflverse play-by-play. Players tied on a mark share its rank."
                    )
                    .font(.caption)
                    .foregroundStyle(chrome.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, DesignTokens.Spacing.sm)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, DesignTokens.Spacing.lg)
            .padding(.bottom, DesignTokens.Spacing.xs)
            .overlay(alignment: .bottom) { hairline }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("player-profile-known-for")
        }
    }

    private func knownForLockup(_ claim: PlayerKnownForClaim) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DesignTokens.Spacing.md))
        return layout {
            Text(claim.valueText)
                .font(.title.weight(.black))
                .monospacedDigit()
                .foregroundStyle(markColor)
            // Two short lines instead of one joined string, so a wrap never strands a
            // separator at the start of a line.
            VStack(alignment: .leading, spacing: 2) {
                Text(claim.when)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                if let matchup = claim.matchup {
                    Text(matchup)
                        .font(.subheadline)
                        .foregroundStyle(chrome.mutedText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func knownForScopeButton(_ claim: PlayerKnownForClaim) -> some View {
        Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                knownForScopeOpen.toggle()
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "info.circle")
                Text(claim.scope)
                    .multilineTextAlignment(.leading)
            }
            .font(.caption)
            .foregroundStyle(chrome.faintText)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(
            knownForScopeOpen ? "Hides how this is measured" : "Shows how this is measured"
        )
        .accessibilityIdentifier("player-profile-known-for-scope")
    }

    private func sectionHeader(
        _ title: String, meta: String?, isOpen: Binding<Bool>, identifier: String
    ) -> some View {
        Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                isOpen.wrappedValue.toggle()
            }
        } label: {
            let titleText = Text(title)
                .font(.caption2.weight(.heavy))
                .tracking(1.4)
                .foregroundStyle(chrome.mutedText)
            let metaText = meta.map {
                Text($0)
                    .font(.caption2)
                    .tracking(0.6)
                    .foregroundStyle(chrome.faintestText)
            }
            HStack(spacing: DesignTokens.Spacing.sm) {
                // Side by side, the meta squeezes the title into a mid-word hyphenation
                // ("ACCO-LADES") at accessibility sizes, so the pair stacks there.
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 2) {
                        titleText
                        if let metaText { metaText }
                    }
                } else {
                    titleText
                    if let metaText { metaText }
                }
                Spacer(minLength: 0)
                Image(systemName: isOpen.wrappedValue ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(markColor)
            }
            .frame(minHeight: 44)
            // The full header row accepts the tap, not just the label glyphs.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            meta.map { "\(title.capitalized), \($0.lowercased())" } ?? title.capitalized
        )
        .accessibilityValue(isOpen.wrappedValue ? "Expanded" : "Collapsed")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(identifier)
    }
}

// The injury tag's color: the same hue for every team, lightened where the page needs it.
func playerAvailabilityColor(_ availability: PlayerAvailability, chrome: DepthChrome) -> Color {
    switch availability {
    case .healthy: chrome.mutedText
    case .questionable: DesignTokens.Colors.warning
    case .out: chrome.injured
    }
}

// The role tag's color: team-driven for a starter, fixed otherwise. The caller passes a
// TeamSurfaces-resolved accent.
func playerRoleColor(_ player: Player, accent: Color, chrome: DepthChrome) -> Color {
    switch player.roleLabel.flatMap(PlayerStatus.init(rawValue:)) {
    case .starter: accent
    case .rookie: DesignTokens.Colors.statusRookie
    default: chrome.mutedText
    }
}

// The depth rank label's color: an injured athlete takes the injury tag's color.
func playerRankColor(_ player: Player, accent: Color, chrome: DepthChrome) -> Color {
    player.status == .injured
        ? playerAvailabilityColor(player.availability, chrome: chrome)
        : playerRoleColor(player, accent: accent, chrome: chrome)
}

enum PlayerProfileSection {
    static let seasonStatsTitle = "SEASON STATS"
    /// The ledger's title where one season already has its own section above it.
    static let everySeasonTitle = "EVERY SEASON"
    static let depthChartTitle = "DEPTH CHART"
    static let bioTitle = "BIO"
    static let knownForTitle = "KNOWN FOR"
}
