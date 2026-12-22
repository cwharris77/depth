import SwiftUI

// PlayerProfileView's season ledger: category
// tabs generated from the player's own data, one hairline row per season with a bar scaled
// to the career best (the dashed mark every row shares), a tap-to-open detail strip, and a
// CAREER totals line. Bars sit on no track so they read as amounts, not progress. The vocabulary
// (which metric, which figures) is PlayerStatCategory's -- this view only lays it out.
struct PlayerStatsLedger: View {
    let stats: [PlayerSeasonStats]
    let position: Position
    /// The team the profile was opened from. Seasons played for it get the team-tinted bar;
    /// seasons elsewhere stay neutral, so a trade reads at a glance.
    let currentTeamAbbrev: String?
    /// The season to highlight; nil highlights the newest row.
    let highlightedSeason: Int?
    /// The season still being played (`PlayerStatLedger.inProgressSeason`); its row gets the
    /// striped bar and IN PROGRESS tag.
    let inProgressSeason: Int?
    @Environment(\.depthChrome) private var chrome
    let mark: Color

    @State private var selectedScope: PlayerSeasonType?
    @State private var selection: PlayerStatCategory?
    @State private var expanded: Set<String> = []

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var yearWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .caption) private var teamWidth: CGFloat = 32
    @ScaledMetric(relativeTo: .caption2) private var careerLabelWidth: CGFloat = 72

    private var includesPlayoffs: Bool {
        stats.contains { $0.seasonType == .postseason && $0.hasPlayedGames }
    }

    private var scope: PlayerSeasonType {
        guard includesPlayoffs else { return .regular }
        if let selectedScope { return selectedScope }
        return stats.contains { $0.seasonType == .regular && $0.hasPlayedGames }
            ? .regular : .postseason
    }

    var body: some View {
        let seasons = PlayerStatLedger.playedSeasons(stats, in: scope)
        let categories = PlayerStatCategory.categories(for: seasons, position: position)
        let category = selection.flatMap { categories.contains($0) ? $0 : nil } ?? categories.first
        VStack(alignment: .leading, spacing: 0) {
            if includesPlayoffs {
                DepthSegmentedControl(
                    options: [PlayerSeasonType.regular, .postseason].map {
                        DepthSegmentedOption(
                            value: $0, label: $0.title,
                            identifier: "player-profile-stats-scope-\($0.rawValue)")
                    },
                    selection: scope,
                    onChange: { selectedScope = $0 },
                    activeColor: chrome.fill,
                    activeTextColor: chrome.onFill,
                    fullWidth: true
                )
                .padding(.vertical, DesignTokens.Spacing.sm)
            }

            if let category {
                DepthTabBar(
                    options: categories.map {
                        DepthSegmentedOption(
                            value: $0, label: $0.title,
                            identifier: "player-profile-full-tab-\($0.rawValue)"
                        )
                    },
                    selection: category,
                    onChange: { selection = $0 },
                    activeColor: mark
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { hairline(DesignTokens.Colors.borderDefault) }

                let best = category.careerBest(among: seasons)
                caption(category, best: best)

                ForEach(Array(seasons.enumerated()), id: \.element.id) { index, season in
                    row(
                        season, index: index, category: category, best: best,
                        barFraction: category.barFraction(season, among: seasons))
                }

                careerRow(category, seasons: seasons)
            } else {
                Text("No \(scope.title.lowercased()) stats available")
                    .font(.footnote)
                    .foregroundStyle(DesignTokens.Colors.textMuted)
                    .padding(.vertical, DesignTokens.Spacing.md)
            }
        }
        .monospacedDigit()
    }

    // The trailing figure names what the dashed mark at the end of every bar stands for, so
    // it sits flush with that mark. Narrow widths and large type drop "CAREER", then stack.
    private func caption(_ category: PlayerStatCategory, best: PlayerSeasonStats?) -> some View {
        let title = "\(category.barMetricName) BY SEASON"
        let bestFigure = best.map { "\(category.headline($0).value) · \(String($0.season))" }
        let bestLabel = scope == .postseason ? "PLAYOFF BEST" : "CAREER BEST"
        return ViewThatFits(in: .horizontal) {
            captionLine(title, best: bestFigure.map { "\(bestLabel) \($0)" })
            captionLine(title, best: bestFigure.map { "BEST \($0)" })
            VStack(alignment: .leading, spacing: 2) {
                captionText(title, color: chrome.faintestText)
                if let bestFigure {
                    captionText("CAREER BEST \(bestFigure)", color: DesignTokens.Colors.textFaint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 10)
        .padding(.bottom, 4)
        .accessibilityHidden(true)
    }

    private func captionLine(_ title: String, best: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
            captionText(title, color: chrome.faintestText)
            Spacer(minLength: 0)
            if let best { captionText(best, color: DesignTokens.Colors.textFaint) }
        }
    }

    private func captionText(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .tracking(0.9)
            .foregroundStyle(color)
            .fixedSize()
    }

    private func row(
        _ season: PlayerSeasonStats, index: Int, category: PlayerStatCategory,
        best: PlayerSeasonStats?, barFraction: Double
    ) -> some View {
        let key = "\(category.rawValue)-\(season.id)"
        let isOpen = expanded.contains(key)
        let details = category.details(season)
        let isHighlighted = PlayerStatLedger.isHighlighted(
            season, index: index, highlightedSeason: highlightedSeason)
        let isCurrentTeam = currentTeamAbbrev != nil && season.teamAbbrev == currentTeamAbbrev
        let isCareerBest = best?.id == season.id
        let isInProgress =
            season.seasonType == .regular && index == 0 && season.season == inProgressSeason
        let barColor =
            isHighlighted ? mark : isCurrentTeam ? mark.opacity(0.5) : Color.white.opacity(0.22)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                    if isOpen { expanded.remove(key) } else { expanded.insert(key) }
                }
            } label: {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    rowFigures(
                        season: season, category: category, isHighlighted: isHighlighted,
                        isCurrentTeam: isCurrentTeam,
                        status: isInProgress ? .inProgress : isCareerBest ? .careerBest : nil,
                        chevron: details.isEmpty ? nil : isOpen
                    )
                    bar(
                        fraction: barFraction,
                        color: barColor, isInProgress: isInProgress, showsBestMark: best != nil
                    )
                }
                .padding(.vertical, 10)
                // The whole padded row accepts the tap, not just its glyphs.
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(details.isEmpty)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                PlayerStatLedger.rowLabel(
                    for: season, category: category, isCareerBest: isCareerBest,
                    isInProgress: isInProgress)
            )
            .accessibilityValue(details.isEmpty ? "" : isOpen ? "Expanded" : "Collapsed")
            .accessibilityHint(details.isEmpty ? "" : "Shows more stats for this season")
            .accessibilityIdentifier("player-profile-full-season-\(season.season)")

            if isOpen {
                detailStrip(details)
                    .padding(.bottom, 11)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .top) { hairline(DesignTokens.Colors.borderSubtle) }
    }

    @ViewBuilder
    private func rowFigures(
        season: PlayerSeasonStats, category: PlayerStatCategory, isHighlighted: Bool,
        isCurrentTeam: Bool, status: SeasonStatus?, chevron isOpen: Bool?
    ) -> some View {
        let year = Text(String(season.season))
            .font(.footnote.weight(isHighlighted ? .heavy : .bold))
            .foregroundStyle(isHighlighted ? mark : DesignTokens.Colors.textPrimary)
        let team = Text(season.teamAbbrev ?? "—")
            .font(.caption)
            .foregroundStyle(
                isCurrentTeam ? DesignTokens.Colors.textMuted : DesignTokens.Colors.textFaint)
        let headline = Text(category.headline(season).value)
            .font(.footnote.weight(.heavy))
            .foregroundStyle(DesignTokens.Colors.textPrimary)
        let summary = summaryText(category.summary(season))

        // At accessibility sizes the fixed year/team columns can't hold their text, so the
        // row stacks into an identity line over a figures line.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
                    year
                    team
                    statusTag(status)
                    Spacer(minLength: 0)
                    chevronIcon(isOpen)
                }
                headline
                summary
            }
        } else {
            // The status tag rides inline when the figures leave room for it, otherwise it
            // drops to its own line rather than squeezing the headline figure into a wrap.
            let figures = { (tag: SeasonStatus?) in
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
                    year.frame(width: yearWidth, alignment: .leading)
                    team.frame(width: teamWidth, alignment: .leading)
                    statusTag(tag)
                    Spacer(minLength: 10)
                    headline.lineLimit(1).fixedSize()
                    summary.lineLimit(1).fixedSize()
                    chevronIcon(isOpen)
                }
            }
            ViewThatFits(in: .horizontal) {
                figures(status)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    figures(nil)
                    statusTag(status)
                }
            }
        }
    }

    private func summaryText(_ figures: [PlayerStatFigure]) -> some View {
        Text(figures.map { "\($0.value) \($0.short)" }.joined(separator: " · "))
            .font(.caption)
            .foregroundStyle(DesignTokens.Colors.textMuted)
    }

    @ViewBuilder
    private func chevronIcon(_ isOpen: Bool?) -> some View {
        Group {
            if let isOpen {
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isOpen ? mark : chrome.faintestText)
            } else {
                Color.clear
            }
        }
        .frame(width: 14, alignment: .trailing)
    }

    private enum SeasonStatus {
        case inProgress
        case careerBest
    }

    // An in-progress season outranks the best tag: the caption already names the best
    // season's year, but nothing else says this season's total is still growing.
    @ViewBuilder
    private func statusTag(_ status: SeasonStatus?) -> some View {
        switch status {
        case .inProgress:
            Text("IN PROGRESS")
                .font(.caption2.weight(.bold))
                .tracking(0.6)
                .foregroundStyle(mark)
                .fixedSize()
        case .careerBest:
            Text("BEST")
                .font(.caption2.weight(.bold))
                .tracking(0.6)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(DesignTokens.Colors.surfaceChip, in: Capsule())
                .fixedSize()
        case nil:
            EmptyView()
        }
    }

    // No background track: a filled track reads as a gauge filling up as games are played.
    // The full width is the career best, marked by a dashed tick that lines up row to row.
    private func bar(fraction: Double, color: Color, isInProgress: Bool, showsBestMark: Bool)
        -> some View
    {
        GeometryReader { proxy in
            Group {
                if isInProgress {
                    InProgressBarFill(color: color)
                } else {
                    Capsule().fill(color)
                }
            }
            .frame(width: proxy.size.width * fraction)
        }
        .frame(height: 6)
        .overlay(alignment: .trailing) {
            if showsBestMark {
                CareerBestMark()
                    .stroke(
                        DesignTokens.Colors.textFaint,
                        style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])
                    )
                    .frame(width: 2, height: 18)
            }
        }
        .accessibilityHidden(true)
    }

    // A hairline grid: cells sit on the app ground over a white-alpha backing, so the 1pt
    // gaps between them read as rules. Four figures lay out 2x2 rather than 3+1; any other
    // short final row is padded with blank cells so the backing never shows as a gray block.
    private func detailStrip(_ figures: [PlayerStatFigure]) -> some View {
        let columnCount =
            dynamicTypeSize.isAccessibilitySize
            ? 1
            : figures.count == 4 ? 2 : min(3, figures.count)
        let padded =
            figures.map(Optional.some)
            + Array(
                repeating: nil, count: (columnCount - figures.count % columnCount) % columnCount)
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: columnCount),
            spacing: 1
        ) {
            ForEach(Array(padded.enumerated()), id: \.offset) { _, figure in
                VStack(alignment: .leading, spacing: 2) {
                    if let figure {
                        Text(figure.short)
                            .font(.caption2.weight(.bold))
                            .tracking(0.9)
                            .foregroundStyle(DesignTokens.Colors.textFaint)
                        Text(figure.value)
                            .font(.subheadline.weight(.heavy))
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, DesignTokens.Spacing.sm)
                .background(chrome.ground)
                .background(DesignTokens.Colors.surfaceCard2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(figure.map { "\($0.spoken), \($0.value)" } ?? "")
                .accessibilityHidden(figure == nil)
            }
        }
        .background(DesignTokens.Colors.surfaceChip)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    private func careerRow(_ category: PlayerStatCategory, seasons: [PlayerSeasonStats])
        -> some View
    {
        let career = PlayerStatLedger.careerTotals(seasons)
        let games = career.games ?? 0
        // The row already leads with career GP, so a summary that is itself GP (single-metric
        // defensive categories) would print it twice.
        let summary = category.summary(career).filter { $0.short != "GP" }
        let careerScope = career.seasonType == .postseason ? "Career playoffs" : "Career"
        let label = HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
            Text("CAREER")
                .font(.caption2.weight(.heavy))
                .tracking(0.9)
                .foregroundStyle(mark)
                .frame(
                    width: dynamicTypeSize.isAccessibilitySize ? nil : careerLabelWidth,
                    alignment: .leading)
            Text("\(games) GP")
                .font(.caption)
                .foregroundStyle(DesignTokens.Colors.textFaint)
        }
        .fixedSize()
        let totals = HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
            Text(category.headline(career).value)
                .font(.footnote.weight(.heavy))
                .foregroundStyle(mark)
            summaryText(summary)
            // Holds the chevron column the season rows reserve, so the figures align.
            Color.clear.frame(width: 14)
        }
        .lineLimit(1)
        .fixedSize()
        // One line when it fits; otherwise the totals move under the label, still
        // right-aligned, rather than wrapping the summary mid-figure.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
                label
                Spacer(minLength: 10)
                totals
            }
            VStack(alignment: .trailing, spacing: DesignTokens.Spacing.xs) {
                label.frame(maxWidth: .infinity, alignment: .leading)
                totals
            }
        }
        .padding(.top, 11)
        .padding(.bottom, 2)
        .overlay(alignment: .top) { hairline(mark.opacity(0.45)) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            ([
                "\(careerScope), \(games) games played",
                "\(category.headline(career).spoken) \(category.headline(career).value)",
            ]
                + summary.map { "\($0.value) \($0.spoken)" })
                .joined(separator: ", ")
        )
        .accessibilityIdentifier("player-profile-full-career")
    }

    private func hairline(_ color: Color) -> some View {
        Rectangle().fill(color).frame(height: 1)
    }
}

