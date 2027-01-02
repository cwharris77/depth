import SwiftUI

/// Settings, in the favorite team's colors: the team, the account, the teams followed, the field,
/// then help and legal. Everything it opens for longer than a choice is pushed inside the sheet.
struct TeamSettingsView: View {
    enum Page: Hashable { case teams, signIn, code, account }

    @Environment(\.dismiss) private var dismiss
    let sessionStore: AuthSessionStore
    let authService: any DepthAuthServicing
    let events: any AppEventsRecording
    let clearPrivateData: @Sendable () async -> Void
    let onboarding: OnboardingController
    let settingsStore: UserSettingsStore

    @State private var signIn: AuthFlowViewModel
    @State private var path: [Page] = []
    @State private var teams: [Team] = []
    @State private var hasReadTeams = false
    @State private var cover: Cover?
    #if INTERNAL_BUILD
        @State private var confirmsReset = false
    #endif
    @State private var topInset: CGFloat = 0

    private enum Cover: Identifiable {
        case favorite, feedback, report, deletion
        #if INTERNAL_BUILD
            case flags
        #endif
        var id: Self { self }
    }

    init(
        sessionStore: AuthSessionStore, authService: any DepthAuthServicing,
        events: any AppEventsRecording, clearPrivateData: @escaping @Sendable () async -> Void,
        onboarding: OnboardingController, settingsStore: UserSettingsStore
    ) {
        self.sessionStore = sessionStore
        self.authService = authService
        self.events = events
        self.clearPrivateData = clearPrivateData
        self.onboarding = onboarding
        self.settingsStore = settingsStore
        _signIn = State(
            initialValue: AuthFlowViewModel(
                service: authService, sessionStore: sessionStore, events: events))
    }

    private var favorite: Team? { teams.first { $0.id == settingsStore.favoriteTeamId } }
    private var look: TeamLook {
        favorite.map { TeamLook(colors: $0.colors.jersey, teamId: $0.id) } ?? .neutral
    }
    private var chrome: DepthChrome { DepthChrome(look: look) }

    var body: some View {
        DepthSheet(showClose: false, background: chrome.ground) {
            NavigationStack(path: $path) {
                root
                    .navigationTitle("Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarBackground(.hidden, for: .navigationBar)
                    .toolbar {
                        // The team's name is this page's title.
                        ToolbarItem(placement: .principal) { Color.clear.frame(width: 1) }
                        ToolbarItem(placement: .topBarTrailing) {
                            CloseButton(
                                action: { dismiss() }, identifier: "account-close-button")
                        }
                    }
                    .navigationDestination(for: Page.self) { page in
                        destination(page)
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbarBackground(.hidden, for: .navigationBar)
                    }
            }
        }
        .sheet(item: $cover, content: covered)
        .environment(\.teamLook, look)
        .tint(chrome.mark)
        .onChange(of: signIn.step) { _, step in
            guard path.last == .signIn else { return }
            if step == .code { path.append(.code) }
            // The reader went back while the code was still being checked.
            if step == .success { path = [] }
        }
        .onChange(of: path) { _, path in
            // Going back from the code is how a wrong address is fixed.
            if path.last == .signIn, signIn.step == .code { signIn.editEmail() }
        }
        .onChange(of: sessionStore.user == nil) { _, isSignedOut in
            if !isSignedOut {
                // The account can have a favorite of its own.
                Task { await settingsStore.load() }
            } else if path.last == .account {
                path = []
            }
        }
        .task {
            await settingsStore.load()
            // The permission may have changed in iOS Settings since the last foreground.
            await DepthEnvironment.notificationSettings.refresh()
        }
        .task {
            if let read = try? await DepthEnvironment.repository.teams(), !read.isEmpty {
                teams = read
                DepthEnvironment.followedTeams.keep(
                    only: read, favorite: settingsStore.favoriteTeamId)
            }
            hasReadTeams = true
        }
    }

    @ViewBuilder private func destination(_ page: Page) -> some View {
        switch page {
        case .teams:
            FollowedTeamsView(
                store: DepthEnvironment.followedTeams,
                notifications: DepthEnvironment.notificationSettings,
                favoriteId: settingsStore.favoriteTeamId, teams: teams)
        case .signIn: SignInPage(viewModel: signIn, team: favorite, teams: teams)
        case .code: SignInCodePage(viewModel: signIn) { path = [] }
        case .account:
            AccountPage(
                sessionStore: sessionStore, team: favorite, teams: teams,
                clearPrivateData: clearPrivateData
            ) { cover = .deletion }
        }
    }

    @ViewBuilder private func covered(_ cover: Cover) -> some View {
        switch cover {
        case .favorite:
            TeamListPickerSheet(
                repository: DepthEnvironment.repository, events: events, title: "Your team",
                selectedTeamId: settingsStore.favoriteTeamId ?? "",
                leadingOption: .noFavorite(in: settingsStore)
            ) { settingsStore.selectTeam($0) }
        case .feedback: FeedbackForm(title: "Send Feedback", isReport: false)
        case .report: FeedbackForm(title: "Report a Data Issue", isReport: true)
        case .deletion:
            if let email = sessionStore.user?.email {
                AccountDeletionSheet(
                    viewModel: AccountDeletionViewModel(
                        email: email, service: authService, sessionStore: sessionStore,
                        clearPrivateData: clearPrivateData))
            }
        #if INTERNAL_BUILD
            case .flags: FeatureFlagsSheet(store: DepthEnvironment.featureFlags)
        #endif
        }
    }

    // MARK: - Page

    private var root: some View {
        ScrollView {
            VStack(spacing: 0) {
                TeamSettingsHeader(
                    team: favorite, look: look, teams: teams, topInset: topInset,
                    isWaiting: !hasReadTeams && favorite == nil
                        && settingsStore.favoriteTeamId != nil
                ) { cover = .favorite }
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xl) {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                        account
                        if let error = settingsStore.updateError {
                            Text(error).font(.footnote).foregroundStyle(chrome.mutedText)
                                .accessibilityIdentifier("settings-favorite-update-error")
                        }
                    }
                    FollowedTeamsStrip(
                        store: DepthEnvironment.followedTeams,
                        favoriteId: settingsStore.favoriteTeamId, teams: teams
                    ) { path.append(.teams) }
                    FieldSettingsSection(
                        team: favorite, look: look,
                        opensOnFavorite: Binding(
                            get: { settingsStore.startOnFavorite },
                            set: { settingsStore.setStartOnFavorite($0) }))
                    help
                    UsageAnalyticsToggle()
                    legal
                }
                .settingsColumn()
                .padding(.vertical, DesignTokens.Spacing.md)
            }
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .onGeometryChange(for: CGFloat.self) {
            $0.safeAreaInsets.top
        } action: {
            topInset = $0
        }
        .background(chrome.ground.ignoresSafeArea())
    }

