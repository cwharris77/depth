import Charts
import SwiftUI

/// One season against the previous one: unit ranks, each game's point margin, and the
/// measured differences between the two seasons.
struct TeamSeasonDetailView: View {
    let detail: TeamSeasonDetail
    /// Players a factor row can open, keyed by ESPN id.
    let loadPlayers: (Set<String>) async -> [String: TeamSeasonPlayerLink]
    let onSelectPlayer: (TeamSeasonPlayerLink) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.depthChrome) private var chrome
    @State private var players: [String: TeamSeasonPlayerLink] = [:]

    private static let primaryBar = Color(hex: "#8a98ad")
    private static let otherBar = Color(hex: "#c9a96e")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                if !detail.ranks.isEmpty { rankSection }
                if !detail.margins.isEmpty { marginSection }
                if !detail.factors.isEmpty { factorSection }
            }
            .padding(.vertical, DesignTokens.Spacing.md)
        }
        // The classic page keeps the system ground.
        .background { if chrome.look != nil { chrome.ground.ignoresSafeArea() } }
        .publishesGround()
        .navigationTitle(Text(verbatim: "\(detail.season) Season"))
        .navigationBarTitleDisplayMode(.inline)
        .task { players = await loadPlayers(Set(detail.factors.compactMap(\.playerId))) }
    }

    private func header(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption.bold())
            .tracking(1.0)
            .foregroundStyle(DesignTokens.Colors.textFaint)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.sm)
            .accessibilityAddTraits(.isHeader)
    }

    private var hairline: some View {
        Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
    }

    // MARK: Ranks

    private var rankSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            header(
                "RANK OUT OF \(TeamSeasonStoryBuilder.leagueSize) · ○ \(detail.season - 1) "
                    + "● \(detail.season)"
            )
            .accessibilityLabel(
                "Rank out of \(TeamSeasonStoryBuilder.leagueSize), "
                    + "\(detail.season - 1) and \(detail.season)")
            // Names the track ends once for every row.
            HStack {
                Text("1st")
                Spacer()
                Text("Last")
            }
            .font(.caption2)
            .foregroundStyle(chrome.faintestText)
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.xs)
            .accessibilityHidden(true)
            ForEach(detail.ranks, id: \.label) { row in
                rankRow(row)
            }
        }
    }

    private func rankRow(_ row: TeamSeasonRankRow) -> some View {
        let tint = row.improved.map {
            $0 ? DesignTokens.Colors.statusWin : DesignTokens.Colors.statusInjured
        }
        let current = (row.tied ? "T-" : "") + ordinal(row.rank)
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
        return VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            layout {
                Text(verbatim: row.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: DesignTokens.Spacing.xs) {
                    if let prior = row.priorRank {
                        Text(verbatim: "\(ordinal(prior)) →")
                            .foregroundStyle(DesignTokens.Colors.textFaint)
                    }
                    Text(verbatim: current)
                        .foregroundStyle(tint ?? DesignTokens.Colors.textPrimary)
                }
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
            }
            RankTrack(
                rank: row.rank, priorRank: row.priorRank,
                tint: tint ?? DesignTokens.Colors.textPrimary, showsMidpoint: true,
                connectsPrior: true)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .overlay(alignment: .top) { hairline }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [
                row.label, "\(current) in \(detail.season)",
                row.priorRank.map { "\(ordinal($0)) in \(detail.season - 1)" },
            ].compactMap(\.self).joined(separator: ", "))
    }

    // MARK: Margins

    private var marginSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            header("POINT MARGIN BY GAME")
            Chart {
                ForEach(detail.margins) { bar in
                    BarMark(x: .value("Week", String(bar.week)), y: .value("Margin", bar.margin))
                        .foregroundStyle(fill(bar))
                        .accessibilityLabel(barLabel(bar))
                        .accessibilityValue("")
                }
                RuleMark(y: .value("Even", 0))
                    .foregroundStyle(DesignTokens.Colors.borderInput)
                    .accessibilityHidden(true)
            }
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks { _ in AxisValueLabel() }
            }
            .frame(height: 140)
            .padding(.horizontal, DesignTokens.Spacing.md)
            .accessibilityIdentifier("season-detail-margins")
            if !detail.starters.isEmpty { legend }
        }
    }

    /// With two quarterbacks the bars say who started; otherwise they say who won.
    private func fill(_ bar: TeamMarginBar) -> Color {
        guard !detail.starters.isEmpty else {
            return bar.margin >= 0
                ? DesignTokens.Colors.statusWin : DesignTokens.Colors.statusInjured
        }
        guard let starter = bar.starter, starter != detail.primaryStarter else {
            return Self.primaryBar
        }
        return Self.otherBar.opacity(0.45)
    }

    private var legend: some View {
        let names =
            [detail.primaryStarter].compactMap(\.self)
            + detail.starters.filter { $0 != detail.primaryStarter }
        // One starter a line, so long names never wrap against each other.
        return VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            ForEach(names, id: \.self) { name in
                let isPrimary = name == detail.primaryStarter
                HStack(spacing: DesignTokens.Spacing.xs) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isPrimary ? Self.primaryBar : Self.otherBar.opacity(0.45))
                        .overlay {
                            if !isPrimary {
                                RoundedRectangle(cornerRadius: 2)
                                    .strokeBorder(Self.otherBar, lineWidth: 1)
                            }
                        }
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                    Text(verbatim: "\(name) started")
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textFaint)
                }
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, DesignTokens.Spacing.sm)
    }

    private func barLabel(_ bar: TeamMarginBar) -> String {
        let outcome =
            bar.margin == 0
            ? "tied" : bar.margin > 0 ? "won by \(bar.margin)" : "lost by \(-bar.margin)"
        return ["Week \(bar.week)", outcome, bar.starter.map { "\($0) started" }]
            .compactMap(\.self).joined(separator: ", ")
    }

    // MARK: Factors

    private var factorSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            header("WHAT'S DIFFERENT FROM \(detail.season - 1)")
            ForEach(detail.factors) { row in
                if let player = row.playerId.flatMap({ players[$0] }) {
                    Button {
                        onSelectPlayer(player)
                    } label: {
                        factorRow(row, opens: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the player profile")
                } else {
                    factorRow(row, opens: false)
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func factorRow(_ row: TeamFactorRow, opens: Bool) -> some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return HStack(spacing: DesignTokens.Spacing.sm) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                layout {
                    Text(verbatim: row.title)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let value = row.value {
                        Text(verbatim: value)
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                if let detail = row.detail {
                    Text(verbatim: detail)
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if opens {
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(DesignTokens.Colors.textFaint)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .overlay(alignment: .top) { hairline }
    }
}
