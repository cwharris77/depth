import SwiftUI

/// The league bracket, full screen. A wide window shows both conferences around the Super Bowl;
/// a narrower one shows one `BracketPart` a page at a time.
struct PlayoffPictureScreen: View {
    @State private var viewModel: PlayoffPictureViewModel
    @State private var opened: OpenedMatchup?
    @Environment(\.dismiss) private var dismiss

    init(viewModel: PlayoffPictureViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    struct OpenedMatchup: Identifiable {
        let round: PostseasonRoundKind
        let matchup: BracketMatchup
        var id: String { matchup.id }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .depthGround(textured: true)
        // Tiles have a set width, so text stops growing before it stops fitting.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .tracksScreen(.bracketOpened)
        .task { await viewModel.load() }
        .sheet(item: $opened) { opened in
            if case .loaded(let picture) = viewModel.loadState {
                PlayoffMatchupSheet(
                    round: opened.round, matchup: opened.matchup, picture: picture,
                    repository: viewModel.repository)
            }
        }
        .neutralChrome()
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
                .buttonStyle(.plain)
                .accessibilityLabel("Close bracket")
                .accessibilityIdentifier("bracket-close")
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.loadState {
        case .loading:
            ProgressView("Loading bracket…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(let picture):
            PlayoffPictureContent(picture: picture, teamId: viewModel.teamId) {
                opened = OpenedMatchup(round: $0, matchup: $1)
            }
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

private struct PlayoffPictureContent: View {
    let picture: PlayoffPicture
    let teamId: String?
    let onOpen: (PostseasonRoundKind, BracketMatchup) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var part: BracketPart?
    @State private var position = BracketPosition()
    /// Lines draw in and beaten teams lose their color once the bracket is on screen.
    @State private var isSettled = false

    private static let wideWidth: CGFloat = 744
    private static let maximumWidth: CGFloat = 1100
    private static let shortHeight: CGFloat = 640

    var body: some View {
        let layout = BracketLayout(bracket: picture.bracket)
        GeometryReader { proxy in
            let isShort = proxy.size.height < Self.shortHeight
            if proxy.size.width >= Self.wideWidth {
                wide(layout, width: min(proxy.size.width, Self.maximumWidth))
                    .frame(maxWidth: .infinity)
            } else {
                paged(layout, width: proxy.size.width, isShort: isShort)
            }
        }
        .onAppear {
            guard !isSettled else { return }
            if reduceMotion {
                isSettled = true
            } else {
                withAnimation(.easeOut(duration: 1).delay(0.35)) { isSettled = true }
            }
        }
    }

    // MARK: - What the bracket is

    /// A finished bracket already shows who won, so it takes no team card or caption.
    private var isOver: Bool { picture.champion != nil }

    private var caption: some View {
        HStack(spacing: 7) {
            if picture.isProjected {
                Text("PROJECTED")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.white, in: Capsule())
                Text("Today’s standings")
            } else if let round = picture.currentRound {
                Text(
                    verbatim: [
                        round == .conference
                            ? "Conference championships" : round.name(season: picture.season),
                        PostseasonCalendar.dates(of: round, season: picture.season),
                    ].compactMap { $0 }.joined(separator: " · "))
            }
        }
        .font(.caption.weight(.semibold))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bracket-caption")
    }

    private func banner(isShort: Bool) -> some View {
        PlayoffCard(
            picture: picture, teamId: teamId,
            isOwn: teamId == DepthEnvironment.userSettingsStore.favoriteTeamId,
            minHeight: isShort ? 54 : 76)
    }

    // MARK: - A page at a time

    private var openingPart: BracketPart {
        guard let teamId, let standing = picture.standing(of: teamId) else { return .afc }
        switch picture.latestGame(of: teamId)?.round {
        case .conference: return .title(of: standing.team.conference)
        case .superBowl: return .superBowl
        default: break
        }
        return BracketPart(conference: standing.team.conference)
    }

    private func paged(_ layout: BracketLayout, width: CGFloat, isShort: Bool) -> some View {
        VStack(spacing: isShort ? 6 : 10) {
            if !isOver { caption.padding(.top, -6) }
            VStack(spacing: isShort ? 6 : 10) {
                if teamId != nil, !isOver { banner(isShort: isShort) }
                PlayoffMiniMap(
                    layout: layout, teamId: teamId, selected: part ?? openingPart,
                    position: position, height: isShort ? 58 : 86, onSelect: go)
            }
            .padding(.horizontal, 12)
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(BracketPart.allCases) { part in
                        scrollingOnlyIfNeeded {
                            page(part, layout, width: width - 24, isShort: isShort)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 2)
                                .padding(.bottom, DesignTokens.Spacing.md)
                        }
                        .frame(width: width)
                        .accessibilityHidden(part != (self.part ?? openingPart))
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $part)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) {
                $0.contentOffset.x / max($0.containerSize.width, 1)
            } action: { _, progress in
                position.progress = min(max(progress, 0), CGFloat(BracketPart.allCases.count - 1))
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .onAppear { if part == nil { part = openingPart } }
    }

    /// A page that fits doesn't scroll or bounce; a taller one still reaches all of itself.
    private func scrollingOnlyIfNeeded(@ViewBuilder _ content: () -> some View) -> some View {
        let content = content()
        return ViewThatFits(in: .vertical) {
            content.frame(maxHeight: .infinity, alignment: .top)
            ScrollView(.vertical) { content }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
        }
    }

    private func go(to part: BracketPart) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) { self.part = part }
    }

    @ViewBuilder
    private func page(
        _ part: BracketPart, _ layout: BracketLayout, width: CGFloat, isShort: Bool
    ) -> some View {
        switch part {
        case .afc: side(layout, "AFC", width: width, isShort: isShort)
        case .nfc: side(layout, "NFC", width: width, isShort: isShort)
        case .afcTitle: titleGame(layout, "AFC")
        case .nfcTitle: titleGame(layout, "NFC")
        case .superBowl: superBowl(layout)
        }
    }

    /// The first two rounds of one conference, running toward the Super Bowl.
    private func side(
        _ layout: BracketLayout, _ conference: String, width: CGFloat, isShort: Bool
    ) -> some View {
        let columns = layout.columns.filter { $0.conference == conference }
        let isMirrored = conference == "NFC"
        let gap = DesignTokens.Spacing.lg
        let first = ((width - gap) * 0.555).rounded()
        let wildCard = columns.first { $0.round == .wildCard }
        let divisional = columns.first { $0.round == .divisional }
        return VStack(spacing: isShort ? 10 : 18) {
            BracketTree(layout: layout, joins: [], teamId: teamId, isSettled: isSettled) {
                HStack(spacing: gap) {
                    if isMirrored {
                        divisionalColumn(divisional, conference)
                        wildCardColumn(wildCard).frame(width: first)
                    } else {
                        wildCardColumn(wildCard).frame(width: first)
                        divisionalColumn(divisional, conference)
                    }
                }
            }
            if picture.isProjected {
                PlayoffRaceSection(picture: picture, conference: conference)
            }
        }
    }

    private func wildCardColumn(_ column: BracketLayout.Column?) -> some View {
        VStack(spacing: 0) {
            heading("WILD CARD", isTrailing: column?.conference == "NFC")
            VStack(spacing: 12) {
                ForEach(column?.tiles ?? []) { tile($0, .wildCard) }
            }
        }
    }

    private func divisionalColumn(
        _ column: BracketLayout.Column?, _ conference: String
    ) -> some View {
        VStack(spacing: 0) {
            heading("DIVISIONAL", isTrailing: conference == "AFC")
            VStack(spacing: 0) {
                let tiles = column?.tiles ?? []
                if let first = tiles.first { tile(first, .divisional) }
                join(height: 13)
                titleButton(conference)
                ForEach(tiles.dropFirst()) {
                    join(height: 13)
                    tile($0, .divisional)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func titleButton(_ conference: String) -> some View {
        Button {
            go(to: .title(of: conference))
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                if conference == "NFC" { Image(systemName: "chevron.left") }
                Text(verbatim: "\(conference) Championship").lineLimit(1).minimumScaleFactor(0.7)
                if conference == "AFC" { Image(systemName: "chevron.right") }
            }
            .font(.footnote.weight(.heavy))
            .foregroundStyle(DesignTokens.Colors.onAccent)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(.white, in: RoundedRectangle(cornerRadius: DesignTokens.Spacing.sm))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bracket-title-\(conference)")
    }

    private func titleGame(_ layout: BracketLayout, _ conference: String) -> some View {
        finalTile(layout, .conference, conference)
            .padding(.top, DesignTokens.Spacing.md)
    }

    private func superBowl(_ layout: BracketLayout) -> some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            LombardiTrophy().frame(height: 120)
            finalTile(layout, .superBowl, nil)
        }
        .padding(.top, DesignTokens.Spacing.md)
    }

    private func join(height: CGFloat) -> some View {
        Rectangle().fill(.white.opacity(0.38)).frame(width: 1.5, height: height)
    }

    @ViewBuilder
    private func finalTile(
        _ layout: BracketLayout, _ round: PostseasonRoundKind, _ conference: String?,
        isWide: Bool = true
    ) -> some View {
        let column = layout.columns.first { $0.round == round && $0.conference == conference }
        VStack(spacing: 0) {
            heading(
                conference.map { isWide ? "\($0) CHAMPIONSHIP" : "\($0) TITLE" }
                    ?? round.title(season: picture.season))
            ForEach(column?.tiles ?? []) { tile($0, round, isWide: isWide) }
        }
    }

    // MARK: - The whole tree

    private func wide(_ layout: BracketLayout, width: CGFloat) -> some View {
        let gap: CGFloat = 20
        let unit = (width - DesignTokens.Spacing.md * 2 - gap * 4) / 822
        return scrollingOnlyIfNeeded {
            VStack(spacing: DesignTokens.Spacing.md) {
                if !isOver {
                    HStack(spacing: gap) {
                        if teamId != nil { banner(isShort: true) }
                        caption
                            .frame(maxWidth: teamId == nil ? .infinity : nil)
                            .fixedSize(horizontal: teamId != nil, vertical: false)
                    }
                }
                BracketTree(
                    layout: layout, joins: joins(layout), teamId: teamId, isSettled: isSettled
                ) {
                    HStack(spacing: gap) {
                        ForEach(["AFC", "NFC"], id: \.self) { conference in
                            let columns = layout.columns.filter { $0.conference == conference }
                            if conference == "NFC" {
                                VStack(spacing: 12) {
                                    finalTile(layout, .conference, "AFC", isWide: false)
                                    finalTile(layout, .superBowl, nil, isWide: false)
                                    finalTile(layout, .conference, "NFC", isWide: false)
                                }
                                .frame(width: 174 * unit)
                            }
                            // Already in screen order: the first round is outermost.
                            ForEach(columns.filter { $0.round != .conference }) { column in
                                sideColumn(column)
                                    .frame(width: (column.round == .wildCard ? 176 : 148) * unit)
                            }
                        }
                    }
                }
                if picture.isProjected {
                    HStack(alignment: .top, spacing: 36) {
                        PlayoffRaceSection(
                            picture: picture, conference: "AFC", namesConference: true)
                        PlayoffRaceSection(
                            picture: picture, conference: "NFC", namesConference: true)
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.md)
            .frame(width: width)
        }
    }

    private func sideColumn(_ column: BracketLayout.Column) -> some View {
        VStack(spacing: 0) {
            heading(
                column.round == .wildCard
                    ? "\(column.conference ?? "") WILD CARD" : column.round.title,
                isTrailing: column.conference == "NFC")
            VStack(spacing: column.round == .wildCard ? 12 : 48) {
                ForEach(column.tiles) { tile($0, column.round) }
            }
            .frame(maxHeight: .infinity)
        }
    }

    /// The Divisional games and the title game they lead to, joined before either is decided.
    private func joins(_ layout: BracketLayout) -> [BracketTreeJoin] {
        ["AFC", "NFC"].flatMap { conference -> [BracketTreeJoin] in
            let columns = layout.columns.filter { $0.conference == conference }
            guard let title = columns.first(where: { $0.round == .conference })?.tiles.first
            else { return [] }
            return (columns.first { $0.round == .divisional }?.tiles ?? []).map {
                BracketTreeJoin(fromID: $0.id, toID: title.id, isMirrored: conference == "NFC")
            }
        }
    }

    // MARK: - Pieces

    private func heading(_ text: String, isTrailing: Bool? = nil) -> some View {
        Text(verbatim: text)
            .font(.caption2.weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(
                maxWidth: .infinity,
                alignment: isTrailing.map { $0 ? .trailing : .leading } ?? .center
            )
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }

    private func ring(_ includesTeam: Bool, _ team: Team?) -> Color? {
        guard includesTeam, let team else { return nil }
        return Color(hex: TeamLook(colors: team.colors.jersey, teamId: team.id).brightMark)
    }

    private func tile(
        _ tile: BracketLayout.Tile, _ round: PostseasonRoundKind, isWide: Bool = false
    ) -> some View {
        let team = teamId.flatMap { picture.standing(of: $0)?.team }
        return Group {
            switch tile {
            case .bye(let bye):
                PlayoffByeTile(
                    team: bye, picture: picture, ring: ring(bye.team.id == teamId, team))
            case .matchup(let matchup):
                PlayoffTile(
                    round: round, matchup: matchup, picture: picture,
                    ring: ring(matchup.includes(teamId), team), isWide: isWide,
                    isSettled: isSettled, onOpen: { onOpen(round, $0) })
            }
        }
        .anchorPreference(key: BracketTreeBounds.self, value: .bounds) { [tile.id: $0] }
    }
}

/// Two tiles joined whether or not anyone has advanced between them.
private struct BracketTreeJoin {
    let fromID: String
    let toID: String
    let isMirrored: Bool
}

private struct BracketTreeBounds: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(
        value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]
    ) {
        value.merge(nextValue()) { $1 }
    }
}

/// Tiles with the lines between them drawn behind.
private struct BracketTree<Content: View>: View {
    let layout: BracketLayout
    let joins: [BracketTreeJoin]
    let teamId: String?
    let isSettled: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .backgroundPreferenceValue(BracketTreeBounds.self) { anchors in
                GeometryReader { proxy in
                    ForEach(joins.indices, id: \.self) { index in
                        let join = joins[index]
                        if let from = anchors[join.fromID], let to = anchors[join.toID] {
                            Elbow(from: proxy[from], to: proxy[to], isMirrored: join.isMirrored)
                                .stroke(.white.opacity(0.38), lineWidth: 1.5)
                        }
                    }
                    ForEach(layout.advances.indices, id: \.self) { index in
                        let advance = layout.advances[index]
                        if let from = anchors[advance.fromID], let to = anchors[advance.toID] {
                            let isMine = advance.team.team.id == teamId
                            Elbow(
                                from: proxy[from], to: proxy[to],
                                isMirrored: advance.isMirrored
                            )
                            .trim(from: 0, to: isSettled ? 1 : 0)
                            .stroke(
                                isMine ? mark(advance.team.team) : .white.opacity(0.6),
                                style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)
                            )
                            .zIndex(isMine ? 1 : 0)
                        }
                    }
                }
                .accessibilityHidden(true)
            }
            .fixedSize(horizontal: false, vertical: true)
    }

    private func mark(_ team: Team) -> Color {
        Color(hex: TeamLook(colors: team.colors.jersey, teamId: team.id).brightMark)
    }
}

/// A line from one tile's inner edge to the next round's.
private struct Elbow: Shape {
    let from: CGRect
    let to: CGRect
    let isMirrored: Bool

    func path(in rect: CGRect) -> Path {
        let start = CGPoint(x: isMirrored ? from.minX : from.maxX, y: from.midY)
        let end = CGPoint(x: isMirrored ? to.maxX : to.minX, y: to.midY)
        let turn = (start.x + end.x) / 2
        return Path { path in
            path.move(to: start)
            path.addLine(to: CGPoint(x: turn, y: start.y))
            path.addLine(to: CGPoint(x: turn, y: end.y))
            path.addLine(to: end)
        }
    }
}
