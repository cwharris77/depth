import SwiftUI

/// Counts a screen for as long as it is showing.
private struct TracksScreen: ViewModifier {
    let event: AppEvent
    /// True while the app, not the reader, put the screen up.
    let isSuppressed: Bool
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            .onChange(of: isVisible && !isSuppressed) { _, counts in
                if counts {
                    DepthEnvironment.appEvents.screenAppeared(event)
                } else {
                    DepthEnvironment.appEvents.screenDisappeared(event)
                }
            }
    }
}

extension View {
    func tracksScreen(_ event: AppEvent, isSuppressed: Bool = false) -> some View {
        modifier(TracksScreen(event: event, isSuppressed: isSuppressed))
    }
}
