import SwiftUI

/// What the wristband shows, resolved by the team page.
struct WristbandContent {
    let page: TeamPage
    let unit: Unit
    let scheduleNote: String?
    let recordNote: String?
    let formations: [TeamFormation]
    let activeFormation: TeamFormation?
    let uniforms: [Uniform]
    let uniformTeamName: String
    let selectedUniformID: String?
    let customPositions: Int
    /// The chart on the field when Team and My Chart are kept apart; nil when they are not.
    let showsMyChart: Bool?
    /// Listed starters with a designation; empty hides the Injuries cell.
    let injuries: [InjuryReportRow]
    let isHistorical: Bool
    /// The chart to share; nil where there is none, such as a past season.
    let shareSnapshot: TeamSnapshot?
    let canReport: Bool
}

/// What a tap on the wristband asks the page to do once the band has slid away.
enum WristbandAction {
    case page(TeamPage)
    case formation(TeamFormation)
    case editLineup
    case pastSeasons
    case report
    case player(Player)
}

/// The cards that flip open above the formations, one at a time.
private enum WristbandPanel {
    case uniforms
    case chart
    case injuries
}

/// A page hinged along its bottom edge. It starts face down on the card below and turns up
/// and over, showing its plain back until it is past upright. It fades out as it lands, so a
/// closed page never sits on top of the card it turned onto.
private struct WristbandFlip: ViewModifier, @MainActor Animatable {
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(hex: WristbandStyle.number))
                    .opacity(angle < -90 ? 1 : 0)
                    .allowsHitTesting(false)
            }
            // So the page fades as one sheet instead of showing its mirrored front.
            .compositingGroup()
            .rotation3DEffect(
                .degrees(angle), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5
            )
            .opacity(min(1, max(0, (angle + 180) / 45)))
    }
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

/// One of the two elastic cuffs, a little narrower than the window it holds.
private struct WristbandElastic<Content: View>: View {
    let isTop: Bool
    @ViewBuilder let content: () -> Content

    private var shape: UnevenRoundedRectangle {
        let outer: CGFloat = 22
        return UnevenRoundedRectangle(
            topLeadingRadius: isTop ? outer : 0, bottomLeadingRadius: isTop ? 0 : outer,
            bottomTrailingRadius: isTop ? 0 : outer, topTrailingRadius: isTop ? outer : 0)
    }

    var body: some View {
        content()
            .frame(maxWidth: .infinity, minHeight: 44)
            .background { WristbandFabric().clipShape(shape) }
            .overlay { shape.strokeBorder(.white.opacity(0.16), lineWidth: 1) }
            .padding(.horizontal, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
    }
}

/// The clear window: a stitched black binding around a glossy plastic pocket that holds the
/// laminated cards.
private struct WristbandWindow: ViewModifier {
    func body(content: Content) -> some View {
        let pocket = RoundedRectangle(cornerRadius: 11)
        let binding = RoundedRectangle(cornerRadius: 18)
        content
            .padding(6)
            .background { pocket.fill(.white.opacity(0.2)) }
            .overlay { pocket.strokeBorder(.white.opacity(0.55), lineWidth: 1.5) }
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.22), location: 0),
                        .init(color: .clear, location: 0.16),
                        .init(color: .clear, location: 0.82),
                        .init(color: .white.opacity(0.1), location: 1),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .clipShape(pocket)
                .allowsHitTesting(false)
            }
            .padding(9)
            .background { binding.fill(Color(hex: WristbandStyle.fabric)) }
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .inset(by: 4)
                    .stroke(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .allowsHitTesting(false)
            }
            .overlay {
                binding.strokeBorder(.white.opacity(0.16), lineWidth: 1).allowsHitTesting(false)
            }
    }
}

/// The closed band: a low tab at the trailing edge.
struct WristbandTab: View {
    static let height: CGFloat = 44

    let detail: String
    /// Marks the detail in the highlight color, for a field that isn't the team's own chart.
    var isHighlighted = false
    let action: () -> Void

