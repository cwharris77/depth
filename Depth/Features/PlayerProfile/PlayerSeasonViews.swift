import SwiftUI

/// The player's age, size and college as large figures over their labels.
struct PlayerFactsRow: View {
    @Environment(\.depthChrome) private var chrome
    let facts: [PlayerFact]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    ForEach(facts, id: \.label, content: figure)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ViewThatFits(in: .horizontal) {
                    row(facts)
                    // A long college takes a line of its own.
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                        row(facts.dropLast())
                        if let last = facts.last { figure(last) }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(facts.map(\.spoken).joined(separator: ", "))
        .accessibilityIdentifier("player-profile-full-vitals")
    }

    private func row(_ facts: some RandomAccessCollection<PlayerFact>) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(facts), id: \.label) { fact in
                figure(fact).fixedSize()
                if fact.label != facts.last?.label {
                    Spacer(minLength: DesignTokens.Spacing.sm)
                }
            }
        }
    }

    private func figure(_ fact: PlayerFact) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: fact.value)
                .font(.title3.weight(.heavy))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            Text(verbatim: fact.label)
                .font(.caption.weight(.medium))
                .foregroundStyle(chrome.mutedText)
        }
    }
}

/// One season beside the one before it: a tab for each stat category and its short tables.
struct PlayerSeasonSection: View {
    let sheet: PlayerSeasonSheet
    let isInProgress: Bool
    /// The tables' heading bands.
    let header: Color
    let mark: Color

    @State private var selection: PlayerStatCategory?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.depthChrome) private var chrome

    var body: some View {
        let category =
            selection.flatMap { sheet.categories.contains($0) ? $0 : nil } ?? sheet.categories[0]
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 4) {
            heading
            if sheet.categories.count > 1 {
                DepthTabBar(
                    options: sheet.categories.map {
                        DepthSegmentedOption(
                            value: $0, label: UniformStatRow.sentenceCase($0.title),
                            identifier: "player-profile-season-tab-\($0.rawValue)")
                    },
                    selection: category, onChange: { selection = $0 }, activeColor: mark,
                    look: chrome.look
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
                }
            }
            ForEach(sheet.tables(for: category), id: \.self, content: table)
        }
        .monospacedDigit()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player-profile-season")
    }

    private var heading: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.sm))
        let games = "\(sheet.games) game\(sheet.games == 1 ? "" : "s")"
        return layout {
            Text(verbatim: "\(sheet.season) season")
                .font(.title3.weight(.heavy))
                .fontWidth(.condensed)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: isInProgress ? "\(games), in progress" : games)
                .font(.footnote)
                .foregroundStyle(chrome.mutedText)
        }
    }

    private func table(_ table: PlayerSeasonSheet.Table) -> some View {
        VStack(spacing: 0) {
            columns(
                Text(verbatim: table.title).font(.subheadline.weight(.heavy)),
                Text(verbatim: String(sheet.season)).font(.subheadline.weight(.heavy)),
                sheet.priorSeason.map {
                    Text(verbatim: String($0)).font(.subheadline.weight(.medium))
                }
            )
            .fontWidth(.condensed)
            .foregroundStyle(.white)
            .frame(minHeight: 26)
            .background(header)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(table.title)
            .accessibilityAddTraits(.isHeader)
            ForEach(Array(table.lines.enumerated()), id: \.element) { index, line in
                columns(
                    Text(verbatim: line.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DesignTokens.Colors.textPrimary),
                    Text(verbatim: line.current)
                        .font(.title3.weight(.heavy)).fontWidth(.condensed)
                        .foregroundStyle(DesignTokens.Colors.textPrimary),
                    sheet.priorSeason == nil
                        ? nil
                        : Text(verbatim: line.prior ?? "–")
                            .font(.body.weight(.semibold)).fontWidth(.condensed)
                            .foregroundStyle(chrome.insetMutedText)
                )
                .frame(minHeight: 31)
                .background(index.isMultiple(of: 2) ? .clear : DepthChrome.insetStripe)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(line))
            }
        }
        .background(DepthChrome.insetFill)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    /// The label over its figures at accessibility sizes, where three columns would not fit.
    private func columns(_ label: some View, _ current: some View, _ prior: (some View)?)
        -> some View
    {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            label.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: isLarge ? DesignTokens.Spacing.md : 0) {
                current
                    .frame(minWidth: 72, alignment: isLarge ? .leading : .trailing)
                if let prior {
                    prior.frame(minWidth: 66, alignment: .trailing)
                }
            }
            .lineLimit(1)
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, isLarge ? DesignTokens.Spacing.xs : 0)
    }

    private func spoken(_ line: PlayerSeasonSheet.Line) -> String {
        guard let priorSeason = sheet.priorSeason else { return "\(line.label), \(line.current)" }
        let prior = line.prior.map { "\(priorSeason): \($0)" } ?? "\(priorSeason): not recorded"
        return "\(line.label). \(sheet.season): \(line.current). \(prior)"
    }
}

/// A depth chart row that leads with the number. The player on screen is filled with the team's
/// color.
struct UniformDepthRow: View {
    @Environment(\.depthChrome) private var chrome
    let player: Player
    let isCurrent: Bool
    let fill: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm + 4))
        HStack(spacing: DesignTokens.Spacing.sm) {
            layout {
                Text(verbatim: String(player.number))
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? .white : chrome.mutedText)
                    .frame(minWidth: 34)
                Text(verbatim: player.name.isEmpty ? "#\(player.number)" : player.name)
                    .font(.body.weight(isCurrent ? .heavy : .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(isLarge ? nil : 1)
                if !isLarge { Spacer(minLength: 0) }
                Text(verbatim: depthRankLabel(player.depthRank).capitalized)
                    .font(.footnote.weight(.semibold))
                    .fontWidth(.standard)
                    .foregroundStyle(isCurrent ? .white : chrome.mutedText)
            }
            .fontWidth(.condensed)
            if isLarge { Spacer(minLength: 0) }
            Image(systemName: isCurrent ? "checkmark" : "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(isCurrent ? .white : chrome.mutedText)
                .frame(width: 16)
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, DesignTokens.Spacing.xs)
        .frame(minHeight: 48)
        .background(
            isCurrent ? fill : .clear, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }
}

/// Where the player was drafted and born, as a card of labeled rows.
struct PlayerBioCard: View {
    let drafted: String?
    let born: String?
    /// A bio that is more than a birthplace, printed whole.
    let bio: String?

    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let drafted {
                row("Drafted", drafted)
                    .accessibilityIdentifier("player-profile-full-draft")
            }
            if drafted != nil, born != nil { divider }
            if let born { row("Born", born) }
            if let bio {
                if drafted != nil { divider }
                Text(bio)
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, DesignTokens.Spacing.sm + 4)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }

    private var divider: some View {
        Rectangle().fill(DesignTokens.Colors.borderDefault).frame(height: 1)
    }

    private func row(_ label: String, _ value: String) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout =
            isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.md))
        return layout {
            Text(verbatim: label)
                .foregroundStyle(chrome.mutedText)
            if !isLarge { Spacer(minLength: 0) }
            Text(verbatim: value)
                .fontWeight(.bold)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .multilineTextAlignment(isLarge ? .leading : .trailing)
        }
        .font(.subheadline)
        .monospacedDigit()
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
