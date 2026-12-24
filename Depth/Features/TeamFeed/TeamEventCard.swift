import SwiftUI

/// One event as shown everywhere it appears: its headline, its detail when it has one,
/// how far a record chase has come, and the source and date it rests on.
struct TeamEventCard: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    /// Tints the progress bar; the team's accent where one is known.
    var accent: Color = DesignTokens.Colors.accent
    /// Leaves the date out of the caption, for a list that heads each day.
    var showsDate = true
    /// Marks an event this device has not opened yet.
    var isUnread = false
    /// What is known beyond the headline.
    var story = EventStory()

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm) {
            if isUnread {
                Circle()
                    .fill(chrome.mark(classic: accent))
                    .frame(width: 8, height: 8)
                    // Centers the dot on the headline's first line.
                    .padding(.top, 6)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text(event.headline)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = event.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let progress = TeamEventCaption.progress(for: event) {
                    ProgressView(value: progress)
                        .tint(chrome.mark(classic: accent))
                        .accessibilityLabel("Progress toward the record")
                        .accessibilityValue("\(Int((progress * 100).rounded())) percent")
                }
                ForEach(story.facts) { fact in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(fact.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(chrome.mutedText)
                        Text(fact.value)
                            .font(.subheadline)
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, DesignTokens.Spacing.xs)
                    .accessibilityElement(children: .combine)
                }
                let caption = TeamEventCaption.line(for: event, includesDate: showsDate)
                if !caption.isEmpty {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
                if let credit = story.credit {
                    Text(credit)
                        .font(.caption)
                        .foregroundStyle(DesignTokens.Colors.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .depthCard(dense: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team-event-card")
    }
}
