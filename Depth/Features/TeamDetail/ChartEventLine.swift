import SwiftUI

/// The change that led to this depth chart, as one line over the field.
struct ChartEventLine: View {
    let event: TeamEvent
    let teamName: String
    let accent: Color
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Capsule().fill(accent).frame(width: 3)
                .padding(.vertical, DesignTokens.Spacing.sm)
                .accessibilityHidden(true)
            Text(FeedLine(event, teamName: teamName).text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, DesignTokens.Spacing.sm)
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.footnote.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
            .accessibilityIdentifier("team-event-card-dismiss")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, DesignTokens.Spacing.screenMargin)
        .padding(.trailing, DesignTokens.Spacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team-event-card")
    }
}
