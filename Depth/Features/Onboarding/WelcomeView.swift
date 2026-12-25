import SwiftUI

// First-run tutorial, screen one of two: a single full-screen welcome shown
// before any coachmark, with an explicit Skip action.
// Presented as a `.fullScreenCover` from ContentView so it reads as the app's own
// opening screen rather than a sheet stacked over content the user hasn't seen yet.
// Both actions end here: the main one hands off to OnboardingController, which goes on
// to the setup steps or straight to the coachmark tour; "Skip" ends the whole flow
// immediately. The tour is optional and this screen is not a gate.
struct WelcomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.depthChrome) private var chrome
    let controller: OnboardingController
    let repository: any DepthRepository

    @State private var teams: [Team] = []

    private var isNewLook: Bool { DepthEnvironment.featureFlags.isEnabled(.uniformLook) }

    @ViewBuilder
    var body: some View {
        if isNewLook {
            uniformWelcome
        } else if dynamicTypeSize.isAccessibilitySize {
            ScrollView { welcomeContent }
                .depthGround(textured: true)
        } else {
            welcomeContent
        }
    }

    private var welcomeContent: some View {
        VStack(spacing: DesignTokens.Spacing.xl) {
            Spacer()

            DepthBrandMark(size: 72)

            VStack(spacing: DesignTokens.Spacing.sm) {
                Text("Welcome to \(AppBuildInfo.displayName)")
                    .font(.largeTitle.bold())
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                Text(
                    "Every NFL team's depth chart, on a real field. Tap a player for their bio and stats, or compare two teams side by side."
                )
                .font(.body)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DesignTokens.Spacing.lg)
            }

            Spacer()

            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .depthGround(textured: true)
        .accessibilityIdentifier("onboarding-welcome")
    }

    private var actions: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            Button {
                controller.continueFromWelcome()
            } label: {
                Text(controller.offersSetup ? "Get Started" : "Take the Tour")
                    .frame(maxWidth: .infinity)
            }
            .depthProminentButton()
            .controlSize(.large)
            .tint(DesignTokens.Colors.accent)
            .foregroundStyle(DesignTokens.Colors.onAccent)
            .accessibilityIdentifier("onboarding-welcome-tour")

            Button {
                controller.skipWelcome()
            } label: {
                Text("Skip")
                    .foregroundStyle(chrome.mutedText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("onboarding-welcome-skip")
        }
        .padding(.horizontal, DesignTokens.Spacing.lg)
        .padding(.bottom, DesignTokens.Spacing.lg)
    }

    /// The team wall runs behind the headline. At accessibility sizes the words take the whole
    /// screen and scroll, with the buttons held at the bottom.
    private var uniformWelcome: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView { headline.padding(.top, DesignTokens.Spacing.xl) }
            } else {
                VStack(spacing: 0) {
                    OnboardingTeamWall(teams: teams)
                        .ignoresSafeArea(edges: .top)
                    headline
                }
            }
        }
        .safeAreaInset(edge: .bottom) { actions.padding(.top, DesignTokens.Spacing.md) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DepthChrome(look: .neutral).ground.ignoresSafeArea())
        // No team is chosen yet, so this screen wears none.
        .environment(\.teamLook, .neutral)
        .accessibilityIdentifier("onboarding-welcome")
        .task { teams = (try? await repository.teams()) ?? [] }
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack(spacing: DesignTokens.Spacing.sm) {
                DepthBrandMark(size: 24)
                Text(AppBuildInfo.displayName)
                    .font(.title3.bold())
                    .foregroundStyle(DesignTokens.Colors.textPrimary)
            }
            .accessibilityElement(children: .combine)
            Text("Every depth chart, on a real field")
                .font(.largeTitle.bold())
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("All 32 teams. Tap a player for bio and stats, or compare two teams side by side.")
                .font(.body)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DesignTokens.Spacing.lg)
    }
}
