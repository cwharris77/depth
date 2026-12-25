import SwiftUI

/// The feed's events by day and kind, split by the "You were here" line.
struct FeedPage: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.scenePhase) private var scenePhase
    let model: FeedTabModel
    /// The row whose destination is being looked up.
    let openingId: String?
    /// Whether the field scrolls with the list instead of staying above it.
    let hasField: Bool
    /// Whether the field is in view to play the stories in this list.
    let playsOnField: Bool
    let onSelect: (TeamEvent) -> Void
    let onOpenOnField: (TeamEvent) -> Void
    let onPickFavorite: () -> Void

    /// Changes on every scroll without needing a redraw.
    private final class Scroll {
        var visibleIds: [String] = []
        var isIdle = true
    }
    @State private var scroll = Scroll()
    /// Counts the times the list came to rest, each of which may change what the field plays.
    @State private var rests = 0

    private var list: FeedList { model.list }

    var body: some View {
        ScrollViewReader { proxy in
            page.task(id: list.events.isEmpty ? nil : model.focusId) {
                if let id = model.focusId { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    private var page: some View {
        ScrollView {
            switch list.state {
            case .loading: skeleton
            case .failed: failure
            case .loaded(let events) where events.isEmpty && !list.hasMore: empty
            case .loaded: loaded(model.digest)
            }
        }
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.7) { ids in
            scroll.visibleIds = ids
            if scroll.isIdle { rests += 1 }
        }
        .onScrollPhaseChange { _, phase in
            if phase == .interacting { model.focusId = nil }
            scroll.isIdle = phase == .idle
            if scroll.isIdle { rests += 1 }
        }
        .task(id: Follow(rests: rests, isOn: playsOnField && model.followsList)) {
            guard playsOnField, (try? await Task.sleep(for: .milliseconds(250))) != nil else {
                return
            }
            let byId = Dictionary(list.events.map { ($0.id, $0) }) { first, _ in first }
            model.follow(scroll.visibleIds.compactMap { byId[$0] })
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

    private struct Follow: Hashable {
        let rests: Int
        let isOn: Bool
    }

    private func loaded(_ digest: FeedDigest) -> some View {
        let playingId = playsOnField ? model.fieldCue?.event.id : nil
        return LazyVStack(alignment: .leading, spacing: 0) {
            if list.refreshFailed {
                RefreshFailedBanner()
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.vertical, DesignTokens.Spacing.sm)
            }
            if model.favoriteId == nil { pickFavorite }
            if hasField {
                FeedField(model: model, followsList: false, onOpenOnField: onOpenOnField)
            }
            days(digest.new, playingId: playingId)
            if let marker = digest.marker { line(marker) }
            days(digest.earlier, playingId: playingId)
            if list.hasMore { more } else { end }
        }
        .scrollTargetLayout()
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

    private func days(_ days: [TeamFeedDay], playingId: String?) -> some View {
        ForEach(days) { day in
            Text(day.title)
                .font(.title3.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.top, DesignTokens.Spacing.lg)
                .accessibilityAddTraits(.isHeader)
            let sections = day.sections
            ForEach(sections) { section in
                // A topic with one kind of news has already said what it is.
                if sections.count > 1 { heading(section.kind) }
                ForEach(section.events) { row($0, isOnField: $0.id == playingId) }
            }
        }
    }

    private func heading(_ kind: FeedKind) -> some View {
        Label(kind.title, systemImage: kind.symbol)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(kind.isMajor ? chrome.mark : chrome.mutedText)
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            .padding(.top, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.xs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(kind.title)
            .accessibilityAddTraits(.isHeader)
    }

    private var end: some View {
        let isInjuryNews = [.lineups, .injuries].contains(model.topic)
        return Text(
            "Big news stays for a month, the rest for a week."
                + (isInjuryNews
                    ? " Practice reports from \(InjuryReport.attribution)." : "")
        )
        .multilineTextAlignment(.center)
        .font(.footnote).foregroundStyle(chrome.mutedText)
        .frame(maxWidth: .infinity)
        .padding(DesignTokens.Spacing.lg)
        .accessibilityIdentifier("feed-end")
    }

    private func row(_ event: TeamEvent, isOnField: Bool) -> some View {
        let isOneTeam = model.scope.isOneTeam
        return FeedRow(
            event: event, team: model.teams[event.teamId],
            isOwn: !isOneTeam && event.teamId == model.favoriteId,
            ownLook: model.favoriteId.flatMap { model.look(of: $0) }, namesTeam: !isOneTeam,
            isOpening: openingId == event.id,
            isOnField: isOnField, details: model.details(of: event),
            action: model.destination(of: event) == .feed ? nil : { onSelect(event) },
            onOpenOnField: event.isLineupChange ? { onOpenOnField(event) } : nil
        )
        .onAppear { model.readDetails(for: event) }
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
        Text("Nothing new here lately.")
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
