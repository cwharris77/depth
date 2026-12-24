import SwiftUI

/// The filters over the feed: every team, the reader's own, its division, and any other.
struct FeedScopeBar: View {
    let model: FeedTabModel
    let onPickOther: () -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                chip("All teams", scope: .all, identifier: "feed-scope-all")
                if let favorite = model.favorite {
                    chip(favorite.name, scope: .team(favorite.id), identifier: "feed-scope-own")
                    chip(
                        "\(favorite.conference) \(favorite.division)",
                        scope: .division(
                            conference: favorite.conference, name: favorite.division),
                        identifier: "feed-scope-division")
                }
                FeedChip(
                    title: otherTeam?.name ?? "More", isSelected: otherTeam != nil,
                    identifier: "feed-scope-other", action: onPickOther
                )
                .accessibilityLabel(
                    otherTeam.map { "\($0.name), choose another team" } ?? "More teams")
            }
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    private var otherTeam: Team? {
        guard case .team(let id) = model.scope, id != model.favoriteId else { return nil }
        return model.teams[id]
    }

    private func chip(_ title: String, scope: FeedScope, identifier: String) -> some View {
        FeedChip(title: title, isSelected: model.scope == scope, identifier: identifier) {
            model.show(scope)
        }
    }
}
