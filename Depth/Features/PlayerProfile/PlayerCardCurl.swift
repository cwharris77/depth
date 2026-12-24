import SwiftUI

/// The geometry of a card's bottom trailing corner rolled up over the card. Past the crease the
/// card wraps a cylinder lying on it; after half a turn it runs flat back over the face, so its
/// underside shows. Distances are measured from the corner along the diagonal.
struct CornerCurl: Equatable {
    let size: CGSize
    /// From the corner to the crease.
    let reach: CGFloat
    /// Of the cylinder.
    let radius: CGFloat

    private static let half = CGFloat(0.5.squareRoot())
    /// The card's length around a quarter of the cylinder, where the face turns out of sight.
    private var quarter: CGFloat { radius * .pi / 2 }

    /// How far past the crease a length of card is seen from above. Negative once it has come
    /// back over the crease.
    func seen(_ length: CGFloat) -> CGFloat {
        length < .pi * radius ? radius * sin(length / radius) : .pi * radius - length
    }

    /// From the corner to the outer edge of the roll: nothing of the card is seen nearer.
    var fold: CGFloat { reach - (reach < quarter ? seen(reach) : radius) }

    /// The point `distance` from the corner on the diagonal, moved `along` across it.
    private func point(_ distance: CGFloat, _ along: CGFloat = 0) -> CGPoint {
        CGPoint(
            x: size.width - Self.half * distance + Self.half * along,
            y: size.height - Self.half * distance - Self.half * along)
    }

    /// The strip of the flat card between two distances.
    func strip(from near: CGFloat, to far: CGFloat) -> Path {
        let span = (size.width + size.height) * 2
        var path = Path()
        path.addLines([
            point(near, -span), point(far, -span), point(far, span), point(near, span),
        ])
        path.closeSubpath()
        return path
    }

    /// The part of the roll whose printed side still faces up, in flat bands: the strip of the
    /// flat card each covers, and the squeeze along the diagonal that carries it into place.
    var risingBands: [(strip: Path, transform: CGAffineTransform)] {
        let count = 4
        let step = min(reach, quarter) / CGFloat(count)
        return (0..<count).map { band in
            let start = step * CGFloat(band)
            let end = start + step
            let squeeze = (seen(end) - seen(start)) / max(end - start, 0.001)
            // A distance `d` lands at `squeeze * d + shift`.
            let shift = reach - seen(start) - squeeze * (reach - start)
            let n = CGVector(dx: -Self.half, dy: -Self.half)
            let stretch = squeeze - 1
            let move = shift - stretch * (n.dx * size.width + n.dy * size.height)
            return (
                strip(from: reach - end - (end == reach ? 1 : 0), to: reach - start + 0.5),
                CGAffineTransform(
                    a: 1 + stretch * n.dx * n.dx, b: stretch * n.dx * n.dy,
                    c: stretch * n.dx * n.dy, d: 1 + stretch * n.dy * n.dy,
                    tx: move * n.dx, ty: move * n.dy)
            )
        }
    }

    /// The outline of the underside that has rolled into view, or nil before any has.
    func underside(cornerRadius: CGFloat) -> Path? {
        let turned = reach - quarter
        guard turned > 0.5 else { return nil }
        // Along the bottom edge, round the corner and up the side.
        let edge = turned / Self.half
        var outline: [CGPoint] = []
        let steps = 10
        let corner = min(cornerRadius, edge / 2)
        for i in 0...steps {
            let x = edge + (corner - edge) * CGFloat(i) / CGFloat(steps)
            outline.append(CGPoint(x: x, y: 0))
        }
        for i in 1..<steps {
            let angle = CGFloat.pi / 2 * CGFloat(i) / CGFloat(steps)
            outline.append(
                CGPoint(x: corner * (1 - sin(angle)), y: corner * (1 - cos(angle))))
        }
        for i in 0...steps {
            let y = corner + (edge - corner) * CGFloat(i) / CGFloat(steps)
            outline.append(CGPoint(x: 0, y: y))
        }
        var path = Path()
        path.addLines(
            outline.map { inset in
                let distance = (inset.x + inset.y) * Self.half
                let along = (inset.y - inset.x) * Self.half
                return point(reach - seen(reach - distance), along)
            })
        path.closeSubpath()
        return path
    }

