import SwiftUI

// The field's own markings, drawn through the layout's yard scale.
//
// This used to draw a yard line every 10% of the card and the line of scrimmage at a flat
// 50%, both in card-relative percentages. Once the card was cropped to a unit's yard window
// that stopped being a ruler at all: the "yard lines" were worth ~2.9 real yards each and
// the line of scrimmage was no longer the line the front was aligned on.
//
// Now every marking is placed by real distance from the line of scrimmage, through the same
// `FieldYardScale` the players are positioned with — so counting ticks beside a dot gives
// its actual pre-snap depth. That ruler is what makes the vertical axis self-describing:
// without legible gradations the eye judges depth against the field's *width*, which is
// where "that quarterback is ten yards back" came from.
struct FieldMarkings: View {
    var yardScale: FieldYardScale
    /// The uniform look's painted field: the team's end zone, white lines every five yards and
    /// numbers on the tens. Nil draws the classic ruler.
    var paint: Paint? = nil

    struct Paint {
        let look: TeamLook
        let teamName: String
        let painting: FieldPainting
    }

    /// A tick every yard, a full-width line and a number every five.
    private let majorEvery = 5
    /// Widest window any unit produces is ~20 yards (special teams spans both sides of the
    /// line); ticks outside the card are simply not drawn.
    private let maxYardsEitherSide = 24

    var body: some View {
        if let paint {
            PaintedFieldMarkings(yardScale: yardScale, paint: paint)
        } else {
            rulerBody
        }
    }

    private var rulerBody: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height

            ZStack(alignment: .topLeading) {
                ForEach(-maxYardsEitherSide...maxYardsEitherSide, id: \.self) { yard in
                    let y = yardScale.screenY(
                        charted: FieldYardScale.charted(yardsFromLine: CGFloat(yard)))
                    if y >= 0, y <= h {
                        marking(yard: yard, y: y, width: w)
                    }
                }

                // Line of scrimmage — solid blue, matching TV broadcast overlays.
                let losY = yardScale.screenY(charted: FieldYardScale.lineOfScrimmage)
                if losY >= 0, losY <= h {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: losY))
                        path.addLine(to: CGPoint(x: w, y: losY))
                    }
                    .stroke(DesignTokens.Colors.fieldLineOfScrimmage, lineWidth: 2)
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func marking(yard: Int, y: CGFloat, width: CGFloat) -> some View {
        let isMajor = yard % majorEvery == 0
        // The line of scrimmage draws itself above; a 0 tick underneath it would double up.
        if yard != 0 {
            if isMajor {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: width, y: y))
                }
                .stroke(DesignTokens.Colors.fieldChalkMajor, lineWidth: 1)
            } else {
                // Per-yard gradation, kept to a rail on both edges so it reads as a ruler
                // rather than clutter across the middle of the formation. Long enough to
                // actually count: a first pass drew these at 7pt and they vanished, which
                // defeats the point — the ruler is what makes the vertical axis legible.
                Path { path in
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: 14, y: y))
                    path.move(to: CGPoint(x: width - 14, y: y))
                    path.addLine(to: CGPoint(x: width, y: y))
                }
                .stroke(DesignTokens.Colors.fieldChalk, lineWidth: 1)
            }
        }

        if isMajor, yard != 0 {
            Text(verbatim: "\(abs(yard))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .offset(x: 5, y: y - 13)
        }
    }
}

/// The painted field: an end zone in the team's colors with its name, white lines every five
/// yards, hash ticks, numbers only on the tens (one digit each side of the line, both sides of
/// the field) with an arrow toward the nearer goal line, and the blue line of scrimmage.
private struct PaintedFieldMarkings: View {
    let yardScale: FieldYardScale
    let paint: FieldMarkings.Paint

    private let maxYardsEitherSide = 40
    private let numberSize: CGFloat = 26
    private let chalk = Color.white.opacity(0.92)
    private let numberChalk = Color.white.opacity(0.55)
    private let hashChalk = Color.white.opacity(0.75)