    private let tabShape = UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 10)

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Wristband")
                    .font(WristbandStyle.font(.caption, .medium))
                    .foregroundStyle(.white.opacity(0.86))
                Text(detail)
                    .font(WristbandStyle.font(.subheadline))
                    .foregroundStyle(
                        isHighlighted ? Color(hex: WristbandStyle.highlight) : .white)
            }
            .lineLimit(1)
            .padding(.leading, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
            .padding(.trailing, DesignTokens.Spacing.sm)
            .frame(minWidth: 104, minHeight: Self.height, alignment: .leading)
            .background { WristbandFabric().clipShape(tabShape) }
            .overlay { tabShape.strokeBorder(.white.opacity(0.18), lineWidth: 1) }
            .contentShape(tabShape)
            .shadow(color: .black.opacity(0.45), radius: 5, x: -2, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Wristband, \(detail)")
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
    /// Switches the field between Team (false) and My Chart (true) behind the band.
    let onSelectChart: (Bool) -> Void
    let onboarding: OnboardingController
    let onClose: (WristbandAction?) -> Void

    @State private var isOut = false
    @State private var isClosing = false
    /// The card on screen, which trails `chosen` while one closes ahead of the next.
    @State private var panel: WristbandPanel?
    @State private var chosen: WristbandPanel?
    @State private var isTurning = false

    private static let maxWidth: CGFloat = 380
    private static let margin: CGFloat = 10
    private static let rowHeight: CGFloat = 46
    private static let fieldColumnWidth: CGFloat = 134

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.88, Self.maxWidth)
            ZStack(alignment: .bottomTrailing) {
                Color.black.opacity(isOut ? 0.4 : 0)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityHidden(true)
                band
                    .frame(width: width)
                    .frame(maxHeight: proxy.size.height, alignment: .bottom)
                    .padding(.trailing, Self.margin)
                    .padding(
                        .bottom,
                        max(0, bottomInset - proxy.safeAreaInsets.bottom) + DesignTokens.Spacing.sm
                    )
                    .offset(x: reduceMotion || isOut ? 0 : width + 40)
                    .opacity(reduceMotion && !isOut ? 0 : 1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomTrailing)
        }
        .onAppear { withAnimation(motion) { isOut = true } }
        .accessibilityAction(.escape) { close() }
        .coachmarkOverlay { anchors, proxy in
            CoachmarkOverlayView(
                controller: onboarding, anchors: anchors, proxy: proxy, isOnWristband: true)
        }
        .onChange(of: onboarding.currentStep?.showsJerseys, initial: true) { _, shows in
            guard onboarding.isWalkthrough, let shows else { return }
            show(shows ? .uniforms : nil)
        }
        // The walkthrough moved on to a step that is not on the band.
        .onChange(of: onboarding.currentStep?.needsWristband == true) { wasNeeded, isNeeded in
            if wasNeeded, !isNeeded { close() }
        }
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

    /// The band never moves under a finger. Where it is too tall for the screen it first shows
    /// fewer formations, and only then scrolls as a whole.
    private var band: some View {
        ViewThatFits(in: .vertical) {
            sleeve(visibleRows: 5.5)
            sleeve(visibleRows: 4.5)
            sleeve(visibleRows: 3.5)
            ScrollView { sleeve(visibleRows: 3.5) }.scrollBounceBehavior(.basedOnSize)
        }
        .shadow(color: .black.opacity(0.6), radius: 16, x: -4, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wristband")
    }

    private func sleeve(visibleRows: CGFloat) -> some View {
        VStack(spacing: 0) {
            WristbandElastic(isTop: true) {
                HStack {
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
                .padding(.trailing, DesignTokens.Spacing.xs)
            }
            VStack(spacing: DesignTokens.Spacing.sm) {
                pagesCard
                if content.page == .roster { fieldCards(visibleRows: visibleRows) }
            }
            .modifier(WristbandWindow())
            WristbandElastic(isTop: false) { reportLink }
        }
    }

    @ViewBuilder private var reportLink: some View {
        if content.page == .roster, content.canReport {
            Button {
                close(.report)
            } label: {
                Text("Report a lineup issue")
                    .font(WristbandStyle.font(.footnote, .medium))
                    .underline()
                    .foregroundStyle(.white.opacity(0.86))
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WristbandButtonStyle())
            .accessibilityIdentifier("report-lineup-issue")
        }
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
        .coachmarkAnchor(.wristbandPages)
    }

    private func pageCell(_ page: TeamPage, title: String, note: String?) -> some View {
        let isActive = page == content.page
        return Button {
            close(isActive ? nil : .page(page))
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(WristbandStyle.font(.headline))
                // A space holds the line where there is no note, so the card keeps its height.
                Text(note ?? " ")
                    .font(WristbandStyle.font(.footnote, .medium))
                    .foregroundStyle(
                        Color(hex: isActive ? WristbandStyle.ink : WristbandStyle.note))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .modifier(WristbandCell(fill: isActive ? WristbandStyle.highlight : nil, minHeight: 50))
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier("page-switcher-\(page.rawValue)")
    }

    // MARK: Field

    /// Without formations to list, the jerseys take their place and stay open.
    @ViewBuilder private func fieldCards(visibleRows: CGFloat) -> some View {
        if content.formations.isEmpty {
            if panel == .chart { flipped { chartPanel } }
            if panel == .injuries { flipped { injuryPanel } }
            VStack(spacing: 1) {
                if !content.uniforms.isEmpty {
                    header("Uniforms")
                    jerseys.coachmarkAnchor(.wristbandJerseys)
                }
                header("Field").coachmarkAnchor(.wristbandActions)
                HStack(spacing: 1) {
                    lineupCell
                    if !content.injuries.isEmpty { injuriesCell }
                }
                HStack(spacing: 1) {
                    seasonsCell
                    if content.shareSnapshot != nil { shareCell }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .modifier(WristbandCard())
        } else {
            switch panel {
            case .uniforms:
                flipped {
                    VStack(spacing: 1) {
                        header("Uniforms")
                        jerseys
                    }
                    .coachmarkAnchor(.wristbandJerseys)
                }
            case .chart:
                flipped { chartPanel }
            case .injuries:
                flipped { injuryPanel }
            case nil:
                EmptyView()
            }
            HStack(alignment: .top, spacing: 1) {
                VStack(spacing: 1) {
                    header("Formations", note: "% of snaps")
                    formationList(visibleRows: visibleRows)
                }
                .coachmarkAnchor(.wristbandFormations)
                VStack(spacing: 1) {
                    header("Field")
                    if !content.uniforms.isEmpty { uniformsCell }
                    lineupCell
                    if !content.injuries.isEmpty { injuriesCell }
                    seasonsCell
                    shareCell
                }
                .frame(width: Self.fieldColumnWidth)
                .coachmarkAnchor(.wristbandActions)
            }
            .fixedSize(horizontal: false, vertical: true)
            .modifier(WristbandCard())
        }
    }

    private func flipped<Card: View>(@ViewBuilder _ card: () -> Card) -> some View {
        card()
            .fixedSize(horizontal: false, vertical: true)
            .modifier(WristbandCard())
            .transition(
                reduceMotion
                    ? .opacity
                    : .modifier(
                        active: WristbandFlip(angle: -180), identity: WristbandFlip(angle: 0))
            )
            // Over the cards it turns across.
            .zIndex(1)
    }

    private func toggle(_ target: WristbandPanel) {
        guard !isClosing else { return }
        show(chosen == target ? nil : target)
    }

    /// One page at a time: the open one shuts before the next turns up.
    private func show(_ target: WristbandPanel?) {
        chosen = target
        // The close in flight opens whatever is chosen when it lands.
        guard !isTurning else { return }
        guard panel != nil, panel != target else {
            withAnimation(motion) { panel = target }
            return
        }
        isTurning = true
        withAnimation(motion) {
            panel = nil
        } completion: {
            isTurning = false
            withAnimation(motion) { panel = chosen }
        }
    }

    private var chartPanel: some View {
        VStack(spacing: 1) {
            header("Depth chart")
            HStack(spacing: 1) {
                chartCell("Team", isMine: false)
                chartCell("My Chart", isMine: true)
            }
            editCell
        }
    }

    private var injuriesCell: some View {
        let isOpen = chosen == .injuries
        return cell(
            "Injuries", icon: "cross.case.fill", note: injurySummary(content.injuries),
            fill: isOpen ? WristbandStyle.sky : nil
        ) { toggle(.injuries) }
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("wristband-injuries")
    }

    /// Scrolls past four rows, so a long report doesn't push the band off the screen.
    private var injuryPanel: some View {
        let rows = VStack(spacing: 1) {
            ForEach(content.injuries, id: \.key) { injuryRow($0) }
        }
        return VStack(spacing: 1) {
            header("Injury report", note: content.unit.wristbandLabel)
            if content.injuries.count > 4 {
                ScrollView { rows }.frame(height: Self.rowHeight * 4.5)
            } else {
                rows
            }
            if content.injuries.contains(where: { $0.movedUp != nil }) {
                Text("↑ comes from the depth chart, not a confirmed starter.")
                    .font(WristbandStyle.font(.caption, .medium))
                    .foregroundStyle(Color(hex: WristbandStyle.note))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(DesignTokens.Spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: WristbandStyle.card))
            }
        }
    }

    private func injuryRow(_ row: InjuryReportRow) -> some View {
        HStack(spacing: 0) {
            Text(row.spot)
                .font(WristbandStyle.font(.footnote))
                .frame(width: 34)
                .frame(maxHeight: .infinity)
                .background(Color(hex: WristbandStyle.card))
            playerButton(row.listed, id: "listed-\(row.key)") {
                statusLine(row.listed)
            }
            if let next = row.movedUp {
                Image(systemName: "arrow.right")
                    .font(.caption.weight(.bold))
                    .frame(maxHeight: .infinity)
                    .background(Color(hex: WristbandStyle.card))
                    .accessibilityHidden(true)
                playerButton(next, id: "next-\(row.key)") {
                    Text("↑ Moved up").font(WristbandStyle.font(.caption, .medium))
                }
            }
        }
        .foregroundStyle(Color(hex: WristbandStyle.ink))
        .fixedSize(horizontal: false, vertical: true)
    }

    private func playerButton<Detail: View>(
        _ player: Player, id: String, @ViewBuilder detail: () -> Detail
    ) -> some View {
        Button {
            close(.player(player))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text("#\(player.number) \(formatLastName(player.name))")
                    .font(WristbandStyle.font(.subheadline))
                detail()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .modifier(WristbandCell(minHeight: Self.rowHeight))
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private func statusLine(_ player: Player) -> some View {
        let text = Text(player.statusLabel).font(WristbandStyle.font(.caption))
        if player.fieldDesignation == "Q" {
            text
                .padding(.horizontal, DesignTokens.Spacing.xs)
                .background(
                    DesignTokens.Colors.warning, in: Capsule())
        } else {
            text.foregroundStyle(Color(hex: WristbandStyle.pen))
        }
    }

    private func chartCell(_ title: String, isMine: Bool) -> some View {
        let isActive = content.showsMyChart == isMine
        return Button {
            guard !isClosing else { return }
            onSelectChart(isMine)
        } label: {
            Text(title)
                .font(WristbandStyle.font(.subheadline))
                .frame(maxWidth: .infinity)
                .modifier(WristbandCell(fill: isActive ? WristbandStyle.highlight : nil))
        }
        .buttonStyle(WristbandButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(isMine ? "depth-chart-mine" : "depth-chart-team")
    }

    private func header(_ title: String, note: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.xs) {
            Text(title).font(WristbandStyle.font(.subheadline))
            if let note { Text(note).font(WristbandStyle.font(.footnote, .medium)) }
        }
        .lineLimit(1)
        .foregroundStyle(Color(hex: WristbandStyle.ink))
        .frame(maxWidth: .infinity, minHeight: 26)
        .background(Color(hex: WristbandStyle.sky))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Scrolls past the rows that fit; the half row at the bottom shows there are more.
    private func formationList(visibleRows: CGFloat) -> some View {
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
            .frame(height: Self.rowHeight * min(CGFloat(rows.count), visibleRows))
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
            close(.formation(formation))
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
        let isOpen = chosen == .uniforms
        return cell(
            "Uniforms", icon: "tshirt.fill",
            fill: isOpen ? WristbandStyle.sky : nil
        ) {
            toggle(.uniforms)
            onboarding.didTap(.wristbandUniforms)
        }
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("choose-uniform")
        .coachmarkAnchor(.wristbandUniforms)
    }

    /// Opens the chart panel once there is a My Chart to switch to, and the editor before that.
    @ViewBuilder private var lineupCell: some View {
        if let showsMyChart = content.showsMyChart,
            content.customPositions > 0 || content.isHistorical
        {
            let isOpen = chosen == .chart
            cell(
                "My Chart", icon: "pencil",
                note: content.isHistorical ? "Read-only" : showsMyChart ? "Showing" : nil,
                fill: isOpen ? WristbandStyle.sky : nil
            ) { toggle(.chart) }
            .disabled(content.isHistorical)
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("wristband-my-chart")
        } else {
            editCell
        }
    }

    private var editCell: some View {
        let title =
            content.showsMyChart == nil
            ? "Edit lineup"
            : content.customPositions == 0 ? "Create my chart" : "Edit my chart"
        return cell(
            title, icon: "pencil",
            note: content.isHistorical
                ? "Read-only"
                : content.customPositions > 0 ? "\(content.customPositions) custom" : nil
        ) { close(.editLineup) }
        .disabled(content.isHistorical)
        .accessibilityIdentifier("edit-depth-order")
    }

    private var seasonsCell: some View {
        cell("Past seasons", icon: "clock.arrow.circlepath") { close(.pastSeasons) }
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
        _ title: String, icon: String? = nil, note: String? = nil,
        fill: String? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Spacing.xs) {
                WristbandIcon(name: icon)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(WristbandStyle.font(.subheadline))
                    if let note { penNote(note) }
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .modifier(WristbandCell(fill: fill))
        }
        .buttonStyle(WristbandButtonStyle())
    }

    private func penNote(_ note: String) -> some View {
        Text(note)
            .font(WristbandStyle.font(.caption).italic())
            .foregroundStyle(Color(hex: WristbandStyle.pen))
    }

    private var jerseys: some View {
        WristbandJerseyCarousel(
            uniforms: content.uniforms, teamName: content.uniformTeamName,
            selectedID: content.selectedUniformID, onSelect: onSelectUniform)
    }
}

/// A fixed-width slot, so titles line up whether or not a cell has an icon.
private struct WristbandIcon: View {
    let name: String?

    var body: some View {
        Group {
            if let name { Image(systemName: name) } else { Color.clear }
        }
        .font(.subheadline.weight(.semibold))
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

/// The jerseys on a sliding rack. The one in the middle is the one worn: swiping, an arrow or
/// a tap on a neighbor brings another round. Only its name is printed, in full.
private struct WristbandJerseyCarousel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let teamName: String
    let onSelect: (String) -> Void

    /// Fixed on first appearance, so the order doesn't shift as the selection changes.
    @State private var uniforms: [Uniform]
    /// Each jersey's place in the order it was given, for the counter.
    @State private var numbers: [String: Int]
    @State private var position: String?

    private static let slotWidth: CGFloat = 88
    private static let height: CGFloat = 84

    init(
        uniforms: [Uniform], teamName: String, selectedID: String?,
        onSelect: @escaping (String) -> Void
    ) {
        let worn = uniforms.firstIndex { $0.id == selectedID } ?? 0
        let first =
            uniforms.isEmpty ? 0 : (worn - uniforms.count / 2 + uniforms.count) % uniforms.count
        _uniforms = State(initialValue: Array(uniforms[first...] + uniforms[..<first]))
        _numbers = State(
            initialValue: Dictionary(
                uniforms.enumerated().map { ($1.id, $0 + 1) },
                uniquingKeysWith: { first, _ in first }
            ))
        self.teamName = teamName
        self.onSelect = onSelect
        _position = State(initialValue: selectedID ?? uniforms.first?.id)
    }

    private var index: Int { uniforms.firstIndex { $0.id == position } ?? 0 }

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 0) {
                arrow("chevron.left", label: "Previous uniform", to: index - 1)
                rack
                arrow("chevron.right", label: "Next uniform", to: index + 1)
            }
            if uniforms.indices.contains(index) {
                Text(UniformPresentation(uniforms[index], teamName: teamName).title)
                    .font(WristbandStyle.font(.subheadline))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                    .accessibilityHidden(true)
                Text("\(numbers[uniforms[index].id] ?? 1) of \(uniforms.count)")
                    .font(WristbandStyle.font(.caption, .medium).monospacedDigit())
                    .foregroundStyle(Color(hex: WristbandStyle.note))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color(hex: WristbandStyle.ink))
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(Color(hex: WristbandStyle.card))
        .onChange(of: position) { _, id in
            if let id { onSelect(id) }
        }
        .sensoryFeedback(.selection, trigger: position)
    }

    private var rack: some View {
        GeometryReader { proxy in
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(uniforms) { uniform in
                            jersey(uniform).id(uniform.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(
                    .horizontal, max(0, (proxy.size.width - Self.slotWidth) / 2),
                    for: .scrollContent
                )
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $position, anchor: .center)
                .scrollIndicators(.hidden)
                // The bound position alone does not place the rack when it first appears.
                .onAppear { reader.scrollTo(position, anchor: .center) }
            }
        }
        .frame(height: Self.height)
    }

    private func turn(to id: String) {
        withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
            position = id
        }
    }

    private func arrow(_ symbol: String, label: String, to target: Int) -> some View {
        Button {
            turn(to: uniforms[target].id)
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.bold))
                .frame(width: 36, height: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(WristbandButtonStyle())
        .disabled(!uniforms.indices.contains(target))
        .opacity(uniforms.indices.contains(target) ? 1 : 0.25)
        .accessibilityLabel(label)
    }

    private func jersey(_ uniform: Uniform) -> some View {
        let isSelected = uniform.id == position
        let presentation = UniformPresentation(uniform, teamName: teamName)
        return Button {
            turn(to: uniform.id)
        } label: {
            UniformThumb(
                url: UniformArt.jerseyURL(for: uniform.id), size: 70, heightMultiplier: 0.81
            )
            .frame(width: Self.slotWidth - 8, height: Self.height - 8)
            .background(
                Color(hex: isSelected ? WristbandStyle.highlight : WristbandStyle.card),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .frame(width: Self.slotWidth, height: Self.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(WristbandButtonStyle())
        .scrollTransition(.interactive, axis: .horizontal) { view, phase in
            view.scaleEffect(1 - min(abs(phase.value), 1) * 0.24)
        }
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
            HStack(spacing: DesignTokens.Spacing.xs) {
                WristbandIcon(name: "square.and.arrow.up")
                Text("Share").font(WristbandStyle.font(.subheadline))
            }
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

/// One laminated card.
private struct WristbandCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        content
            .background(Color(hex: WristbandStyle.ink))
            .clipShape(shape)
    }
}

private struct WristbandCell: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    var fill: String?
    var minHeight: CGFloat = 44

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color(hex: isEnabled ? WristbandStyle.ink : WristbandStyle.note))
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .frame(
                maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .leading
            )
            .background(Color(hex: fill ?? WristbandStyle.card))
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
