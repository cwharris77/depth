import SwiftUI

/// The four units the uniform look's Stats page colors its headers by.
enum StatsUnit {
    case offense, defense, ballSecurity, specialTeams

    var title: String {
        switch self {
        case .offense: "Offense"
        case .defense: "Defense"
        case .ballSecurity: "Ball security"
        case .specialTeams: "Special teams"
        }
    }

    var color: Color {
        switch self {
        case .offense: Color(hex: "#226FDD")
        case .defense: Color(hex: "#C9272D")
        case .ballSecurity: Color(hex: "#C0720E")
        case .specialTeams: Color(hex: "#1F8A5B")
        }
    }

    var lens: TeamStatsLens {
        switch self {
        case .offense: .offense
        case .defense: .defense
        case .ballSecurity: .ballSecurity
        case .specialTeams: .specialTeams
        }
    }

    init(_ unit: StatsSheet.Unit) {
        switch unit {
        case .offense: self = .offense
        case .defense: self = .defense
        case .ballSecurity: self = .ballSecurity
        case .specialTeams: self = .specialTeams
        }
    }
}

/// A league rank drawn as a chip: white for the top five, a red outline for the bottom
/// five, a quiet outline between.
struct StatsRankPill: View {
    let place: Int
    let population: Int

    private enum Tier { case top, bottom, middle }

    private var tier: Tier {
        if place <= 5 { return .top }
        if place > population - 5 { return .bottom }
        return .middle
    }

    var body: some View {
        Text(verbatim: String(place))
            .font(.footnote.weight(.heavy))
            .fontWidth(.condensed)
            .monospacedDigit()
            .foregroundStyle(foreground)
            .frame(minWidth: 28, minHeight: 18)
            .background(tier == .top ? Color.white : Color.clear, in: pillShape)
            .overlay { pillShape.strokeBorder(border, lineWidth: 1) }
            .accessibilityLabel("Ranked \(ordinal(place)) of \(population)")
    }

    private var pillShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 6)
    }

    private var foreground: Color {
        switch tier {
        case .top: .black
        case .bottom: DesignTokens.Colors.danger
        case .middle: DesignTokens.Colors.textMuted
        }
    }

    private var border: Color {
        switch tier {
        case .top: .clear
        case .bottom: DesignTokens.Colors.danger
        case .middle: DesignTokens.Colors.borderStrong
        }
    }
}

/// How good a rank is, as length: first fills the track and last barely starts it.
struct StatsStrengthBar: View {
    let place: Int
    let population: Int
    let tint: Color

