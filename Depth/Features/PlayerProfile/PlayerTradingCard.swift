import SwiftUI

/// A trading card on cream stock: the player in front of their team's name, over the team's
/// stripe, with a season table on the back. The bottom corner of the card on top is curled up:
/// tapping the card, or pulling that corner across it, shows the other side.
///
/// The card is a printed object, so it is laid out in its own 330 by 462 units and scaled to
/// `width`. Its type does not follow the text size setting; the page around it repeats every
/// fact at the reader's size, and the face that is up is one VoiceOver element.
struct PlayerTradingCard: View {
    /// How much of a card is made. Each step costs a print of the artwork and a photo.
    enum Readiness: Comparable {
        /// Deep in the deck, where only a sliver of its edge shows.
        case blank
        /// Next to be dealt: the front is printed and lies flat.
        case printed
        /// On top, with its corner curled.
        case active
    }

    let card: PlayerCardModel
    let player: Player
    /// Every regular season the player has.
    let careerStats: [PlayerSeasonStats]
    let width: CGFloat
    var readiness = Readiness.active
    /// Rolls the corner well up, once, before it settles, to show that the card turns over.
    var showsHint = false
    @Binding var isFlipped: Bool

    static let aspect: CGFloat = 462 / 330

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var photo: UIImage?
    /// Each face printed to an image once, so curling the corner moves an image instead of
    /// laying out the artwork, the wordmark and the season table on every frame.
    @State private var printedFront: UIImage?
    @State private var printedBack: UIImage?
    /// How far the corner is up, with 1 its place at rest. It rises when the card reaches the
    /// top and after each turn.
    @State private var curl: Double = 0
    @State private var hasHinted = false
    @State private var isPressed = false
    @State private var isHovered = false
    /// How far a finger has pulled the corner across the card.
    @State private var pulled: Double = 0
    /// The side showing when the card started to turn, while it turns. Nil at rest.
    @State private var turningFrom: Bool?
    /// How far the card has turned, from 0 to 180 degrees.
    @State private var turn: Double = 0
    /// The turn under way, so that leaving the top of the deck can stop it.
    @State private var turning: Task<Void, Never>?

    private static let settle = Animation.spring(duration: 0.35, bounce: 0.2)
    /// How far the corner comes up for the hint and while the card is held, and the furthest a
    /// finger can pull it.
    private static let raisedCurl: Double = 2.2
    private static let pulledCurl: Double = 7
    /// How long the corner takes to flatten before the card turns, and how long the turn takes.
    private static let flattenDuration: Double = 0.12
    private static let turnDuration: Double = 0.55

    private var lift: Double { curl + pulled * (Self.pulledCurl - 1) }

    private var look: TeamLook? {
        card.jersey.map { TeamLook(colors: $0, teamId: card.team?.id) }
    }
    private var surface: Color {
        look.map { Color(hex: $0.surface) } ?? DesignTokens.Colors.surfaceCard
    }
    private var highlight: Color {
        look.map { Color(hex: $0.highlight) } ?? DesignTokens.Colors.surfaceCard2
    }
    private var accent: Color { look.map { Color(hex: $0.cardAccent) } ?? .white }

    /// One card unit in points.
    private var unit: CGFloat { width / 330 }
    private func u(_ value: CGFloat) -> CGFloat { value * unit }
    private var size: CGSize { CGSize(width: width, height: width * Self.aspect) }

    var body: some View {
        Button(action: flip) {
            if let face = isFlipped ? printedBack : printedFront {
                ZStack {
                    CurledCard(face: face, curl: lift, size: size, unit: unit)
                        // The other side starts flat, and its corner curls once it is uncovered.
                        .id(isFlipped)
                        .transition(.identity)
                        .rotation3DEffect(
                            .degrees(counterTurn), axis: (x: 0, y: 1, z: 0), perspective: 0)
                }
                .background {
                    if readiness == .active { underneath }
                }
                .rotation3DEffect(
                    .degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0)
            } else {
                blank
            }
        }
        .buttonStyle(CardButtonStyle(onPress: press))
        .onHover(perform: hover)
        .accessibilityRepresentation {
            Button(isFlipped ? backLabel : frontLabel, action: flip)
                .accessibilityHint(
                    isFlipped
                        ? "Turns the card back to the front"
                        : "Turns the card over to show \(card.teamName) numbers"
                )
                .accessibilityIdentifier(isFlipped ? "player-card-back" : "player-card-front")
        }
        .overlay(alignment: .bottomTrailing) {
            if readiness == .active { corner }
        }
        .frame(width: size.width, height: size.height)
        .task(id: PhotoRequest(url: card.photoUrl, isWanted: readiness > .blank)) {
            await loadPhoto()
        }
        .task(id: printRequest(isWanted: readiness > .blank)) { await printFront() }
        .task(id: printRequest(isWanted: readiness == .active)) { await printBack() }
        .task(id: curlRequest) { await raiseCorner() }
        .onChange(of: readiness) { _, readiness in
            if readiness != .active { stopTurning() }
        }
        .onDisappear(perform: stopTurning)
    }

