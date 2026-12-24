import SwiftUI

/// How a card sits part way through being turned over.
///
/// `turns` counts half turns: a whole number is a card lying flat, front up when even. The card
/// is picked up by its trailing corner, so that edge comes toward the viewer and over.
struct FlipPose: Equatable {
    let showsFront: Bool
    /// About the vertical axis, in degrees.
    let angle: Double
    /// 0 lying flat, 1 at its highest.
    let lift: Double
    /// The one corner curled: which side of the face showing, and how far in radians. The
    /// front rests with its trailing corner up and the back lies flat. Before edge-on the
    /// curl is the trailing corner in the fingers; past it the same corner of the card is at
    /// the leading side and flattens, then the new face comes to rest.
    let curl: CornerCurl.Side
    let curlAngle: Double

    /// How far the trailing corner of a card lying front up is turned up.
    static let restAngle = 1.05

    init(turns: Double) {
        // The nearest flat position, and how far from it the card is, from -0.5 to 0.5.
        let flat = (turns + 0.5).rounded(.down)
        let offset = turns - flat
        showsFront = Int(flat).isMultiple(of: 2)
        angle = -180 * offset
        lift = sin(.pi * abs(offset))
        let rest = showsFront ? Self.restAngle : 0
        if offset >= 0 {
            curl = .trailing
            curlAngle = rest + (showsFront ? 0.45 : 1.5) * lift
        } else if lift > 0.5 {
            curl = .leading
            curlAngle = 1.3 * (2 * lift - 1)
        } else {
            curl = .trailing
            curlAngle = rest * (1 - 2 * lift)
        }
    }
}

