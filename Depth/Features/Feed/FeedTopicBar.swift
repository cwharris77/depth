import SwiftUI

/// What kind of news the feed lists. Plain text, so it reads as a second choice under the
/// teams' chips.
struct FeedTopicBar: View {
    @Environment(\.depthChrome) private var chrome
    let model: FeedTabModel

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DesignTokens.Spacing.md) {
                ForEach(model.scope.topics, id: \.self) { topic in
                    let isSelected = topic == model.topic
                    Button {
                        model.show(topic)
                    } label: {
                        Text(topic.title)
                            .font(.subheadline.weight(isSelected ? .bold : .medium))
                            .foregroundStyle(
                                isSelected ? DesignTokens.Colors.textPrimary : chrome.mutedText
                            )
                            .frame(minWidth: 44, minHeight: 44)
                            .overlay(alignment: .bottom) {
                                if isSelected {
                                    Capsule().fill(chrome.mark).frame(height: 3)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("feed-topic-\(topic)")
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }
}
