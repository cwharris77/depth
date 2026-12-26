import SwiftUI

/// A team's end zone over a page, beside it where the page is wider than it is tall.
struct EndZonePage<Content: View>: View {
    let team: Team?
    /// The wall shown while there is no team.
    let teams: [Team]
    @ViewBuilder let content: () -> Content

    @State private var size = CGSize.zero

    private var isWide: Bool { size.width >= 600 && size.width > size.height }

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 0) {
                    art.frame(width: size.width * 0.42).ignoresSafeArea(edges: .bottom)
                    ScrollView { column }
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        art
                        column
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        .scrollDismissesKeyboard(.interactively)
        .depthGround(textured: true)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md, content: content)
            .settingsColumn()
            .padding(.vertical, DesignTokens.Spacing.lg)
    }

    @ViewBuilder private var art: some View {
        if let team {
            EndZoneArtView(team: team, fillsHeight: isWide)
        } else {
            OnboardingTeamWall(teams: teams).frame(height: isWide ? nil : 180)
        }
    }
}

/// The team's end zone and the grass in front of it.
private struct EndZoneArtView: View {
    let team: Team
    /// Runs the field down the whole space instead of stopping five yards out.
    let fillsHeight: Bool

    /// An end zone is 160 by 30 feet, with fifteen more of field.
    private static let ratio: CGFloat = 160.0 / 45
    private static let goalLine: CGFloat = 4

    var body: some View {
        if fillsHeight { field } else { field.aspectRatio(Self.ratio, contentMode: .fit) }
    }

    private var field: some View {
        let look = TeamLook(colors: team.colors.jersey, teamId: team.id)
        return Canvas { context, size in
            let depth = size.width * 30 / 160
            let fiveYards = size.width * 15 / 160
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(DesignTokens.Colors.paintedField1))
            for (index, y) in stride(from: depth + fiveYards, to: size.height, by: fiveYards)
                .enumerated()
            {
                if index.isMultiple(of: 2) {
                    context.fill(
                        Path(CGRect(x: 0, y: y, width: size.width, height: fiveYards)),
                        with: .color(DesignTokens.Colors.paintedField2))
                }
                context.fill(
                    Path(CGRect(x: 0, y: y - 1, width: size.width, height: 2)),
                    with: .color(.white.opacity(0.6)))
            }
            EndZonePainter(look: look, teamName: team.name, teamId: team.id).draw(
                in: context, rect: CGRect(x: 0, y: 0, width: size.width, height: depth),
                goalLine: Self.goalLine, goalIsBelow: true)
            context.fill(
                Path(
                    CGRect(
                        x: 0, y: depth - Self.goalLine, width: size.width, height: Self.goalLine)),
                with: .color(.white.opacity(0.92)))
        }
        .overlay { FieldGrain.blades.resizable(resizingMode: .tile) }
        .accessibilityHidden(true)
    }
}

/// The one page for new and returning readers: an email, which a code is sent to.
struct SignInPage: View {
    @Environment(\.depthChrome) private var chrome
    @Bindable var viewModel: AuthFlowViewModel
    let team: Team?
    let teams: [Team]
    @FocusState private var isFocused: Bool

    var body: some View {
        EndZonePage(team: team, teams: teams) {
            Text("Take \(team.map { "the \($0.name)" } ?? "your team") with you")
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(
                "Sign in or create an account to keep your team and edited lineups on every device."
            )
            .foregroundStyle(chrome.mutedText)
            .accessibilityIdentifier("auth-signup-copy")
            TextField(
                "Email", text: $viewModel.email,
                prompt: Text("Email address").foregroundStyle(chrome.mutedText)
            )
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.send)
            .onSubmit { Task { await viewModel.sendCode() } }
            .focused($isFocused)
            .padding(DesignTokens.Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .fill(DesignTokens.Colors.surfaceRaised)
                    .strokeBorder(.white.opacity(0.2))
            )
            .accessibilityIdentifier("auth-email")
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            AuthErrorText(error: viewModel.error)
            // The cooldown belongs to the address, so it also holds back the next one typed.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let wait = viewModel.resendWait(at: context.date)
                Button(AuthSheet.sendCodeLabel(viewModel, wait: wait)) {
                    Task { await viewModel.sendCode() }
                }
                .depthProminentButton()
                .disabled(viewModel.isSubmitting || (wait != nil && !viewModel.hasPendingCode))
                .accessibilityIdentifier("auth-send-code")
            }
            AuthLegalDisclosure()
        }
        .navigationTitle("Sign in")
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1) } }
    }
}

