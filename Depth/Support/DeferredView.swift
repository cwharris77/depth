import SwiftUI

/// Evaluates its content in its own body rather than inside the caller's.
///
/// Each modifier in an unoptimized build copies the whole value it wraps onto the stack, so a
/// long chain over a large view can use up most of the 1 MB an iPhone gives the main thread.
/// This view is the size of one closure, which keeps the chain above it small and lets the
/// caller's stack frame go before the content's begins.
struct DeferredView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}
