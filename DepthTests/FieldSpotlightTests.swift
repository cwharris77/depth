import CoreGraphics
import Testing

@testable import Depth

private let field = CGSize(width: 393, height: 300)

private func away(_ x: CGFloat, _ y: CGFloat, offense: Bool) -> CGSize {
    FieldSpotlight.outgoingOffset(
        from: CGPoint(x: x, y: y), in: field, dotSize: 32, isOffense: offense)
}

@Test func aPlayerWhoLeftStandsBehindHisSideOfTheBall() {
    let tackle = away(125, 172, offense: true)
    #expect(tackle.width == 0 && tackle.height > 0)
    let lineman = away(164, 179, offense: false)
    #expect(lineman.width == 0 && lineman.height < 0)
}

@Test func aPlayerWhoLeftStepsAsideWhereTheFieldEnds() {
    let quarterback = away(195, 234, offense: true)
    #expect(quarterback.height == 0 && quarterback.width < 0)
    let back = away(229, 234, offense: true)
    #expect(back.height == 0 && back.width > 0)
    let leftCorner = away(39, 85, offense: false)
    #expect(leftCorner.height == 0 && leftCorner.width > 0)
    let freeSafety = away(259, 27, offense: false)
    #expect(freeSafety.height == 0 && freeSafety.width < 0)
}

@Test func namesAtTheSidelinesRunInward() {
    #expect(FieldSpotlight.labelAlignment(at: 20, in: field) == .leading)
    #expect(FieldSpotlight.labelAlignment(at: 196, in: field) == .center)
    #expect(FieldSpotlight.labelAlignment(at: 373, in: field) == .trailing)
}