/// The emailed code, a player on the line for each digit. It verifies itself once all six are in.
struct SignInCodePage: View {
    @Environment(\.depthChrome) private var chrome
    @Bindable var viewModel: AuthFlowViewModel
    let onDone: () -> Void
    /// Digits typed on an earlier visit, which don't send themselves again.
    @State private var openedWithCode = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                line
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                    Text("Line up your code")
                        .font(.largeTitle.weight(.heavy))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if viewModel.step == .success {
                        Text(verbatim: "Signed in as \(viewModel.normalizedEmail).")
                            .foregroundStyle(chrome.mutedText)
                    } else {
                        Text(
                            "We sent six digits to \(Text(verbatim: viewModel.normalizedEmail).foregroundStyle(DesignTokens.Colors.textPrimary)). Wrong address? Go back to change it."
                        )
                        .foregroundStyle(chrome.mutedText)
                    }
                    AuthErrorText(error: viewModel.error)
                    if viewModel.code.count == 6, viewModel.step == .code,
                        viewModel.error != nil || openedWithCode
                    {
                        Button("Try again") { Task { _ = await viewModel.verifyCode() } }
                            .depthProminentButton()
                            .disabled(viewModel.isSubmitting)
                            .accessibilityIdentifier("auth-verify-code")
                    }
                    if viewModel.step != .success { resend }
                }
                .settingsColumn()
                .padding(.vertical, DesignTokens.Spacing.lg)
            }
        }
        .depthGround(textured: true)
        .navigationTitle("Enter your code")
        .onAppear { openedWithCode = viewModel.code.count == 6 }
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1) } }
        .navigationBarBackButtonHidden(viewModel.step == .success)
        .task(id: viewModel.step) {
            guard viewModel.step == .success else { return }
            AccessibilityNotification.Announcement(outcome).post()
            guard (try? await Task.sleep(for: .seconds(1.6))) != nil else { return }
            onDone()
        }
    }

    private var outcome: String { viewModel.isNewAccount ? "Account created" : "Welcome back" }

    private var line: some View {
        VStack(spacing: DesignTokens.Spacing.md) {
            OtpCodeField(
                code: $viewModel.code,
                disabled: viewModel.isSubmitting || viewModel.step == .success,
                look: chrome.look
            ) { Task { _ = await viewModel.verifyCode() } }
            .frame(maxWidth: 400)
            Text(
                viewModel.step == .success
                    ? outcome : viewModel.isSubmitting ? "Checking…" : " "
            )
            .font(.headline).foregroundStyle(.white)
            .shadow(color: .black.opacity(0.9), radius: 1.5, y: 0.5)
            .accessibilityIdentifier("auth-outcome")
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.top, 64)
        .padding(.bottom, DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity)
        .background {
            Canvas { context, size in
                context.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .color(DesignTokens.Colors.paintedField1))
                context.fill(
                    Path(CGRect(x: 0, y: 0, width: size.width, height: 46)),
                    with: .color(DesignTokens.Colors.paintedField2))
                context.fill(
                    Path(CGRect(x: 0, y: 46, width: size.width, height: 4)),
                    with: .color(DesignTokens.Colors.fieldLineOfScrimmage))
            }
            .overlay { FieldGrain.blades.resizable(resizingMode: .tile) }
        }
    }

    private var resend: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let wait = viewModel.resendWait(at: context.date) {
                Text("Send a new code in \(wait)s").foregroundStyle(chrome.mutedText)
                    .frame(minHeight: 44)
            } else {
                Button {
                    Task { await viewModel.sendCode() }
                } label: {
                    Text("Send a new code").fontWeight(.semibold).foregroundStyle(chrome.mark)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isSubmitting)
                .accessibilityIdentifier("auth-resend-code")
            }
        }
        .font(.subheadline)
    }
}

private struct AuthErrorText: View {
    let error: DepthAuthError?

    var body: some View {
        if let error {
            Text(error.message).font(.subheadline).foregroundStyle(DesignTokens.Colors.danger)
                .accessibilityIdentifier("auth-error")
        }
    }
}

/// What the account keeps, and the ways out of it.
struct AccountPage: View {
    @Environment(\.depthChrome) private var chrome
    let sessionStore: AuthSessionStore
    let team: Team?
    let teams: [Team]
    let clearPrivateData: @Sendable () async -> Void
    let onDelete: () -> Void

    @State private var signOutError: DepthAuthError?

    var body: some View {
        EndZonePage(team: team, teams: teams) {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                Text("Your account").font(.largeTitle.weight(.heavy))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: sessionStore.user?.email ?? "").foregroundStyle(chrome.mutedText)
                    .accessibilityIdentifier("settings-signed-in-as")
            }
            Button {
                Task { await signOut() }
            } label: {
                Text("Sign out").font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .frame(minHeight: 36)
                    .background(DesignTokens.Colors.surfacePlaceholder, in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings-sign-out")
            if let signOutError {
                Text(signOutError.message).font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.danger)
                    .accessibilityIdentifier("settings-sign-out-error")
            }
            VStack(spacing: 0) {
                row("Favorite team", isSynced: true)
                row("Edited lineups", isSynced: DepthEnvironment.overrideSync.isSyncEnabled)
                row("Followed teams", isSynced: false)
            }
            Button(action: onDelete) {
                Text("Delete account").foregroundStyle(DesignTokens.Colors.danger)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, DesignTokens.Spacing.lg)
            .accessibilityIdentifier("settings-delete-account")
        }
        .navigationTitle("Your account")
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1) } }
    }

    private func row(_ title: String, isSynced: Bool) -> some View {
        LabeledContent(title) {
            Text(isSynced ? "Synced" : "This phone only").foregroundStyle(chrome.mutedText)
        }
        .foregroundStyle(DesignTokens.Colors.textPrimary)
        .frame(minHeight: SettingsMetrics.linkRowHeight)
        .overlay(alignment: .top) { DesignTokens.Colors.borderInput.frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private func signOut() async {
        signOutError = nil
        do {
            try await sessionStore.signOut()
            await clearPrivateData()
        } catch {
            signOutError = error as? DepthAuthError ?? .server
        }
    }
}