// A vertical line down the middle of its frame: the career-best tick at the end of each bar.
private struct CareerBestMark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}

// Diagonal stripes for a season still being played, so its bar reads as unfinished
// without implying how much is left.
private struct InProgressBarFill: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color.opacity(0.4)))
            var stripes = Path()
            var x = -size.height
            while x < size.width {
                stripes.move(to: CGPoint(x: x, y: size.height))
                stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 5
            }
            context.stroke(stripes, with: .color(color), lineWidth: 2.5)
        }
        .clipShape(Capsule())
    }
}

// Stands in for the ledger while stats load, sized to the same row rhythm so the section
// doesn't jump when real rows land.
struct PlayerStatsLedgerSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(DesignTokens.Colors.surfacePlaceholder).frame(width: 140, height: 12)
                .padding(.vertical, 16)
            ForEach(0..<3, id: \.self) { _ in
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    HStack {
                        Capsule().fill(DesignTokens.Colors.surfacePlaceholder).frame(
                            width: 64, height: 12)
                        Spacer()
                        Capsule().fill(DesignTokens.Colors.surfacePlaceholder).frame(
                            width: 96, height: 12)
                    }
                    Capsule().fill(DesignTokens.Colors.borderSubtle).frame(height: 6)
                }
                .padding(.vertical, 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading season stats")
    }
}
