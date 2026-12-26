import SwiftUI

extension View {
    /// A root tab's title. Hidden, it still names the page to VoiceOver and to the back button
    /// of a page pushed over it; the tab bar names it for everyone else.
    func rootTitle(_ title: String, isHidden: Bool) -> some View {
        navigationTitle(title).toolbar {
            if isHidden {
                ToolbarItem(placement: .principal) {
                    Color.clear
                        .frame(width: 1, height: 1)
                        .accessibilityElement()
                        .accessibilityLabel(title)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
    }
}
