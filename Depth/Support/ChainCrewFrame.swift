import Foundation

/// Where everything in the chain-moving loader sits at one instant. The launch mark's
/// first-down marker turns into the rear stick, then both sticks inchworm downfield: the
/// rear walks up until the markers nearly touch, the front walks out until the chain is taut.
///
/// x is measured from the horizontal center of the screen; y from the ground line, growing
/// downward.
struct ChainCrewFrame {
    struct Stick {
        var x: CGFloat
        var lift: CGFloat
        var tilt: Double
    }

    struct Chain {
        var start: CGPoint
        var control1: CGPoint
        var control2: CGPoint
        var end: CGPoint
    }

    static let morphDuration: TimeInterval = 0.45
    static let cycleDuration: TimeInterval = 1.8

    /// Points per unit of the 1024-unit brand mark, at launch and while walking.
    static let launchScale: CGFloat = 180.0 / 1024.0
    static let walkingScale: CGFloat = 0.2
    /// Bottom center of the launch mark's marker, relative to the screen center.
    static let launchMarker = CGPoint(
        x: (270 - 512) * launchScale, y: (862 - 512) * launchScale)
    /// The ground pattern repeats over this distance. One step of the walk must be a whole
    /// number of these so the loop does not jump.
    static let groundPeriod: CGFloat = 160

    private static let tautGap: CGFloat = 220
    private static let closedGap: CGFloat = 60
    private static let step: CGFloat = 160
    private static let chainHeight: CGFloat = 44

    var rear: Stick
    var front: Stick
    var chain: Chain
    var scale: CGFloat
    var barsOpacity: Double
    var barsShift: CGFloat
    /// Ground and caption.
    var sceneOpacity: Double
    var chainOpacity: Double
    /// How far the ground has scrolled left, within one period.
    var groundOffset: CGFloat

    /// - Parameters:
    ///   - elapsed: seconds since the mark started turning into the loader.
    ///   - offscreenX: where the front stick enters from.
    init(elapsed: TimeInterval, offscreenX: CGFloat) {
        let morph = Self.smooth(elapsed / Self.morphDuration)
        let walking = max(0, elapsed - Self.morphDuration)
        let phase = walking.truncatingRemainder(dividingBy: Self.cycleDuration) / Self.cycleDuration

        let rearStep = Self.smooth((phase - 0.04) / 0.42)
        let frontStep = Self.smooth((phase - 0.52) / 0.4)
        let rearArc = sin(.pi * rearStep)
        let frontArc = sin(.pi * frontStep)
        let camera = Self.step * phase

        let rearX = Self.lerp(
            Self.launchMarker.x, -Self.tautGap / 2 + Self.step * rearStep - camera, morph)
        let frontX = Self.lerp(
            offscreenX, Self.tautGap / 2 + Self.step * frontStep - camera, morph)
        rear = Stick(x: rearX, lift: 12 * rearArc, tilt: 7 * rearArc)
        front = Stick(x: frontX, lift: 12 * frontArc, tilt: 7 * frontArc)

        chain = Self.chain(rear: rear, front: front)
        scale = Self.lerp(Self.launchScale, Self.walkingScale, morph)
        barsOpacity = 1 - Self.clamp(morph * 2)
        barsShift = 70 * morph
        sceneOpacity = morph
        chainOpacity = Self.clamp((morph - 0.35) / 0.4)
        groundOffset = camera.truncatingRemainder(dividingBy: Self.groundPeriod)
    }

    /// Taut, the chain hangs just below its attach points. Closed up, the slack spills onto
    /// the turf on both sides.
    private static func chain(rear: Stick, front: Stick) -> Chain {
        let start = CGPoint(x: rear.x, y: -chainHeight - rear.lift)
        let end = CGPoint(x: front.x, y: -chainHeight - front.lift)
        let gap = end.x - start.x
        let slack = clamp((tautGap - gap) / (tautGap - closedGap))
        // Control depth at which the curve's lowest point rests just above the ground.
        let resting = (4 * -4 - (start.y + end.y) / 2) / 3
        let drop = slack.squareRoot()
        return Chain(
            start: start,
            control1: CGPoint(
                x: lerp(start.x + gap / 3, start.x - 55, slack),
                y: lerp(start.y + 9, resting, drop)),
            control2: CGPoint(
                x: lerp(end.x - gap / 3, end.x + 55, slack),
                y: lerp(end.y + 9, resting, drop)),
            end: end)
    }

    private static func clamp(_ value: Double) -> Double { min(1, max(0, value)) }

    private static func smooth(_ value: Double) -> Double {
        let t = clamp(value)
        return t * t * (3 - 2 * t)
    }

    private static func lerp(_ from: CGFloat, _ to: CGFloat, _ amount: Double) -> CGFloat {
        from + (to - from) * amount
    }
}

/// The loader's animation time. It advances by at most `maxStep` per frame, so a stalled
/// main thread (the first draw compiles shaders) pauses the morph instead of skipping it.
final class ChainCrewClock {
    static let maxStep: TimeInterval = 1.0 / 20

    private var last: Date?
    private var elapsed: TimeInterval = 0

    func elapsed(at date: Date) -> TimeInterval {
        if let last { elapsed += min(Self.maxStep, max(0, date.timeIntervalSince(last))) }
        last = date
        return elapsed
    }
}
