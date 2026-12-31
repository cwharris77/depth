import SwiftUI

/// The opt-out for the usage counters, on by default.
struct UsageAnalyticsToggle: View {
    @Environment(\.depthChrome) private var chrome
    @AppStorage(AnalyticsPreference.enabledKey) private var isSharing = true

    var body: some View {
        Toggle(isOn: $isSharing) {
            Text("Share usage analytics")
            Text("Which features get used, under a random ID for this install")
                .font(.subheadline).foregroundStyle(chrome.mutedText)
        }
        .tint(chrome.switchOn)
        .foregroundStyle(DesignTokens.Colors.textPrimary)
        .accessibilityIdentifier("settings-share-analytics")
    }
}
