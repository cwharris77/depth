import SwiftUI

/// The way in to the followed teams: up to four of their cards, or three and a count.
struct FollowedTeamsStrip: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let store: FollowedTeamsStore
    let favoriteId: String?
    let teams: [Team]
    let onOpen: () -> Void

    private static let slots = 4
    private static let cardHeight: CGFloat = 76

    var body: some View {
        let summary = store.summary(favorite: favoriteId, teams: teams)
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        heading.fixedSize()
                        Spacer(minLength: DesignTokens.Spacing.md)
                        detail(summary).fixedSize()
                    }
                    VStack(alignment: .leading) {
                        heading
                        detail(summary)
                    }
                }
                if !dynamicTypeSize.isAccessibilitySize { cards }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Teams you follow")
        .accessibilityValue(summary)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("settings-followed-teams")
    }

    private var heading: some View {
        Text("Teams you follow").font(.headline)
            .foregroundStyle(DesignTokens.Colors.textPrimary)
    }

    private func detail(_ text: String) -> some View {
        HStack(spacing: DesignTokens.Spacing.xs) {
            Text(text).font(.subheadline)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
        }
        .foregroundStyle(chrome.mutedText)
    }

    private var cards: some View {
        let ids = store.teamIds(favorite: favoriteId)
        let shown = ids.prefix(ids.count > Self.slots ? Self.slots - 1 : Self.slots)
            .compactMap { id in teams.first { $0.id == id } }
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: DesignTokens.Spacing.sm), count: Self.slots)
        return LazyVGrid(columns: columns, spacing: 0) {
            ForEach(shown) { team in
                OnboardingTeamCard(team: team, title: team.abbrev, minHeight: Self.cardHeight)
                    // The favorite's card is the color of the page under it.
                    .overlay {
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                            .strokeBorder(.white.opacity(0.16))
                    }
            }
            if ids.count != Self.slots {
                Text(ids.count > Self.slots ? "+\(ids.count - shown.count)" : "+")
                    .font(.headline).foregroundStyle(DesignTokens.Colors.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: Self.cardHeight)
                    .background(
                        DesignTokens.Colors.surfacePlaceholder,
                        in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            }
        }
    }
}

