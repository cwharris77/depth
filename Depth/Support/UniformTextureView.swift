import SwiftUI

/// The header ground of the uniform look: the team's surface color with its uniform stripe
/// laid across it on the diagonal, dimmed by a scrim so text on top stays readable. A team
/// with no stripe gets plain color.
struct UniformTextureView: View {
    let look: TeamLook

    /// Points per catalog unit.
    private let unitScale: CGFloat = 0.3
    private let angle = Angle.degrees(-32)

    var body: some View {
        ZStack {
            Color(hex: look.surface)
            if let stripe = look.stripe, stripe.totalUnits > 0 {
                Canvas { context, size in
                    let thickness = CGFloat(stripe.totalUnits) * unitScale
                    // A repeat leaves a gap as wide as the stripe so single bands still read
                    // as stripes.
                    let period = thickness * 2
                    let reach = hypot(size.width, size.height)
                    context.translateBy(x: size.width / 2, y: size.height / 2)
                    context.rotate(by: angle)
                    var offset = -reach
                    while offset < reach {
                        var y = offset
                        for segment in stripe.segments {
                            let height = CGFloat(segment.units) * unitScale
                            if let hex = segment.hex {
                                context.fill(
                                    Path(CGRect(x: -reach, y: y, width: reach * 2, height: height)),
                                    with: .color(Color(hex: hex)))
                            }
                            y += height
                        }
                        offset += period
                    }
                }
                Color(hex: look.surface).opacity(TeamLook.textureScrim)
            }
        }
        .accessibilityHidden(true)
    }
}
