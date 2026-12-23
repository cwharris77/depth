import SwiftUI

/// The uniform look's page ground. The top carries the team's color, lit from the leading
/// corner, with the team's uniform stripe woven in tone on tone; it fades into the plain page
/// color below. A team with no stripe gets the color alone.
struct UniformTextureView: View {
    let look: TeamLook

    /// How far down the textured band reaches, fade included.
    var bandHeight: CGFloat = 400

    var body: some View {
        Color(hex: look.page)
            .overlay(alignment: .top) {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: look.highlight), location: 0),
                        .init(color: Color(hex: look.surface), location: 0.46),
                        .init(color: Color(hex: look.page), location: 1),
                    ],
                    startPoint: UnitPoint(x: -0.1, y: 0.18), endPoint: UnitPoint(x: 1.1, y: 0.82)
                )
                .overlay { UniformThreads(look: look) }
                .frame(height: bandHeight)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.5), .init(color: .clear, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

}

/// The team's uniform stripe woven tone on tone over whatever is behind. Empty for a team with
/// no stripe.
struct UniformThreads: View {
    let look: TeamLook

    /// Points per catalog unit.
    private let unitScale: CGFloat = 0.3
    private let angle = Angle.degrees(-32)

    private var light: GraphicsContext.Shading { .color(.white.opacity(TeamLook.textureLight)) }
    private var dark: GraphicsContext.Shading { .color(.black.opacity(TeamLook.textureDark)) }

    var body: some View {
        if let stripe = look.stripe, stripe.totalUnits > 0 {
            Canvas { context, size in
                if stripe.isFeathered {
                    drawFeathers(in: context, size: size)
                } else {
                    drawBands(of: stripe, in: context, size: size)
                }
            }
        }
    }

    /// The stripe's own bands and gaps on the diagonal. A band lighter than the ground is a
    /// light thread and a darker one a dark thread, so the order and widths stay the team's.
    private func drawBands(of stripe: UniformStripe, in base: GraphicsContext, size: CGSize) {
        var context = base
        let thickness = CGFloat(stripe.totalUnits) * unitScale
        // A repeat leaves a gap as wide as the stripe so single bands still read as stripes.
        let period = thickness * 2
        let reach = hypot(size.width, size.height)
        let ground = relativeLuminance(look.surface)
        context.translateBy(x: size.width / 2, y: size.height / 2)
        context.rotate(by: angle)
        for start in stride(from: -reach, to: reach, by: period) {
            var y = start
            for segment in stripe.segments {
                let height = CGFloat(segment.units) * unitScale
                if let hex = segment.hex {
                    let band = CGRect(x: -reach, y: y, width: reach * 2, height: height)
                    context.fill(
                        Path(band), with: relativeLuminance(hex) > ground ? light : dark)
                }
                y += height
            }
        }
    }

    /// The feather from the home pants, repeated in offset rows. Each is stitched: a dark line
    /// one point under a light one.
    private func drawFeathers(in context: GraphicsContext, size: CGSize) {
        let tile = CGSize(width: 24, height: 28)
        var feathers = Path()
        for row in -1...Int(size.height / (tile.height / 2)) {
            let inset = row.isMultiple(of: 2) ? 0 : tile.width / 2
            for column in -1...Int(size.width / tile.width) {
                feathers.addPath(
                    Self.feather,
                    transform: CGAffineTransform(
                        translationX: CGFloat(column) * tile.width + inset,
                        y: CGFloat(row) * tile.height / 2))
            }
        }
        let line = StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
        context.stroke(feathers.offsetBy(dx: 0, dy: 1), with: dark, style: line)
        context.stroke(feathers, with: light, style: line)
    }

    /// One feather in a 24 by 21 box: the two vanes, the quill and two pairs of barbs.
    private static let feather = Path { path in
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(to: CGPoint(x: 12, y: 21), control: CGPoint(x: 1, y: 15))
        path.addQuadCurve(to: CGPoint(x: 24, y: 0), control: CGPoint(x: 23, y: 15))
        path.move(to: CGPoint(x: 12, y: 3))
        path.addLine(to: CGPoint(x: 12, y: 20))
        for (tip, dx, rise) in [(9.0, 6.0, 5.0), (15.0, 7.0, 6.0)] {
            path.move(to: CGPoint(x: 12 - dx, y: tip - rise))
            path.addLine(to: CGPoint(x: 12, y: tip))
            path.addLine(to: CGPoint(x: 12 + dx, y: tip - rise))
        }
    }
}
