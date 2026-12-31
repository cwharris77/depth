import SwiftUI

/// The feed's tabs, one for each kind of news. Lineups is marked while the field plays one.
struct FeedTopicBar: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let model: FeedTabModel
    /// Grows with the symbol, which would otherwise be clipped at large text sizes.
    @ScaledMetric(relativeTo: .body) private var iconHeight: CGFloat = 22

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView(.horizontal) {
                    HStack(spacing: DesignTokens.Spacing.lg) { tabs }
                        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                }
                .scrollIndicators(.hidden)
            } else {
                HStack(spacing: 0) { tabs }
            }
        }
        // With no field above, the bar meets the status bar, which a background fills by default.
        .background(.white.opacity(0.06), ignoresSafeAreaEdges: [])
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }

    private var tabs: some View {
        ForEach(FeedTopic.allCases, id: \.self) { topic in
            let isSelected = topic == model.topic
            Button {
                model.show(topic)
            } label: {
                VStack(spacing: DesignTokens.Spacing.xs) {
                    Image(systemName: topic.symbol)
                        .font(.body.weight(.semibold))
                        .frame(height: iconHeight)
                        .overlay(alignment: .topTrailing) {
                            if topic == playing {
                                Image(systemName: "play.circle.fill")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(chrome.mark)
                                    .offset(x: 14, y: -4)
                            }
                        }
                    Text(topic.title).font(.footnote.weight(.bold)).lineLimit(1)
                }
                .foregroundStyle(isSelected ? DesignTokens.Colors.textPrimary : chrome.mutedText)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(isSelected ? .white.opacity(0.1) : .clear, ignoresSafeAreaEdges: [])
                .overlay(alignment: .bottom) {
                    if isSelected {
                        let red = chrome.look?.leagueRed
                        Rectangle().fill(red.map { Color(hex: $0) } ?? chrome.mark)
                            .frame(height: red == nil ? 3 : 4)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(topic.title)
            .accessibilityValue(topic == playing ? "Now playing" : "")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("feed-topic-\(topic)")
        }
    }

    private var playing: FeedTopic? {
        model.fieldCue.flatMap { $0.event.isLineupChange ? FeedTopic($0.event) : nil }
    }
}
