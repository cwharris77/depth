import SwiftUI

// Compare's By-team metric stack. The lens tabs swap a vertical stack of grouped metric
// tables in place: each group is one bordered card whose header row carries the group name
// and the two team abbrevs as columns, and whose rows are a label plus two right-aligned,
// tabular-figure numbers. The leader in each row is tinted in that team's ring color and
// the trailing side dims, so the winner reads without a per-row badge.
//
// The lens tabs use an in-place vertical stack because:
//  - A horizontal pager inside the page's own
//    vertical ScrollView fought the outer gesture once the tables grew past one screen.
//  - The per-lens eyebrow ("OFFENSE LENS"), the takeaway headline ("Seattle leads in epa /
//    play"), and the explanation sentence are gone. Three metrics could be summarized in a
//    sentence; fifteen across three groups cannot, and the tinted leader now says per row
//    what the headline said once for the first row only.
//  - The source line is shown beside the season picker, where it applies to every number
//    on the page instead of being repeated under each lens.
//  - Three metrics per lens became four to five per group, because a season comparison that
//    fits on one screen was never the constraint — every added row reads a field that was
//    already being ingested. The catalog lives in Domain/CompareMetrics.swift.
struct CompareLensesView: View {
    @Environment(\.teamLook) private var look
    let viewModel: CompareViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            lensSelector

            switch viewModel.evidenceLoadState {
            case .loading:
                // The skeleton mirrors the grouped table it resolves into, so the page does
                // not relayout when data arrives.
                if look == nil {
                    CompareMetricsSkeleton(viewModel: viewModel)
                } else {
                    UniformCompareSkeleton()
                }
            case .idle, .loaded:
                if viewModel.metricsUnavailable {
                    CompareNoMetricsState(viewModel: viewModel)
                } else {
                    metricGroups
                }
            }
        }
        .loadStateTransition(viewModel.evidenceLoadState)
    }

    /// Use the field page's underline tab bar instead of a second filled pill. By team/By
    /// position is already a full-width segmented control directly above it, so a second
    /// filled control would make the two controls read as one stack. `DepthUnitTabBar`
    /// keeps the unit-selection treatment consistent across the app.
    private var lensSelector: some View {
        DepthUnitTabBar(
            selection: viewModel.lens.unit,
            onChange: { unit in viewModel.selectLens(CompareViewModel.Lens(unit: unit)) },
            activeColor: look.map { Color(hex: $0.underline) } ?? DesignTokens.Colors.accent,
            identifierPrefix: "compare-lens",
            look: look
        )
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var metricGroups: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 4) {
            if viewModel.isThinSample {
                CompareSampleCaution(stamp: viewModel.seasonStamp)
            }

            ForEach(look == nil ? viewModel.metricGroups : viewModel.uniformMetricGroups) {
                group in
                table(
                    title: group.title, rows: group.rows, identifier: "compare-group-\(group.id)")
            }

            if let recordRows {
                table(
                    title: "SEASON RECORD", rows: recordRows,
                    identifier: "compare-group-season-record")
            }
        }
        // The lens is the identity of this stack: re-keying it crossfades between lenses
        // instead of animating fifteen rows into fifteen different rows.
        .id(viewModel.lens)
        .transition(.opacity)
    }

    @ViewBuilder
    private func table(title: String, rows: [CompareMetricRow], identifier: String) -> some View {
        if look == nil {
            CompareMetricTable(
                title: title, rows: rows, teamA: viewModel.teamA, teamB: viewModel.teamB,
                identifier: identifier)
        } else {
            UniformCompareTable(
                title: title, rows: rows, teamA: viewModel.teamA, teamB: viewModel.teamB,
                identifier: identifier)
        }
    }

    /// The record table needs a real row on both sides — a one-sided record table would be
    /// a column of em dashes, which the metric groups filter out and this should too.
    private var recordRows: [CompareMetricRow]? {
        guard let statsA = viewModel.effectiveStatsA, let statsB = viewModel.effectiveStatsB
        else { return nil }
        return CompareRecordCatalog.rows(a: statsA, b: statsB)
    }
}

// MARK: - Metric table

