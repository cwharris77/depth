import SwiftUI

/// One post: the team's logo when the list has several, a short line, and what kind of news it is.
struct FeedRow: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    let team: Team?
    /// The reader's own team among others, which gets its color behind the row.
    let isOwn: Bool
    let namesTeam: Bool
    let isOpening: Bool
    /// Nil for an event with nowhere more specific to go, which is then plain text.
    let action: (() -> Void)?

    private var line: FeedLine { FeedLine(event, teamName: team?.name) }

    var body: some View {
        Group {
            if let action {
                Button(action: action) { label.contentShape(Rectangle()) }.buttonStyle(.plain)
            } else {
                label.accessibilityElement(children: .ignore)
            }
        }
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("feed-row-\(event.id)")
    }

    private var label: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            if !namesTeam {
                // Every row would carry the same logo.
                EmptyView()
            } else if let team {
                TeamBadge(team: team)
            } else {
                Circle().fill(DesignTokens.Colors.surfacePlaceholder)
                    .frame(width: TeamBadge.baseSize, height: TeamBadge.baseSize)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(line.text)
                    .font(event.kind.isMajor ? .body.weight(.bold) : .subheadline.weight(.medium))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                caption
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if isOpening { ProgressView() }
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(
            .vertical,
            event.kind.isMajor
                ? DesignTokens.Spacing.sm + DesignTokens.Spacing.xs : DesignTokens.Spacing.sm
        )
        .background { if isOwn, let look = chrome.look { Color(hex: look.ownRow) } }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }

    @ViewBuilder private var caption: some View {
        let rest = facts.joined(separator: " · ")
        if isOwn {
            let own = Text("Your team").fontWeight(.bold)
                .foregroundStyle(chrome.look.map { Color(hex: $0.ownRowMark) } ?? chrome.mark)
            Text("\(own)\(rest.isEmpty ? "" : " · \(rest)")")
                .font(.footnote).foregroundStyle(DesignTokens.Colors.textSecondary)
        } else {
            let text = ([namesTeam ? team?.name : nil].compactMap { $0 } + facts)
                .joined(separator: " · ")
            if !text.isEmpty {
                Text(text).font(.footnote).foregroundStyle(chrome.mutedText)
            }
        }
    }

    private var facts: [String] { [kind, line.note, happenedOn].compactMap { $0 } }

    /// Left out where the heading over the row says the same.
    private var kind: String? {
        switch event.kind {
        case .records, .transactions, .other: line.kind
        case .lineups, .trades, .injuries, .games, .depth: nil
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
        let all = [line.kind, line.note, happenedOn].compactMap { $0 }
        return ([line.text] + whose + all).joined(separator: ", ")
    }
}