/// Every team on one wall. A faded card isn't followed; the favorite always is, and its card
/// opens its notifications.
struct FollowedTeamsView: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let store: FollowedTeamsStore
    let notifications: NotificationSettingsStore
    let favoriteId: String?
    let teams: [Team]

    /// Followed teams first, as they were when the page opened, so no card moves under a finger.
    @State private var leading: [String]
    @State private var showsNotifications = false

    init(
        store: FollowedTeamsStore, notifications: NotificationSettingsStore, favoriteId: String?,
        teams: [Team]
    ) {
        self.store = store
        self.notifications = notifications
        self.favoriteId = favoriteId
        self.teams = teams
        _leading = State(initialValue: store.teamIds(favorite: favoriteId))
    }

    private var followed: [String] { store.teamIds(favorite: favoriteId) }
    private var showsAll: Bool { store.showsAll(favorite: favoriteId) }
    private var favorite: Team? { teams.first { $0.id == favoriteId } }

    private var ordered: [Team] {
        let first = leading.compactMap { id in teams.first { $0.id == id } }
        let rest = teams.filter { !leading.contains($0.id) }
            .sorted { "\($0.city) \($0.name)" < "\($1.city) \($1.name)" }
        return first + rest
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Teams you follow").font(.title.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(summary).font(.subheadline).foregroundStyle(chrome.mutedText)
                        .lineLimit(2, reservesSpace: true)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("followed-teams-summary")
                }
                allTeams
                wall
            }
            .padding(.horizontal, DesignTokens.Spacing.screenMargin)
            .padding(.bottom, DesignTokens.Spacing.lg)
        }
        .depthGround()
        .navigationTitle("Teams you follow")
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1) } }
        .sheet(isPresented: $showsNotifications) {
            if let favorite { TeamNotificationsSheet(store: notifications, team: favorite) }
        }
    }

    private var summary: String {
        let ids = followed
        let feed: String
        if showsAll {
            feed = "Your feed has all \(teams.count) teams."
        } else if ids.count == 1 {
            let name = teams.first { $0.id == ids[0] }?.name
            feed = "Your feed is only the \(name ?? "team you picked")."
        } else {
            feed = "Your feed has these \(ids.count) teams."
        }
        guard let favorite else { return feed }
        return feed + " Tap the \(favorite.name) for notifications."
    }

    private var allTeams: some View {
        Button {
            // With nobody followed there is nothing else to show.
            if !followed.isEmpty { store.setShowsAll(!showsAll) }
        } label: {
            HStack(spacing: DesignTokens.Spacing.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("All teams").font(.body.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text(
                        !showsAll && followed.count >= FollowedTeamsStore.manyTeams
                            ? "Following a lot? This puts everyone in your feed."
                            : "Everyone in your feed"
                    )
                    .font(.subheadline).foregroundStyle(chrome.mutedText)
                }
                Spacer(minLength: 0)
                Image(systemName: showsAll ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(showsAll ? chrome.onFill : chrome.mutedText, chrome.fill)
                    .accessibilityHidden(true)
            }
            .padding(DesignTokens.Spacing.md)
            .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
            .contentShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(showsAll ? .isSelected : [])
        .accessibilityIdentifier("followed-teams-all")
    }

    /// Three across on a phone and as many as fit on a wider page.
    private var wall: some View {
        let spacing = DesignTokens.Spacing.sm + DesignTokens.Spacing.xs
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: isLarge ? 280 : 100), spacing: spacing)],
            spacing: spacing
        ) {
            ForEach(ordered) { card($0, minHeight: isLarge ? 72 : 108) }
        }
    }

    private func card(_ team: Team, minHeight: CGFloat) -> some View {
        let isFavorite = team.id == favoriteId
        let isFollowed = followed.contains(team.id)
        return Button {
            if isFavorite {
                showsNotifications = true
            } else {
                store.toggle(team.id, favorite: favoriteId)
            }
        } label: {
            OnboardingTeamCard(
                team: team, title: team.name, minHeight: minHeight, isSelected: isFollowed,
                selectedSymbol: isFavorite
                    ? (notifications.activeTier == .off
                        ? "bell.slash.circle.fill" : "bell.circle.fill")
                    : "checkmark.circle.fill"
            )
            .opacity(isFollowed || showsAll ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isFollowed)
        .accessibilityLabel("\(team.city) \(team.name)")
        .accessibilityValue(
            isFavorite
                ? "Your team, notifications: \(notifications.activeTier.title)"
                : isFollowed ? "Following" : "Not following"
        )
        .accessibilityHint(isFavorite ? "Opens notification choices" : "")
        .accessibilityAddTraits(isFollowed ? .isSelected : [])
        .accessibilityIdentifier("followed-team-\(team.id)")
    }
}

extension NotificationSettingsStore {
    /// What is delivered now: nothing until the system permission is given.
    var activeTier: NotificationTier { authorization == .authorized ? tier : .off }
}

/// How much to hear about the favorite team, in its colors.
struct TeamNotificationsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.depthChrome) private var chrome
    let store: NotificationSettingsStore
    let team: Team

    var body: some View {
        let look = TeamLook(colors: team.colors.jersey, teamId: team.id)
        DepthSheet(sizing: .height(390), closePlacement: .overlay) {
            ScrollView {
                VStack(spacing: 0) {
                    Text(team.name)
                        .font(.title.weight(.heavy).width(.condensed))
                        .foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)
                        .padding(DesignTokens.Spacing.md)
                        .frame(maxWidth: .infinity, minHeight: 104, alignment: .bottomLeading)
                        .background { TeamArtView.card(look) }
                        .overlay(alignment: .bottom) {
                            Color(hex: look.bright).frame(height: 4)
                        }
                    choices
                        .settingsColumn()
                        .padding(.vertical, DesignTokens.Spacing.sm)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @ViewBuilder private var choices: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            if store.authorization == .denied {
                NotificationNotice(
                    title: "Notifications are off for \(AppBuildInfo.displayName)",
                    detail: "Allow them in iOS Settings, then choose what to hear about here.",
                    action: "Open iOS Settings",
                    identifier: "settings-notifications-system-settings"
                ) {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            } else {
                ForEach([NotificationTier.everything, .bigMoments, .off], id: \.self) { tier in
                    SettingsOptionRow(
                        title: tier.title,
                        detail: tier == .off
                            ? "Stays in your feed. No notifications." : tier.summary,
                        isSelected: store.activeTier == tier
                    ) {
                        Task { await store.setTier(tier, candidateTeamId: team.id) }
                    }
                    .accessibilityIdentifier("settings-notifications-tier-\(tier.rawValue)")
                }
            }
            Text("Your favorite team is always followed.")
                .font(.footnote).foregroundStyle(chrome.mutedText)
        }
    }
}