    private var fraction: Double {
        population > 0 ? Double(population - place + 1) / Double(population) : 0
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(DesignTokens.Colors.borderStrong)
                Capsule()
                    .fill(place > population - 5 ? DesignTokens.Colors.danger : tint)
                    .frame(width: max(proxy.size.height, proxy.size.width * fraction))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

/// One stat in a unit's page: label, value, strength bar and league rank.
struct UniformStatRow: View {
    let label: String
    let value: String
    var valueColor: Color = DesignTokens.Colors.textPrimary
    var place: Int?
    var population: Int = 32
    var tint: Color
    var isStory = false
    var zebra = false
    var isOpen = false

    private static let barWidth: CGFloat = 88
    private static let rankWidth: CGFloat = 40

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    labelView
                    HStack {
                        valueView
                        Spacer(minLength: DesignTokens.Spacing.sm)
                        rank
                    }
                }
            } else {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    labelView.frame(maxWidth: .infinity, alignment: .leading)
                    valueView
                    if let place {
                        StatsStrengthBar(place: place, population: population, tint: tint)
                            .frame(width: Self.barWidth)
                    }
                    rank.frame(minWidth: Self.rankWidth, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(zebra && !isOpen ? Color.white.opacity(0.08) : Color.clear)
        .accessibilityElement(children: .combine)
    }

    private var labelView: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: Self.sentenceCase(label))
                .font(.subheadline.weight(isOpen ? .bold : .medium))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            if isStory {
                Circle().fill(tint).frame(width: 6, height: 6)
                    .accessibilityLabel("Part of the season story")
            }
        }
    }

    /// The catalogs label rows in capitals; this page reads them in sentence case with the
    /// football acronyms kept.
    nonisolated static func sentenceCase(_ label: String) -> String {
        let acronyms = ["epa": "EPA", "qb": "QB", "ints": "INTs", "int": "INT", "fg": "FG"]
        let words = label.lowercased()
            .replacingOccurrences(of: "/ gm", with: "a game")
            .replacingOccurrences(of: "/ att", with: "avg")
            .replacingOccurrences(of: "/ ", with: "a ")
            .split(separator: " ").map(String.init)
        return words.enumerated().map { index, word in
            if let acronym = acronyms[word] { return acronym }
            return index == 0 ? word.prefix(1).uppercased() + word.dropFirst() : word
        }.joined(separator: " ")
    }

    /// Whole numbers read with thousands separators ("4,063"); anything else is left as is.
    nonisolated static func grouped(_ value: String) -> String {
        guard let number = Int(value), abs(number) >= 1000 else { return value }
        return number.formatted(.number.grouping(.automatic))
    }

    private var valueView: some View {
        Text(verbatim: Self.grouped(value))
            .font(.title3.weight(.heavy))
            .fontWidth(.condensed)
            .monospacedDigit()
            .foregroundStyle(valueColor)
    }

    /// The ordinal, with the teams ranked only when that is not the whole league.
    @ViewBuilder private var rank: some View {
        if let place {
            VStack(alignment: .trailing, spacing: 0) {
                Text(verbatim: ordinal(place))
                    .font(.subheadline.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(rankColor(place))
                if population != StatsSheet.leagueSize {
                    Text(verbatim: "of \(population)")
                        .font(.caption2)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Ranked \(ordinal(place)) of \(population)")
        }
    }

    private func rankColor(_ place: Int) -> Color {
        if place <= 5 { return DesignTokens.Colors.textPrimary }
        if place > population - 5 { return DesignTokens.Colors.danger }
        return DesignTokens.Colors.textMuted
    }
}

/// A unit's colored header band over its rows.
struct UniformStatSection<Content: View>: View {
    let title: String
    let color: Color
    var note: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DesignTokens.Spacing.sm)
                .padding(.vertical, DesignTokens.Spacing.xs)
                .background(color)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }
                .background(DesignTokens.Colors.bg.opacity(0.6))
            if let note {
                Text(verbatim: note)
                    .font(.caption2)
                    .foregroundStyle(DesignTokens.Colors.textFaintest)
                    .padding(.horizontal, DesignTokens.Spacing.sm)
                    .padding(.top, DesignTokens.Spacing.xs)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }
}

/// One stat for all 32 teams, best first, with the page's team picked out.
struct LeagueStatChart: View {
    let standing: LeagueStatStanding
    let tint: Color

