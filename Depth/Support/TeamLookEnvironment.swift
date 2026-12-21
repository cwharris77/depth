import SwiftUI

private struct TeamLookKey: EnvironmentKey {
    static let defaultValue: TeamLook? = nil
}

extension EnvironmentValues {
    /// The uniform look for the current team; nil with `uniformLook` off.
    var teamLook: TeamLook? {
        get { self[TeamLookKey.self] }
        set { self[TeamLookKey.self] = newValue }
    }
}

private struct ProminentButtonModifier: ViewModifier {
    @Environment(\.teamLook) private var look

    func body(content: Content) -> some View {
        if let look {
            content.buttonStyle(
                .depth(.team(fill: Color(hex: look.bright), label: Color(hex: look.onBright))))
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}

extension View {
    /// `.borderedProminent`, or the uniform look's flat team-colored button when it is on.
    func depthProminentButton() -> some View {
        modifier(ProminentButtonModifier())
    }
}

private struct OpenTeamPageKey: EnvironmentKey {
    static let defaultValue: @MainActor (String, Int) -> Void = { _, _ in }
}

extension EnvironmentValues {
    /// Opens a team's depth chart page on a past season. RootTabView supplies it, because it
    /// owns the tab selection; screens pushed on any tab call it without knowing which.
    var openTeamPage: @MainActor (String, Int) -> Void {
        get { self[OpenTeamPageKey.self] }
        set { self[OpenTeamPageKey.self] = newValue }
    }
}
