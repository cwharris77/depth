import UIKit

/// Where each player's name goes on the painted field: against the top or the bottom of the
/// dot. Along a tight line, neighbors take opposite sides, so every name can be set at a
/// readable size without pointer lines.
struct FieldNamePlacement: Equatable {
    enum Side { case above, below }

    struct Name: Equatable {
        let side: Side
        /// How far the name slides sideways to stay on the field.
        let shift: CGFloat
        /// Whether the position tag sits a line lower, clear of a neighbor's name.
        var lowersTag = false
        /// Whether it is clear of every other name and dot.
        let fits: Bool
    }

    /// One player to name, at the point its dot is drawn.
    struct Dot {
        let key: String
        let center: CGPoint
        let name: String
    }

    let names: [String: Name]

    static let lineHeight: CGFloat = 16
    private static let edgeMargin: CGFloat = 4
    private static let tagSize = CGSize(width: 22, height: 13)

    static func font(size: CGFloat) -> UIFont {
        .systemFont(ofSize: size, weight: .heavy, width: .condensed)
    }

    static func compute(
        dots: [Dot], dotSize: CGFloat, fieldSize: CGSize, fontSize: CGFloat
    ) -> FieldNamePlacement {
        let font = font(size: fontSize)
        let height = lineHeight * fontSize / 14
        let circles = dots.map { dot in
            CGRect(
                x: dot.center.x - dotSize / 2, y: dot.center.y - dotSize / 2,
                width: dotSize, height: dotSize)
        }
        var placed: [CGRect] = []
        var labels: [CGRect] = []
        var names: [String: Name] = [:]
        let order = dots.indices.filter { !dots[$0].name.isEmpty }.sorted {
            let (a, b) = (dots[$0].center, dots[$1].center)
            return abs(a.y - b.y) > dotSize / 2 ? a.y < b.y : a.x < b.x
        }
        for index in order {
            let dot = dots[index]
            let width = ceil((dot.name as NSString).size(withAttributes: [.font: font]).width)
            let half = width / 2 + edgeMargin
            let x = max(half, min(fieldSize.width - half, dot.center.x))

            func rects(_ side: Side) -> [CGRect] {
                let bottom = dot.center.y + dotSize / 2 + 1
                let nameTop = side == .below ? bottom : dot.center.y - dotSize / 2 - 1 - height
                let tagTop = side == .below ? bottom + height : bottom
                return [
                    // Padded, so two names never read as one word.
                    CGRect(x: x - width / 2 - 2, y: nameTop, width: width + 4, height: height),
                    CGRect(
                        x: dot.center.x - tagSize.width / 2, y: tagTop,
                        width: tagSize.width, height: tagSize.height),
                ]
            }
            /// The area covered on other dots and names, plus anything off the field.
            func overlap(_ side: Side) -> CGFloat {
                rects(side).reduce(0) { total, rect in
                    let others =
                        circles.enumerated().filter { $0.offset != index }.map(\.element) + placed
                    let covered = others.reduce(CGFloat(0)) { sum, other in
                        let shared = rect.intersection(other)
                        return shared.isNull ? sum : sum + shared.width * shared.height
                    }
                    let outside = max(0, -rect.minY) + max(0, rect.maxY - fieldSize.height)
                    return total + covered + outside * rect.width
                }
            }
            let below = overlap(.below)
            let above = below > 0 ? overlap(.above) : 0
            let side: Side = below <= above ? .below : .above
            placed += side == .below ? rects(side) : [rects(side)[0]]
            labels.append(rects(side)[0])
            names[dot.key] = Name(
                side: side, shift: x - dot.center.x, fits: min(below, above) < 12)
        }
        // A tag under a dot whose name is above joins the row of tags below its neighbors'
        // names when one of those names reaches under it.
        for dot in dots where names[dot.key]?.side == .above {
            let tag = CGRect(
                x: dot.center.x - tagSize.width / 2, y: dot.center.y + dotSize / 2 + 1,
                width: tagSize.width, height: tagSize.height)
            names[dot.key]?.lowersTag = labels.contains { $0.intersects(tag) }
        }
        return FieldNamePlacement(names: names)
    }
}
