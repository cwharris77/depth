import SwiftUI

/// The feed's events by day, split by the "You were here" line.
struct FeedPage: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.scenePhase) private var scenePhase
    let model: FeedTabModel
    /// The row whose destination is being looked up.
    let openingId: String?
    let onSelect: (TeamEvent) -> Void
    let onPickFavorite: () -> Void

    private var list: FeedList { model.list }

    var body: some View {
        ScrollView {
            switch list.state {
            case .loading: skeleton
            case .failed: failure
            case .loaded(let events) where events.isEmpty: empty
            case .loaded: loaded(model.digest)
            }
        }
        .refreshable { await model.load() }
        // Runs on every return to the tab and to the app, so each can begin a visit.
        .task(id: scenePhase == .active ? model.requestCount : nil) {
            guard scenePhase == .active, DepthEnvironment.onboarding.activeTab == .feed else {
                return
            }
            model.appear()
            await model.load()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.leave() }
        }
        .accessibilityIdentifier("feed-page")
    }

    private func loaded(_ digest: FeedDigest) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if list.refreshFailed {
                RefreshFailedBanner()
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.vertical, DesignTokens.Spacing.sm)
            }
            if model.favoriteId == nil { pickFavorite }
            FeedReplayField(model: model, onSelect: onSelect)
            days(digest.new)
            if let marker = digest.marker { line(marker) }
            days(digest.earlier)
            if list.hasMore { more }
        }
        .padding(.bottom, DesignTokens.Spacing.lg)
    }

    private var pickFavorite: some View {
        Button(action: onPickFavorite) {
            HStack {
                Text("Pick your team to make its news stand out")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold))
            }
            .foregroundStyle(chrome.mark)
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("feed-pick-team")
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
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.vertical, DesignTokens.Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("feed-marker")
    }

    private func days(_ days: [TeamFeedDay]) -> some View {
        ForEach(days) { day in
            Text(day.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(chrome.mutedText)
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.top, DesignTokens.Spacing.md)
                .padding(.bottom, DesignTokens.Spacing.sm)
                .accessibilityAddTraits(.isHeader)
            ForEach(day.events) { row($0) }
        }
    }

    private func row(_ event: TeamEvent) -> some View {
        let isOneTeam = if case .team = model.scope { true } else { false }
        return FeedRow(
            event: event, team: model.teams[event.teamId],
            isOwn: !isOneTeam && event.teamId == model.favoriteId, namesTeam: !isOneTeam,
            isOpening: openingId == event.id,
            action: model.destination(of: event) == .feed ? nil : { onSelect(event) })
    }

    private var more: some View {
        Group {
            if list.loadMoreFailed {
                Button("Try again") { Task { await list.loadMore() } }.depthStateButton()
            } else {
                // A new page moves this down, off the screen; coming back loads the next one.
                ProgressView()
                    .task(id: list.events.count) { await list.loadMore() }
                    .accessibilityLabel("Loading more")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(DesignTokens.Spacing.lg)
    }

    private var empty: some View {
        Text("Nothing yet. Starter changes, injuries, trades and big games show up here.")
            .foregroundStyle(DesignTokens.Colors.textSecondary)
            .padding(DesignTokens.Spacing.screenMargin)
            // A scroll view is only as wide as its content, and the page ground with it.
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("feed-empty")
    }

    private var failure: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            Text("Couldn't load the feed").font(.headline)
            Button("Try again") { Task { await list.retry() } }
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
