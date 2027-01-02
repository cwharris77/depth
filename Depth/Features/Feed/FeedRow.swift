import SwiftUI

/// One post: the team's logo, a short line, and what kind of news it is.
struct FeedRow: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    let team: Team?
    /// The reader's own team among others, which gets its color behind the row.
    let isOwn: Bool
    let ownLook: TeamLook?
    let namesTeam: Bool
    /// Whether the logo leads the row even where every row would carry the same one.
    var alwaysBadged = false
    /// League news, which says only its detail under the line; the logo names the team.
    var isHighlight = false
    let isOpening: Bool
    /// The field above the list is showing this story.
    let isOnField: Bool
    /// The day it was recorded, when it is listed under another.
    let otherDay: String?
    /// What is known beyond the event itself.
    let details: [String]
    /// Nil for an event with nothing to play or open, which is then plain text.
    let action: (() -> Void)?
    /// Opens the player's page. Nil for a row about nobody in particular.
    let onOpenPage: (() -> Void)?
    /// Draws a button for the page. Elsewhere it is a VoiceOver action on the row.
    let showsPageButton: Bool
    /// Opens the team's own depth chart, for a lineup change.
    let onOpenOnField: (() -> Void)?

    private var line: FeedLine {
        FeedLine(event, teamName: team?.name, isHighlight: isHighlight)
    }

    var body: some View {
        HStack(spacing: 0) {
            main
            if showsPageButton, let onOpenPage { pageButton(onOpenPage) }
        }
        .background { if isOwn, let ownLook { Color(hex: ownLook.ownRow) } }
        .background { if isOnField { Color.white.opacity(0.08) } }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }

    private var main: some View {
        Group {
            if let action {
                Button(action: action) { label.contentShape(Rectangle()) }.buttonStyle(.plain)
            } else {
                label.accessibilityElement(children: .ignore)
            }
        }
        .contextMenu {
            if let onOpenOnField {
                Button("Open depth chart", systemImage: "sportscourt", action: onOpenOnField)
            }
        }
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(isOnField ? .isSelected : [])
        .accessibilityActions {
            if let onOpenPage { Button("Open player page", action: onOpenPage) }
        }
        .accessibilityIdentifier("feed-row-\(event.id)")
    }

    private func pageButton(_ open: @escaping () -> Void) -> some View {
        Button(action: open) {
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.1), in: Circle())
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, DesignTokens.Spacing.sm)
        .accessibilityLabel("Open player page, \(line.text)")
        .accessibilityIdentifier("feed-page-button-\(event.id)")
    }

    private var label: some View {
        HStack(alignment: .center, spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            if !namesTeam, !alwaysBadged {
                EmptyView()
            } else if let team {
                TeamBadge(team: team)
            } else {
                Circle().fill(DesignTokens.Colors.surfacePlaceholder)
                    .frame(width: TeamBadge.baseSize, height: TeamBadge.baseSize)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(line.text)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                caption
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if isOpening { ProgressView() }
        }
        .padding(.leading, DesignTokens.Spacing.screenMargin)
        .padding(
            .trailing,
            showsPageButton && onOpenPage != nil
                ? DesignTokens.Spacing.xs : DesignTokens.Spacing.screenMargin
        )
        .padding(.vertical, DesignTokens.Spacing.sm)
    }

    @ViewBuilder private var caption: some View {
        let mark = isOwn ? ownLook.map { Color(hex: $0.ownRowMark) } ?? chrome.mark : chrome.mark
        // Always a line, so a row doesn't grow when it starts to play.
        let text = (facts.isEmpty ? [line.kind ?? ""] : facts).joined(separator: " · ")
        if isPlaying {
            let playing = Text("\(Image(systemName: "play.circle.fill")) Now playing")
                .fontWeight(.bold).foregroundStyle(mark)
            Text("\(playing) · \(text)").font(.footnote).foregroundStyle(chrome.mutedText)
        } else {
            Text(text).font(.footnote).foregroundStyle(chrome.mutedText)
        }
    }

    /// Other news lights the player without moving anyone, so nothing is playing.
    private var isPlaying: Bool { isOnField && event.isLineupChange }

    private var facts: [String] {
        [otherDay, kind, line.note, happenedOn].compactMap { $0 } + details
    }

    /// Left out where the heading over the row, or the line itself, says the same.
    private var kind: String? {
        switch event.kind {
        case .records, .other: line.kind
        case .lineups, .trades, .transactions, .injuries, .games, .depth: nil
        }
    }

    /// Rows sit under the day they were recorded, so a move made earlier says when.
    private var happenedOn: String? {
        guard ["trade", "signing", "cut"].contains(event.type),
            !Calendar.current.isDate(event.occurredAt, inSameDayAs: event.recordTime)
        else { return nil }
        return event.occurredAt.formatted(.dateTime.month(.abbreviated).day())
    }

    private var spoken: String {
        let whose = [team?.name, isOwn ? "your team" : nil].compactMap { $0 }
        let all = [otherDay, line.kind, line.note, happenedOn].compactMap { $0 } + details
        return ([line.text] + whose + all + (isPlaying ? ["now playing"] : [])).joined(
            separator: ", ")
    }
}
