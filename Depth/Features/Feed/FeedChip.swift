import SwiftUI

/// One choice in a row of them over the feed.
struct FeedChip: View {
    @Environment(\.depthChrome) private var chrome
    let title: String
    let isSelected: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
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
