import SwiftUI

/// The team's colors as the 3pt vertical rail that labels a kit with its team — the same
/// gradient the archive's team cards and the depth chart's team accent use.
struct UniformTeamRail: View {
    let colors: TeamColors
    var height: CGFloat = 13

    var body: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(hex: colors.primary), Color(hex: colors.secondary)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 3, height: height)
            .accessibilityHidden(true)
    }
}
