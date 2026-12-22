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
            .font(.subheadline.weight(.heavy))
            .monospacedDigit()
            .foregroundStyle(foreground)
            .frame(minWidth: 40, minHeight: 28)
            .background(tier == .top ? Color.white : Color.clear, in: pillShape)
            .overlay { pillShape.strokeBorder(border, lineWidth: 1.5) }
            .accessibilityLabel("Ranked \(ordinal(place)) of \(population)")
    }

    private var pillShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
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

/// Best-to-worst track: the dot sits left for first and right for last.
struct StatsBestWorstTrack: View {
    let place: Int
    let population: Int
    let tint: Color

    private var fraction: Double {
        population > 1 ? Double(place - 1) / Double(population - 1) : 0
    }

    var body: some View {
        GeometryReader { proxy in
            let dot: CGFloat = 14
            ZStack(alignment: .leading) {
                Capsule().fill(DesignTokens.Colors.borderStrong).frame(height: 3)
                Circle()
                    .fill(place > population - 5 ? DesignTokens.Colors.danger : tint)
                    .frame(width: dot, height: dot)
                    .offset(x: (proxy.size.width - dot) * fraction)
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
        .accessibilityHidden(true)
    }
}

/// One stat in a unit's page: label, value, best-to-worst track and rank chip.
struct UniformStatRow: View {
    let label: String
    let value: String
    var valueColor: Color = DesignTokens.Colors.textPrimary
    var place: Int?
    var population: Int = 32
    var tint: Color
    var isStory = false
    var zebra = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    labelView
                    HStack {
                        valueView
                        Spacer(minLength: DesignTokens.Spacing.sm)
                        pill
                    }
                }
            } else {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    labelView.frame(maxWidth: .infinity, alignment: .leading)
                    valueView
                    if let place {
                        StatsBestWorstTrack(place: place, population: population, tint: tint)
                            .frame(width: 96)
                    }
                    pill.frame(minWidth: 40)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(zebra ? Color.white.opacity(0.04) : Color.clear)
        .accessibilityElement(children: .combine)
    }

