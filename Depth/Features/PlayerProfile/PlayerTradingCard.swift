import SwiftUI

/// A vertical trading card: headshot, number and name on the team's own colors with its
/// uniform stripe. Tapping the card flips it to the player's numbers with that team; the
/// team strip opens that team's page. A curled corner marks the flip, and back edges behind
/// the card mark more cards in the deck.
struct PlayerTradingCard: View {
    let card: PlayerCardModel
    let player: Player
    /// Every regular-season row the player has, for the back's career line.
    let careerStats: [PlayerSeasonStats]
    @Binding var isFlipped: Bool
    /// How many cards wait behind this one; 0 draws no edges.
    var stackedBehind = 0
    /// Rocks the card once, the first time a card is shown on this device.
    var nudgesOnFirstShow = false
    let onOpenTeam: (PlayerCardModel) -> Void

    /// Cards are a fixed graphic size, 5:7, so a photo's own size never moves the layout.
    static let width: CGFloat = 260

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("playerCardFlipNudgeSeen") private var nudgeSeen = false
    @State private var nudge: Double = 0

    private var look: TeamLook? {
        card.jersey.map { TeamLook(colors: $0, teamId: card.team?.id) }
    }
    private var surface: Color {
        look.map { Color(hex: $0.surface) } ?? DesignTokens.Colors.surfaceCard
    }
    private var bright: Color { look.map { Color(hex: $0.bright) } ?? DesignTokens.Colors.accent }
    /// The bright color for type on the card.
    private var brightText: Color {
        look.map { Color(hex: $0.brightOnSurface) } ?? DesignTokens.Colors.accent
    }
    private var onBright: Color {
        look.map { Color(hex: $0.onBright) } ?? DesignTokens.Colors.onAccent
    }
    private var photoFillHex: String {
        card.jersey.map { TeamSurfaces.fill($0) } ?? darkBackgroundHex
    }
    private var photoFill: Color { Color(hex: photoFillHex) }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.md, style: .continuous)
    }

    var body: some View {
        ZStack {
            ForEach((0..<min(stackedBehind, 2)).reversed(), id: \.self) { depth in
                shape
                    .fill(surface.opacity(0.85 - Double(depth) * 0.2))
                    .overlay { shape.strokeBorder(.white, lineWidth: 3) }
                    .rotationEffect(.degrees(Double(depth + 1) * 3))
                    .offset(x: CGFloat(depth + 1) * 7, y: -CGFloat(depth + 1) * 5)
                    .accessibilityHidden(true)
            }
            face
        }
        .frame(width: Self.width, height: Self.width * 1.4)
        .task {
            guard nudgesOnFirstShow, !nudgeSeen, !reduceMotion else { return }
            nudgeSeen = true
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeInOut(duration: 0.45)) { nudge = 22 }
            try? await Task.sleep(for: .milliseconds(550))
            withAnimation(.spring(duration: 0.5, bounce: 0.35)) { nudge = 0 }
        }
    }

    // MARK: - Flip

    @ViewBuilder
    private var face: some View {
        if reduceMotion {
            // A crossfade stands in for the turn.
            ZStack {
                if isFlipped { back } else { front }
            }
            .animation(.easeInOut(duration: 0.2), value: isFlipped)
        } else {
            FlipFace(angle: (isFlipped ? 180 : 0) + nudge, front: front, back: back)
                .animation(.easeInOut(duration: 0.45), value: isFlipped)
        }
    }

    private func flip() {
        isFlipped.toggle()
        // The face VoiceOver had focused is replaced, so ask it to look again.
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    // MARK: - Faces

    private var front: some View {
        ZStack(alignment: .bottom) {
            Button(action: flip) {
                frontBody
            }
            .buttonStyle(.plain)
            .accessibilityLabel(frontLabel)
            .accessibilityHint("Flips the card to show \(card.teamName) numbers")
            .accessibilityIdentifier("player-card-front")
            strip
        }
        .accessibilityElement(children: .contain)
    }

    private var frontBody: some View {
        VStack(spacing: 0) {
            photoFill
                .overlay(alignment: .bottom) { photo }
                .frame(maxHeight: .infinity)
                .clipped()
            stripe
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(String(player.number))
                        .font(.title.weight(.black))
                        .foregroundStyle(brightText)
                        .monospacedDigit()
                    Text(player.position.rawValue)
                        .font(.footnote.weight(.bold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer(minLength: 0)
                }
                Text(displayName.uppercased())
                    .font(.headline.weight(.heavy))
                    .tracking(0.5)
                    .foregroundStyle(.white)
                    // The photo above gives up its height, so a large type size wraps the name
                    // instead of cutting it off.
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DesignTokens.Spacing.sm + 4)
            .padding(.top, DesignTokens.Spacing.sm)
            .padding(.bottom, card.isCurrent ? DesignTokens.Spacing.sm + 4 : 52)
        }
        .background(surface)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white, lineWidth: 3) }
        .overlay(alignment: .bottomTrailing) { curl }
        .contentShape(shape)
    }

    private var back: some View {
        ZStack(alignment: .bottom) {
            Button(action: flip) {
                backBody
            }
            .buttonStyle(.plain)
            .accessibilityLabel(backLabel)
            .accessibilityHint("Flips the card back to the front")
            .accessibilityIdentifier("player-card-back")
            strip
        }
        .accessibilityElement(children: .contain)
    }

    private var backBody: some View {
        ScrollView(showsIndicators: false) {
            backContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(DesignTokens.Spacing.md)
        .padding(.bottom, card.isCurrent ? 0 : 40)
        .background(surface)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white, lineWidth: 3) }
        .overlay(alignment: .bottomTrailing) { curl }
        .contentShape(shape)
    }

    private var backContent: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text(card.teamName.uppercased())
                .font(.caption.weight(.heavy))
                .tracking(1.4)
                .foregroundStyle(brightText)
            ForEach(backRows, id: \.label) { row in
                HStack(alignment: .firstTextBaseline) {
                    Text(row.label)
                        .font(.footnote.weight(row.isTotal ? .heavy : .semibold))
                        .foregroundStyle(.white.opacity(row.isTotal ? 1 : 0.75))
                    Spacer(minLength: DesignTokens.Spacing.sm)
                    Text(row.value)
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            if backRows.isEmpty {
                Text("No stats yet")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private struct BackRow {
        let label: String
        let value: String
        var isTotal = false
    }

    /// The newest few seasons with this team, then the team total and the career line, each
    /// led by the position's headline stat.
    private var backRows: [BackRow] {
        let stintSeasons = card.stint?.seasons ?? []
        guard
            let category = PlayerStatCategory.categories(
                for: careerStats, position: player.position
            ).first
        else {
            return stintSeasons.suffix(5).reversed().map {
                BackRow(label: "\($0.season)", value: "\($0.games ?? 0) G")
            }
        }
        func line(_ stats: PlayerSeasonStats) -> String {
            let figure = category.headline(stats)
            let games = stats.games.map { "\($0) G · " } ?? ""
            return "\(games)\(figure.value) \(figure.short)"
        }
        var rows = stintSeasons.suffix(5).reversed().map {
            BackRow(label: "\($0.season)", value: line($0))
        }
        if stintSeasons.count > 1 {
            rows.append(
                BackRow(
                    label: "With \(card.teamAbbrev)",
                    value: line(PlayerStatLedger.careerTotals(stintSeasons)), isTotal: true))
        }
        if !careerStats.isEmpty {
            rows.append(
                BackRow(
                    label: "Career", value: line(PlayerStatLedger.careerTotals(careerStats)),
                    isTotal: true))
        }
        return rows
    }

    // MARK: - Parts

    @ViewBuilder
    private var photo: some View {
        if let url = (card.photoUrl ?? player.photoUrl).flatMap(URL.init(string:)) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    numeral
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .accessibilityHidden(true)
        } else {
            numeral
        }
    }

    private var numeral: some View {
        Text(PlayerProfileDisplay.initials(player.name) ?? String(player.number))
            .font(.system(size: 64, weight: .black))
            .foregroundStyle(Color(hex: readableTextOn(photoFillHex)))
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var stripe: some View {
        if let look, look.stripe != nil {
            UniformStripeView(stripe: look.stripe, thickness: 10)
        } else {
            bright.frame(height: 4).accessibilityHidden(true)
        }
    }

    /// A page corner folding up: the flip cue. Drawn on both faces so it also reads as the
    /// way back.
    private var curl: some View {
        ZStack(alignment: .bottomTrailing) {
            CurlShape().fill(.white.opacity(0.92))
            CurlShape().stroke(.black.opacity(0.18), lineWidth: 1)
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// The team strip: crest, years and a chevron. Absent on the current team's card.
    @ViewBuilder
    private var strip: some View {
        if !card.isCurrent {
            Button {
                onOpenTeam(card)
            } label: {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    if let team = card.team {
                        TeamIconView(team: team, size: 22)
                    }
                    Text(card.stripText)
                        .font(.footnote.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if card.team != nil {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold))
                    }
                }
                .foregroundStyle(onBright)
                .padding(.horizontal, DesignTokens.Spacing.sm + 4)
                .frame(minHeight: 44)
                .background(bright, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(card.team == nil)
            .padding(.leading, DesignTokens.Spacing.sm)
            .padding(.trailing, 44)
            .padding(.bottom, DesignTokens.Spacing.sm)
            .accessibilityLabel(stripLabel)
            .accessibilityHint("Opens the \(card.teamName) page")
            .accessibilityIdentifier("player-card-team-strip")
        }
    }

    // MARK: - Labels

    private var displayName: String { player.name.isEmpty ? "#\(player.number)" : player.name }

    private var frontLabel: String {
        "\(displayName), number \(player.number), \(player.position.fullName), \(card.teamName). Card front"
    }

    private var backLabel: String {
        let rows = backRows.map { "\($0.label), \($0.value)" }.joined(separator: ". ")
        return
            "\(displayName) with \(card.teamName). \(rows.isEmpty ? "No stats yet" : rows). Card back"
    }

    private var stripLabel: String {
        guard let stint = card.stint else { return card.teamName }
        return "\(card.teamName), \(stint.yearsLabel)"
    }
}

/// Shows `front` until the card passes edge-on, then `back`, turning about the vertical
/// axis. An `Animatable` view re-evaluates every frame, so the swap lands at 90 degrees.
private struct FlipFace<Front: View, Back: View>: View {
    var angle: Double
    let front: Front
    let back: Back

    var body: some View {
        ZStack {
            if angle.truncatingRemainder(dividingBy: 360) < 90 {
                front
            } else {
                back.rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}

extension FlipFace: @preconcurrency Animatable {
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
}

private struct CurlShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
