import SwiftUI

/// What the wristband shows, resolved by the team page.
struct WristbandContent {
    let teamName: String
    let page: TeamPage
    let unit: Unit
    let scheduleNote: String?
    let recordNote: String?
    let formations: [TeamFormation]
    let activeFormation: TeamFormation?
    let uniforms: [Uniform]
    let uniformTeamName: String
    let selectedUniformID: String?
    let unreadChanges: Int
    let customPositions: Int
    let isHistorical: Bool
    /// The chart to share; nil where there is none, such as a past season.
    let shareSnapshot: TeamSnapshot?
    let canReport: Bool

    var title: String {
        guard page == .roster else { return teamName }
        switch unit {
        case .offense: return "\(teamName), offense"
        case .defense: return "\(teamName), defense"
        case .special: return "\(teamName), special teams"
        }
    }
}

/// What a tap on the wristband asks the page to do once the band has slid away.
enum WristbandAction {
    case page(TeamPage)
    case formation(TeamFormation)
    case editLineup
    case changes
    case pastSeasons
    case report
}

/// A quarterback's play-call wristband: white laminated cards on black ribbed fabric. The
/// colors are the object's own and do not follow the team.
enum WristbandStyle {
    static let fabric = "#17191c"
    static let rib = "#24272c"
    static let card = "#fcfcf9"
    static let ink = "#15181c"
    static let note = "#4a5057"
    static let highlight = "#f4e63c"
    static let sky = "#8fd0f0"
    static let pen = "#b3221a"
    static let number = "#e6e7e3"

    static func font(_ style: Font.TextStyle, _ weight: Font.Weight = .bold) -> Font {
        .system(style).weight(weight).width(.condensed)
    }
}

/// Fine vertical ribs, drawn at one point per rib.
private struct WristbandFabric: View {
    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(Color(hex: WristbandStyle.fabric)))
            var ribs = Path()
            for x in stride(from: CGFloat(2), to: size.width, by: 4) {
                ribs.addRect(CGRect(x: x, y: 0, width: 2, height: size.height))
            }
            context.fill(ribs, with: .color(Color(hex: WristbandStyle.rib)))
        }
        .accessibilityHidden(true)
    }
}

private struct WristbandEdge: ViewModifier {
    let radius: CGFloat

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: radius)
    }

    func body(content: Content) -> some View {
        content
            .background { WristbandFabric().clipShape(shape) }
            .overlay { shape.strokeBorder(.white.opacity(0.18), lineWidth: 1) }
            .contentShape(shape)
    }
}

/// The closed band: a low tab at the trailing edge.
struct WristbandTab: View {
    static let height: CGFloat = 44

    let detail: String
    let unreadChanges: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Wristband")
                    .font(WristbandStyle.font(.caption, .medium))
                    .foregroundStyle(.white.opacity(0.86))
                Text(detail)
                    .font(WristbandStyle.font(.subheadline))
                    .foregroundStyle(.white)
            }
            .lineLimit(1)
            .padding(.leading, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
            .padding(.trailing, DesignTokens.Spacing.sm)
            .frame(minWidth: 104, minHeight: Self.height, alignment: .leading)
            .modifier(WristbandEdge(radius: 10))
            .overlay(alignment: .topLeading) {
                if unreadChanges > 0 {
                    Circle()
                        .fill(Color(hex: WristbandStyle.highlight))
                        .frame(width: 9, height: 9)
                        .offset(x: -3, y: -3)
                }
            }
            .shadow(color: .black.opacity(0.45), radius: 5, x: -2, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Wristband, \(detail)")
        .accessibilityValue(unreadChanges > 0 ? "\(unreadChanges) new" : "")
        .accessibilityHint("Opens formations, uniforms, schedule and stats")
        .accessibilityIdentifier("wristband-tab")
    }
}

