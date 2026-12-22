import SwiftUI

/// The archive's full-width action: the flat team button in the uniform look, an accent
/// capsule otherwise.
struct UniformActionButton: View {
    @Environment(\.teamLook) private var look
    let title: String
    let action: () -> Void

    var body: some View {
        if look != nil {
            Button(title, action: action).depthProminentButton()
        } else {
            Button(action: action) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.Colors.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(DesignTokens.Colors.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
