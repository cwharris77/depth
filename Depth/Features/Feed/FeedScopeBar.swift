import SwiftUI

/// The filters over the feed: every team, the reader's own, its division, and any other.
struct FeedScopeBar: View {
    @Environment(\.depthChrome) private var chrome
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
                chip(
                    otherTeam?.name ?? "More", isSelected: otherTeam != nil,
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
        chip(title, isSelected: model.scope == scope, identifier: identifier) { model.show(scope) }
    }

    private func chip(
        _ title: String, isSelected: Bool, identifier: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isSelected ? chrome.chipText : .white)
                .padding(.horizontal, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
                .frame(minHeight: 34)
                .background(isSelected ? chrome.chipFill : .white.opacity(0.14), in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
