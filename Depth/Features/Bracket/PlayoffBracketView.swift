import SwiftUI

// The league bracket, full screen. A wide window shows all seven columns at once; a
// narrower one swipes across the same tree a column at a time.
struct PlayoffBracketScreen: View {
    @State private var viewModel: PlayoffBracketViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: PlayoffBracketViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            header
            content
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.Colors.bg.ignoresSafeArea())
        // Columns have a set width, so text stops growing before it stops fitting.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .tracksScreen(.bracketOpened)
        .task { await viewModel.load() }
    }

    private var header: some View {
        ZStack {
            Text(verbatim: "\(viewModel.season) PLAYOFFS")
                .font(.headline.weight(.black))
                .accessibilityAddTraits(.isHeader)
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.bold())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .accessibilityLabel("Close bracket")
                .accessibilityIdentifier("bracket-close")
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.loadState {
        case .loading:
            ProgressView("Loading bracket…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(let bracket):
            PlayoffBracketGrid(bracket: bracket)
        case .failed(let error):
            ContentUnavailableView {
                Label("Couldn't load bracket", systemImage: "wifi.slash")
            } description: {
                Text(error.recoveryDescription)
            } actions: {
                Button("Retry") { Task { await viewModel.load() } }
                    .depthStateButton()
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("bracket-retry")
            }
        }
    }
}

struct PlayoffBracketGrid: View {
    let bracket: PostseasonBracket

    private static let columnCount: CGFloat = 7
    private static let compactSpacing: CGFloat = 12
    private static let minimumColumnWidth: CGFloat = 96
    private static let swipeColumnWidth: CGFloat = 148
    private static let swipeSpacing: CGFloat = 24
    private static let maximumHeight: CGFloat = 600

    @State private var position: String?

    static func showsWholeTree(width: CGFloat) -> Bool {
        width >= columnCount * minimumColumnWidth + (columnCount - 1) * compactSpacing
    }

