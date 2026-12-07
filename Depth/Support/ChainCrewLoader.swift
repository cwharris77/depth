import SwiftUI

/// Full-screen loader that starts as the launch mark and becomes the first-down chains
/// moving downfield. Its first frame matches `StartupBackdrop`, so it can replace it
/// without a visible cut. Under Reduce Motion it holds the taut-chain pose.
struct ChainCrewLoader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                scene(
                    size: proxy.size,
                    elapsed: reduceMotion
                        ? ChainCrewFrame.morphDuration
                        : timeline.date.timeIntervalSince(start))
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

    private func drawGround(
        _ context: GraphicsContext, frame: ChainCrewFrame, centerX: CGFloat, ground: CGFloat
    ) {
        let halfWidth: CGFloat = 195
        let spacing = ChainCrewFrame.tickSpacing
        var line = Path()
        line.move(to: CGPoint(x: centerX - halfWidth, y: ground))
        line.addLine(to: CGPoint(x: centerX + halfWidth, y: ground))

        var yardLines = Path()
        var hashes = Path()
        for index in -15...20 {
            let x = centerX + CGFloat(index) * spacing / 5 - frame.groundOffset
            let isYardLine = index.isMultiple(of: 5)
            var tick = Path()
            tick.move(to: CGPoint(x: x, y: ground + 1))
            tick.addLine(to: CGPoint(x: x, y: ground + (isYardLine ? 15 : 7)))
            if isYardLine {
                yardLines.addPath(tick)
            } else {
                hashes.addPath(tick)
            }
        }

        // The field fades out toward both ends instead of stopping at an edge.
        func fading(_ opacity: Double) -> GraphicsContext.Shading {
            let color = DesignTokens.Colors.textPrimary
            return .linearGradient(
                Gradient(stops: [
                    .init(color: color.opacity(0), location: 0),
                    .init(color: color.opacity(opacity), location: 0.25),
                    .init(color: color.opacity(opacity), location: 0.75),
                    .init(color: color.opacity(0), location: 1),
                ]),
                startPoint: CGPoint(x: centerX - halfWidth, y: ground),
                endPoint: CGPoint(x: centerX + halfWidth, y: ground))
        }

        var field = context
        field.opacity = frame.sceneOpacity
        field.stroke(line, with: fading(0.18), lineWidth: 1)
        field.stroke(yardLines, with: fading(0.3), lineWidth: 2)
        field.stroke(hashes, with: fading(0.13), lineWidth: 1)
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
