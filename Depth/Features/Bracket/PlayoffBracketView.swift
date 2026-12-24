import SwiftUI

// The league bracket, presented full screen in landscape so all four rounds of both
// conferences are on screen at once.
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
        // Seven columns share the width, so text stops growing before it stops fitting.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .task { await viewModel.load() }
        .onAppear { DepthAppDelegate.setLandscapeLocked(true) }
        .onDisappear { DepthAppDelegate.setLandscapeLocked(false) }
    }

    private var header: some View {
        ZStack {
            Text(verbatim: "\(viewModel.season) PLAYOFFS")
                .font(.headline.weight(.black))
                .accessibilityAddTraits(.isHeader)
            HStack {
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
                Spacer()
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

    private static let columnSpacing: CGFloat = 12

    var body: some View {
        let layout = BracketLayout(bracket: bracket)
        HStack(spacing: Self.columnSpacing) {
            ForEach(layout.columns) { column in
                BracketColumnView(column: column, season: bracket.season)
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
        .padding(.bottom, DesignTokens.Spacing.xs)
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
        Text(verbatim: titleText)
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

    private var titleText: String {
        guard let conference = column.conference else {
            return column.round.title(season: season)
        }
        return column.round == .conference
            ? "\(conference) TITLE" : "\(conference) \(column.round.title)"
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
            BracketMatchupCard(matchup: matchup, isSuperBowl: column.round == .superBowl)
        case .bye(let team):
            BracketByeCard(team: team)
        }
    }
}

private struct BracketMatchupCard: View {
    let matchup: BracketMatchup
    let isSuperBowl: Bool

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            // Visitor over host, the order scoreboards list them.
            VStack(spacing: 0) {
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

    private func row(_ team: BracketTeam?, score: Int?) -> some View {
        let isWinner = team != nil && team?.team.id == matchup.winnerId
        let isLoser = matchup.winnerId != nil && !isWinner
        return BracketTeamRow(team: team, isDimmed: isLoser) {
            if let score {
                Text(verbatim: "\(score)")
                    .font(.caption.weight(isWinner ? .black : .regular))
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
        return sides.joined(separator: ", ")
    }
}

private struct BracketByeCard: View {
    let team: BracketTeam

    var body: some View {
        BracketTeamRow(team: team, isDimmed: false) {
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
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 3) {
            if let team {
                Text(verbatim: team.seed.map(String.init) ?? "")
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textFaint)
                    .frame(minWidth: 8)
                TeamIconView(team: team.team, size: 16)
                Text(verbatim: team.team.abbrev)
                    .font(.caption.weight(.bold))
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
        .frame(minHeight: 24)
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
