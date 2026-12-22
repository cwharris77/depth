import SwiftUI

/// Draws an end zone: the team's own (`EndZoneSpec`), or for a team without one, the ground in
/// its color and its name in heavy letters stretched toward the sidelines, outlined. Shared by
/// the chart and the true-scale field.
struct EndZonePainter {
    let look: TeamLook
    let teamName: String
    let teamId: String?

    /// `rect` is the whole band to fill; `goalLine` is the strip of it the goal line covers,
    /// at the bottom of a band above the field and at the top of one below it.
    func draw(
        in context: GraphicsContext, rect: CGRect, goalLine: CGFloat, goalIsBelow: Bool
    ) {
        let visible = CGRect(
            x: rect.minX, y: rect.minY + (goalIsBelow ? 0 : goalLine),
            width: rect.width, height: rect.height - goalLine)
        if let spec = EndZoneArt.spec(teamId: teamId) {
            draw(spec, end: goalIsBelow ? .near : .far, in: context, visible: visible)
        } else {
            context.fill(Path(rect), with: .color(Color(hex: look.surface)))
            if rect.height >= 24 { drawName(in: context, visible: visible) }
        }
    }

    /// The color along the band's edge, for running it on past the band. Nil where that edge is
    /// grass.
    func edgeColor(goalIsBelow: Bool) -> String? {
        guard let spec = EndZoneArt.spec(teamId: teamId) else { return look.surface }
        return spec.grassBorder ? nil : spec.paint(for: goalIsBelow ? .near : .far).ground
    }

    /// The band is drawn over grass, so a spec without a ground shows it.
    private func draw(
        _ spec: EndZoneSpec, end: EndZoneSpec.End, in context: GraphicsContext, visible: CGRect
    ) {
        guard visible.height > 0 else { return }
        let paint = spec.paint(for: end)
        let border = spec.grassBorder ? visible.height * 0.06 : 0
        let band = visible.insetBy(dx: border, dy: border)
        if let ground = paint.ground {
            context.fill(Path(band), with: .color(Color(hex: ground)))
        }
        let fit = Self.fit(in: visible.size)
        var clipped = context
        clipped.clip(to: Path(band))
        for layer in paint.layers {
            guard var path = EndZoneArt.paths[layer.art] else { continue }
            if let placement = layer.placement,
                let box = EndZoneArt.paths[placement.anchor]?.boundingRect
            {
                path = path.applying(
                    CGAffineTransform(translationX: placement.x, y: placement.y)
                        .scaledBy(x: placement.scale, y: placement.scale)
                        .translatedBy(x: -box.midX, y: -box.midY))
            }
            let scale =
                layer.fillsBand
                ? CGSize(
                    width: visible.width / EndZoneSpec.artWidth,
                    height: visible.height / EndZoneSpec.artHeight) : fit
            path = path.applying(
                CGAffineTransform(translationX: visible.midX, y: visible.midY)
                    .scaledBy(x: scale.width, y: scale.height)
                    .translatedBy(x: -EndZoneSpec.artWidth / 2, y: -EndZoneSpec.artHeight / 2))
            if let outline = layer.outline {
                // Half of the stroke is under the fill. Never thinner than a point, so the
                // outline survives on a small card.
                let width = max(1, layer.outlineWidth * scale.height)
                clipped.stroke(
                    path, with: .color(Color(hex: outline)),
                    style: StrokeStyle(lineWidth: width * 2, lineJoin: .round))
            }
            clipped.fill(path, with: .color(Color(hex: layer.fill)), style: FillStyle(eoFill: true))
        }
    }

    /// Points per art unit across and down. The chart's band is wider for its height than a
    /// real end zone, so the lettering may stretch by up to a quarter to use it.
    static func fit(in size: CGSize) -> CGSize {
        let across = size.width / EndZoneSpec.artWidth
        let down = size.height / EndZoneSpec.artHeight
        return CGSize(width: min(across, down * 1.25), height: min(down, across * 1.25))
    }

    private func drawName(in context: GraphicsContext, visible: CGRect) {
        let font = UIFont.systemFont(ofSize: 60, weight: .black, width: .expanded)
        let name = Text(verbatim: teamName.uppercased()).font(Font(font))
        let outline = context.resolve(name.foregroundStyle(Color(hex: look.wordmarkOutline)))
        let fill = context.resolve(name.foregroundStyle(Color(hex: look.wordmark)))
        let text = fill.measure(in: CGSize(width: 10_000, height: 200))
        guard text.width > 0 else { return }
        let scaleY = visible.height * 0.68 / font.capHeight
        // Short names stop short of the sidelines rather than stretch out of shape.
        let scaleX = min(visible.width * 0.91 / text.width, scaleY * 1.2)
        let baseline = fill.firstBaseline(in: text)
        func drawText(_ resolved: GraphicsContext.ResolvedText, _ offset: CGPoint) {
            var glyphs = context
            glyphs.translateBy(x: visible.midX + offset.x, y: visible.midY + offset.y)
            glyphs.scaleBy(x: scaleX, y: scaleY)
            glyphs.draw(
                resolved,
                in: CGRect(
                    x: -text.width / 2, y: font.capHeight / 2 - baseline,
                    width: text.width, height: text.height))
        }
        // An outline in the letters' own color would only close up their counters.
        if look.wordmark != look.wordmarkOutline {
            // Two points at the chart's size, in proportion on a taller band.
            let weight = max(1, visible.height / 60)
            for offset in Self.outlineOffsets {
                drawText(outline, CGPoint(x: offset.x * weight, y: offset.y * weight))
            }
        }
        drawText(fill, .zero)
    }

    /// Eight offsets around the glyphs, which draws the outline without a stroked text API.
    private static let outlineOffsets: [CGPoint] = [
        CGPoint(x: -2, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 0, y: -2), CGPoint(x: 0, y: 2),
        CGPoint(x: -1.5, y: -1.5), CGPoint(x: 1.5, y: -1.5), CGPoint(x: -1.5, y: 1.5),
        CGPoint(x: 1.5, y: 1.5),
    ]
}
