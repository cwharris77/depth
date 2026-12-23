import CoreGraphics
import Testing
import UIKit

@testable import Depth

@MainActor
@Suite struct TeamArtTests {
    private static let looks = TeamLookTests.homeColors.map { id, primary, secondary, accent in
        TeamLook(
            colors: JerseyColors(primary: primary, secondary: secondary, accent: accent),
            teamId: id)
    }

    private func request(
        _ look: TeamLook, _ surface: ArtSurface, teamId: String? = nil
    ) -> TeamArtRenderer.Request {
        let canvas = surface.canvas
        let size = CGSize(width: canvas.width, height: canvas.height)
        return TeamArtRenderer.Request(
            teamId: teamId ?? look.teamId ?? "", surface: surface,
            ground: surface == .uniformCard
                ? .flat(look.surface)
                : .lit(highlight: look.highlight, surface: look.surface, page: look.page),
            surfaceHex: look.surface, size: size, artHeight: size.height, scale: 1)
    }

    @Test func everyTeamHasArtOfItsOwn() {
        #expect(Set(TeamArt.byTeam.keys) == Set(TeamLookTests.homeColors.map(\.0)))
        for (team, art) in TeamArt.byTeam {
            for surface in ArtSurface.allCases {
                #expect(!art.layers(for: surface).isEmpty, "\(team) \(surface)")
                for case .image(let image, _) in art.layers(for: surface) {
                    #expect(image.teamId == team, "\(image) on \(team)")
                }
            }
        }
    }

    @Test func everyDrawingIsReadable() {
        #expect(TeamArtFile.names == Set(TeamImage.allCases.map(\.rawValue)))
        for image in TeamImage.allCases {
            let groups = TeamArtFile.groups(image)
            #expect(!groups.isEmpty, "\(image)")
            for shape in groups.flatMap(\.s) {
                #expect(TeamArtFile.path(from: shape.d) != nil, "\(image)")
                #expect(
                    shape.f == "surface" || shape.f.wholeMatch(of: /#[0-9A-F]{6}/) != nil,
                    "\(image) \(shape.f)")
            }
        }
    }

    @Test func pathReaderRejectsWhatItCannotDraw() {
        #expect(TeamArtFile.path(from: "M0 0L10 0L10 -5.5Z")?.boundingBox.height == 5.5)
        for source in ["", "M0", "L1 1", "M0 0Q1 1 2 2", "M0 0H4"] {
            #expect(TeamArtFile.path(from: source) == nil, "\(source)")
        }
    }

    /// White text reads at 4.5:1 or better on every pixel of every team's art, and unselected
    /// labels do too.
    @Test(arguments: ArtSurface.allCases)
    func textReadsOnTheLightestPixel(_ surface: ArtSurface) throws {
        for look in Self.looks {
            let image = try #require(TeamArtRenderer.draw(request(look, surface)))
            let lightest = try Self.pixels(of: image).lightest
            #expect(contrastRatio("#FFFFFF", lightest) >= 4.5, "\(look.teamId ?? "") \(lightest)")
            #expect(contrastRatio(look.artMutedText, lightest) >= 4.5, "\(look.teamId ?? "")")
        }
    }

    /// Every team's art shows against its own ground.
    @Test(arguments: ArtSurface.allCases)
    func artIsVisible(_ surface: ArtSurface) throws {
        for look in Self.looks {
            let art = try #require(TeamArtRenderer.draw(request(look, surface)))
            #expect(try Self.pixels(of: art).distinct > 40, "\(look.teamId ?? "") \(surface)")
        }
    }

    @Test func unknownTeamKeepsThePlainGround() {
        #expect(TeamArtRenderer.draw(request(Self.looks[0], .header, teamId: "unknown")) == nil)
    }

    /// The lightest color in the image, and how many different ones it has.
    private static func pixels(of image: CGImage) throws -> (lightest: String, distinct: Int) {
        let data = try #require(image.dataProvider?.data as Data?)
        var seen = Set<Int>()
        for i in stride(from: 0, to: data.count - 3, by: 4) {
            seen.insert(Int(data[i]) << 16 | Int(data[i + 1]) << 8 | Int(data[i + 2]))
        }
        let lightest = seen.map { String(format: "#%06X", $0) }
            .max { relativeLuminance($0) < relativeLuminance($1) }
        return (try #require(lightest), seen.count)
    }
}
