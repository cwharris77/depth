import SwiftUI

/// Full-screen loader that starts as the launch mark and becomes the first-down chains
/// moving downfield. Its first frame matches `StartupBackdrop`, so it can replace it
/// without a visible cut. Under Reduce Motion it holds the taut-chain pose.
struct ChainCrewLoader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clock = ChainCrewClock()

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                scene(
                    size: proxy.size,
                    elapsed: reduceMotion
                        ? ChainCrewFrame.morphDuration
                        : clock.elapsed(at: timeline.date))
            }
        }
        .background(Color("LaunchBackground"))
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }

    private func scene(size: CGSize, elapsed: TimeInterval) -> some View {
        let frame = ChainCrewFrame(elapsed: elapsed, offscreenX: size.width / 2 + 80)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let ground = center.y + ChainCrewFrame.launchMarker.y

        return ZStack {
            Canvas { context, _ in
                drawGround(context, frame: frame, centerX: center.x, ground: ground)
                drawBars(context, frame: frame, center: center)

                var onGround = context
                onGround.translateBy(x: center.x, y: ground)
                drawChain(onGround, frame: frame)
                drawStick(onGround, frame.rear, scale: frame.scale, morph: frame.sceneOpacity)
                drawStick(onGround, frame.front, scale: frame.scale, morph: frame.sceneOpacity)
            }

            Text("Moving the chains")
                .textCase(.uppercase)
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(DesignTokens.Colors.textFaint)
                .opacity(frame.sceneOpacity)
                .position(x: center.x, y: ground + 52)
        }
    }

    /// A strip of turf seen from the side, in the same flat view as the sticks.
    private func drawGround(
        _ context: GraphicsContext, frame: ChainCrewFrame, centerX: CGFloat, ground: CGFloat
    ) {
        let halfWidth: CGFloat = 195
        let left = centerX - halfWidth

        // The strip fades out toward both ends instead of stopping at an edge.
        func fading(_ color: Color) -> GraphicsContext.Shading {
            .linearGradient(
                Gradient(stops: [
                    .init(color: color.opacity(0), location: 0),
                    .init(color: color, location: 0.25),
                    .init(color: color, location: 0.75),
                    .init(color: color.opacity(0), location: 1),
                ]),
                startPoint: CGPoint(x: left, y: ground),
                endPoint: CGPoint(x: centerX + halfWidth, y: ground))
        }

        // Uneven lean and height, repeating every four blades.
        let blades: [(lean: CGFloat, height: CGFloat)] = [(-2, 5), (1, 4), (2, 6), (-1, 3)]
        let spacing: CGFloat = 8
        let count = Int((halfWidth * 2 + ChainCrewFrame.groundPeriod) / spacing)
        var grass = Path()
        for index in 0...count {
            let blade = blades[index % blades.count]
            let x = left + CGFloat(index) * spacing - frame.groundOffset
            grass.move(to: CGPoint(x: x, y: ground + 1.5))
            grass.addLine(to: CGPoint(x: x + blade.lean, y: ground + 1.5 - blade.height))
        }

        var turf = context
        turf.opacity = frame.sceneOpacity
        turf.fill(
            Path(CGRect(x: left, y: ground, width: halfWidth * 2, height: 9)),
            with: fading(DesignTokens.Colors.surfaceField2))
        turf.fill(
            Path(CGRect(x: left, y: ground + 9, width: halfWidth * 2, height: 7)),
            with: fading(DesignTokens.Colors.surfaceField1))
        turf.stroke(
            grass, with: fading(DesignTokens.Colors.fieldGrassBlade),
            style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
    }

    private func drawBars(_ context: GraphicsContext, frame: ChainCrewFrame, center: CGPoint) {
        var bars = context
        bars.opacity = frame.barsOpacity
        bars.translateBy(
            x: center.x - 512 * ChainCrewFrame.launchScale + frame.barsShift,
            y: center.y - 512 * ChainCrewFrame.launchScale)
        bars.scaleBy(x: ChainCrewFrame.launchScale, y: ChainCrewFrame.launchScale)
        DepthBrandMark.drawBars(in: bars)
    }

    private func drawChain(_ context: GraphicsContext, frame: ChainCrewFrame) {
        var path = Path()
        path.move(to: frame.chain.start)
        path.addCurve(
            to: frame.chain.end, control1: frame.chain.control1, control2: frame.chain.control2)

        var chain = context
        chain.opacity = frame.chainOpacity
        let steel = GraphicsContext.Shading.color(Color(hex: "#C3C9D1"))
        // Alternating edge-on and face-on links; the last stroke hollows the face-on ones.
        chain.stroke(
            path, with: steel,
            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [6, 10], dashPhase: 8))
        chain.stroke(
            path, with: steel, style: StrokeStyle(lineWidth: 7, lineCap: .round, dash: [5, 11]))
        chain.stroke(
            path, with: .color(Color("LaunchBackground")),
            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [5, 11]))
    }

    private func drawStick(
        _ context: GraphicsContext, _ stick: ChainCrewFrame.Stick, scale: CGFloat, morph: Double
    ) {
        var marker = context
        marker.translateBy(x: stick.x, y: -stick.lift)
        marker.translateBy(x: 0, y: -60)
        marker.rotate(by: .degrees(stick.tilt * morph))
        marker.translateBy(x: 0, y: 60)
        marker.scaleBy(x: scale, y: scale)
        // From mark coordinates, with the marker's bottom center as the origin.
        marker.translateBy(x: -270, y: -862)
        DepthBrandMark.drawMarker(in: marker, hole: Color("LaunchBackground"))
    }
}

#Preview {
    ChainCrewLoader()
}