    private static let height: CGFloat = 58

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            HStack(alignment: .bottom, spacing: 2.5) {
                ForEach(Array(standing.barFractions.enumerated()), id: \.offset) { index, bar in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(index == standing.index ? tint : Color.white.opacity(0.3))
                        .frame(height: Self.height * bar)
                }
            }
            .frame(height: Self.height, alignment: .bottom)
            HStack {
                caption(standing.entries.first, isTeam: standing.index == 0)
                Spacer(minLength: DesignTokens.Spacing.sm)
                if standing.index > 0, standing.index < standing.entries.count - 1 {
                    caption(standing.team, isTeam: true)
                    Spacer(minLength: DesignTokens.Spacing.sm)
                }
                caption(
                    standing.entries.last, isTeam: standing.index == standing.entries.count - 1)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.bottom, DesignTokens.Spacing.sm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    @ViewBuilder
    private func caption(_ entry: LeagueStatStanding.Entry?, isTeam: Bool) -> some View {
        if let entry {
            Text(verbatim: text(entry))
                .font(.caption.weight(isTeam ? .heavy : .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
    }

    private func text(_ entry: LeagueStatStanding.Entry) -> String {
        "\(entry.abbrev) \(UniformStatRow.grouped(standing.stat.format(entry.value)))"
    }

    private var summary: String {
        var parts = [
            "\(text(standing.team)), \(ordinal(standing.place)) of \(standing.entries.count)"
        ]
        if let best = standing.entries.first { parts.append("Best, \(text(best))") }
        if let worst = standing.entries.last { parts.append("Worst, \(text(worst))") }
        return parts.joined(separator: ". ")
    }
}

/// A ring drawn as if by marker: an ellipse that wobbles and overshoots where it began.
struct MarkerRing: Shape {
    var seed: Double

    func path(in rect: CGRect) -> Path {
        let points = (0..<27).map { step -> CGPoint in
            let angle = -2.3 + Double(step) / 24 * 2 * .pi
            let swell = 1 + 0.035 * sin(angle * 2 + seed) + Double(step) * 0.0035
            let jitter = 0.5 * sin(Double(step) * 12.9898 + seed * 78.233)
            return CGPoint(
                x: rect.midX + rect.width / 2 * swell * cos(angle),
                y: rect.midY + rect.height / 2 * swell * sin(angle) + jitter)
        }
        return Path { path in
            path.move(to: points[0])
            for index in 1..<(points.count - 1) {
                let next = points[index + 1]
                path.addQuadCurve(
                    to: CGPoint(
                        x: (points[index].x + next.x) / 2, y: (points[index].y + next.y) / 2),
                    control: points[index])
            }
        }
    }
}

/// The overview's call sheet: four unit blocks of headline numbers with the league rank beside
/// each, a See all into the unit's page, and the best and worst ranks marked by hand.
struct UniformCallSheet: View {
    let sheet: StatsSheet
    /// The line the page's headline is about.
    let headlineLineId: String?
    let showRanks: Bool
    let onSeeAll: (TeamStatsLens) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private enum Mark: Hashable { case row(String), pill(String) }

    private struct MarkBounds: PreferenceKey {
        static let defaultValue: [Mark: Anchor<CGRect>] = [:]
        static func reduce(
            value: inout [Mark: Anchor<CGRect>], nextValue: () -> [Mark: Anchor<CGRect>]
        ) {
            value.merge(nextValue()) { _, new in new }
        }
    }

    private static let best = Color(hex: "#FFE03D")
    private static let worst = Color(hex: "#FF6A6A")
    private static let gutter: CGFloat = 8
    private static let noteHeight: CGFloat = 36

    /// The marks point across columns, so they are left off when the blocks stack.
    private var showsMarks: Bool { showRanks && !dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let worstLine = showsMarks ? sheet.worst : nil
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Season stats")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if showRanks {
                    Text(verbatim: "Rank out of \(StatsSheet.leagueSize)")
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
            }
            blocks
                .padding(.bottom, worstLine == nil ? 0 : Self.noteHeight)
                .overlayPreferenceValue(MarkBounds.self) { bounds in
                    if showsMarks {
                        GeometryReader { proxy in
                            marks(bounds, worst: worstLine, in: proxy)
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
        }
    }

    private var blocks: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Self.gutter))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Self.gutter))
        return VStack(spacing: Self.gutter) {
            layout {
                block(.offense)
                block(.defense)
            }
            layout {
                block(.ballSecurity)
                block(.specialTeams)
            }
        }
    }