    private func screenY(_ yards: Int) -> CGFloat {
        yardScale.screenY(charted: FieldYardScale.charted(yardsFromLine: CGFloat(yards)))
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let goalY = screenY(-paint.painting.goalYardsAhead)

            ZStack(alignment: .topLeading) {
                grass(width: w, height: h)
                if goalY > 0 { endZone(width: w, goalY: goalY) }

                ForEach(-maxYardsEitherSide...maxYardsEitherSide, id: \.self) { yard in
                    let y = screenY(yard)
                    if y >= 0, y <= h, paint.painting.yardsFromGoal(yardsFromLine: yard) >= 0 {
                        // The line of scrimmage draws itself below, over this yard's line.
                        if yard != 0 {
                            if paint.painting.drawsLine(yardsFromLine: yard) {
                                line(
                                    y: y, width: w,
                                    thickness: yard == -paint.painting.goalYardsAhead ? 6 : 2.5)
                            } else {
                                hashes(y: y, width: w)
                            }
                        }
                        if let number = paint.painting.number(yardsFromLine: yard) {
                            numerals(number, yard: yard, y: y, width: w)
                        }
                    }
                }

                let losY = screenY(0)
                if losY >= 0, losY <= h {
                    Rectangle()
                        .fill(DesignTokens.Colors.fieldLineOfScrimmage)
                        .frame(width: w, height: 4)
                        .offset(y: losY - 2)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func line(y: CGFloat, width: CGFloat, thickness: CGFloat) -> some View {
        Rectangle().fill(chalk).frame(width: width, height: thickness).offset(y: y - thickness / 2)
    }

    /// A one-yard tick in four columns: both sidelines and the two inner hash lines.
    private func hashes(y: CGFloat, width: CGFloat) -> some View {
        Path { path in
            for x in [0, width / 3, width * 2 / 3, width - 12] {
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + 12, y: y))
            }
        }
        .stroke(hashChalk, lineWidth: 2)
    }

    /// Mown stripes: the turf alternates between two greens every five yards.
    private func grass(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(DesignTokens.Colors.paintedField1))
            for yard in stride(from: -maxYardsEitherSide, to: maxYardsEitherSide, by: 5)
            where (paint.painting.yardsFromGoal(yardsFromLine: yard) / 5).isMultiple(of: 2) == false
            {
                let top = screenY(yard)
                let band = CGRect(x: 0, y: top, width: size.width, height: screenY(yard + 5) - top)
                context.fill(Path(band), with: .color(DesignTokens.Colors.paintedField2))
            }
        }
        .frame(width: width, height: height)
    }

    /// The end zone: the team's name in heavy letters stretched toward the sidelines, outlined.
    private func endZone(width: CGFloat, goalY: CGFloat) -> some View {
        let font = UIFont.systemFont(ofSize: 60, weight: .black, width: .expanded)
        return Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(Color(hex: paint.look.surface)))
            guard size.height >= 24 else { return }
            let name = Text(verbatim: paint.teamName.uppercased()).font(Font(font))
            let outline = context.resolve(
                name.foregroundStyle(Color(hex: paint.look.wordmarkOutline)))
            let fill = context.resolve(name.foregroundStyle(Color(hex: paint.look.wordmark)))
            let text = fill.measure(in: CGSize(width: 10_000, height: 200))
            guard text.width > 0 else { return }
            // The goal line covers the bottom three points.
            let visibleHeight = size.height - 3
            let scaleY = visibleHeight * 0.68 / font.capHeight
            // Short names stop short of the sidelines rather than stretch out of shape.
            let scaleX = min(size.width * 0.91 / text.width, scaleY * 1.2)
            let baseline = fill.firstBaseline(in: text)
            func draw(_ resolved: GraphicsContext.ResolvedText, _ offset: CGPoint) {
                var glyphs = context
                glyphs.translateBy(
                    x: size.width / 2 + offset.x, y: visibleHeight / 2 + offset.y)
                glyphs.scaleBy(x: scaleX, y: scaleY)
                glyphs.draw(
                    resolved,
                    in: CGRect(
                        x: -text.width / 2, y: font.capHeight / 2 - baseline,
                        width: text.width, height: text.height))
            }
            // An outline in the letters' own color would only close up their counters.
            if paint.look.wordmark != paint.look.wordmarkOutline {
                for offset in Self.outlineOffsets { draw(outline, offset) }
            }
            draw(fill, .zero)
        }
        .frame(width: width, height: goalY)
    }

    /// Eight offsets around the glyphs, which draws the outline without a stroked text API.
    private static let outlineOffsets: [CGPoint] = [
        CGPoint(x: -2, y: 0), CGPoint(x: 2, y: 0), CGPoint(x: 0, y: -2), CGPoint(x: 0, y: 2),
        CGPoint(x: -1.5, y: -1.5), CGPoint(x: 1.5, y: -1.5), CGPoint(x: -1.5, y: 1.5),
        CGPoint(x: 1.5, y: 1.5),
    ]

    /// The two digits of a yard number either side of the line, on both halves of the field,
    /// with the arrow toward the nearer goal line on the goal-line side of the digits.
    @ViewBuilder
    private func numerals(_ number: Int, yard: Int, y: CGFloat, width: CGFloat) -> some View {
        let digits = Array(String(number))
        let step = numberSize * 0.62
        let up = paint.painting.arrowPointsUp(yardsFromLine: yard)
        ForEach([0.15, 0.85], id: \.self) { fraction in
            let leftSide = fraction < 0.5
            // Left numerals read top to bottom, right ones bottom to top.
            ForEach(Array(digits.enumerated()), id: \.offset) { index, digit in
                let above = leftSide ? index == 0 : index == digits.count - 1
                Text(verbatim: String(digit))
                    .font(.system(size: numberSize, weight: .bold, design: .rounded))
                    .foregroundStyle(numberChalk)
                    .rotationEffect(.degrees(leftSide ? 90 : -90))
                    .position(x: width * fraction, y: y + (above ? -step : step))
            }
            if let up {
                Triangle()
                    .fill(numberChalk)
                    .frame(width: 12, height: 10)
                    .rotationEffect(.degrees(up ? 0 : 180))
                    .position(x: width * fraction, y: y + (up ? -step * 2.1 : step * 2.1))
            }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
