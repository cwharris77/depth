import CoreGraphics
import Testing
import UIKit

@testable import Depth

/// Every formation the field can draw, with long names, at phone-sized fields: each player is
/// named and nothing drawn for one player covers anything drawn for another.
@Suite struct FieldNameOverlapTests {
    private static let names = [
        "Smith-Njigba", "Leighton Vander Esch", "Lindstrom", "Westbrook-Ikhine", "Perkins Jr.",
        "Henderson", "Terrell Jr.", "Christensen", "Okwuegbunam", "Pearce Jr.", "McGlinchey",
    ]
    private static let sizes = [
        CGSize(width: 375, height: 560), CGSize(width: 402, height: 620),
        CGSize(width: 402, height: 714), CGSize(width: 440, height: 790),
    ]
    /// The default text size and a large one short of the accessibility sizes.
    private static let textScales: [CGFloat] = [1, 1.3]

    private static func slots(_ formation: [FormationSlot]) -> [RenderSlot] {
        formation.enumerated().map { index, slot in
            RenderSlot(
                key: slot.id, x: slot.x, y: slot.y, label: slot.label,
                player: Player(
                    id: slot.id, name: names[index % names.count], position: slot.position,
                    depthRank: 1, number: index),
                onLine: slot.onLine)
        }
    }

    private struct Box {
        let owner: String
        let kind: String
        let rect: CGRect
    }

    private static func problems(
        _ slots: [RenderSlot], unit: Depth.Unit, size: CGSize, textScale: CGFloat
    )
        -> [String]
    {
        let layout = DepthChartFieldLayout.compute(
            slots: slots, fieldSize: size, fillWidth: unit == .offense,
            zoomToUnit: unit != .offense,
            goalYardsBehind: unit == .defense ? FieldPainting(unit: .defense).lineOfScrimmage : nil,
            textScale: textScale)
        let tagFont = UIFont.systemFont(ofSize: 11 * textScale, weight: .semibold)
        var boxes: [Box] = []
        for slot in slots {
            guard let p = layout.positions[slot.key], let player = slot.player else {
                return ["\(slot.key) has no position"]
            }
            let dot = CGPoint(
                x: p.x,
                y: p.y
                    + DepthChartFieldLayout.lineOffset(
                        y: slot.y, onLine: slot.onLine, dotSize: layout.dotSize))
            let tagTop = dot.y + layout.dotSize / 2 + DepthChartFieldLayout.labelTopGap
            let tagWidth = (slot.label as NSString).size(withAttributes: [.font: tagFont]).width
            let name = formatLastName(player.name)
            let nameWidth = (name as NSString).size(withAttributes: [
                .font: UIFont.systemFont(
                    ofSize: DepthChartFieldLayout.nameFontSize * textScale, weight: .bold)
            ]).width
            boxes.append(
                Box(
                    owner: slot.key, kind: "dot",
                    rect: CGRect(
                        x: dot.x - layout.dotSize / 2, y: dot.y - layout.dotSize / 2,
                        width: layout.dotSize, height: layout.dotSize)))
            boxes.append(
                Box(
                    owner: slot.key, kind: "tag",
                    rect: CGRect(
                        x: dot.x - tagWidth / 2, y: tagTop, width: tagWidth, height: 13 * textScale)
                ))
            if let callout = layout.nameCallouts[slot.key] {
                boxes.append(
                    Box(
                        owner: slot.key, kind: "name",
                        rect: CGRect(
                            x: callout.x - nameWidth / 2 - 6, y: callout.y - 7.5 * textScale,
                            width: nameWidth + 12, height: 15 * textScale)))
            } else {
                boxes.append(
                    Box(
                        owner: slot.key, kind: "name",
                        rect: CGRect(
                            x: dot.x - nameWidth / 2, y: tagTop + 15 * textScale, width: nameWidth,
                            height: 11 * textScale)))
            }
        }
        // Every player hurt and wearing the role patch, which is more than a real field shows.
        for slot in slots {
            guard let dot = boxes.first(where: { $0.owner == slot.key && $0.kind == "dot" })?.rect
            else { continue }
            let center = CGPoint(x: dot.midX, y: dot.midY)
            let patch = layout.dotSize * DepthChartFieldLayout.rolePatchScale
            boxes.append(
                Box(
                    owner: slot.key, kind: "injury",
                    rect: DepthChartFieldLayout.markRect(
                        CGSize(width: 15, height: 13), isTop: true, isLeading: false,
                        center: center,
                        dotSize: layout.dotSize)))
            boxes.append(
                Box(
                    owner: slot.key, kind: "role",
                    rect: DepthChartFieldLayout.markRect(
                        CGSize(width: patch, height: patch), isTop: false, isLeading: false,
                        center: center,
                        dotSize: layout.dotSize)))
        }
        let field = CGRect(origin: .zero, size: size)
        var problems: [String] = []
        for (i, a) in boxes.enumerated() {
            if !field.contains(a.rect) { problems.append("\(a.owner) \(a.kind) off field") }
            for b in boxes.dropFirst(i + 1) where b.owner != a.owner {
                // Half a point of slack: edges that merely touch are not an overlap.
                if a.rect.insetBy(dx: 0.5, dy: 0.5).intersects(b.rect.insetBy(dx: 0.5, dy: 0.5)) {
                    problems.append("\(a.owner) \(a.kind) × \(b.owner) \(b.kind)")
                }
            }
        }
        return problems
    }

    private func check(_ formation: [FormationSlot], unit: Depth.Unit, _ context: String) {
        for size in Self.sizes {
            for textScale in Self.textScales {
                let problems = Self.problems(
                    Self.slots(formation), unit: unit, size: size, textScale: textScale)
                #expect(
                    problems.isEmpty,
                    "\(context) \(Int(size.width))x\(Int(size.height)) @\(textScale): \(problems)")
            }
        }
    }

    @Test func everyDefenseNamesEveryPlayerWithoutOverlap() {
        for dl in 0...5 {
            for lb in 0...5 {
                let db = 11 - dl - lb
                guard (2...8).contains(db) else { continue }
                check(
                    buildRealDefenseFormation("\(dl)-\(lb)-\(db)"), unit: .defense,
                    "\(dl)-\(lb)-\(db)")
            }
        }
        check(baseDefense, unit: .defense, "base")
    }

    @Test func everyOffenseNamesEveryPlayerWithoutOverlap() {
        for alignment in ["UNDER CENTER", "SHOTGUN", "PISTOL", "I_FORM", "SINGLEBACK", "EMPTY"] {
            for code in ["00", "01", "02", "03", "10", "11", "12", "13", "20", "21", "22"] {
                check(
                    buildRealFormation(alignment: alignment, code: code), unit: .offense,
                    "\(alignment) \(code)")
            }
        }
        check(offenseFormation, unit: .offense, "base")
    }
}
