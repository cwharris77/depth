import SwiftUI

/// The lineup changes since the last visit, one page each, drawn on the field.
struct FeedLineupLead: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let events: [TeamEvent]
    let feed: TeamFeed
    let onSelect: (TeamEvent) -> Void

    @State private var shownId: String?

    private var index: Int { events.firstIndex { $0.id == shownId } ?? 0 }

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            if dynamicTypeSize.isAccessibilitySize {
                ForEach(events) { event in
                    FeedHeadline(
                        event: event, headline: copy(event).headline, detail: copy(event).reason,
                        action: { onSelect(event) })
                }
            } else {
                pages
                if events.count > 1 { segments }
            }
        }
        // The field runs edge to edge; plain text keeps the page's margin.
        .padding(
            .horizontal,
            dynamicTypeSize.isAccessibilitySize ? 0 : -DesignTokens.Spacing.screenMargin)
    }

    private var pages: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(events) { event in
                    FeedLineupPage(
                        event: event, copy: copy(event), feed: feed,
                        isShown: event.id == events[index].id
                    )
                    .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $shownId)
        .onTapGesture { onSelect(events[index]) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(events[index]))
        .accessibilityValue(events.count > 1 ? "\(index + 1) of \(events.count)" : "")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSelect(events[index]) }
        .accessibilityAdjustableAction { direction in
            let next = index + (direction == .increment ? 1 : -1)
            if events.indices.contains(next) { shownId = events[next].id }
        }
        .accessibilityIdentifier("feed-lead")
    }

    private var segments: some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            ForEach(events.indices, id: \.self) { i in
                Capsule().fill(i == index ? chrome.mark : Color.white.opacity(0.25))
                    .frame(height: 3)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .accessibilityHidden(true)
    }

    private func copy(_ event: TeamEvent) -> FeedLineupCopy {
        FeedLineupCopy(
            event: event,
            incoming: feed.snapshot?.players.first { $0.id == event.playerId }?.name)
    }

    private func spoken(_ event: TeamEvent) -> String {
        [copy(event).headline + ".", copy(event).reason, TeamEventCaption.line(for: event)]
            .compactMap { $0 }.joined(separator: " ")
    }
}

private struct FeedLineupPage: View {
    static let fieldHeight: CGFloat = 300

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let event: TeamEvent
    let copy: FeedLineupCopy
    let feed: TeamFeed
    let isShown: Bool

    @State private var hasPlayed = false
    @State private var snapFact: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let snapshot = feed.snapshot {
                if let lineup = FeedLineup.make(event: event, snapshot: snapshot) {
                    field(lineup, snapshot: snapshot)
                }
            } else if feed.isRosterLoading {
                Color.white.opacity(0.04).frame(height: Self.fieldHeight)
            }
            FeedHeadline(
                event: event, headline: copy.headline,
                detail: [copy.reason ?? event.detail, snapFact].compactMap { $0 }
                    .joined(separator: " "),
                action: nil
            )
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        }
        .task {
            guard let playerId = event.playerId else { return }
            snapFact = await feed.snapFact(playerId: playerId)
        }
    }

    private func field(_ lineup: FeedLineup, snapshot: TeamSnapshot) -> some View {
        DepthChartFieldView(
            snapshot: snapshot, unit: lineup.unit, formation: lineup.formation,
            nameMode: .inlineOnly,
            spotlight: FieldSpotlight(
                slotKey: lineup.slotKey, incomingName: lineup.incomingName,
                outgoingLabel: lineup.outgoingLabel,
                isSettled: hasPlayed || reduceMotion),
            onSelectPlayer: { _ in }
        )
        .allowsHitTesting(false)
        .frame(height: Self.fieldHeight)
        .task(id: isShown) {
            guard isShown, !hasPlayed else { return }
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            withAnimation(DesignTokens.Motion.formation) { hasPlayed = true }
        }
    }
}
