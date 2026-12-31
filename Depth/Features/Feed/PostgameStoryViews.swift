import SwiftUI

/// A story as a feed row.
struct PostgameStoryRow: View {
    @Environment(\.depthChrome) private var chrome
    let story: PostgameStory
    let teams: [String: Team]
    /// Said on a row listed under a day other than its own.
    var otherDay: String?

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            if let team = teams[story.teamId] { TeamBadge(team: team) }
            VStack(alignment: .leading, spacing: 2) {
                Text(story.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(chrome.mutedText)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(chrome.mutedText)
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
        .contentShape(Rectangle())
    }

    private var caption: String {
        ["Story", story.result { teams[$0]?.name ?? $0.capitalized }, otherDay]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// One story: the final score, its headline, the numbers behind it and a short account.
struct PostgameStoryView: View {
    @Environment(\.depthChrome) private var chrome
    let story: PostgameStory
    let teams: [String: Team]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                score
                Text(story.headline)
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let card = story.card { table(card) }
                Text(story.body)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                Text(story.sourceLine)
                    .font(.footnote)
                    .foregroundStyle(chrome.mutedText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DesignTokens.Spacing.screenMargin)
        }
        .depthGround(textured: true)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("postgame-story")
    }

    private var score: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            side(story.away)
            side(story.home)
            Text("Final · \(story.weekLabel)")
                .font(.footnote)
                .foregroundStyle(chrome.mutedText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(DesignTokens.Spacing.md)
        .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }

    private func side(_ side: PostgameStory.Side) -> some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            if let team = teams[side.teamId] { TeamBadge(team: team) }
            Text(teams[side.teamId]?.name ?? side.teamId.capitalized)
                .font(.headline)
            Spacer()
            Text(side.score, format: .number)
                .font(.title2.weight(.heavy).monospacedDigit())
        }
        .foregroundStyle(DesignTokens.Colors.textPrimary)
        .accessibilityElement(children: .combine)
    }

    private func table(_ card: PostgameStory.Card) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(card.title)
                .font(.footnote.weight(.bold))
                .foregroundStyle(chrome.mutedText)
                .padding(DesignTokens.Spacing.md)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(card.rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.md) {
                    Text(row.label)
                    Spacer()
                    Text(row.value).monospacedDigit()
                }
                .font(.subheadline.weight(row.highlight ? .bold : .regular))
                .foregroundStyle(
                    row.highlight ? chrome.mark : DesignTokens.Colors.textSecondary
                )
                .padding(.horizontal, DesignTokens.Spacing.md)
                .padding(.vertical, DesignTokens.Spacing.sm)
                .background(row.highlight ? DesignTokens.Colors.surfaceRaised : .clear)
                .accessibilityElement(children: .combine)
            }
        }
        .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
    }
}
