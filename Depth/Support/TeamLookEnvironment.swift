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