    /// The side that the raised corner uncovers, or bare stock until it is printed.
    @ViewBuilder
    private var underneath: some View {
        if let face = isFlipped ? printedFront : printedBack {
            Image(uiImage: face).resizable()
        } else {
            RoundedRectangle(cornerRadius: u(13), style: .continuous).fill(CardStock.paper)
        }
    }

    // MARK: - Printing the faces

    private struct PhotoRequest: Equatable {
        let url: String?
        let isWanted: Bool
    }

    /// What the printed faces depend on.
    private struct PrintRequest: Equatable {
        let isWanted: Bool
        let cardID: String
        let number: Int?
        let width: CGFloat
        let scale: CGFloat
        let photo: ObjectIdentifier?
        let seasons: Int
    }

    private struct CurlRequest: Equatable {
        let isUp: Bool
        let side: Bool
    }

    private var isTurning: Bool { turningFrom != nil }

    /// The incoming face's half of the turn, so its text lands upright. The outer turn stays on
    /// one view, while this swaps at the edge-on midpoint.
    private var counterTurn: Double {
        guard let turningFrom else { return 0 }
        return isFlipped == turningFrom ? 0 : 180
    }

    private var curlRequest: CurlRequest {
        CurlRequest(
            isUp: readiness == .active && printedFront != nil && !isTurning, side: isFlipped)
    }

    private func printRequest(isWanted: Bool) -> PrintRequest {
        PrintRequest(
            isWanted: isWanted, cardID: card.id, number: card.number, width: width,
            scale: displayScale, photo: photo.map(ObjectIdentifier.init),
            seasons: careerStats.count)
    }

    private func printFront() async {
        guard readiness > .blank else { return }
        // A photo already in memory goes straight onto the first print, which setting it starts.
        if photo == nil, let url = photoURL, let ready = PlayerPhoto.cached(url, size: .card) {
            photo = ready
            return
        }
        // The top card goes first, and a card behind it gives its photo a moment to arrive so
        // that one print does.
        if readiness < .active { try? await Task.sleep(for: .milliseconds(350)) }
        guard !Task.isCancelled else { return }
        printedFront = render(front)
    }

    private func printBack() async {
        guard readiness == .active else { return }
        // Waits for the front to come up and curl, then is done ahead of the first tap.
        if !isFlipped { try? await Task.sleep(for: .milliseconds(600)) }
        guard !Task.isCancelled else { return }
        printedBack = render(back)
    }

    private func render(_ face: some View) -> UIImage? {
        let renderer = ImageRenderer(
            content:
                face
                .frame(width: size.width, height: size.height)
                .environment(\.colorScheme, colorScheme))
        renderer.scale = displayScale
        return renderer.uiImage
    }

