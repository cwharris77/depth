import SwiftUI

// The main action raises the system permission dialog. Declining here leaves it unspent.
struct NotificationStepView: View {
    @Environment(\.teamLook) private var currentLook
    let controller: OnboardingController
    let repository: any DepthRepository
    let favoriteTeamId: String?
    let store: NotificationSettingsStore

    @State private var team: Team?
    @State private var isAsking = false

    private var look: TeamLook? {
        guard let team else { return currentLook }
        return TeamLook.ifEnabled(colors: team.colors.jersey, teamId: team.id)
    }

    private var chrome: DepthChrome { DepthChrome(look: look) }

    var body: some View {
        ScrollView {
            VStack(spacing: DesignTokens.Spacing.lg) {
                if DepthEnvironment.featureFlags.isEnabled(.uniformLook) {
                    NotificationStack(team: team)
                } else {
                    NotificationExample(team: team)
                }

                VStack(spacing: DesignTokens.Spacing.sm) {
                    Text(team.map { "Turn on \($0.name) notifications" } ?? "Turn on notifications")
                        .font(.title.bold())
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(
                        controller.isReturningNotificationStep
                            ? "Alerts are off. Turn them on for big moments from your teams."
                            : "A new starter. A trade. A record chase. A historic game. Nothing else."
                    )
                    .font(.body)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                }
                .padding(.horizontal, DesignTokens.Spacing.lg)
            }
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) { actions }
        .background {
            if DepthEnvironment.featureFlags.isEnabled(.uniformLook), let look {
                UniformTextureView(look: look, bandHeight: 520, art: .header).ignoresSafeArea()
            } else {
                chrome.ground.ignoresSafeArea()
            }
        }
        .tint(chrome.mark)
        .environment(\.teamLook, look)
        .task {
            guard let favoriteTeamId, let teams = try? await repository.teams() else { return }
            team = teams.first { $0.id == favoriteTeamId }
        }
    }

    private var actions: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            Button {
                guard !isAsking else { return }
                isAsking = true
                Task {
                    if let favoriteTeamId {
                        await store.enable(teamId: favoriteTeamId)
                    } else {
                        await store.followedTeamsChanged(asking: true)
                    }
                    controller.continueFromNotifications()
                }
            } label: {
                Text("Enable Notifications")
                    .frame(maxWidth: .infinity)
            }
            .depthProminentButton()
            .controlSize(.large)
            .foregroundStyle(DesignTokens.Colors.onAccent)
            .disabled(isAsking)
            .accessibilityIdentifier("onboarding-notifications-enable")

            Button {
                controller.continueFromNotifications()
            } label: {
                Text("Not Now")
                    .foregroundStyle(chrome.mutedText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isAsking)
            .accessibilityIdentifier("onboarding-notifications-not-now")
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.top, DesignTokens.Spacing.sm)
        .padding(.bottom, DesignTokens.Spacing.lg)
        .background(chrome.ground)
    }
}

/// What is being offered, drawn rather than described: a strip of the field with one
/// player marked as changed, and the notification that would announce it.
private struct NotificationExample: View {
    @Environment(\.depthChrome) private var chrome
    let team: Team?

    private static let height: CGFloat = 340
    private static let dotSize: CGFloat = 30

    private var teamColor: Color {
        team.map { Color(hex: $0.colors.primary) } ?? DesignTokens.Colors.navy
    }

    private var headline: String {
        "\(team?.name ?? "Your team"): a new starter at left tackle"
    }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceField1, DesignTokens.Colors.surfaceField2,
                    DesignTokens.Colors.surfaceField1,
                ],
                startPoint: .top, endPoint: .bottom)

            VStack(spacing: 0) {
                Spacer()
                Rectangle().fill(DesignTokens.Colors.fieldLineOfScrimmage).frame(height: 2)
                HStack(spacing: DesignTokens.Spacing.md) {
                    ForEach(0..<5, id: \.self) { index in dot(isMarked: index == 0) }
                }
                .padding(.top, DesignTokens.Spacing.md)
                dot(isMarked: false)
                    .padding(.top, DesignTokens.Spacing.lg)
                    .padding(.bottom, DesignTokens.Spacing.xl)
            }

            // Fades the strip into the page so it reads as a view of the field, not a
            // boxed picture.
            LinearGradient(
                colors: [chrome.ground.opacity(0), chrome.ground],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 64)
            .frame(maxHeight: .infinity, alignment: .bottom)

            banner
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.top, 84)
        }
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example notification: \(headline)")
        .accessibilityIdentifier("onboarding-notifications-example")
    }

    private func dot(isMarked: Bool) -> some View {
        Circle()
            .fill(teamColor)
            .frame(width: Self.dotSize, height: Self.dotSize)
            .overlay {
                Circle().strokeBorder(DesignTokens.Colors.fieldChalk, lineWidth: 1)
            }
            .overlay {
                if isMarked {
                    Circle()
                        .strokeBorder(DesignTokens.Colors.textPrimary, lineWidth: 2)
                        .padding(-5)
                }
            }
            .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
    }

    private var banner: some View {
        NotificationBanner(title: AppBuildInfo.displayName, message: headline)
    }
}

/// The uniform look's example: one banner for each kind of notification on offer.
private struct NotificationStack: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let team: Team?

    private var examples: [(title: String, message: String)] {
        let name = team?.name ?? "Your team"
        return [
            ("New starter", "\(name): a new starter at left tackle"),
            ("Trade", "\(name): a trade changes the depth chart"),
            ("Record chase", "A team record is within reach on Sunday"),
            ("Historic game", "That one was for the record books"),
        ]
    }

    var body: some View {
        // One banner is enough where four would push the words off the screen.
        let shown = dynamicTypeSize.isAccessibilitySize ? Array(examples.prefix(1)) : examples
        VStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            ForEach(Array(shown.enumerated()), id: \.offset) { index, example in
                NotificationBanner(title: example.title, message: example.message)
                    .padding(.leading, CGFloat(index) * DesignTokens.Spacing.xs)
                    .padding(.trailing, CGFloat(shown.count - 1 - index) * DesignTokens.Spacing.xs)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.screenMargin)
        .padding(.top, DesignTokens.Spacing.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Example notifications: \(examples.map { "\($0.title). \($0.message)" }.joined(separator: ". "))"
        )
        .accessibilityIdentifier("onboarding-notifications-example")
    }
}

/// A notification as the system draws one.
private struct NotificationBanner: View {
    @Environment(\.depthChrome) private var chrome
    let title: String
    let message: String

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.sm + DesignTokens.Spacing.xs) {
            DepthBrandMark(size: 24)
                .frame(width: 40, height: 40)
                .background(
                    DesignTokens.Colors.bg,
                    in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.Colors.textPrimary)
                    Spacer(minLength: DesignTokens.Spacing.sm)
                    Text("now")
                        .font(.footnote)
                        .foregroundStyle(chrome.mutedText)
                }
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(DesignTokens.Spacing.sm + DesignTokens.Spacing.xs)
        .background(
            chrome.look == nil ? DesignTokens.Colors.navy : chrome.card,
            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
        )
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .strokeBorder(DesignTokens.Colors.borderStrong, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.45), radius: 16, y: 12)
    }
}
