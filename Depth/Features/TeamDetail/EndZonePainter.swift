import SwiftUI

/// Draws an end zone in the team's colors: the ground, then the team's name in heavy letters
/// stretched toward the sidelines, outlined. Shared by the chart and the true-scale field.
struct EndZonePainter {
    let look: TeamLook
    let teamName: String

    /// `rect` is the whole band to fill; `goalLine` is the strip of it the goal line covers,
    /// at the bottom of a band above the field and at the top of one below it.
    func draw(
        in context: GraphicsContext, rect: CGRect, goalLine: CGFloat, goalIsBelow: Bool
    ) {
        context.fill(Path(rect), with: .color(Color(hex: look.surface)))
        guard rect.height >= 24 else { return }
        let visible = CGRect(
            x: rect.minX, y: rect.minY + (goalIsBelow ? 0 : goalLine),
            width: rect.width, height: rect.height - goalLine)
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
