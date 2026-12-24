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
struct FieldMarkings: View, Equatable {
    var yardScale: FieldYardScale
    /// The uniform look's painted field: the team's end zone, white lines every five yards and
    /// numbers on the tens. Nil draws the classic ruler.
    var paint: Paint? = nil

    struct Paint: Equatable {
        let look: TeamLook
        let teamName: String
        let teamId: String?
        let painting: FieldPainting
        /// How much of the drawn height is under the tab bar.
        var underlap: CGFloat = 0
    }

    /// A tick every yard, a full-width line and a number every five.
    private let majorEvery = 5
    /// Widest window any unit produces is ~20 yards (special teams spans both sides of the
    /// line); ticks outside the card are simply not drawn.
    private let maxYardsEitherSide = 24

    /// The strip that follows a field `height` tall, lined up with it.
    func continued(below height: CGFloat, by extra: CGFloat) -> some View {
        var markings = self
        markings.paint?.underlap = extra
        return
            markings
            .frame(height: height + extra)
            .frame(height: extra, alignment: .bottom)
            .clipped()
    }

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

/// The size and spacing of a painted yard number, shared by both fields. Real numbers are
/// 6 ft tall and 4 ft wide with a 3 ft arrow.
struct YardNumeralMetrics {
    let digitHeight: CGFloat
    let digitWidth: CGFloat
    let arrowLength: CGFloat
    /// From the yard line to the centre of each digit, leaving room for a name tag between.
    let step: CGFloat
    /// From the yard line to the centre of the arrow, a fifth of a yard off the outer digit.
    let arrowStep: CGFloat
    /// The font is sized so its figures stand `digitHeight` tall, then squeezed to width.
    let fontSize: CGFloat
    let squeeze: CGFloat

    init(pointsPerYard: CGFloat) {
        digitHeight = pointsPerYard * 2
        digitWidth = digitHeight * 2 / 3
        arrowLength = pointsPerYard
        step = 14 + digitWidth / 2
        arrowStep = step + digitWidth / 2 + pointsPerYard / 5 + arrowLength / 2
        let unit = UIFont.systemFont(ofSize: 100, weight: .bold)
        fontSize = digitHeight * 100 / unit.capHeight
        let advance = ("0" as NSString).size(withAttributes: [.font: unit]).width
        squeeze = digitWidth / (advance * fontSize / 100)
    }
}

/// The painted field: an end zone in the team's colors with its name, white lines every five
/// yards, hash ticks, numbers only on the tens (one digit each side of the line, both sides of
/// the field) with an arrow toward the nearer goal line, and the blue line of scrimmage.
private struct PaintedFieldMarkings: View {
    let yardScale: FieldYardScale
    let paint: FieldMarkings.Paint

    private let maxYardsEitherSide = 40
    private var metrics: YardNumeralMetrics {
        YardNumeralMetrics(pointsPerYard: yardScale.pointsPerYard)
    }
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
            let goalY = screenY(paint.painting.goalYards)

            ZStack(alignment: .topLeading) {
                grass(width: w, height: h)
                if paint.painting.showsEndZone, goalY > 0, goalY < h {
                    endZone(width: w, height: h, goalY: goalY)
                }
                ZStack(alignment: .topLeading) {
                    ForEach(-maxYardsEitherSide...maxYardsEitherSide, id: \.self) { yard in
                        let y = screenY(yard)
                        // A number reaches past its line, so it is still drawn, cut off,
                        // when the line itself is just outside the card.
                        let reach = metrics.digitWidth * 2 + metrics.arrowLength
                        if paint.painting.yardsFromGoal(yardsFromLine: yard) >= 0,
                            let number = paint.painting.number(yardsFromLine: yard),
                            y >= -reach, y <= h + reach
                        {
                            numerals(number, yard: yard, y: y, width: w)
                        }
                        if y >= 0, y <= h,
                            paint.painting.yardsFromGoal(yardsFromLine: yard) >= 0
                        {
                            // The line of scrimmage draws itself below, over this yard's line.
                            if yard != 0 {
                                if paint.painting.drawsLine(yardsFromLine: yard) {
                                    line(
                                        y: y, width: w,
                                        thickness: yard == paint.painting.goalYards ? 6 : 2.5)
                                } else {
                                    hashes(y: y, width: w)
                                }
                            }
                        }
                    }

                }
                .frame(width: w, height: h, alignment: .topLeading)
                .mask { FieldGrain.wear.resizable(resizingMode: .tile) }
                FieldGrain.blades.resizable(resizingMode: .tile).frame(width: w, height: h)

                // Broadcast graphics, not paint, so it stays clean.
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

    /// The end zone fills the card from the goal line to the edge past it.
    private func endZone(width: CGFloat, height: CGFloat, goalY: CGFloat) -> some View {
        let above = paint.painting.goalIsAbove
        return Canvas { context, size in
            // Below the field, the lettering stays clear of the tab bar and the end zone's own
            // color runs on behind it.
            let painter = EndZonePainter(
                look: paint.look, teamName: paint.teamName, teamId: paint.teamId)
            var rect = CGRect(origin: .zero, size: size)
            if !above {
                if let color = painter.edgeColor(goalIsBelow: above) {
                    context.fill(Path(rect), with: .color(Color(hex: color)))
                }
                rect.size.height = max(0, rect.height - paint.underlap)
            }
            painter.draw(in: context, rect: rect, goalLine: 3, goalIsBelow: above)
        }
        .frame(width: width, height: above ? goalY : height - goalY)
        .offset(y: above ? 0 : goalY)
    }

    /// The two digits of a yard number either side of the line, on both halves of the field,
    /// with the arrow toward the nearer goal line on the goal-line side of the digits.
    @ViewBuilder
    private func numerals(_ number: Int, yard: Int, y: CGFloat, width: CGFloat) -> some View {
        let digits = Array(String(number))
        let metrics = metrics
        let up = paint.painting.arrowPointsUp(yardsFromLine: yard)
        // The defense's line stands over the usual columns on the line of scrimmage, so its
        // numbers sit nearer the sidelines.
        let inset = paint.painting.goalIsAbove ? 0.15 : 0.1
        ForEach([inset, 1 - inset], id: \.self) { fraction in
            let leftSide = fraction < 0.5
            // Left numerals read top to bottom, right ones bottom to top.
            ForEach(Array(digits.enumerated()), id: \.offset) { index, digit in
                let above = leftSide ? index == 0 : index == digits.count - 1
                Text(verbatim: String(digit))
                    .font(.system(size: metrics.fontSize, weight: .bold))
                    .foregroundStyle(numberChalk)
                    .fixedSize()
                    .scaleEffect(x: metrics.squeeze)
                    .rotationEffect(.degrees(leftSide ? 90 : -90))
                    .position(x: width * fraction, y: y + (above ? -metrics.step : metrics.step))
            }
            if let up {
                Triangle()
                    .fill(numberChalk)
                    .frame(width: metrics.arrowLength / 2, height: metrics.arrowLength)
                    .rotationEffect(.degrees(up ? 0 : 180))
                    .position(
                        x: width * fraction, y: y + (up ? -metrics.arrowStep : metrics.arrowStep))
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
