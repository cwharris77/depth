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
        // A bigger roll needs more bands to look round.
        let count = max(4, min(10, Int(quarter / 12)))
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
        // Insets from the bottom trailing corner, and only what has turned over.
        let edges = clipped(cardOutline(cornerRadius: min(cornerRadius, turned)), to: turned)
        guard edges.count > 2 else { return nil }
        // A straight edge bends as it goes round, so it is carried over in short pieces.
        var outline: [CGPoint] = []
        for (start, end) in zip(edges, edges.dropFirst() + edges.prefix(1)) {
            let steps = hypot(end.x - start.x, end.y - start.y) > 3 ? 12 : 1
            for step in 0..<steps {
                let part = CGFloat(step) / CGFloat(steps)
                outline.append(
                    CGPoint(
                        x: start.x + (end.x - start.x) * part,
                        y: start.y + (end.y - start.y) * part))
            }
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

    /// The whole card's outline, as insets from its bottom trailing corner.
    private func cardOutline(cornerRadius: CGFloat) -> [CGPoint] {
        let centers = [
            CGPoint(x: cornerRadius, y: cornerRadius),
            CGPoint(x: cornerRadius, y: size.height - cornerRadius),
            CGPoint(x: size.width - cornerRadius, y: size.height - cornerRadius),
            CGPoint(x: size.width - cornerRadius, y: cornerRadius),
        ]
        let steps = 8
        return centers.enumerated().flatMap { index, center in
            (0...steps).map { step in
                let turn = Double(index) + Double(step) / Double(steps)
                let angle = 1.5 * .pi - turn * .pi / 2
                return CGPoint(
                    x: center.x + cornerRadius * cos(angle),
                    y: center.y + cornerRadius * sin(angle))
            }
        }
    }

    /// The part of an outline no further than `limit` from the corner along the diagonal.
    private func clipped(_ outline: [CGPoint], to limit: CGFloat) -> [CGPoint] {
        var kept: [CGPoint] = []
        for (start, end) in zip(outline, outline.dropFirst() + outline.prefix(1)) {
            let from = (start.x + start.y) * Self.half
            let to = (end.x + end.y) * Self.half
            if from <= limit { kept.append(start) }
            if (from <= limit) != (to <= limit) {
                let part = (limit - from) / (to - from)
                kept.append(
                    CGPoint(
                        x: start.x + (end.x - start.x) * part,
                        y: start.y + (end.y - start.y) * part))
            }
        }
        return kept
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
    /// Whether this face is being peeled off the one below it. It then has room to roll past
    /// the card's edges, fades as it goes, and casts its shadow only on the face below.
    var isPeeling = false

    /// The curl at which a peeling face is gone.
    static let gone: Double = 17
    /// Room for the roll past the leading and top edges, in card units.
    private static let overhang = CGSize(width: 200, height: 80)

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
            radius: (8 + 5 * min(max(lifted - 1, 0), 1.2) + 7.5 * max(lifted - 2.2, 0)) * unit)
        let overhang =
            isPeeling
            ? CGSize(width: Self.overhang.width * unit, height: Self.overhang.height * unit) : .zero
        ZStack {
            if isPeeling {
                // Kept to the card, so the page does not get a second shadow.
                stock(cut: geometry.fold)
                    .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius * unit))
            } else {
                stock(cut: geometry.fold)
            }
            if lifted > 0.001 {
                Canvas { context, _ in
                    var card = context
                    card.translateBy(x: overhang.width, y: overhang.height)
                    draw(geometry, in: card)
                }
                .padding(.leading, -overhang.width)
                .padding(.top, -overhang.height)
            } else {
                Image(uiImage: face).resizable()
            }
        }
        .frame(width: size.width, height: size.height)
        .opacity(isPeeling ? min(1, (Self.gone - curl) / 7) : 1)
    }

    /// The paper and the shadow it casts.
    private func stock(cut: CGFloat) -> some View {
        CardOutline(cornerRadius: Self.cornerRadius * unit, cut: cut)
            .fill(CardStock.paper)
            .shadow(color: .black.opacity(0.35), radius: 9 * unit, y: 6 * unit)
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

/// A face rolling off the card, from wherever its corner already was, to show the one below.
struct PeelingCard: View {
    let face: UIImage
    let start: Double
    let size: CGSize
    let unit: CGFloat
    let onGone: () -> Void

    /// Also how long the corner of the face below waits to curl.
    static let duration = 0.42

    @State private var curl: Double?

    var body: some View {
        CurledCard(face: face, curl: curl ?? start, size: size, unit: unit, isPeeling: true)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeInOut(duration: Self.duration)) {
                    curl = CurledCard.gone
                } completion: {
                    onGone()
                }
            }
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
