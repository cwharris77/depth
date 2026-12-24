import SwiftUI

/// One team's feed: the lead, then the days, split by the "You were here" line.
struct FeedPage: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.scenePhase) private var scenePhase
    let feed: TeamFeed
    /// Changes when a notification asks for the feed, whose events may be newer than the list.
    let request: Int
    let onSelect: (TeamEvent) -> Void

    @State private var openedBackupMoves: Set<String> = []

    var body: some View {
        ScrollView {
            switch feed.state {
            case .loading: skeleton
            case .failed: failure
            case .loaded(let events) where events.isEmpty: empty
            case .loaded: loaded(feed.digest)
            }
        }
        .refreshable { await load() }
        // Runs on every return to the tab and to the app, so each can begin a visit.
        .task(id: scenePhase == .active ? request : nil) {
            guard scenePhase == .active, DepthEnvironment.onboarding.activeTab == .feed else {
                return
            }
            feed.appear()
            await load()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { feed.leave() }
        }
        .accessibilityIdentifier("feed-page")
    }

    private func load() async {
        async let roster: Void = feed.loadRoster()
        await feed.loadEvents()
        await roster
    }

    private func loaded(_ digest: FeedDigest) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if feed.refreshFailed {
                RefreshFailedBanner().padding(.vertical, DesignTokens.Spacing.sm)
            }
            switch digest.lead {
            case .lineup(let events): FeedLineupLead(events: events, feed: feed, onSelect: onSelect)
            case .headline(let event): FeedHeadline(event: event, action: action(for: event))
            case nil: EmptyView()
            }
            days(digest.new)
            if let marker = digest.marker { line(marker) }
            days(digest.earlier)
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.bottom, DesignTokens.Spacing.lg)
    }

    private func line(_ marker: String) -> some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Rectangle().fill(chrome.mark).frame(height: 1)
            Text(marker).font(.footnote.weight(.bold)).foregroundStyle(chrome.mark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Rectangle().fill(chrome.mark).frame(height: 1)
        }
        .padding(.vertical, DesignTokens.Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("feed-marker")
    }

    private func days(_ days: [FeedDigest.Day]) -> some View {
        ForEach(days) { day in
            Text(day.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(chrome.mutedText)
                .padding(.top, DesignTokens.Spacing.md)
                .padding(.bottom, DesignTokens.Spacing.xs)
                .accessibilityAddTraits(.isHeader)
            ForEach(day.rows) { row in
                switch row {
                case .event(let event): eventRow(event)
                case .backupMoves(let events): backupMoves(events, id: row.id)
                }
            }
        }
    }

    @ViewBuilder private func eventRow(_ event: TeamEvent) -> some View {
        let player = event.playerId.flatMap { id in
            feed.snapshot?.players.first { $0.id == id }
        }
        FeedRow(event: event, player: player, action: action(for: event))
    }

    @ViewBuilder private func backupMoves(_ events: [TeamEvent], id: String) -> some View {
        let isOpen = openedBackupMoves.contains(id)
        Button {
            openedBackupMoves.formSymmetricDifference([id])
        } label: {
            HStack {
                Text(events.count == 1 ? "1 backup move" : "\(events.count) backup moves")
                    .font(.subheadline)
                Spacer()
                Text(isOpen ? "Hide" : "Show").font(.subheadline.weight(.semibold))
                    .foregroundStyle(chrome.mark)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("feed-backup-moves")
        if isOpen { ForEach(events) { eventRow($0) } }
    }

    /// Nil for an event with nowhere more specific to go, which is then plain text.
    private func action(for event: TeamEvent) -> (() -> Void)? {
        feed.destination(of: event) == .feed ? nil : { onSelect(event) }
    }

    private var empty: some View {
        Text(
            "Nothing yet. Starter changes, injuries, trades and records for the \(feed.team?.name ?? "team") show up here."
        )
        .foregroundStyle(DesignTokens.Colors.textSecondary)
        .padding(DesignTokens.Spacing.screenMargin)
        // A scroll view is only as wide as its content, and the page ground with it.
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("feed-empty")
    }

    private var failure: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Text("Couldn't load the feed").font(.headline)
            Button("Try again") { Task { await feed.retry() } }
                .depthStateButton()
                .accessibilityIdentifier("feed-retry")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, DesignTokens.Spacing.xl)
    }

    private var skeleton: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            ForEach(0..<8, id: \.self) { _ in
                HStack(spacing: DesignTokens.Spacing.sm) {
                    Circle().frame(width: 36, height: 36)
                    Capsule().frame(height: 16)
                }
            }
        }
        .foregroundStyle(DesignTokens.Colors.surfacePlaceholder)
        .padding(DesignTokens.Spacing.screenMargin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading the feed")
    }
}

/// A plain row on the page ground: the player's number, what happened, and a hairline.
struct FeedRow: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    let player: Player?
    let action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { label.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("feed-row-\(event.id)")
        } else {
            label
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("feed-row-\(event.id)")
        }
    }

    private var label: some View {
        HStack(alignment: .top, spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            Text(verbatim: player.map { "\($0.number)" } ?? event.payload.position ?? "")
                .font(.caption.weight(.bold))
                .foregroundStyle(chrome.onFill)
                .minimumScaleFactor(0.6)
                .frame(width: 36, height: 36)
                .background(chrome.fill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.headline).font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(chrome.mutedText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if event.type == "injury_change", let designation = event.payload.designation,
                !designation.isEmpty
            {
                Text(designation).font(.caption2.weight(.bold))
                    .foregroundStyle(
                        ["out", "injured reserve"].contains(designation.lowercased())
                            ? DesignTokens.Colors.statusInjured : DesignTokens.Colors.warning)
            }
        }
        .padding(.vertical, DesignTokens.Spacing.sm + 2)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
        }
    }

    private var detail: String? {
        // A starter taken off the report isn't about to miss time.
        if event.type == "injury_change",
            ["questionable", "doubtful"].contains(event.payload.designation?.lowercased()),
            let next = event.payload.replacementName,
            let position = event.payload.position.flatMap(Position.init(chartKey:))
        {
            return "\(next) is next at \(position.fullName.lowercased())."
        }
        return event.detail
    }
}

/// The biggest new event, set large, when no starter changed.
struct FeedHeadline: View {
    @Environment(\.depthChrome) private var chrome
    let event: TeamEvent
    var headline: String?
    var detail: String?
    let action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { label.contentShape(Rectangle()) }.buttonStyle(.plain)
                .accessibilityIdentifier("feed-lead")
        } else {
            label.accessibilityElement(children: .combine).accessibilityIdentifier("feed-lead")
        }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text(headline ?? event.headline)
                .font(.title.weight(.heavy).width(.condensed))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            if let detail = detail ?? event.detail {
                Text(detail).font(.body).foregroundStyle(DesignTokens.Colors.textSecondary)
            }
            if let progress = TeamEventCaption.progress(for: event) {
                ProgressView(value: progress).tint(chrome.mark)
                    .accessibilityLabel("Progress toward the record")
            }
            Text(TeamEventCaption.line(for: event)).font(.caption).foregroundStyle(chrome.mutedText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DesignTokens.Spacing.md)
    }
}