    /// The team's ground with nothing printed on it.
    private var blank: some View {
        stock(
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [highlight, surface], startPoint: .top, endPoint: .bottom)
                slab
            }
            .frame(width: u(310), height: u(442), alignment: .topLeading)
        )
        .shadow(color: .black.opacity(0.35), radius: u(9), y: u(6))
    }

    private var photoURL: URL? { card.photoUrl.flatMap(URL.init(string:)) }

    private func loadPhoto() async {
        guard readiness > .blank, let url = photoURL,
            let image = await PlayerPhoto.image(url, size: .card), !Task.isCancelled,
            image !== photo
        else { return }
        photo = image
    }

    // MARK: - Turning

    /// Where the corner sits while nothing is pulling it.
    private var restCurl: Double {
        guard curlRequest.isUp else { return 0 }
        return (isPressed || isHovered) && !reduceMotion ? Self.raisedCurl : 1
    }

    /// Raises the corner under a finger. A finger has no hover, so this is its counterpart.
    private func press(_ isDown: Bool) {
        // A tap that turned the card has already ended its press.
        guard isPressed != isDown else { return }
        isPressed = isDown
        withAnimation(Self.settle) { curl = restCurl }
    }

    private func hover(_ isOver: Bool) {
        isHovered = isOver
        withAnimation(Self.settle) { curl = restCurl }
    }

    private func flip() {
        // A tap during the turn is ignored, so no second turn is queued behind this one.
        guard !isTurning else { return }
        // A tap can beat the back's print.
        if printedBack == nil { printedBack = render(back) }
        isPressed = false
        pulled = 0
        guard !reduceMotion else {
            curl = 1
            isFlipped.toggle()
            // The face VoiceOver had focused is replaced, so ask it to look again.
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
            return
        }
        turningFrom = isFlipped
        // The corner goes flat first, so the whole flat card is the thing that turns.
        withAnimation(.easeInOut(duration: Self.flattenDuration)) { curl = 0 }
        turning = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.flattenDuration))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: Self.turnDuration)) {
                turn = 180
            } completion: {
                turn = 0
                turningFrom = nil
                // The face VoiceOver had focused is replaced, so ask it to look again.
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
            }
            // The edge-on midpoint, where the face in the tree changes to the incoming side.
            try? await Task.sleep(for: .seconds(Self.turnDuration / 2))
            guard !Task.isCancelled else { return }
            isFlipped.toggle()
        }
    }

    /// Lays a card that is leaving the top flat, without finishing its turn. The deck has
    /// already put it back on its front.
    private func stopTurning() {
        turning?.cancel()
        turning = nil
        pulled = 0
        turn = 0
        turningFrom = nil
    }

    private func raiseCorner() async {
        guard !isTurning, curl != restCurl else { return }
        guard !reduceMotion else {
            curl = restCurl
            return
        }
        // Lets the flat face reach the screen, so there is something to curl from.
        try? await Task.sleep(for: .seconds(0.03))
        if curlRequest.isUp, showsHint, !hasHinted, !Task.isCancelled {
            hasHinted = true
            withAnimation(.easeOut(duration: 0.3)) { curl = Self.raisedCurl }
            try? await Task.sleep(for: .milliseconds(320))
        }
        guard !Task.isCancelled else { return }
        withAnimation(Self.settle) { curl = restCurl }
    }

    /// The corner as a control of its own, so that turning the card has a named button
    /// for VoiceOver and Voice Control.
    private var corner: some View {
        Button(action: flip) {
            Color.clear
                .frame(width: max(u(80), 44), height: max(u(80), 44))
                .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle(onPress: press))
        .highPriorityGesture(pull)
        .accessibilityLabel(
            isFlipped
                ? "Front of card" : card.isCurrent ? "Career stats" : "\(card.teamName) stats"
        )
        .accessibilityHint("Turns the card over")
        .accessibilityIdentifier("player-card-turn")
    }

    /// Pulls the corner across the card with the finger; far enough shows the other side.
    private var pull: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                guard !reduceMotion, !isTurning else { return }
                pulled = min(max(-value.translation.width / width, 0), 1)
            }
            .onEnded { value in
                guard !isTurning else { return }
                if -value.predictedEndTranslation.width > width * 0.4 {
                    flip()
                } else {
                    withAnimation(Self.settle) { pulled = 0 }
                }
            }
    }

    private func stock(_ content: some View) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: u(5), style: .continuous))
            .padding(u(10))
            .background(
                CardStock.paper, in: RoundedRectangle(cornerRadius: u(13), style: .continuous)
            )
    }

    // MARK: - Front

    private var front: some View {
        stock(frontBody)
            .overlay(alignment: .topLeading) {
                positionBadge.offset(x: u(20), y: u(316 - slabLift))
            }
    }

    private var frontBody: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                stops: [
                    .init(color: highlight, location: 0), .init(color: surface, location: 1),
                ],
                startPoint: UnitPoint(x: 0.2, y: 0), endPoint: UnitPoint(x: 0.8, y: 1)
            )
            .overlay {
                if let look {
                    TeamArtView(
                        look: look, surface: .playerCard,
                        ground: .lit(
                            highlight: look.highlight, surface: look.surface, page: look.surface))
                }
            }
            Text(card.teamName.uppercased())
                .font(.system(size: u(118), weight: .black))
                .fontWidth(.compressed)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .frame(width: u(294), height: u(120))
                // Taller letters than the font has, so the name still shows around the head.
                .scaleEffect(y: 1.35)
                .offset(x: u(8), y: u(17))
                // Artwork: the card's label gives the team.
                .accessibilityHidden(true)
            portrait
                .frame(width: u(400), height: u(292), alignment: .bottom)
                .clipped()
                .offset(x: u(-45), y: u(70))
            slab
            nameAndNumber
        }
        .frame(width: u(310), height: u(442), alignment: .topLeading)
    }

    /// How far the foot of the card is raised to clear the name. Feathers run inside the dark
    /// ground rather than along its edge, so they need more.
    private var slabLift: CGFloat { look?.cardHasFeathers == true ? 36 : 14 }

    /// The team's dark ground across the foot of the card, under its slanted stripe.
    private var slab: some View {
        ZStack(alignment: .topLeading) {
            SlantedBand(top: 40, height: nil).fill(surface)
            if look?.cardHasFeathers == true {
                FeatherRow().fill(accent)
            } else {
                SlantedBand(top: 34, height: 9).fill(accent)
                if look?.cardStripeHasLine != false {
                    SlantedBand(top: 47, height: 3).fill(.white)
                }
            }
        }
        .frame(width: u(310), height: u(SlantedBand.size.height))
        .offset(y: u(322 - slabLift))
    }

    private var nameAndNumber: some View {
        let name = PlayerProfileDisplay.splitName(displayName)
        return HStack(alignment: .lastTextBaseline, spacing: u(8)) {
            VStack(alignment: .leading, spacing: u(-8)) {
                if !name.first.isEmpty {
                    Text(verbatim: name.first)
                        .font(.system(size: u(20), weight: .bold))
                }
                Text(verbatim: name.last)
                    .font(.system(size: u(41), weight: .black))
                    .minimumScaleFactor(0.45)
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            if let number = card.number {
                HStack(alignment: .top, spacing: u(2)) {
                    // Small and level with the tops of the figures, as cards print it.
                    Text(verbatim: "#")
                        .font(.system(size: u(33), weight: .black))
                        .padding(.top, u(9))
                    Text(verbatim: String(number))
                        .font(.system(size: u(66), weight: .black))
                }
                .foregroundStyle(look.map { Color(hex: $0.underline) } ?? .white)
                .fixedSize()
            }
        }
        .fontWidth(.condensed)
        .lineLimit(1)
        .padding(.leading, u(15))
        // The number stands clear of the curled corner.
        .padding(.trailing, u(card.number == nil ? 15 : 26))
        .padding(.bottom, u(10))
        .frame(width: u(310), height: u(442), alignment: .bottom)
    }

    private var positionBadge: some View {
        Text(verbatim: player.position.rawValue)
            .font(.system(size: u(20), weight: .black))
            .fontWidth(.condensed)
            .foregroundStyle(CardStock.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(u(5))
            .frame(width: u(46), height: u(46))
            .background(CardStock.paper, in: Circle())
            .shadow(color: .black.opacity(0.35), radius: u(4), y: u(3))
    }

    @ViewBuilder
    private var portrait: some View {
        if let photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .shadow(color: .black.opacity(0.45), radius: u(7), y: u(6))
        } else {
            initials
        }
    }

    private var initials: some View {
        Text(verbatim: PlayerProfileDisplay.initials(player.name) ?? String(player.number))
            .font(.system(size: u(120), weight: .black))
            .fontWidth(.condensed)
            .foregroundStyle(.white.opacity(0.9))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Back

    private var back: some View {
        stock(backBody)
    }

    private var table: PlayerCardTable {
        PlayerCardTable(
            seasons: card.isCurrent || card.stint == nil
                ? careerStats : card.stint?.seasons ?? [],
            career: careerStats, position: player.position,
            stayLabel: card.isCurrent || card.stint == nil ? nil : "With \(card.teamAbbrev)")
    }

    private var facts: [PlayerFact] {
        PlayerProfileDisplay.facts(
            age: player.age, experience: player.experience, height: player.height,
            weight: player.weight, college: player.college)
    }

    private var backBody: some View {
        let table = table
        return VStack(spacing: 0) {
            backHeader
            backFacts
            backTable(table)
            Spacer(minLength: 0)
            marks(table.marks)
        }
        .frame(width: u(310), height: u(442), alignment: .top)
        .background(CardStock.paper)
        .foregroundStyle(CardStock.ink)
        .fontWidth(.condensed)
        .lineLimit(1)
    }

    private var backHeader: some View {
        HStack(spacing: u(10)) {
            if let number = card.number {
                Text(verbatim: "#\(number)")
                    .font(.system(size: u(46), weight: .black))
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: u(1)) {
                Text(verbatim: displayName)
                    .font(.system(size: u(24), weight: .heavy))
                Text(verbatim: "\(player.position.fullName), \(fullTeamName)")
                    .font(.system(size: u(13), weight: .semibold))
            }
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, u(12))
        .frame(width: u(310), height: u(66))
        .background {
            highlight
        }
    }

    private var backFacts: some View {
        let figures = facts.filter { $0.label != "College" }
        let college = facts.first { $0.label == "College" }
        let born = PlayerProfileDisplay.birthplace(player.bio)
        return VStack(spacing: u(6)) {
            HStack(spacing: 0) {
                ForEach(figures, id: \.label) { fact in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: fact.value).font(.system(size: u(18), weight: .heavy))
                        Text(verbatim: fact.label)
                            .font(.system(size: u(12), weight: .medium))
                            .foregroundStyle(CardStock.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            HStack(spacing: u(6)) {
                if let college { detail("College", college.value) }
                Spacer(minLength: u(8))
                if let born { detail("Born", born) }
            }
            .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, u(10))
        .padding(.vertical, u(7))
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(spacing: u(6)) {
            Text(verbatim: label)
                .font(.system(size: u(12), weight: .medium)).foregroundStyle(CardStock.muted)
            Text(verbatim: value).font(.system(size: u(14), weight: .bold))
        }
    }

    // MARK: - Season table

    /// Widths of the year, team and games columns; the stat columns share what is left.
    private static let yearWidth: CGFloat = 50
    private static let teamWidth: CGFloat = 34
    private static let gamesWidth: CGFloat = 24

    @ViewBuilder
    private func backTable(_ table: PlayerCardTable) -> some View {
        if table.rows.isEmpty {
            Text("No seasons played yet")
                .font(.system(size: u(15), weight: .semibold))
                .foregroundStyle(CardStock.muted)
                .padding(.top, u(40))
        } else {
            VStack(spacing: 0) {
                cells(
                    year: "Year", team: "Team", games: "G", values: table.columns.map(\.title)
                )
                .font(.system(size: u(12), weight: .bold))
                .foregroundStyle(.white)
                .frame(height: u(20))
                .background(CardStock.ink)
                ForEach(Array(table.rows.enumerated()), id: \.element) { index, row in
                    tableRow(
                        row, columns: table.columns, isBanded: index.isMultiple(of: 2) == false)
                }
            }
        }
    }

    private func tableRow(
        _ row: PlayerCardTable.Row, columns: [PlayerCardTable.Column], isBanded: Bool
    ) -> some View {
        let isSeason = row.kind == .season
        return cells(
            year: row.label, team: row.team ?? "", games: row.games, values: row.values,
            bold: row.isBest ? columns.firstIndex(where: \.isLead) : nil, spansTeam: !isSeason
        )
        .font(.system(size: u(isSeason ? 15.5 : 16.5), weight: isSeason ? .semibold : .heavy))
        .foregroundStyle(row.kind == .career ? Color.white : CardStock.ink)
        .frame(height: u(isSeason ? 21.5 : 25))
        .background {
            switch row.kind {
            case .career: surface
            case .stay: CardStock.tab
            case .season: isBanded ? CardStock.ink.opacity(0.07) : Color.clear
            }
        }
    }

    private func cells(
        year: String, team: String, games: String, values: [String], bold: Int? = nil,
        spansTeam: Bool = false
    ) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: year)
                .frame(
                    width: u(spansTeam ? Self.yearWidth + Self.teamWidth : Self.yearWidth),
                    alignment: .leading)
            if !spansTeam {
                Text(verbatim: team).frame(width: u(Self.teamWidth), alignment: .leading)
            }
            Text(verbatim: games).frame(width: u(Self.gamesWidth), alignment: .trailing)
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                Text(verbatim: value)
                    .fontWeight(index == bold ? .black : nil)
                    // Keeps a full column from running into the one before it.
                    .padding(.leading, u(4))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            if values.isEmpty { Spacer(minLength: 0) }
        }
        .monospacedDigit()
        .minimumScaleFactor(0.6)
        .padding(.horizontal, u(8))
    }

    private func marks(_ marks: [PlayerCardTable.Mark]) -> some View {
        HStack(alignment: .top, spacing: u(10)) {
            ForEach(Array(marks.enumerated()), id: \.element) { index, mark in
                VStack(alignment: index == 0 ? .leading : .trailing, spacing: 0) {
                    Text(verbatim: mark.text).font(.system(size: u(17), weight: .black))
                    Text(verbatim: mark.detail)
                        .font(.system(size: u(12), weight: .medium))
                        .foregroundStyle(CardStock.muted)
                }
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : .trailing)
            }
        }
        .padding(.leading, u(10))
        // Clear of the curled corner.
        .padding(.trailing, u(28))
        .padding(.bottom, u(4))
    }

    // MARK: - Labels

    private var displayName: String { player.name.isEmpty ? "#\(player.number)" : player.name }
    private var fullTeamName: String {
        card.team.map { "\($0.city) \($0.name)" } ?? card.teamAbbrev
    }

    private var frontLabel: String {
        let number = card.number.map { ", number \($0)" } ?? ""
        return
            "\(displayName)\(number), \(player.position.fullName), \(card.teamName). Card front"
    }

    private var backLabel: String {
        let table = table
        let rows = table.rows.map { row in
            let team = row.team.map { " \($0)" } ?? ""
            let values = zip(table.columns, row.values).map { "\($0.spoken) \($1)" }
            return (["\(row.label)\(team)", "\(row.games) games"] + values)
                .joined(separator: ", ")
        }
        let marks = table.marks.map { "\($0.text), \($0.detail)" }
        let lines =
            ["\(displayName), \(player.position.fullName), \(fullTeamName)"]
            + facts.map(\.spoken) + (rows.isEmpty ? ["No seasons played yet"] : rows) + marks
        return lines.joined(separator: ". ") + ". Card back"
    }
}

