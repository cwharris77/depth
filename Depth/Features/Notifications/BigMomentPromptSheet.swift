import SwiftUI

/// The one-time prompt: a real event about the user's team, then the offer to be told
/// about the next one. Accepting leads to the system permission dialog.
struct BigMomentPromptSheet: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    let onAccept: () -> Void
    let onDecline: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// What a big moment is, as the notification levels define it.
    private static let moments: [(title: String, symbol: String)] = [
        ("Starters", FeedKind.lineups.symbol), ("Trades", FeedKind.trades.symbol),
        ("Records", FeedKind.records.symbol), ("Big games", FeedKind.games.symbol),
    ]

    var body: some View {
        DepthSheet(
            title: "New on your team", sizing: .medium, closeIdentifier: "big-moment-prompt-close"
        ) {
            ScrollView {
                VStack(spacing: DesignTokens.Spacing.lg) {
                    moment
                    Divider()
                    offer

                    VStack(spacing: DesignTokens.Spacing.sm) {
                        Button(action: onAccept) {
                            Text("Notify me about big moments")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .depthProminentButton()
                        .foregroundStyle(DesignTokens.Colors.onAccent)
                        .accessibilityIdentifier("big-moment-prompt-accept")

                        Button(action: onDecline) {
                            Text("Not now")
                                .foregroundStyle(chrome.mutedText)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("big-moment-prompt-decline")
                    }
                }
                .padding(DesignTokens.Spacing.md)
            }
            .scrollIndicators(.hidden)
        }
        .tint(chrome.mark)
    }

    private var moment: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: FeedKind(type: event.type).symbol)
                .font(.title2.weight(.bold))
                .foregroundStyle(chrome.mark)
                .accessibilityHidden(true)
            Text(event.headline)
                .font(.title2.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            Text(event.occurredAt, format: .dateTime.weekday(.wide).month().day())
                .font(.footnote)
                .foregroundStyle(chrome.mutedText)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("big-moment-prompt-event")
    }

    private var offer: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: DesignTokens.Spacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return VStack(spacing: DesignTokens.Spacing.md) {
            Text("Get only the big moments")
                .font(.headline)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            layout {
                ForEach(Self.moments, id: \.title) { moment in
                    VStack(spacing: DesignTokens.Spacing.xs) {
                        Image(systemName: moment.symbol)
                            .foregroundStyle(chrome.mark)
                            .frame(height: 22)
                            .accessibilityHidden(true)
                        Text(moment.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(chrome.mutedText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
