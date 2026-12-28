import SwiftUI

/// A 1st-to-last league rank track: this season's rank as a filled dot, an earlier one as a
/// hollow dot.
struct RankTrack: View {
    @Environment(\.depthChrome) private var chrome
    let rank: Int
    var priorRank: Int? = nil
    var population: Int = 32
    let tint: Color
    var showsMidpoint = false
    /// Draws a line from the earlier dot to the current one.
    var connectsPrior = false

    private static let height: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(DesignTokens.Colors.surfacePlaceholder)
                    .frame(height: 2)
                if showsMidpoint {
                    Rectangle()
                        .fill(DesignTokens.Colors.borderInput)
                        .frame(width: 1, height: 9)
                        .offset(x: width / 2)
                }
                if let priorRank {
                    if connectsPrior {
                        let from = position(priorRank, width: width)
                        let to = position(rank, width: width)
                        Rectangle()
                            .fill(Color.white.opacity(0.25))
                            .frame(width: abs(to - from), height: 2)
                            .offset(x: min(from, to))
                    }
                    Circle()
                        .fill(DesignTokens.Colors.bg)
                        .overlay(Circle().strokeBorder(chrome.faintText, lineWidth: 1))
                        .frame(width: 8, height: 8)
                        .offset(x: position(priorRank, width: width) - 4)
                }
                Circle()
                    .fill(tint)
                    .frame(width: 10, height: 10)
                    .offset(x: position(rank, width: width) - 5)
            }
            .frame(height: Self.height)
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }

    /// The dot's center, inset by its radius so the first and last ranks stay on the track.
    private func position(_ rank: Int, width: CGFloat) -> CGFloat {
        let inset: CGFloat = 5
        guard population > 1 else { return inset }
        let fraction = CGFloat(min(max(rank, 1), population) - 1) / CGFloat(population - 1)
        return inset + fraction * (width - inset * 2)
    }
}
