import SwiftUI
import Testing

@testable import Depth

@Suite struct EndZoneTests {
    /// Teams that keep the plain end zone.
    private static let plain: Set<String> = [
        "bears", "bills", "buccaneers", "jaguars", "packers", "panthers", "titans",
    ]
    private static let teams = plain.union([
        "49ers", "bengals", "broncos", "browns", "cardinals", "chargers", "chiefs", "colts",
        "commanders", "cowboys", "dolphins", "eagles", "falcons", "giants", "jets", "lions",
        "patriots", "raiders", "rams", "ravens", "saints", "seahawks", "steelers", "texans",
        "vikings",
    ])

    @Test func everyTeamHasACompleteSpecOrThePlainEndZone() {
        #expect(Self.teams.count == 32)
        #expect(Self.teams.subtracting(EndZoneSpec.byTeam.keys) == Self.plain)
        #expect(Set(EndZoneSpec.byTeam.keys).isSubset(of: Self.teams))
        for id in Self.teams {
            #expect((EndZoneArt.spec(teamId: id) == nil) == Self.plain.contains(id), "\(id)")
        }
        #expect(EndZoneArt.spec(teamId: nil) == nil)
    }

    @Test(arguments: EndZoneSpec.byTeam.keys.sorted())
    func everyLayerIsDrawableInsideTheBand(_ team: String) throws {
        let spec = try #require(EndZoneSpec.byTeam[team])
        let band = CGRect(
            x: 0, y: 0, width: EndZoneSpec.artWidth, height: EndZoneSpec.artHeight
        ).insetBy(dx: -2, dy: -2)
        for end in EndZoneSpec.End.allCases {
            let paint = spec.paint(for: end)
            #expect(!paint.layers.isEmpty)
            for hex in [paint.ground].compactMap({ $0 })
                + paint.layers.flatMap({ [$0.fill, $0.outline].compactMap { $0 } })
            {
                #expect(hex.wholeMatch(of: /#[0-9A-F]{6}/) != nil, "\(hex)")
            }
            for layer in paint.layers {
                let art = try #require(EndZoneArt.paths[layer.art], "\(layer.art)")
                let path = layer.placement.map { art.applying($0.transform) } ?? art
                #expect(band.contains(path.boundingRect), "\(layer.art)")
                // A shape traced inside out covers the whole band except its lettering.
                #expect(
                    layer.fillsBand || path.boundingRect.height < EndZoneSpec.artHeight,
                    "\(layer.art)")
            }
        }
    }

    @Test func everyShapeIsUsed() {
        let used = EndZoneSpec.byTeam.values.flatMap { spec in
            EndZoneSpec.End.allCases.flatMap { spec.paint(for: $0).layers.map(\.art) }
        }
        #expect(Set(EndZoneArt.paths.keys) == Set(used))
    }

    @Test func onlyTeamsWithTwoDesignsDifferBetweenEnds() {
        let two = EndZoneSpec.byTeam.filter {
            $0.value.paint(for: .near) != $0.value.paint(for: .far)
        }
        #expect(Set(two.keys) == ["raiders", "ravens", "steelers"])
    }

    @Test func theGroundRunsOnPastTheBandUnlessItsEdgeIsGrass() {
        let colors = JerseyColors(primary: "#0B162A", secondary: "#C83803", accent: "#C83803")
        func edge(_ id: String, _ goalIsBelow: Bool) -> String? {
            EndZonePainter(look: TeamLook(colors: colors, teamId: id), teamName: "", teamId: id)
                .edgeColor(goalIsBelow: goalIsBelow)
        }
        #expect(edge("raiders", true) == "#000000")
        #expect(edge("raiders", false) == "#A5ACAF")
        #expect(edge("rams", false) == nil)
        #expect(edge("commanders", false) == nil)
        #expect(edge("bears", false) == TeamLook(colors: colors, teamId: "bears").surface)
    }

    @Test func malformedArtIsRejected() {
        #expect(EndZoneArt.path(from: "M0 0L10 0L10 10Z") != nil)
        #expect(EndZoneArt.path(from: "M0 0L10") == nil)
        #expect(EndZoneArt.path(from: "Q0 0 1 1") == nil)
        #expect(EndZoneArt.path(from: "") == nil)
    }

    @Test func letteringStretchesByAtMostAQuarter() {
        for size in [CGSize(width: 390, height: 57), CGSize(width: 320, height: 100)] {
            let fit = EndZonePainter.fit(in: size)
            #expect(fit.width * EndZoneSpec.artWidth <= size.width + 0.01)
            #expect(fit.height * EndZoneSpec.artHeight <= size.height + 0.01)
            #expect(fit.width / fit.height <= 1.2501 && fit.height / fit.width <= 1.2501)
        }
    }
}