/// One grouped metric card: a header band naming the group and the two teams, then a row
/// per metric. The two value columns are a fixed width so every row's numbers line up
/// across every group on the page, not just within one card.
private struct CompareMetricTable: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    let rows: [CompareMetricRow]
    let teamA: Team?
    let teamB: Team?
    let identifier: String

    /// Uses fixed 74px value columns. Fixed (not flexible) so the label column
    /// absorbs width differences and the numbers stay in one vertical line.
    private let valueColumnWidth: CGFloat = 74

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 0) {
                // The header already draws its own bottom hairline, so the first row must
                // not draw its top one as well. Every row after the first still needs its
                // divider.
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    metricRow(row, showsTopDivider: index > 0)
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.md - 2)
            .padding(.bottom, DesignTokens.Spacing.sm + 4)
            .padding(.top, DesignTokens.Spacing.xs)
        }
        .background(DesignTokens.Colors.surfaceCard)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private var header: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
        return layout {
            Text(title)
                .font(.caption2.bold())
                .tracking(0.9)
                .foregroundStyle(chrome.faintText)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !dynamicTypeSize.isAccessibilitySize {
                teamColumnHeader(teamA)
                teamColumnHeader(teamB)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md - 2)
        .padding(.vertical, DesignTokens.Spacing.sm + 3)
        .background(DesignTokens.Colors.surfaceCard2)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
        }
    }

    private func teamColumnHeader(_ team: Team?) -> some View {
        Text(team?.abbrev.uppercased() ?? "—")
            .font(.caption.weight(.black))
            .tracking(0.6)
            .foregroundStyle(
                team.map { Color(hex: TeamSurfaces.mark($0.colors.jersey)) }
                    ?? chrome.faintText
            )
            .frame(width: valueColumnWidth, alignment: .trailing)
    }

    private func metricRow(_ row: CompareMetricRow, showsTopDivider: Bool) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                Text(accessibilityLabel(row))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                compactMetricRow(row)
            }
        }
        .padding(.vertical, DesignTokens.Spacing.sm + 2)
        .overlay(alignment: .top) {
            if showsTopDivider {
                Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(row))
    }

    private func compactMetricRow(_ row: CompareMetricRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm) {
            Text(row.label)
                .font(.caption2.bold())
                .tracking(0.5)
                .foregroundStyle(chrome.mutedText)
                .frame(maxWidth: .infinity, alignment: .leading)
            value(row.a, side: .a, leader: row.leader)
            value(row.b, side: .b, leader: row.leader)
        }
    }

    private func value(_ text: String, side: CompareSide, leader: CompareSide?) -> some View {
        let teamColor = leaderAccent(for: side, leader: leader)
        return Text(text)
            .font(.subheadline.weight(.heavy))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(color(for: side, leader: leader))
            .padding(.horizontal, teamColor == nil ? 0 : DesignTokens.Spacing.xs / 2)
            .padding(.vertical, teamColor == nil ? 0 : 2)
            .background {
                if let teamColor {
                    Capsule().strokeBorder(teamColor.opacity(0.5), lineWidth: 1)
                }
            }
            .frame(width: valueColumnWidth, alignment: .trailing)
    }

    /// The leading side takes its own team's accent, the trailing side dims to `textFaint`,
    /// and a row with no leader (tied, neutral, or a thin live sample) leaves both plain.
    private func color(for side: CompareSide, leader: CompareSide?) -> Color {
        if let teamColor = leaderAccent(for: side, leader: leader) { return teamColor }
        guard leader == nil else { return chrome.faintText }
        return DesignTokens.Colors.textPrimary
    }

    private func leaderAccent(for side: CompareSide, leader: CompareSide?) -> Color? {
        guard leader == side else { return nil }
        let team = side == .a ? teamA : teamB
        return team.map { Color(hex: TeamSurfaces.mark($0.colors.jersey)) }
    }

    private func accessibilityLabel(_ row: CompareMetricRow) -> String {
        compareRowDescription(row, teamA: teamA, teamB: teamB)
    }
}

// MARK: - Thin-sample caution

/// A live season with barely any football played still shows its numbers, but explains why
/// they may look extreme and stops calling a leader. Never shown for a completed season —
/// see `CompareSampleGuard.isThin`.
private struct CompareSampleCaution: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.teamLook) private var look
    let stamp: CompareSeasonStamp

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm) {
            Image(systemName: "exclamationmark.circle")
                .font(.caption)
                .foregroundStyle(chrome.mutedText)
            Text(copy)
                .font(.caption)
                .foregroundStyle(chrome.mutedText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DesignTokens.Spacing.sm + 4)
        .padding(.vertical, DesignTokens.Spacing.sm + 2)
        .background(
            look == nil ? DesignTokens.Colors.surfaceCard2 : UniformCompare.quietFill,
            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
        )
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("compare-thin-sample-caution")
    }

    private var copy: String {
        guard case .live(let games) = stamp else { return "" }
        let played = games == 1 ? "One game" : "\(games) games"
        return
            "\(played) played. Per-play rates swing hard at this sample size — no leader is called yet."
    }
}

// MARK: - No metrics for this season

