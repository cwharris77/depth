import CoreGraphics
import Testing

@testable import Depth

@Suite struct FieldNamePlacementTests {
    private let field = CGSize(width: 402, height: 520)

    private func place(_ dots: [(String, CGFloat, CGFloat)]) -> [String: FieldNamePlacement.Name] {
        FieldNamePlacement.compute(
            dots: dots.map { .init(key: $0.0, center: CGPoint(x: $0.1, y: $0.2), name: $0.0) },
            dotSize: 32, fieldSize: field, fontSize: 14
        ).names
    }

    @Test func aNameWithRoomSitsUnderItsDot() {
        let name = place([("Darnold", 200, 300)])["Darnold"]
        #expect(name == .init(side: .below, shift: 0, fits: true))
    }

    @Test func neighborsOnATightLineTakeOppositeSides() {
        let line = ["Dawkins", "Anderson", "McGovern", "Torrence", "Brown", "Kincaid"]
        let names = place(line.enumerated().map { ($1, 110 + 34 * CGFloat($0), 260) })
        #expect(names.count == line.count)
        for (a, b) in zip(line, line.dropFirst()) {
            #expect(names[a]?.side != names[b]?.side, "\(a) and \(b)")
        }
        #expect(names["Anderson"]?.lowersTag == true)
    }

    @Test func aLongNameAtTheSidelineSlidesOntoTheField() {
        let shift = place([("Smith-Njigba", 20, 260)])["Smith-Njigba"]?.shift ?? 0
        #expect(shift > 0)
    }
}