    private func block(_ sheetUnit: StatsSheet.Unit) -> some View {
        let unit = StatsUnit(sheetUnit)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                onSeeAll(unit.lens)
            } label: {
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Text(verbatim: unit.title)
                        .font(.subheadline.weight(.heavy))
                        .fontWidth(.condensed)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("See all")
                        .font(.caption.weight(.semibold))
                        .fontWidth(.condensed)
                        .lineLimit(1)
                    Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DesignTokens.Spacing.sm)
                .frame(maxWidth: .infinity, minHeight: 26)
                .background(unit.color)
                // The band is slim; its target runs down over the first row, which has no
                // action of its own.
                .padding(.bottom, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, -18)
            .zIndex(1)
            .accessibilityLabel("\(unit.title), see all")
            .accessibilityIdentifier("stats-lens-row-\(unit.lens.rawValue)")
            ForEach(Array((sheet.blocks[sheetUnit] ?? []).enumerated()), id: \.element.id) {
                index, line in
                row(line)
                    .background(index.isMultiple(of: 2) ? Color.clear : Color.white.opacity(0.08))
            }
        }
        .background(DesignTokens.Colors.bg.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        .frame(maxWidth: .infinity)
    }

    private func row(_ line: StatsSheet.Line) -> some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: line.label)
                .font(.caption.weight(.medium))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 2)
            Text(verbatim: UniformStatRow.grouped(line.value))
                .font(.callout.weight(.heavy))
                .fontWidth(.condensed)
                .monospacedDigit()
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .lineLimit(1)
            if let place = line.place {
                StatsRankPill(place: place, population: StatsSheet.leagueSize)
                    .anchorPreference(key: MarkBounds.self, value: .bounds) {
                        [.pill(line.id): $0]
                    }
            }
        }
        .padding(.leading, DesignTokens.Spacing.sm)
        .padding(.trailing, DesignTokens.Spacing.xs)
        .frame(minHeight: 25)
        // Adds to the pill's own anchor; `anchorPreference` here would replace it.
        .transformAnchorPreference(key: MarkBounds.self, value: .bounds) { bounds, anchor in
            bounds[.row(line.id)] = anchor
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func marks(
        _ bounds: [Mark: Anchor<CGRect>], worst: StatsSheet.Line?, in proxy: GeometryProxy
    ) -> some View {
        let stroke = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
        if let best = sheet.best(headlineLineId: headlineLineId), let row = bounds[.row(best.id)] {
            let frame = proxy[row].insetBy(dx: -6, dy: -4)
            MarkerRing(seed: 3)
                .stroke(Self.best, style: stroke)
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
        }
        if let worst, let place = worst.place, let pill = bounds[.pill(worst.id)],
            let row = bounds[.row(worst.id)]
        {
            let frame = proxy[pill].insetBy(dx: -4, dy: -6)
            MarkerRing(seed: 5)
                .stroke(Self.worst, style: stroke)
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
            // The arrow climbs the gap beside the block, so it crosses no other row.
            let edge = proxy[row].maxX + Self.gutter / 2
            let isLeading = edge < proxy.size.width / 2 + Self.gutter
            let turn: CGFloat = isLeading ? 1 : -1
            let noteY = proxy.size.height - Self.noteHeight / 2 + 4
            Path { path in
                path.move(to: CGPoint(x: edge + turn * 32, y: noteY))
                path.addQuadCurve(
                    to: CGPoint(x: edge, y: noteY - 26),
                    control: CGPoint(x: edge + turn * 2, y: noteY))
                path.addLine(to: CGPoint(x: edge, y: frame.maxY))
                path.move(to: CGPoint(x: edge - 5, y: frame.maxY + 8))
                path.addLine(to: CGPoint(x: edge, y: frame.maxY))
                path.addLine(to: CGPoint(x: edge + 5, y: frame.maxY + 8))
            }
            .stroke(Self.worst, style: stroke)
            Text(verbatim: StatsSheet.worstNote(place: place))
                .font(.custom("BradleyHandITCTT-Bold", size: 22, relativeTo: .title3))
                .foregroundStyle(Self.worst)
                .fixedSize()
                .rotationEffect(.degrees(-2))
                .frame(width: 0, alignment: isLeading ? .leading : .trailing)
                .position(x: edge + turn * 40, y: noteY)
        }
    }
}