/// The picked season has no metrics on either side. This names the season and offers the
/// newest one that does have data, which the view model already computes.
private struct CompareNoMetricsState: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.teamLook) private var look
    let viewModel: CompareViewModel

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.sm + 2) {
            Text(title)
                .font(.footnote.weight(.bold))
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .multilineTextAlignment(.center)
            Text(explanation)
                .font(.caption)
                .foregroundStyle(chrome.faintText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 290)

            if let fallback = viewModel.fallbackSeasonWithMetrics {
                Button {
                    viewModel.selectSeason(fallback)
                } label: {
                    Text(verbatim: "Compare \(fallback) instead")
                        .font(.caption.bold())
                        .foregroundStyle(
                            look.map { Color(hex: $0.onBright) } ?? DesignTokens.Colors.accent
                        )
                        .padding(.horizontal, DesignTokens.Spacing.md - 2)
                        .frame(minHeight: 36)
                        .background(
                            look.map { Color(hex: $0.bright) }
                                ?? DesignTokens.Colors.accent.opacity(0.14),
                            in: Capsule()
                        )
                        .overlay {
                            if look == nil {
                                Capsule().strokeBorder(
                                    DesignTokens.Colors.accent.opacity(0.5), lineWidth: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .accessibilityIdentifier("compare-season-fallback")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignTokens.Spacing.xl + DesignTokens.Spacing.xs)
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .background(look == nil ? DesignTokens.Colors.surfaceCard2 : UniformCompare.quietFill)
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                .strokeBorder(
                    DesignTokens.Colors.borderSubtle,
                    style: StrokeStyle(lineWidth: 1, dash: [5])
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        .accessibilityIdentifier("compare-no-metrics")
    }

    private var title: String {
        guard let season = viewModel.resolvedSeason else { return "No metrics yet" }
        return "No \(String(season)) metrics yet"
    }

    private var explanation: String {
        guard let fallback = viewModel.fallbackSeasonWithMetrics else {
            return "There are no comparable metrics for this season yet."
        }
        return
            "The season hasn’t kicked off. \(String(fallback)) is the most recent completed season for both teams."
    }
}

// MARK: - Loading skeleton

/// Two placeholder cards laid out on the same grid as `CompareMetricTable`, keeping the
/// real team abbrevs in the header band because only the numbers are still in flight.
private struct CompareMetricsSkeleton: View {
    @Environment(\.depthChrome) private var chrome
    let viewModel: CompareViewModel

    /// Row counts of the first two offense groups, so the skeleton is the height the real
    /// content resolves into rather than an arbitrary guess.
    private let placeholderRowCounts = [4, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 4) {
            ForEach(Array(placeholderRowCounts.enumerated()), id: \.offset) { _, rowCount in
                card(rowCount: rowCount)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading team metrics")
        .accessibilityIdentifier("compare-metrics-loading")
    }

    private func card(rowCount: Int) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                placeholderBar(width: 84, height: 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                abbrev(viewModel.teamA)
                abbrev(viewModel.teamB)
            }
            .padding(.horizontal, DesignTokens.Spacing.md - 2)
            .padding(.vertical, DesignTokens.Spacing.sm + 3)
            .background(DesignTokens.Colors.surfaceCard2)
            .overlay(alignment: .bottom) {
                Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
            }

            VStack(spacing: 0) {
                ForEach(0..<rowCount, id: \.self) { row in
                    HStack(spacing: DesignTokens.Spacing.sm) {
                        // Varied label widths so the block reads as text, not a bar chart.
                        placeholderBar(width: [96, 72, 110, 88][row % 4], height: 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        placeholderBar(width: 52, height: 15).frame(width: 74, alignment: .trailing)
                        placeholderBar(width: 52, height: 15).frame(width: 74, alignment: .trailing)
                    }
                    .padding(.vertical, DesignTokens.Spacing.sm + 2)
                    .overlay(alignment: .top) {
                        // Matches CompareMetricTable: the header owns the divider under
                        // itself, so the first row does not draw a second one.
                        if row > 0 {
                            Rectangle().fill(DesignTokens.Colors.borderSubtle).frame(height: 1)
                        }
                    }
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.md - 2)
            .padding(.bottom, DesignTokens.Spacing.sm + 4)
            .padding(.top, DesignTokens.Spacing.xs)
        }
        .background(DesignTokens.Colors.surfaceCard)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
        }
    }

    private func abbrev(_ team: Team?) -> some View {
        Text(team?.abbrev.uppercased() ?? "—")
            .font(.caption.weight(.black))
            .tracking(0.6)
            .foregroundStyle(
                team.map { Color(hex: TeamSurfaces.mark($0.colors.jersey)) }
                    ?? chrome.faintText
            )
            .frame(width: 74, alignment: .trailing)
    }

    private func placeholderBar(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
            .fill(DesignTokens.Colors.surfacePlaceholder)
            .frame(width: width, height: height)
    }
}