/// Reports a press and leaves the card's look to it. The plain style fades a pressed card,
/// which shows the deck through it.
private struct CardButtonStyle: ButtonStyle {
    let onPress: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, isPressed in onPress(isPressed) }
    }
}

/// The cream paper a card is printed on, in every team's colors.
enum CardStock {
    static let paperHex = "#F3F0E8"
    static let tabHex = "#DCD7CA"
    static let inkHex = "#14181F"
    static let mutedHex = "#4B5361"

    static let paper = Color(hex: paperHex)
    static let tab = Color(hex: tabHex)
    static let ink = Color(hex: inkHex)
    static let muted = Color(hex: mutedHex)
}

/// A band rising to the right, in the 310 by 160 units of the card's foot. With no height it
/// fills down to the bottom edge.
private struct SlantedBand: Shape {
    static let size = CGSize(width: 310, height: 160)
    static let rise: CGFloat = 30

    let top: CGFloat
    let height: CGFloat?

    func path(in rect: CGRect) -> Path {
        let bottom = height.map { top + $0 }
        var path = Path()
        path.move(to: CGPoint(x: 0, y: top))
        path.addLine(to: CGPoint(x: Self.size.width, y: top - Self.rise))
        path.addLine(
            to: CGPoint(x: Self.size.width, y: bottom.map { $0 - Self.rise } ?? Self.size.height))
        path.addLine(to: CGPoint(x: 0, y: bottom ?? Self.size.height))
        path.closeSubpath()
        return path.applying(
            CGAffineTransform(
                scaleX: rect.width / Self.size.width, y: rect.height / Self.size.height))
    }
}

/// The feathers down the Seahawks' pants, laid along the slant and pointing up it.
private struct FeatherRow: Shape {
    /// One feather pointing right, 18 units tall, repeated every 36.
    private static let points: [CGPoint] = [
        CGPoint(x: -6, y: 0), CGPoint(x: 13, y: 1), CGPoint(x: 23, y: 9), CGPoint(x: 13, y: 17),
        CGPoint(x: -6, y: 18), CGPoint(x: 3, y: 9),
    ]

    func path(in rect: CGRect) -> Path {
        let size = SlantedBand.size
        let slope = -SlantedBand.rise / size.width
        var path = Path()
        for x in stride(from: CGFloat(-10), to: size.width + 36, by: 36) {
            let feather = Self.points.map { point in
                let along = x + point.x
                return CGPoint(x: along, y: 47 + point.y + along * slope)
            }
            path.addLines(feather)
            path.closeSubpath()
        }
        return path.applying(
            CGAffineTransform(scaleX: rect.width / size.width, y: rect.height / size.height))
    }
}