/// Points scored and allowed a game against the season before, with a bar for each.
struct UniformScoringTable: View {
    let comparison: TeamSeasonComparison
    let header: Color
    let tint: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let valueWidth: CGFloat = 52

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text("Scoring per game")
                    .font(.subheadline.weight(.heavy))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: String(comparison.currentSeason))
                    .font(.subheadline.weight(.heavy))
                    .frame(minWidth: Self.valueWidth, alignment: .trailing)
                Text(verbatim: String(comparison.priorSeason))
                    .font(.subheadline.weight(.medium))
                    .frame(minWidth: Self.valueWidth, alignment: .trailing)
            }
            .fontWidth(.condensed)
            .foregroundStyle(.white)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .frame(minHeight: 26)
            .background(header)
            row(
                "Points scored", comparison.pointsForPerGame, comparison.priorPointsForPerGame)
            row(
                "Points allowed", comparison.pointsAgainstPerGame,
                comparison.priorPointsAgainstPerGame
            )
            .background(Color.white.opacity(0.08))
        }
        .background(DesignTokens.Colors.bg.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats-scoring-table")
    }

    /// The bar both rows and both seasons are measured against.
    private var longest: Double {
        max(
            32, comparison.pointsForPerGame, comparison.priorPointsForPerGame,
            comparison.pointsAgainstPerGame, comparison.priorPointsAgainstPerGame)
    }

    private func row(_ label: String, _ current: Double, _ prior: Double) -> some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Text(verbatim: label)
                .font(.footnote.weight(.medium))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    Rectangle().fill(tint).frame(width: 104 * current / longest, height: 5)
                    Rectangle().fill(DesignTokens.Colors.textFaint)
                        .frame(width: 104 * prior / longest, height: 3)
                }
                .frame(width: 104, alignment: .leading)
            }
            Text(verbatim: Self.format(current))
                .font(.title3.weight(.heavy))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .frame(minWidth: Self.valueWidth, alignment: .trailing)
            Text(verbatim: Self.format(prior))
                .font(.body.weight(.semibold))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .frame(minWidth: Self.valueWidth, alignment: .trailing)
        }
        .monospacedDigit()
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .frame(minHeight: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(label). \(comparison.currentSeason): \(Self.format(current)) a game. \(comparison.priorSeason): \(Self.format(prior)) a game."
        )
    }

    private static func format(_ value: Double) -> String { String(format: "%.1f", value) }
}

/// The top of the Stats page: the coach on the left, the record level with the name on the
/// right, and the team's two-color line under both.
struct UniformStatsHeader: View {
    let coachName: String?
    let coachDetail: String
    let record: String?
    let trim: UniformStripe
    /// Nil for a coach with no page to open.
    let onCoaches: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var recordSize: CGFloat = 46

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.md))
        VStack(spacing: DesignTokens.Spacing.xs) {
            layout {
                coach
                if let record {
                    Text(verbatim: record)
                        .font(.system(size: recordSize, weight: .black))
                        .fontWidth(.condensed)
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                        .rollingValue(record)
                        .accessibilityLabel("Record \(record)")
                        .accessibilityIdentifier("stats-record")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            UniformStripeView(stripe: trim, thickness: 5)
        }
    }

    @ViewBuilder private var coach: some View {
        if let onCoaches {
            Button(action: onCoaches) {
                coachText
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows coaches")
            .accessibilityIdentifier(
                coachName == nil ? "stats-coaches-empty-trigger" : "stats-coach")
        } else {
            coachText
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("stats-coach")
        }
    }

    private var coachText: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DesignTokens.Spacing.xs) {
                Text(verbatim: coachName ?? "Coaches")
                    .font(.title2.weight(.heavy))
                    .fontWidth(.condensed)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                if onCoaches != nil {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                        .accessibilityHidden(true)
                }
            }
            Text(verbatim: coachDetail)
                .font(.caption.weight(.medium))
                .foregroundStyle(DesignTokens.Colors.textMuted)
        }
        .multilineTextAlignment(.leading)
    }
}