    /// A shading that runs along the diagonal between two distances.
    func shading(_ stops: [Gradient.Stop], from start: CGFloat, to end: CGFloat)
        -> GraphicsContext.Shading
    {
        .linearGradient(
            Gradient(stops: stops), startPoint: point(start), endPoint: point(end))
    }
}

/// One printed face of a card with its corner curled up toward the reader. It is only artwork:
/// the control around it carries the tap and the accessibility label.
struct CurledCard: View, @preconcurrency Animatable {
    let face: UIImage
    /// 0 lying flat, 1 with the corner curled at rest. More rolls it further across the card.
    var curl: Double
    let size: CGSize
    /// One of the card's own units in points.
    let unit: CGFloat

    /// From the corner to the crease at rest, in card units.
    private static let reach: CGFloat = 34
    private static let cornerRadius: CGFloat = 13

    var animatableData: Double {
        get { curl }
        set { curl = newValue }
    }

    var body: some View {
        let lifted = CGFloat(max(curl, 0))
        // A longer roll is a looser one.
        let geometry = CornerCurl(
            size: size, reach: Self.reach * lifted * unit,
            radius: (8 + 5 * min(max(lifted - 1, 0), 1.2)) * unit)
        ZStack {
            CardOutline(cornerRadius: Self.cornerRadius * unit, cut: geometry.fold)
                .fill(CardStock.paper)
                .shadow(color: .black.opacity(0.35), radius: 9 * unit, y: 6 * unit)
            if lifted > 0.001 {
                Canvas { context, _ in draw(geometry, in: context) }
            } else {
                Image(uiImage: face).resizable()
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func draw(_ curl: CornerCurl, in context: GraphicsContext) {
        let image = context.resolve(Image(uiImage: face))
        let bounds = CGRect(origin: .zero, size: size)
        var flat = context
        flat.clip(to: curl.strip(from: curl.reach, to: curl.reach + size.width + size.height))
        flat.draw(image, in: bounds)
        for band in curl.risingBands {
            var rising = context
            rising.concatenate(band.transform)
            rising.clip(to: band.strip)
            rising.draw(image, in: bounds)
        }
        var card = context
        card.clip(
            to: CardOutline(cornerRadius: Self.cornerRadius * unit, cut: curl.fold)
                .path(in: bounds))
        // Light catches the card where it starts to climb.
        card.fill(
            curl.strip(from: curl.fold, to: curl.reach),
            with: curl.shading(
                [
                    .init(color: .white.opacity(0), location: 0),
                    .init(color: .white.opacity(0.35), location: 0.6),
                    .init(color: .white.opacity(0.1), location: 1),
                ], from: curl.reach, to: curl.fold))
        guard let underside = curl.underside(cornerRadius: Self.cornerRadius * unit) else { return }
        var shadow = card
        shadow.addFilter(.blur(radius: 5 * unit))
        shadow.translateBy(x: -3 * unit, y: 1 * unit)
        shadow.fill(underside, with: .color(.black.opacity(0.55)))
        context.fill(underside, with: .color(CardStock.paper))
        let tip = curl.reach - curl.seen(curl.reach)
        context.fill(
            underside,
            with: curl.shading(
                [
                    .init(color: .black.opacity(0.3), location: 0),
                    .init(color: .white.opacity(0.7), location: 0.3),
                    .init(color: .black.opacity(0.03), location: 0.65),
                    .init(color: .black.opacity(0.12), location: 1),
                ], from: curl.fold, to: max(tip, curl.fold + 1)))
    }
}

/// A card's edge, less the corner beyond a fold `cut` from it along the diagonal.
struct CardOutline: Shape {
    let cornerRadius: CGFloat
    let cut: CGFloat

    func path(in rect: CGRect) -> Path {
        let card = Path(roundedRect: rect, cornerRadius: cornerRadius, style: .continuous)
        guard cut > 0.001 else { return card }
        let edge = cut / CGFloat(0.5.squareRoot())
        var corner = Path()
        corner.addLines([
            CGPoint(x: rect.maxX - edge, y: rect.maxY + 1),
            CGPoint(x: rect.maxX + 1, y: rect.maxY + 1),
            CGPoint(x: rect.maxX + 1, y: rect.maxY - edge),
        ])
        corner.closeSubpath()
        return card.subtracting(corner)
    }
}