/// A two-sided card that lifts, turns over and is set down, with a corner bent up to take hold
/// of. It is only artwork: the control around it carries the tap and the accessibility label.
struct FlippingCard<Front: View, Back: View>: View, @preconcurrency Animatable {
    var turns: Double
    /// 0 at rest, 1 with the corner tugged up to draw the eye.
    var tug: Double
    /// One of the card's own units in points.
    let unit: CGFloat
    let front: Front
    let back: Back

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(turns, tug) }
        set { (turns, tug) = (newValue.first, newValue.second) }
    }

    var body: some View {
        let pose = FlipPose(turns: turns)
        // Held by a corner, a card hangs a little crooked and comes toward the eye.
        let lift = CGFloat(pose.lift)
        let tilt = -4 * pose.lift
        let shade = 0.35 + 0.1 * pose.lift
        let blur: CGFloat = (9 + 16 * lift) * unit
        let drop: CGFloat = (6 + 22 * lift) * unit
        bent(pose)
            .shadow(color: .black.opacity(shade), radius: blur, x: 0, y: drop)
            .rotation3DEffect(.degrees(pose.angle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            .rotationEffect(.degrees(tilt))
            .scaleEffect(1 + 0.05 * lift)
            .offset(y: -14 * lift * unit)
    }

    /// The face that is up, with its corner curled.
    private func bent(_ pose: FlipPose) -> some View {
        let held = CGFloat(pose.lift)
        let reach: CGFloat = (88 + 46 * CGFloat(tug) + 50 * held) * unit
        let angle = pose.curlAngle * (1 + 0.35 * tug)
        // Only the face that is up is in the tree: the bend copies it several times over,
        // and keeping the hidden face mounted would double that work every frame. The swap
        // happens edge-on, where neither face can be seen.
        return Group {
            if pose.showsFront {
                front
            } else {
                back
            }
        }
        .modifier(
            CornerBend(side: pose.curl, cornerRadius: 13 * unit, reach: reach, angle: angle))
    }
}

/// The geometry of one bottom corner curled up toward the viewer. Past the crease the card
/// wraps a cylinder, so seen from above it is drawn in toward the crease. The curve is made of
/// flat bands, each squeezed along the diagonal by the cylinder's slope across it.
struct CornerCurl {
    static let bands = 4

    enum Side { case leading, trailing }

    let size: CGSize
    let side: Side
    /// From the corner to the crease, along the diagonal.
    let reach: CGFloat
    /// How far the corner itself is turned up, in radians. No more than a quarter turn.
    let angle: Double

    private var corner: CGPoint { CGPoint(x: side == .trailing ? size.width : 0, y: size.height) }
    private var inward: CGVector {
        let half = CGFloat(0.5.squareRoot())
        return CGVector(dx: side == .trailing ? -half : half, dy: -half)
    }

    /// Where a length of card past the crease is seen, measured from the crease.
    func seen(_ length: CGFloat) -> CGFloat {
        guard angle > 0.001 else { return length }
        let radius = reach / angle
        return radius * sin(length / radius)
    }

    /// The strip of the flat card between two distances from the corner.
    func strip(from near: CGFloat, to far: CGFloat) -> Path {
        let span = (size.width + size.height) * 2
        let n = inward
        func point(_ distance: CGFloat, _ along: CGFloat) -> CGPoint {
            CGPoint(
                x: corner.x + n.dx * distance - n.dy * along,
                y: corner.y + n.dy * distance + n.dx * along)
        }
        var path = Path()
        path.addLines([
            point(near, -span), point(far, -span), point(far, span), point(near, span),
        ])
        path.closeSubpath()
        return path
    }

    /// Lengths past the crease at the two edges of a band.
    func lengths(_ band: Int) -> (CGFloat, CGFloat) {
        let step = reach / CGFloat(Self.bands)
        return (step * CGFloat(band), step * CGFloat(band + 1))
    }

    /// Carries a band of the flat card to where the curled card shows it.
    func transform(_ band: Int) -> CGAffineTransform {
        let (start, end) = lengths(band)
        let squeeze = (seen(end) - seen(start)) / max(end - start, 0.001)
        // A distance `d` from the corner lands at `squeeze * d + shift`.
        let shift = (reach - seen(start)) - squeeze * (reach - start)
        let n = inward
        let stretch = squeeze - 1
        let origin = n.dx * corner.x + n.dy * corner.y
        let move = shift - stretch * origin
        return CGAffineTransform(
            a: 1 + stretch * n.dx * n.dx, b: stretch * n.dx * n.dy,
            c: stretch * n.dx * n.dy, d: 1 + stretch * n.dy * n.dy,
            tx: move * n.dx, ty: move * n.dy)
    }

    /// Light catches the start of the curl and the steep end falls into shade. One gradient
    /// across the whole curl, so the bands do not show.
    var light: LinearGradient {
        let bend = min(angle, 1.5) / 1.5
        let seenReach = seen(reach)
        func unit(_ distance: CGFloat) -> UnitPoint {
            UnitPoint(
                x: (corner.x + inward.dx * distance) / max(size.width, 1),
                y: (corner.y + inward.dy * distance) / max(size.height, 1))
        }
        return LinearGradient(
            stops: [
                .init(color: .white.opacity(0), location: 0),
                .init(color: .white.opacity(0.16 * bend), location: 0.45),
                .init(color: .black.opacity(0.16 * bend), location: 1),
            ],
            startPoint: unit(reach), endPoint: unit(reach - seenReach))
    }
}

private struct CornerBend: ViewModifier {
    let side: CornerCurl.Side
    let cornerRadius: CGFloat
    let reach: CGFloat
    let angle: Double

    func body(content: Content) -> some View {
        // The copies stay in the tree when the card is flat, so the bend never rebuilds
        // mid-turn; they are copies of a printed face, so each is just an image layer.
        content
            .opacity(0)
            .overlay {
                GeometryReader { proxy in
                    let curl = CornerCurl(
                        size: proxy.size, side: side, reach: max(reach, 1), angle: angle)
                    ZStack {
                        // What the lifted corner leaves behind.
                        Path(
                            roundedRect: CGRect(origin: .zero, size: proxy.size),
                            cornerRadius: cornerRadius, style: .continuous
                        )
                        .intersection(curl.strip(from: -1, to: curl.reach))
                        .fill(.black.opacity(angle > 0.001 ? 0.3 : 0))
                        .blur(radius: cornerRadius * 0.5)
                        content.mask { curl.strip(from: curl.reach - 0.5, to: curl.reach * 40) }
                        ForEach(0..<CornerCurl.bands, id: \.self) { band in
                            let (start, end) = curl.lengths(band)
                            content
                                .mask {
                                    curl.strip(
                                        from: band == CornerCurl.bands - 1 ? -1 : curl.reach - end,
                                        to: curl.reach - start + 0.5)
                                }
                                .transformEffect(curl.transform(band))
                        }
                        curl.strip(from: -1, to: curl.reach)
                            .fill(curl.light)
                            .blendMode(.sourceAtop)
                    }
                }
            }
            .compositingGroup()
    }
}
