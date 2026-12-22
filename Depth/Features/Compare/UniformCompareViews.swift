import SwiftUI

/// Shared by the uniform look's Compare surfaces.
enum UniformCompare {
    /// The ground of every surface that is not a team's: dark enough that muted text reads on
    /// it over the lightest part of the page texture.
    static let quietFill = DesignTokens.Colors.bg.opacity(0.85)

    static func look(for team: Team) -> TeamLook {
        TeamLook(colors: team.colors.jersey, teamId: team.id)
    }

    /// The metric catalog's capitals in sentence case, with rates spelled out ("EPA per play").
    static func rowLabel(_ label: String) -> String {
        UniformStatRow.sentenceCase(label.replacingOccurrences(of: " / ", with: " per "))
    }

    /// The scorebug's second line. The feed ranks every team in a conference, so only the
    /// seven playoff places read as a seed; the rest name the division.
    static func standing(of team: Team, seed: Int?) -> String {
        if let seed, (1...7).contains(seed) { return "\(seed) seed, \(team.conference)" }
        return "\(team.conference) \(team.division)"
    }
}

/// A patch of a team's own ground: its header gradient and woven stripe, cut to `shape`.
private struct UniformTeamPatch<S: InsettableShape>: View {
    let look: TeamLook
    let shape: S
    let border: Color
    /// The tallest the patch gets. The texture fades out over the lower half of its band, so
    /// the band is drawn at twice this height.
    let height: CGFloat

    var body: some View {
        UniformTextureView(look: look, bandHeight: height * 2)
            .clipShape(shape)
            .overlay { shape.strokeBorder(border, lineWidth: 1) }
    }
}

// MARK: - Scorebug