/// The open band. Hosted in a clear full-screen cover, so it lies over the header and the tab
/// bar and VoiceOver stays inside it. It slides itself in and out: `onClose` runs once it has
/// left the screen.
struct TeamWristband: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let content: WristbandContent
    /// Height of the tab bar the band sits above.
    let bottomInset: CGFloat
    let onSelectUniform: (String) -> Void
    let onClose: (WristbandAction?) -> Void

    @State private var isOut = false
    @State private var isClosing = false
    @State private var isSwiping = false
    @State private var dragOffset: CGFloat = 0
    @State private var showsUniforms = false
    @State private var jerseyFrame: CGRect = .zero

    private static let maxWidth: CGFloat = 380
    private static let rowHeight: CGFloat = 46

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.86, Self.maxWidth)
            ZStack(alignment: .bottomTrailing) {
                Color.black.opacity(isOut ? 0.4 : 0)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityHidden(true)
                band
                    .frame(width: width)
                    .frame(maxHeight: proxy.size.height, alignment: .bottom)
                    .padding(
                        .bottom,
                        max(0, bottomInset - proxy.safeAreaInsets.bottom) + DesignTokens.Spacing.sm
                    )
                    .offset(x: reduceMotion || isOut ? dragOffset : width + 40)
                    .opacity(reduceMotion && !isOut ? 0 : 1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomTrailing)
        }
        .onAppear { withAnimation(motion) { isOut = true } }
        .accessibilityAction(.escape) { close() }
    }

    private var motion: Animation {
        DesignTokens.Motion.formation.respectingReduceMotion(reduceMotion)
    }

    private func close(_ action: WristbandAction? = nil) {
        guard !isClosing else { return }
        isClosing = true
        withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
            isOut = false
        } completion: {
            onClose(action)
        }
    }

    /// A press that turned into a swipe also ends on a cell; only the swipe counts.
    private func tapped(_ action: () -> Void) {
        guard !isSwiping, !isClosing else { return }
        action()
    }

    private var band: some View {
        ViewThatFits(in: .vertical) {
            cards
            ScrollView { cards }.scrollBounceBehavior(.basedOnSize)
        }
        .modifier(WristbandEdge(radius: 20))
        .shadow(color: .black.opacity(0.6), radius: 16, x: -6, y: 6)
        .simultaneousGesture(swipe)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wristband")
    }

    /// Measured on the screen, not the band, which moves under the finger.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                guard isSwipe(value) else { return }
                isSwiping = true
                dragOffset = max(0, value.translation.width)
            }
            .onEnded { value in
                if isSwipe(value), value.predictedEndTranslation.width > 80 {
                    close()
                } else {
                    withAnimation(motion) { dragOffset = 0 }
                }
                // The cell under the finger gets its touch-up in this same event.
                Task { isSwiping = false }
            }
    }

    /// The jersey row scrolls sideways itself.
    private func isSwipe(_ value: DragGesture.Value) -> Bool {
        if isSwiping { return true }
        return !jerseyFrame.contains(value.startLocation)
            && value.translation.width > abs(value.translation.height)
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack {
                Text(content.title)
                    .font(WristbandStyle.font(.headline))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    close()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WristbandButtonStyle())
                .accessibilityLabel("Close wristband")
                .accessibilityIdentifier("wristband-close")
            }
            pagesCard
            if content.page == .roster { fieldCards }
        }
        .padding(.leading, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
        .padding(.top, DesignTokens.Spacing.xs)
        .padding(.bottom, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
    }

    // MARK: Pages

    private var pagesCard: some View {
        HStack(spacing: 1) {
            if content.page != .roster {
                pageCell(.roster, title: "Field", note: content.unit.wristbandLabel)
            }
            pageCell(.schedule, title: "Schedule", note: content.scheduleNote)
            pageCell(.stats, title: "Stats", note: content.recordNote)
        }
        .fixedSize(horizontal: false, vertical: true)
        .modifier(WristbandCard())
    }

    private func pageCell(_ page: TeamPage, title: String, note: String?) -> some View {
        let isActive = page == content.page
        return Button {
            tapped { close(isActive ? nil : .page(page)) }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(WristbandStyle.font(.headline))
                // A space holds the line while the note loads, so the card keeps its height.
                Text(note ?? " ")
                    .font(WristbandStyle.font(.footnote, .medium))
                    .foregroundStyle(
                        Color(hex: isActive ? WristbandStyle.ink : WristbandStyle.note))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .modifier(WristbandCell(isActive: isActive, minHeight: 50))
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier("page-switcher-\(page.rawValue)")
    }

    // MARK: Field

    /// Without formations to list, the jerseys take their place and stay open.
    @ViewBuilder private var fieldCards: some View {
        if content.formations.isEmpty {
            VStack(spacing: 1) {
                if !content.uniforms.isEmpty {
                    header("Uniforms", fill: WristbandStyle.highlight)
                    jerseys
                }
                header("Field", fill: WristbandStyle.sky)
                HStack(spacing: 1) {
                    editCell
                    changesCell
                }
                HStack(spacing: 1) {
                    seasonsCell
                    if content.shareSnapshot != nil { shareCell }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .modifier(WristbandCard())
        } else {
            if showsUniforms {
                jerseys
                    .modifier(WristbandCard())
                    .transition(
                        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
            HStack(alignment: .top, spacing: 1) {
                VStack(spacing: 1) {
                    header("Formations", note: "% of snaps", fill: WristbandStyle.highlight)
                    formationList
                }
                VStack(spacing: 1) {
                    header("Field", fill: WristbandStyle.sky)
                    if !content.uniforms.isEmpty { uniformsCell }
                    editCell
                    changesCell
                    seasonsCell
                    shareCell
                }
                .frame(width: 122)
            }
            .fixedSize(horizontal: false, vertical: true)
            .modifier(WristbandCard())
        }
        if content.canReport {
            Button {
                tapped { close(.report) }
            } label: {
                HStack {
                    Text("Report a lineup issue").font(WristbandStyle.font(.subheadline))
                    Spacer()
                    Image(systemName: "arrow.right").font(.footnote.weight(.bold))
                }
                .modifier(WristbandCell())
            }
            .buttonStyle(WristbandButtonStyle())
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("report-lineup-issue")
            .modifier(WristbandCard())
        }
    }

    private func header(_ title: String, note: String? = nil, fill: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.xs) {
            Text(title).font(WristbandStyle.font(.subheadline))
            if let note { Text(note).font(WristbandStyle.font(.footnote, .medium)) }
        }
        .lineLimit(1)
        .foregroundStyle(Color(hex: WristbandStyle.ink))
        .frame(maxWidth: .infinity, minHeight: 26)
        .background(Color(hex: fill))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Scrolls past the rows that fit; the half row at the bottom shows there are more.
    private var formationList: some View {
        let rows = content.formations.sorted { $0.pct > $1.pct }
        return ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(Array(rows.enumerated()), id: \.element) { index, formation in
                        formationRow(formation, number: index + 1).id(formation)
                    }
                }
                .background(Color(hex: WristbandStyle.ink).opacity(0.35))
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: Self.rowHeight * min(CGFloat(rows.count), 5.5))
            .onAppear {
                if let active = content.activeFormation { reader.scrollTo(active) }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(hex: WristbandStyle.card))
    }

    private func formationRow(_ formation: TeamFormation, number: Int) -> some View {
        let isActive = formation == content.activeFormation
        let title = WristbandCopy.formationTitle(formation)
        let words = WristbandCopy.personnel(formation.personnel, unit: formation.unit)
        return Button {
            tapped { close(.formation(formation)) }
        } label: {
            HStack(spacing: 0) {
                Text("\(number)")
                    .font(WristbandStyle.font(.footnote))
                    .frame(width: 22)
                    .frame(maxHeight: .infinity)
                    .background(
                        Color(hex: isActive ? WristbandStyle.highlight : WristbandStyle.number))
                HStack(spacing: DesignTokens.Spacing.xs) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(WristbandStyle.font(.subheadline))
                        if let words {
                            Text(words).font(WristbandStyle.font(.caption, .medium))
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                    Text(WristbandCopy.share(formation))
                        .font(WristbandStyle.font(.footnote, .semibold).monospacedDigit())
                }
                .padding(.horizontal, 6)
                .frame(maxHeight: .infinity)
                .background(Color(hex: isActive ? WristbandStyle.highlight : WristbandStyle.card))
            }
            .foregroundStyle(Color(hex: WristbandStyle.ink))
            .frame(height: Self.rowHeight - 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityLabel(
            [title, words, "\(WristbandCopy.share(formation)) of snaps"].compactMap { $0 }
                .joined(separator: ", ")
        )
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier("formation-row")
    }

    // MARK: Actions

    private var uniformsCell: some View {
        cell(
            "Uniforms", symbol: showsUniforms ? "chevron.up" : "chevron.down",
            isActive: showsUniforms
        ) {
            withAnimation(motion) { showsUniforms.toggle() }
        }
        .accessibilityValue(showsUniforms ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("choose-uniform")
    }

    private var editCell: some View {
        cell(
            "Edit lineup",
            note: content.isHistorical
                ? "Read-only"
                : content.customPositions > 0 ? "\(content.customPositions) custom" : nil
        ) { close(.editLineup) }
        .disabled(content.isHistorical)
        .accessibilityIdentifier("edit-depth-order")
    }

    private var changesCell: some View {
        cell(
            "Changes", note: content.unreadChanges > 0 ? "\(content.unreadChanges) new" : nil
        ) { close(.changes) }
        .accessibilityIdentifier("team-feed-button")
    }

    private var seasonsCell: some View {
        cell("Past seasons") { close(.pastSeasons) }
            .accessibilityIdentifier("history-destination")
    }

    @ViewBuilder private var shareCell: some View {
        if let snapshot = content.shareSnapshot {
            WristbandShareCell(snapshot: snapshot)
        } else {
            Color(hex: WristbandStyle.card)
        }
    }

    private func cell(
        _ title: String, note: String? = nil, symbol: String? = nil, isActive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            tapped(action)
        } label: {
            HStack(spacing: DesignTokens.Spacing.xs) {
                Text(title).font(WristbandStyle.font(.subheadline))
                Spacer(minLength: 0)
                if let note {
                    Text(note)
                        .font(WristbandStyle.font(.caption).italic())
                        .foregroundStyle(Color(hex: WristbandStyle.pen))
                }
                if let symbol { Image(systemName: symbol).font(.caption.weight(.bold)) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .modifier(WristbandCell(isActive: isActive))
        }
        .buttonStyle(WristbandButtonStyle())
    }

    // MARK: Jerseys

    private var jerseys: some View {
        let selected = content.selectedUniformID ?? content.uniforms.first?.id
        return ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: DesignTokens.Spacing.xs) {
                    ForEach(content.uniforms) { uniform in
                        jersey(uniform, isSelected: uniform.id == selected).id(uniform.id)
                    }
                }
                .padding(DesignTokens.Spacing.xs)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.center, for: .alignment)
            .onAppear { reader.scrollTo(selected, anchor: .center) }
        }
        .background(Color(hex: WristbandStyle.card))
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            jerseyFrame = $0
        }
        .onDisappear { jerseyFrame = .zero }
        .sensoryFeedback(.selection, trigger: content.selectedUniformID)
    }

    private func jersey(_ uniform: Uniform, isSelected: Bool) -> some View {
        let presentation = UniformPresentation(uniform, teamName: content.uniformTeamName)
        return Button {
            onSelectUniform(uniform.id)
        } label: {
            VStack(spacing: 2) {
                UniformThumb(
                    url: UniformArt.jerseyURL(for: uniform.id), size: 54, heightMultiplier: 0.81)
                Text(presentation.title)
                    .font(WristbandStyle.font(.caption))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(Color(hex: WristbandStyle.ink))
            .padding(DesignTokens.Spacing.xs)
            .frame(width: 74)
            .background(
                Color(hex: isSelected ? WristbandStyle.highlight : WristbandStyle.card),
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityLabel(presentation.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("wristband-uniform-\(uniform.id)")
    }
}

/// Its own view so a swipe or a jersey tap does not draw the share card again.
private struct WristbandShareCell: View {
    let snapshot: TeamSnapshot

    var body: some View {
        DepthChartShareButton(snapshot: snapshot) {
            Text("Share")
                .font(WristbandStyle.font(.subheadline))
                .modifier(WristbandCell())
        }
        .buttonStyle(WristbandButtonStyle())
    }
}

/// Shades the card while pressed. Unlike the plain style it leaves a disabled cell opaque, so
/// the dark lines between cells do not show through it.
private struct WristbandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(Color(hex: WristbandStyle.ink).opacity(configuration.isPressed ? 0.12 : 0))
    }
}

/// One laminated card: square on the trailing side, where the band runs off the screen.
private struct WristbandCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 6)
        content
            .background(Color(hex: WristbandStyle.ink))
            .clipShape(shape)
    }
}

private struct WristbandCell: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    var isActive = false
    var minHeight: CGFloat = 44

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color(hex: isEnabled ? WristbandStyle.ink : WristbandStyle.note))
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .frame(
                maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .leading
            )
            .background(Color(hex: isActive ? WristbandStyle.highlight : WristbandStyle.card))
            .contentShape(Rectangle())
    }
}

private extension Unit {
    var wristbandLabel: String {
        switch self {
        case .offense: "Offense"
        case .defense: "Defense"
        case .special: "Special teams"
        }
    }
}