    @ViewBuilder private var account: some View {
        if let user = sessionStore.user {
            Button {
                path.append(.account)
            } label: {
                HStack(spacing: DesignTokens.Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: user.email).font(.body.weight(.semibold))
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                        Text(
                            DepthEnvironment.overrideSync.isSyncEnabled
                                ? "Team and lineups synced" : "Team synced"
                        )
                        .font(.subheadline).foregroundStyle(chrome.mutedText)
                    }
                    Spacer(minLength: 0)
                    chevron
                }
                .frame(minHeight: 60)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings-account")
        } else {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Got another device?").font(.headline)
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Text("An account syncs your favorite team and the lineups you edit.")
                        .font(.subheadline).foregroundStyle(chrome.mutedText)
                }
                Button("Sign in or create account") {
                    signIn.startOverIfFinished()
                    path.append(.signIn)
                }
                .depthProminentButton()
                .accessibilityIdentifier("settings-sign-in")
            }
            .padding(DesignTokens.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(chrome.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.md))
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
            .foregroundStyle(chrome.mutedText).accessibilityHidden(true)
    }

    #if INTERNAL_BUILD
        /// Signs out even with no known user, since an expired session can still be stored. The
        /// session is removed before the server is told, so a failed request doesn't keep it.
        private func resetFirstRun() async {
            try? await sessionStore.signOut()
            await clearPrivateData()
            FirstRunReset.schedule()
            exit(0)
        }
    #endif

    private var help: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                cover = .feedback
            } label: {
                SettingsValueRow(title: "Send feedback", symbol: "chevron.right")
            }
            .accessibilityIdentifier("settings-send-feedback")
            Button {
                cover = .report
            } label: {
                SettingsValueRow(title: "Report a data issue", symbol: "chevron.right")
            }
            .accessibilityIdentifier("settings-report-issue")
            // The tour points at the page under this sheet.
            Button {
                dismiss()
                onboarding.replay()
            } label: {
                SettingsValueRow(title: "Take the tour", symbol: "chevron.right")
            }
            .accessibilityIdentifier("settings-take-the-tour")
            #if INTERNAL_BUILD
                Toggle(
                    "Bypass forced-update gate",
                    isOn: Bindable(DepthEnvironment.developerSettings).bypassUpdateGate
                )
                .tint(chrome.switchOn)
                .frame(minHeight: SettingsMetrics.linkRowHeight)
                .accessibilityIdentifier("settings-bypass-update-gate")
                Button {
                    cover = .flags
                } label: {
                    SettingsValueRow(title: "Feature Flags", symbol: "chevron.right")
                }
                .accessibilityIdentifier("settings-feature-flags")
                Button {
                    confirmsReset = true
                } label: {
                    SettingsValueRow(title: "Reset and replay setup", symbol: "chevron.right")
                }
                .accessibilityIdentifier("settings-reset-first-run")
                .confirmationDialog(
                    "Reset and replay setup?", isPresented: $confirmsReset,
                    titleVisibility: .visible
                ) {
                    Button("Reset and close app", role: .destructive) {
                        Task { await resetFirstRun() }
                    }
                } message: {
                    Text(
                        "Signs you out, clears this device's settings and closes the app. Open it again to start setup."
                    )
                }
            #endif
        }
        .buttonStyle(.plain)
    }

    private var legal: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DesignTokens.Spacing.lg) { legalLinks }
                VStack(alignment: .leading, spacing: 0) { legalLinks }
            }
            Text(AppBuildInfo.nonAffiliationDisclaimer)
                .foregroundStyle(chrome.mutedText)
                .accessibilityIdentifier("settings-about-disclaimer")
        }
        .font(.footnote)
    }

    @ViewBuilder private var legalLinks: some View {
        if let url = AppBuildInfo.privacyPolicyURL {
            Link(destination: url) { legalLabel("Privacy") }
                .accessibilityIdentifier("settings-about-privacy")
        }
        if let url = AppBuildInfo.termsOfServiceURL {
            Link(destination: url) { legalLabel("Terms") }
                .accessibilityIdentifier("settings-about-terms")
        }
        Text("Version \(AppBuildInfo.version)").foregroundStyle(chrome.mutedText)
            .fixedSize()
            .frame(minHeight: 44)
            .accessibilityIdentifier("settings-about-version")
    }

    private func legalLabel(_ title: String) -> some View {
        Text(title).fontWeight(.semibold).fixedSize()
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }
}