    var body: some View {
        let layout = BracketLayout(bracket: bracket)
        GeometryReader { proxy in
            if Self.showsWholeTree(width: proxy.size.width) {
                tree(layout, columnWidth: nil, spacing: Self.compactSpacing)
                    .frame(maxHeight: Self.maximumHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                swipeable(layout)
            }
        }
        .padding(.bottom, DesignTokens.Spacing.xs)
    }

    private func swipeable(_ layout: BracketLayout) -> some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            jumpBar(layout.columns)
            ScrollView(.horizontal) {
                tree(layout, columnWidth: Self.swipeColumnWidth, spacing: Self.swipeSpacing)
                    .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position)
            .scrollIndicators(.hidden)
            .frame(maxHeight: Self.maximumHeight)
            Spacer(minLength: 0)
            Text("Swipe to follow the road to the Super Bowl")
                .font(.caption)
                .foregroundStyle(DesignTokens.Colors.textMuted)
        }
    }

    private func jumpBar(_ columns: [BracketLayout.Column]) -> some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            ForEach(columns) { column in
                let isSelected = column.id == (position ?? columns.first?.id)
                Button {
                    withAnimation { position = column.id }
                } label: {
                    Text(verbatim: jumpTitle(column))
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            isSelected
                                ? DesignTokens.Colors.accent : DesignTokens.Colors.surfaceChip,
                            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                }
                .buttonStyle(.plain)
                .foregroundStyle(
                    isSelected ? DesignTokens.Colors.onAccent : DesignTokens.Colors.textSecondary
                )
                .accessibilityLabel(column.title(season: bracket.season))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("bracket-jump-\(column.id)")
            }
        }
    }

    private func jumpTitle(_ column: BracketLayout.Column) -> String {
        let conference = column.conference ?? ""
        return switch column.round {
        case .wildCard: "\(conference) WC"
        case .divisional: "DIV"
        case .conference: conference
        case .superBowl: "SB"
        }
    }

    /// A nil column width shares the window between the columns.
    private func tree(
        _ layout: BracketLayout, columnWidth: CGFloat?, spacing: CGFloat
    ) -> some View {
        HStack(spacing: spacing) {
            ForEach(layout.columns) { column in
                BracketColumnView(
                    column: column, season: bracket.season, isRoomy: columnWidth != nil
                )
                .frame(width: columnWidth)
                .id(column.id)
            }
        }
        .backgroundPreferenceValue(BracketTileBounds.self) { anchors in
            GeometryReader { proxy in
                ForEach(layout.advances.indices, id: \.self) { index in
                    let advance = layout.advances[index]
                    if let from = anchors[advance.fromID], let to = anchors[advance.toID] {
                        connector(
                            from: proxy[from], to: proxy[to], mirrored: advance.isMirrored
                        )
                        .stroke(
                            Color(hex: TeamSurfaces.mark(advance.team.team.colors.jersey)),
                            style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("bracket-grid")
    }

    /// An elbow from one tile's inner edge to the next round's.
    private func connector(from: CGRect, to: CGRect, mirrored: Bool) -> Path {
        let start = CGPoint(x: mirrored ? from.minX : from.maxX, y: from.midY)
        let end = CGPoint(x: mirrored ? to.maxX : to.minX, y: to.midY)
        let turn = (start.x + end.x) / 2
        return Path { path in
            path.move(to: start)
            path.addLine(to: CGPoint(x: turn, y: start.y))
            path.addLine(to: CGPoint(x: turn, y: end.y))
            path.addLine(to: end)
        }
    }
}

private struct BracketTileBounds: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(
        value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]
    ) {
        value.merge(nextValue()) { $1 }
    }
}

private struct BracketColumnView: View {
    let column: BracketLayout.Column
    let season: Int
    let isRoomy: Bool

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            title
            // Equal shares of the height center each later round between the games before it.
            VStack(spacing: 0) {
                ForEach(column.tiles) { tile in
                    tileView(tile)
                        .anchorPreference(key: BracketTileBounds.self, value: .bounds) {
                            [tile.id: $0]
                        }
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private var title: some View {
        Text(verbatim: column.title(season: season))
            .font(.caption2.weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(DesignTokens.Colors.textMuted)
            .padding(.bottom, DesignTokens.Spacing.xs)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                Rectangle().fill(conferenceColor).frame(height: 2)
            }
            .accessibilityAddTraits(.isHeader)
    }

    private var conferenceColor: Color {
        switch column.conference {
        case "AFC": DesignTokens.Colors.conferenceAFC
        case "NFC": DesignTokens.Colors.conferenceNFC
        default: DesignTokens.Colors.trophySilverMid
        }
    }

    @ViewBuilder
    private func tileView(_ tile: BracketLayout.Tile) -> some View {
        switch tile {
        case .matchup(let matchup):
            BracketMatchupCard(
                matchup: matchup, isSuperBowl: column.round == .superBowl, isRoomy: isRoomy)
        case .bye(let team):
            BracketByeCard(team: team, isRoomy: isRoomy)
        }
    }
}

private struct BracketMatchupCard: View {
    let matchup: BracketMatchup
    let isSuperBowl: Bool
    let isRoomy: Bool

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            // Visitor over host, the order scoreboards list them.
            VStack(spacing: 0) {
                // Inside the card so the advance lines still meet its middle.
                if let kickoffLabel {
                    kickoff(kickoffLabel)
                }
                row(matchup.away, score: matchup.awayScore)
                Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
                row(matchup.home, score: matchup.homeScore)
            }
            .bracketCard(
                border: isSuperBowl
                    ? DesignTokens.Colors.trophySilverShade : DesignTokens.Colors.borderDefault)
            if isSuperBowl, let champion = matchup.winner {
                Text(verbatim: "\(champion.team.name.uppercased()) WIN")
                    .font(.caption2.weight(.black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(DesignTokens.Colors.trophySilverLight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("bracket-matchup-\(matchup.id)")
    }

    /// When a game still to be played is on.
    private var kickoffLabel: String? {
        guard let date = matchup.date, matchup.homeScore == nil, matchup.awayScore == nil else {
            return nil
        }
        return ScheduleKickoffFormatter.dateLabel(
            date: date, kickoffTime: matchup.kickoffTime, isPlayed: false)
    }

    /// Breaks at the separator when the column is too narrow for one line.
    private func kickoff(_ label: String) -> some View {
        ViewThatFits(in: .horizontal) {
            Text(verbatim: label)
            Text(verbatim: label.replacingOccurrences(of: " · ", with: "\n"))
                .minimumScaleFactor(0.7)
        }
        .font(.caption2.weight(.semibold))
        .multilineTextAlignment(.center)
        .foregroundStyle(DesignTokens.Colors.textMuted)
        .padding(.horizontal, DesignTokens.Spacing.xs)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.Colors.surfaceChip)
    }

    private func row(_ team: BracketTeam?, score: Int?) -> some View {
        let isWinner = team != nil && team?.team.id == matchup.winnerId
        let isLoser = matchup.winnerId != nil && !isWinner
        return BracketTeamRow(team: team, isDimmed: isLoser, isRoomy: isRoomy) {
            if let score {
                Text(verbatim: "\(score)")
                    .font(
                        (isRoomy ? Font.subheadline : .caption).weight(isWinner ? .black : .regular)
                    )
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .overlay(alignment: .leading) {
            if isWinner, let team {
                Rectangle()
                    .fill(Color(hex: TeamSurfaces.fill(team.team.colors.jersey)))
                    .frame(width: 3)
            }
        }
    }

    private var accessibilityLabel: String {
        guard matchup.away != nil || matchup.home != nil else { return "To be decided" }
        let sides = [(matchup.away, matchup.awayScore), (matchup.home, matchup.homeScore)]
            .map { team, score in
                guard let team else { return "To be decided" }
                let seed = team.seed.map { "seed \($0) " } ?? ""
                let points = score.map { " \($0)" } ?? ""
                return "\(seed)\(team.team.city) \(team.team.name)\(points)"
            }
        return (sides + [kickoffLabel].compactMap { $0 }).joined(separator: ", ")
    }
}

private struct BracketByeCard: View {
    let team: BracketTeam
    let isRoomy: Bool

    var body: some View {
        BracketTeamRow(team: team, isDimmed: false, isRoomy: isRoomy) {
            Text("BYE")
                .font(.caption2.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(DesignTokens.Colors.textFaint)
        }
        .bracketCard(border: DesignTokens.Colors.borderInput, isDashed: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(team.team.city) \(team.team.name), first-round bye")
    }
}

private struct BracketTeamRow<Trailing: View>: View {
    let team: BracketTeam?
    let isDimmed: Bool
    let isRoomy: Bool
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 3) {
            if let team {
                Text(verbatim: team.seed.map(String.init) ?? "")
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textFaint)
                    .frame(minWidth: 8)
                TeamIconView(team: team.team, size: isRoomy ? 20 : 16)
                Text(verbatim: team.team.abbrev)
                    .font((isRoomy ? Font.subheadline : .caption).weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text("TBD")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DesignTokens.Colors.textFaintest)
            }
            Spacer(minLength: 0)
            trailing()
        }
        .foregroundStyle(
            isDimmed ? DesignTokens.Colors.textFaint : DesignTokens.Colors.textPrimary
        )
        .padding(.horizontal, DesignTokens.Spacing.xs)
        .frame(minHeight: isRoomy ? 32 : 24)
    }
}

extension BracketLayout.Column {
    fileprivate func title(season: Int) -> String {
        guard let conference else { return round.title(season: season) }
        return round == .conference ? "\(conference) TITLE" : "\(conference) \(round.title)"
    }
}

extension View {
    fileprivate func bracketCard(border: Color, isDashed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        return
            background(DesignTokens.Colors.surfaceCard)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    border, style: StrokeStyle(lineWidth: 1, dash: isDashed ? [4, 3] : []))
            }
    }
}