    private var labelView: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Text(verbatim: Self.sentenceCase(label))
                .font(.body.weight(.medium))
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
        let words = label.lowercased().split(separator: " ").map(String.init)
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
            .monospacedDigit()
            .foregroundStyle(valueColor)
    }

    @ViewBuilder private var pill: some View {
        if let place { StatsRankPill(place: place, population: population) }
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
                .font(.title3.weight(.heavy))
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

/// The overview's call sheet: four unit blocks, five or four headline numbers each with
/// the league rank beside them, and a See all into the unit's page.
struct UniformCallSheet: View {
    struct Line: Identifiable {
        let id: String
        let label: String
        let value: String
        let place: Int?
    }

    let stats: TeamSeasonStats
    let ranks: TeamStatsRanks?
    let showRanks: Bool
    let onSeeAll: (TeamStatsLens) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Season stats")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Spacer()
                if showRanks {
                    Text("Rank among 32 teams")
                        .font(.footnote)
                        .foregroundStyle(DesignTokens.Colors.textMuted)
                }
            }
            let columns =
                dynamicTypeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.flexible(), spacing: 12), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(
                    [StatsUnit.offense, .defense, .ballSecurity, .specialTeams], id: \.title
                ) { unit in
                    block(unit)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.lg)
    }

    private func block(_ unit: StatsUnit) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                onSeeAll(unit.lens)
            } label: {
                HStack {
                    Text(verbatim: unit.title)
                        .font(.headline.weight(.heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    Text("See all")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, DesignTokens.Spacing.sm)
                .frame(minHeight: 44)
                .frame(maxWidth: .infinity)
                .background(unit.color)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(unit.title), see all")
            .accessibilityIdentifier("stats-lens-row-\(unit.lens.rawValue)")
            ForEach(Array(lines(for: unit).enumerated()), id: \.element.id) { index, line in
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Text(verbatim: line.label)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 2)
                    Text(verbatim: UniformStatRow.grouped(line.value))
                        .font(.headline.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    if let place = line.place {
                        StatsRankPill(place: place, population: 32)
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.sm)
                .frame(minHeight: 44)
                .background(index.isMultiple(of: 2) ? Color.clear : Color.white.opacity(0.04))
                .accessibilityElement(children: .combine)
            }
        }
        .background(DesignTokens.Colors.bg.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    private func place(_ rank: Int?) -> Int? { showRanks ? rank : nil }

    private func lines(for unit: StatsUnit) -> [Line] {
        let m = stats.matchupMetrics
        let r = ranks
        let int = TeamStatsMetricFormat.integer
        let signed1 = TeamStatsMetricFormat.signed(1)
        let dec1 = TeamStatsMetricFormat.decimal(1)
        func line(
            _ id: String, _ label: String, _ value: Double?, _ format: (Double) -> String,
            _ rank: Int?
        )
            -> Line?
        {
            value.map { Line(id: id, label: label, value: format($0), place: place(rank)) }
        }
        switch unit {
        case .offense:
            return [
                line("pf", "Points", Double(stats.pointsFor), int, r?.pointsFor),
                line("py", "Pass yards", stats.passingYards.map(Double.init), int, r?.passingYards),
                line("ry", "Rush yards", stats.rushingYards.map(Double.init), int, r?.rushingYards),
                line("pe", "Pass EPA", m?.passingEPA, signed1, r?.passingEPA),
                line("re", "Rush EPA", m?.rushingEPA, signed1, r?.rushingEPA),
            ].compactMap { $0 }
        case .defense:
            return [
                line("pa", "Points allowed", Double(stats.pointsAgainst), int, r?.pointsAgainst),
                line("sk", "Sacks", m?.defensiveSacks, int, r?.defensiveSacks),
                line(
                    "in", "Interceptions", m?.defensiveInterceptions.map(Double.init), int,
                    r?.defensiveInterceptions),
                line(
                    "tk", "Takeaways", m?.defensiveTakeaways.map(Double.init), int,
                    r?.defensiveTakeaways),
                line(
                    "qh", "QB hits a game", m?.quarterbackHitsPerGame, dec1,
                    r?.quarterbackHitsPerGame),
            ].compactMap { $0 }
        case .ballSecurity:
            return [
                line(
                    "it", "INT thrown", m?.passingInterceptions.map(Double.init), int,
                    r?.passingInterceptions),
                line("fl", "Fumbles lost", m?.fumblesLost.map(Double.init), int, r?.fumblesLost),
                line(
                    "tm", "Turnover margin", m?.turnoverMargin.map(Double.init),
                    TeamStatsMetricFormat.signed(0), r?.turnoverMargin),
                line("sa", "Sacks allowed", m?.sacksSuffered.map(Double.init), int, r?.sackRate),
            ].compactMap { $0 }
        case .specialTeams:
            let goals: Line? = m.flatMap { metrics in
                guard let made = metrics.fieldGoalsMade, let tried = metrics.fieldGoalsAttempted
                else { return nil }
                return Line(
                    id: "fg", label: "Field goals", value: "\(made)/\(tried)",
                    place: place(r?.fieldGoalPercentage))
            }
            return [
                goals,
                line(
                    "kr", "Kick return avg", m?.kickoffReturnYardsPerAttempt, dec1,
                    r?.kickoffReturnYardsPerAttempt),
                line(
                    "pr", "Punt return avg", m?.puntReturnYardsPerAttempt, dec1,
                    r?.puntReturnYardsPerAttempt),
                line(
                    "np", "Net punt avg", m?.netPuntYardsPerAttempt, dec1, r?.netPuntYardsPerAttempt
                ),
            ].compactMap { $0 }
        }
    }
}