/// One team's half of the scorebug: helmet at the outer edge, then the code, record and
/// standing on the team's own ground, with a line in its bright color underneath.
struct CompareScorebugHalf: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let team: Team?
    let side: CompareSide
    let record: String?
    let standing: String?
    let isLoading: Bool

    private var isLeading: Bool { side == .a }
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }
    private var edge: HorizontalAlignment { isLeading || isStacked ? .leading : .trailing }

    private var shape: UnevenRoundedRectangle {
        let outer = DesignTokens.Radius.lg
        return UnevenRoundedRectangle(
            topLeadingRadius: isLeading || isStacked ? outer : 0,
            bottomLeadingRadius: isLeading || isStacked ? outer : 0,
            bottomTrailingRadius: isLeading && !isStacked ? 0 : outer,
            topTrailingRadius: isLeading && !isStacked ? 0 : outer)
    }

    var body: some View {
        Group {
            if let team { filled(team) } else { empty }
        }
        .frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity)
        .contentShape(shape)
    }

    private func filled(_ team: Team) -> some View {
        let look = UniformCompare.look(for: team)
        return HStack(spacing: DesignTokens.Spacing.xs) {
            if isLeading || isStacked { helmet(team) }
            VStack(alignment: edge, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.xs) {
                    if isLeading || isStacked {
                        code(team)
                        Spacer(minLength: 0)
                        recordText
                    } else {
                        recordText
                        Spacer(minLength: 0)
                        code(team)
                    }
                }
                if let standing {
                    Text(verbatim: standing)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        // Keeps clear of the clear button in the inner bottom corner.
                        .padding(isLeading || isStacked ? .trailing : .leading, 20)
                }
            }
            if !isLeading, !isStacked { helmet(team) }
        }
        .padding(isLeading || isStacked ? .trailing : .leading, DesignTokens.Spacing.sm)
        .padding(isLeading || isStacked ? .leading : .trailing, DesignTokens.Spacing.xs)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            UniformTeamPatch(
                look: look, shape: shape, border: .white.opacity(0.16),
                height: isStacked ? 220 : 90)
        }
        .overlay(alignment: .bottom) {
            // Starts where the outer corner's curve ends.
            Rectangle()
                .fill(Color(hex: look.underline))
                .frame(height: 3)
                .padding(isLeading || isStacked ? .leading : .trailing, DesignTokens.Radius.lg)
                .padding(.trailing, isStacked ? DesignTokens.Radius.lg : 0)
        }
    }

    private func helmet(_ team: Team) -> some View {
        TeamHelmetView(teamId: team.id, facingLeft: !isLeading && !isStacked)
            .frame(width: 58, height: 58)
            // Breaks the top edge of the bug.
            .offset(y: -DesignTokens.Spacing.md)
    }

    private func code(_ team: Team) -> some View {
        Text(verbatim: team.abbrev.uppercased())
            .font(.title2.weight(.black))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    @ViewBuilder private var recordText: some View {
        if isLoading {
            RoundedRectangle(cornerRadius: DesignTokens.Spacing.xs)
                .fill(DesignTokens.Colors.surfacePlaceholder)
                .frame(width: 44, height: 18)
        } else if let record {
            Text(verbatim: record)
                .font(.title3.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private var empty: some View {
        Label("Pick a team", systemImage: "plus")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .padding(DesignTokens.Spacing.sm)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(chrome.card, in: shape)
            .overlay {
                shape.strokeBorder(
                    Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5]))
            }
    }
}

/// The black block between the scorebug's halves.
struct CompareScorebugDivider: View {
    var body: some View {
        Text("vs")
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(.white)
            .frame(width: 32)
            .frame(maxHeight: .infinity)
            .background(Color.black)
            .accessibilityHidden(true)
    }
}

// MARK: - Stat rows

/// One metric group: a centered heading, then a row per metric with each team's value in a
/// cell on its own side. The leader's cell is cut from that team's uniform ground.
struct UniformCompareTable: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    let rows: [CompareMetricRow]
    let teamA: Team?
    let teamB: Team?
    let identifier: String

    var body: some View {
        let lookA = teamA.map(UniformCompare.look(for:))
        let lookB = teamB.map(UniformCompare.look(for:))
        VStack(spacing: DesignTokens.Spacing.xs) {
            UniformCompareHeading(title: UniformStatRow.sentenceCase(title))
            ForEach(rows) { row in
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(verbatim: compareRowDescription(row, teamA: teamA, teamB: teamB))
                            .font(.body)
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(DesignTokens.Spacing.sm)
                            .background(
                                UniformCompare.quietFill,
                                in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                    } else {
                        HStack(spacing: DesignTokens.Spacing.sm) {
                            cell(row.a, side: .a, leader: row.leader, look: lookA)
                            Text(verbatim: UniformCompare.rowLabel(row.label))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(DesignTokens.Colors.textPrimary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                                .frame(width: 104)
                            cell(row.b, side: .b, leader: row.leader, look: lookB)
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(compareRowDescription(row, teamA: teamA, teamB: teamB))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func cell(
        _ value: String, side: CompareSide, leader: CompareSide?, look: TeamLook?
    ) -> some View {
        let leads = leader == side
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
        return Text(verbatim: value)
            .font(.title3.weight(leads ? .black : .semibold))
            .monospacedDigit()
            .foregroundStyle(
                leads
                    ? .white
                    : leader == nil
                        ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.textMuted
            )
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
            .frame(
                maxWidth: .infinity, minHeight: 36, alignment: side == .a ? .trailing : .leading
            )
            .background {
                if leads, let look {
                    UniformTeamPatch(
                        look: look, shape: shape,
                        border: Color(hex: look.underline).opacity(0.8), height: 44)
                } else {
                    shape.fill(UniformCompare.quietFill)
                }
            }
    }
}

private struct UniformCompareHeading: View {
    let title: String

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            line
            Text(verbatim: title)
                .font(.headline.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            line
        }
        .padding(.vertical, DesignTokens.Spacing.xs)
    }

    private var line: some View {
        Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1)
    }
}

/// `UniformCompareTable`'s shape while the numbers load.
struct UniformCompareSkeleton: View {
    var body: some View {
        VStack(spacing: DesignTokens.Spacing.xs) {
            ForEach(0..<8, id: \.self) { index in
                if index.isMultiple(of: 4) {
                    bar(width: 96, height: 16).padding(.vertical, DesignTokens.Spacing.sm)
                }
                HStack(spacing: DesignTokens.Spacing.sm) {
                    cell
                    bar(width: 72, height: 10).frame(width: 104)
                    cell
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading team metrics")
        .accessibilityIdentifier("compare-metrics-loading")
    }

    private var cell: some View {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
            .fill(UniformCompare.quietFill)
            .frame(maxWidth: .infinity, minHeight: 36)
    }

    private func bar(width: CGFloat, height: CGFloat) -> some View {
        Capsule().fill(DesignTokens.Colors.surfacePlaceholder).frame(width: width, height: height)
    }
}
