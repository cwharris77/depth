import ImageIO
import SwiftUI

/// A trading card on cream stock: the player in front of their team's name, over the team's
/// stripe, with a season table on the back. The front's bottom corner is bent up: tapping the
/// card, or dragging that corner across it, picks it up and turns it over.
///
/// The card is a printed object, so it is laid out in its own 330 by 462 units and scaled to
/// `width`. Its type does not follow the text size setting; the page around it repeats every
/// fact at the reader's size, and the face that is up is one VoiceOver element.
struct PlayerTradingCard: View {
    let card: PlayerCardModel
    let player: Player
    /// Every regular season the player has.
    let careerStats: [PlayerSeasonStats]
    let width: CGFloat
    /// Cards buried in the deck fan wait to fetch their photo until they near the top, so
    /// the card being looked at is not competing with the whole deck for bandwidth.
    var loadsPhoto = true
    @Binding var isFlipped: Bool

    static let aspect: CGFloat = 462 / 330

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    /// Raised briefly after the card appears, to show that the corner lifts.
    @State private var tug: Double = 0
    /// The photo, loaded once through the shared cache. The bend draws the face several
    /// times over; a per-copy `AsyncImage` would fetch and decode it for every copy.
    @State private var photoImage: UIImage?
    /// Each face printed to an image once. Bending and turning then move image layers
    /// instead of re-laying-out the artwork, the wordmark and the season table per frame.
    @State private var printedFront: UIImage?
    @State private var printedBack: UIImage?
    /// The half turns the card has made, and how far a finger has it into the next one.
    @State private var turns: Double = 0
    @State private var dragged: Double = 0

    private static let turn = Animation.spring(duration: 0.75, bounce: 0.18)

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

    var body: some View {
        Button(action: flip) {
            FlippingCard(
                turns: turns + dragged, tug: tug, unit: unit,
                front: printed(printedFront, fallback: front),
                back: printed(printedBack, fallback: back))
        }
        .buttonStyle(.plain)
        // The curl draws each face several times over, and none of those copies is content.
        .accessibilityRepresentation {
            Button(isFlipped ? backLabel : frontLabel, action: flip)
                .accessibilityHint(
                    isFlipped
                        ? "Turns the card back to the front"
                        : "Turns the card over to show \(card.teamName) numbers"
                )
                .accessibilityIdentifier(isFlipped ? "player-card-back" : "player-card-front")
        }
        .overlay(alignment: .bottomTrailing) { corner }
        .frame(width: width, height: width * Self.aspect)
        .task { await tugCorner() }
        .task(id: "\(card.photoUrl ?? "")|\(loadsPhoto)") { await loadPhoto() }
        .task(id: printKey) { printFaces() }
        .onAppear { turns = isFlipped ? 1 : 0 }
        .onChange(of: isFlipped) { _, flipped in
            // With Reduce Motion the faces swap at once.
            withAnimation(reduceMotion ? nil : Self.turn) {
                if Int(turns).isMultiple(of: 2) == flipped { turns += 1 }
                dragged = 0
            }
        }
    }

    // MARK: - Printing the faces

    /// What a printed face depends on. The photo arriving reprints the front; the back
    /// reprints with it, which is one extra render on a card that just changed anyway.
    private var printKey: String {
        "\(card.id)|\(width)|\(displayScale)|\(photoImage != nil)|\(careerStats.count)"
    }

    @ViewBuilder
    private func printed(_ image: UIImage?, fallback: some View) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .frame(width: width, height: width * Self.aspect)
        } else {
            fallback
        }
    }

    @MainActor
    private func printFaces() {
        printedFront = render(front)
        printedBack = render(back)
    }

    @MainActor
    private func render(_ face: some View) -> UIImage? {
        let renderer = ImageRenderer(
            content: face
                .frame(width: width, height: width * Self.aspect)
                .environment(\.colorScheme, colorScheme))
        renderer.scale = displayScale
        return renderer.uiImage
    }

    private func loadPhoto() async {
        guard loadsPhoto, let url = card.photoUrl.flatMap(URL.init(string:)) else { return }
        // The photo is drawn 400 units wide; ask for that many pixels and no more.
        let image = await PlayerPhotoCache.shared.image(
            url: url, maxPixel: u(400) * displayScale)
        if !Task.isCancelled {
            photoImage = image
        }
    }

    // MARK: - Turning

    private func flip() {
        isFlipped.toggle()
        // The face VoiceOver had focused is replaced, so ask it to look again.
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    /// The corner as a control of its own, so that turning the card has a named button
    /// for VoiceOver and Voice Control.
    private var corner: some View {
        Button(action: flip) {
            Color.clear
                .frame(width: max(u(80), 44), height: max(u(80), 44))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .highPriorityGesture(pull)
        .accessibilityLabel(
            isFlipped
                ? "Front of card" : card.isCurrent ? "Career stats" : "\(card.teamName) stats"
        )
        .accessibilityHint("Turns the card over")
        .accessibilityIdentifier("player-card-turn")
    }

    /// Drags the card over by its corner, turning with the finger.
    private var pull: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                guard !reduceMotion else { return }
                dragged = min(max(-value.translation.width / width, 0), 1)
            }
            .onEnded { value in
                if -value.predictedEndTranslation.width > width * 0.4 {
                    flip()
                } else {
                    withAnimation(Self.turn) { dragged = 0 }
                }
            }
    }

    private func tugCorner() async {
        guard !reduceMotion else { return }
        do {
            try await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeOut(duration: 0.4)) { tug = 1 }
            try await Task.sleep(for: .seconds(0.55))
        } catch {
            // The card left the screen; put the corner back.
        }
        withAnimation(.spring(duration: 0.5, bounce: 0.35)) { tug = 0 }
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
                .accessibilityIdentifier("player-card-wordmark")
            photo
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
                Text(verbatim: String(number))
                    .font(.system(size: u(66), weight: .black))
                    .foregroundStyle(look.map { Color(hex: $0.underline) } ?? .white)
                    .fixedSize()
            }
        }
        .fontWidth(.condensed)
        .lineLimit(1)
        .padding(.horizontal, u(15))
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
    private var photo: some View {
        if let photoImage {
            Image(uiImage: photoImage)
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
                Text(verbatim: String(number))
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
        .padding(.horizontal, u(10))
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

/// Player photos, fetched once and decoded at the size they are drawn.
///
/// Headshots arrive full-resolution, and a card face is drawn several times over by the
/// corner bend, so letting each copy load its own image multiplies both the download and
/// the decode. One shared cache with in-flight de-duplication means a photo is fetched
/// and downsampled once, however many cards or copies ask for it.
actor PlayerPhotoCache {
    static let shared = PlayerPhotoCache()

    private let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    func image(url: URL, maxPixel: CGFloat) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }
        if let task = inFlight[url] {
            return await task.value
        }
        let task = Task<UIImage?, Never> {
            guard let (data, _) = try? await URLSession.shared.data(from: url) else {
                return nil
            }
            return Self.downsample(data: data, maxPixel: maxPixel)
        }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        if let image, let cgImage = image.cgImage {
            cache.setObject(
                image, forKey: url as NSURL, cost: cgImage.bytesPerRow * cgImage.height)
        }
        return image
    }

    /// Decodes straight to a thumbnail no larger than `maxPixel` on its longest side,
    /// instead of decoding the full image and scaling it down at draw time.
    static func downsample(data: Data, maxPixel: CGFloat) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else {
            return nil
        }
        let thumbnailOptions =
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: max(maxPixel, 1),
            ] as CFDictionary
        guard
            let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions)
        else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