extension View {
    /// One readable column, centered where the page is wider than a phone.
    func settingsColumn() -> some View {
        padding(.horizontal, DesignTokens.Spacing.screenMargin)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}

/// The favorite team across the top of Settings, or the wall of teams while there is none.
private struct TeamSettingsHeader: View {
    let team: Team?
    let look: TeamLook
    let teams: [Team]
    let topInset: CGFloat
    /// There is a favorite, whose name and colors are still being read.
    let isWaiting: Bool
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let team { Text(team.city).font(.headline).foregroundStyle(.white) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DesignTokens.Spacing.md) {
                    title
                    Spacer(minLength: 0)
                    change
                }
                VStack(alignment: .leading, spacing: 0) {
                    title
                    change
                }
            }
        }
        .settingsColumn()
        .padding(.top, topInset + (team == nil && !isWaiting ? 96 : DesignTokens.Spacing.sm))
        .padding(.bottom, DesignTokens.Spacing.sm)
        .background {
            if team == nil, !isWaiting {
                OnboardingTeamWall(teams: teams)
                    // The cards carry names of their own, which the title sits on.
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.35),
                                .init(
                                    color: Color(hex: look.surface).opacity(0.94), location: 0.72),
                            ], startPoint: .top, endPoint: .bottom)
                    }
            } else {
                TeamArtView(
                    look: look, surface: .header,
                    ground: .lit(
                        highlight: look.highlight, surface: look.surface, page: look.surface))
            }
        }
        .clipped()
        .overlay(alignment: .bottom) { Color(hex: look.bright).frame(height: 4) }
    }

    private var title: some View {
        Text(team?.name ?? (isWaiting ? " " : "Pick your team"))
            .font(.largeTitle.weight(.heavy).width(.condensed))
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("settings-team-name")
    }

    private var change: some View {
        Button(action: onChange) {
            Text(team == nil ? "Choose" : "Change").font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize()
                .padding(.horizontal, DesignTokens.Spacing.md)
                .frame(minHeight: 32)
                .depthQuietCapsule()
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            team.map { "Change your team, \($0.city) \($0.name)" } ?? "Choose your team"
        )
        .accessibilityIdentifier("settings-favorite-team")
        .opacity(isWaiting ? 0 : 1)
        .disabled(isWaiting)
    }
}
