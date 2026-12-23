import SwiftUI

/// A stripe in a team's uniform colors drawn as a horizontal strip: the stripe's segments stack top to
/// bottom across `thickness`, each scaled by its catalog units, and span the full width.
/// Gaps show whatever is behind.
struct UniformStripeView: View {
    let stripe: UniformStripe?
    var thickness: CGFloat = 12

    var body: some View {
        if let stripe, stripe.totalUnits > 0 {
            let scale = thickness / CGFloat(stripe.totalUnits)
            VStack(spacing: 0) {
                ForEach(Array(stripe.segments.enumerated()), id: \.offset) { _, segment in
                    Rectangle()
                        .fill(segment.hex.map(Color.init(hex:)) ?? .clear)
                        .frame(height: CGFloat(segment.units) * scale)
                }
            }
            .frame(height: thickness)
            .accessibilityHidden(true)
        }
    }
}
