import SwiftUI

/// A football field seen from the side: two end zones, the yard lines and the hash marks.
/// SF Symbols has no gridiron; its field is a soccer pitch.
struct GridironIcon: View {
    var color: Color

    var body: some View {
        Canvas { context, size in
            let line = size.height * 0.06
            let outer = CGRect(origin: .zero, size: size).insetBy(dx: line / 2, dy: line / 2)
            let corner = CGSize(width: line * 2, height: line * 2)
            let border = Path(roundedRect: outer, cornerSize: corner)
            let zone = outer.width * 0.14

            var zones = context
            zones.clip(to: border)
            for x in [outer.minX, outer.maxX - zone] {
                let endZone = CGRect(x: x, y: outer.minY, width: zone, height: outer.height)
                zones.fill(Path(endZone), with: .color(color))
            }

            let play = outer.width - zone * 2
            var marks = Path()
            for step in 1..<5 {
                let x = outer.minX + zone + play * CGFloat(step) / 5
                marks.move(to: CGPoint(x: x, y: outer.minY))
                marks.addLine(to: CGPoint(x: x, y: outer.maxY))
            }
            context.stroke(marks, with: .color(color), lineWidth: line / 2)

            var hashes = Path()
            for step in 0..<15 where step % 3 != 0 {
                let x = outer.minX + zone + play * CGFloat(step) / 15
                for y in [0.34, 0.66] {
                    let middle = outer.minY + outer.height * y
                    hashes.move(to: CGPoint(x: x, y: middle - line))
                    hashes.addLine(to: CGPoint(x: x, y: middle + line))
                }
            }
            context.stroke(hashes, with: .color(color), lineWidth: line / 2)
            context.stroke(border, with: .color(color), lineWidth: line)
        }
        .aspectRatio(1.9, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
