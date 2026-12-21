import SwiftUI

/// A team's uniform stripe drawn as a horizontal strip: the stripe's segments stack top to
/// bottom across `thickness`, each scaled by its catalog units, and span the full width.
/// Gaps show whatever is behind. Draws nothing for a team with no stripe.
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

#Preview("Stripes") {
    ScrollView {
        VStack(spacing: 12) {
            ForEach(UniformStripes.byTeam.keys.sorted(), id: \.self) { team in
                HStack {
                    Text(team).font(.caption).foregroundStyle(.white).frame(width: 80)
                    UniformStripeView(stripe: UniformStripes.byTeam[team], thickness: 24)
                }
            }
        }
        .padding()
    }
    .background(Color(hex: "#101820"))
}
