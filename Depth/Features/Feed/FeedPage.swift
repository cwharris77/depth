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
    let onOpenPage: (TeamEvent) -> Void
    let onReadStory: (PostgameStory) -> Void
    let onOpenOnField: (TeamEvent) -> Void
    let onPickFavorite: () -> Void
    let onChangeTeams: () -> Void

    /// Changes on every scroll without needing a redraw.
    private final class Scroll {
        var visibleIds: [String] = []
        var isIdle = true
    }
    @State private var scroll = Scroll()
    @State private var bracket: PlayoffPictureViewModel?
    /// Counts the times the list came to rest, each of which may change what the field plays.
    @State private var rests = 0
    /// The days whose league news is all showing. One day can stand on both sides of the line.
    @State private var expandedDays: Set<String> = []

    private var list: FeedList { model.list }

    var body: some View {
        ScrollViewReader { proxy in
            page.task(id: list.events.first { $0.id == model.focusId }?.id) {
                if let id = model.focusId { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    private func refreshPlayoffs() async {
        guard DepthEnvironment.isBracketRedesignEnabled else { return }
        await DepthEnvironment.playoffPicture.refresh(force: true)
    }

    private var page: some View {
        ScrollView {
            if let picture = DepthEnvironment.playoffCardPicture {
                PlayoffEntryCard(
                    picture: picture, teamId: model.favoriteId,
                    identifier: "feed-playoff-card"
                ) { bracket = $0 }
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.top, DesignTokens.Spacing.sm)
            }
            if model.followsNobody { followNobody }
            switch list.state {
            case .loading: skeleton
            case .failed: failure
            case .loaded
            where !list.hasMore && model.digest.new.isEmpty && model.digest.earlier.isEmpty:
                if !model.followsNobody { empty }
            case .loaded: loaded(model.digest)
            }
        }
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.7) { ids in
            scroll.visibleIds = ids
            if scroll.isIdle { rests += 1 }
        }
        .onScrollPhaseChange { _, phase in
            if phase == .interacting { model.releasePick() }
            if phase == .animating { model.releaseHold() }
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
        .refreshable {
            async let playoffs: Void = refreshPlayoffs()
            await model.load()
            await playoffs
        }
        .fullScreenCover(item: $bracket) { PlayoffPictureScreen(viewModel: $0) }
        .refreshesPlayoffPicture()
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
            if let team = awayTeam {
                rowLink("Only the \(team). Go back to your teams", id: "feed-go-home") {
                    model.goHome()
                }
            } else if model.favoriteId == nil, !model.followsNobody {
                rowLink(
                    "Pick your team to make its news stand out", id: "feed-pick-team",
                    action: onPickFavorite)
            }
            if hasField {
                FeedField(model: model, followsList: false, onOpenPage: onOpenPage)
            }
            days(digest.new, side: "new", playingId: playingId)
            if let marker = digest.marker { line(marker) }
            days(digest.earlier, side: "earlier", playingId: playingId)
            if list.hasMore { more } else { end }
        }
        .scrollTargetLayout()
        .padding(.bottom, DesignTokens.Spacing.lg)
    }

    /// The team a notification opened, for a reader who doesn't follow it.
    private var awayTeam: String? {
        guard model.home != nil, model.isAway, case .team(let id) = model.scope else { return nil }
        return model.teams[id]?.name
    }

    private func rowLink(
        _ title: String, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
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
        .accessibilityIdentifier(id)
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

    private func days(_ days: [TeamFeedDay], side: String, playingId: String?) -> some View {
        ForEach(days) { day in
            Text(day.title)
                .font(.title3.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.top, DesignTokens.Spacing.lg)
                .padding(.bottom, DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DesignTokens.Colors.borderStrong).frame(height: 1)
                }
                .accessibilityAddTraits(.isHeader)
            let league = FeedHighlights.ranked(day.events.filter(model.isHighlight))
            let followed = day.events.filter { !model.isHighlight($0) }
            // These read as one run, by time. A tab of several kinds divides them.
            if day.isOlder {
                ForEach(followed) {
                    row($0, isOnField: $0.id == playingId, otherDay: day.otherDays[$0.id])
                }
            } else {
                let sections = TeamFeedDay(id: day.id, title: day.title, events: followed).sections
                ForEach(sections) { section in
                    // A topic with one kind of news has already said what it is.
                    if sections.count > 1 { heading(section.kind) }
                    ForEach(section.events) {
                        row($0, isOnField: $0.id == playingId, otherDay: day.otherDays[$0.id])
                    }
                }
            }
            if !league.isEmpty || !day.stories.isEmpty {
                Text("Around the league")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(chrome.mark)
                    .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                    .padding(.top, DesignTokens.Spacing.md)
                    .padding(.bottom, DesignTokens.Spacing.xs)
                    .accessibilityAddTraits(.isHeader)
                // Stories don't count against the day's limit on league news.
                ForEach(day.stories) { story in
                    Button {
                        onReadStory(story)
                    } label: {
                        PostgameStoryRow(
                            story: story, teams: model.teams,
                            otherDay: day.isOlder
                                ? story.publishedAt.formatted(.dateTime.month(.abbreviated).day())
                                : nil)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("feed-story")
                }
                let key = "\(side)-\(day.id.timeIntervalSince1970)"
                let isExpanded = expandedDays.contains(key)
                ForEach(isExpanded ? league : Array(league.prefix(FeedHighlights.perDay))) {
                    row($0, isOnField: $0.id == playingId, otherDay: day.otherDays[$0.id])
                }
                if !isExpanded, league.count > FeedHighlights.perDay {
                    rowLink(
                        "\(league.count - FeedHighlights.perDay) more around the league",
                        id: "feed-more-league"
                    ) { expandedDays.insert(key) }
                }
            }
        }
    }

    private var followNobody: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            Text("You aren’t following any teams")
                .font(.title3.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
            Text("Choose your favorite, or a few, to get their news here.")
                .font(.subheadline)
                .foregroundStyle(chrome.mutedText)
            Button("Choose teams", action: onChangeTeams)
                .depthStateButton()
                .accessibilityIdentifier("feed-choose-teams")
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(DesignTokens.Spacing.xl)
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
        let kept =
            model.followsNobody
            ? "League highlights stay for two weeks."
            : "Big news stays for a \(model.isRedesigned ? "year" : "month"), the rest for a week."
        return VStack(spacing: DesignTokens.Spacing.md) {
            following
            Text(
                kept
                    + (isInjuryNews
                        ? " Practice reports from \(InjuryReport.attribution)." : "")
            )
            .accessibilityIdentifier("feed-end")
        }
        .multilineTextAlignment(.center)
        .font(.footnote).foregroundStyle(chrome.mutedText)
        .frame(maxWidth: .infinity)
        .padding(DesignTokens.Spacing.lg)
    }

    /// Why the list holds what it does, and the way to change it.
    @ViewBuilder private var following: some View {
        if let home = model.home, home != .all, !model.isAway, !model.followsNobody {
            Button(action: onChangeTeams) {
                HStack(spacing: DesignTokens.Spacing.md) {
                    if case .team(let id) = home, let team = model.teams[id] {
                        TeamBadge(team: team)
                    } else {
                        Image(systemName: "person.2.fill").foregroundStyle(chrome.mark)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(followed(home))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                        Text(
                            list.includesHighlights
                                ? "Plus league highlights" : "Add teams to see more"
                        )
                        .font(.footnote)
                        .foregroundStyle(chrome.mutedText)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(chrome.mutedText)
                }
                .padding(DesignTokens.Spacing.md)
                .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
                .contentShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Changes the teams you follow")
            .accessibilityIdentifier("feed-change-teams")
        }
    }

    private func followed(_ home: FeedScope) -> String {
        return switch home {
        case .teams(let ids): "You follow \(ids.count) teams"
        case .team(let id):
            model.teams[id].map { "You follow only the \($0.name)" } ?? "You follow one team"
        case .all, .division: ""
        }
    }

    private func row(_ event: TeamEvent, isOnField: Bool, otherDay: String?) -> some View {
        let isOneTeam = model.scope.isOneTeam
        let isHighlight = model.isHighlight(event)
        let isUntappable =
            model.destination(of: event) == .feed
            && !(playsOnField && model.canPlay(event) == true)
        let opensChart =
            if case .depthChart = model.destination(of: event) { true } else { false }
        return FeedRow(
            event: event, team: model.teams[event.teamId],
            isOwn: !isOneTeam && event.teamId == model.favoriteId,
            ownLook: model.favoriteId.flatMap { model.look(of: $0) },
            namesTeam: !isOneTeam || isHighlight, alwaysBadged: model.isRedesigned,
            isHighlight: isHighlight,
            isOpening: openingId == event.id,
            isOnField: isOnField, otherDay: otherDay, details: model.details(of: event),
            action: isUntappable ? nil : { onSelect(event) },
            onOpenPage: model.hasPage(event) ? { onOpenPage(event) } : nil,
            // Where the row plays on the field, the button is there, by the player. A row that
            // opens the depth chart instead needs its own.
            showsPageButton: !playsOnField && opensChart,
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
        VStack(spacing: DesignTokens.Spacing.sm) {
            if let team = awayTeam {
                rowLink("Only the \(team). Go back to your teams", id: "feed-go-home") {
                    model.goHome()
                }
            }
            VStack(spacing: DesignTokens.Spacing.md) {
                GridironIcon(color: chrome.mark).frame(height: 56)
                Text("All quiet on the field")
                    .font(.title.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                Text("No news yet. We’ll blow the whistle when something happens.")
                    .foregroundStyle(chrome.mutedText)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, DesignTokens.Spacing.xl)
            .padding(.vertical, DesignTokens.Spacing.md)
            // A scroll view is only as wide as its content, and the page ground with it.
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("feed-empty")
            following.foregroundStyle(chrome.mutedText)
        }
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
