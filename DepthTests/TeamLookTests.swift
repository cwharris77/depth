import Testing

@testable import Depth

private func look(_ team: String, _ primary: String, _ secondary: String, _ accent: String)
    -> TeamLook
{
    TeamLook(
        colors: JerseyColors(primary: primary, secondary: secondary, accent: accent),
        teamId: team)
}

@Suite struct TeamLookTests {
    @Test func brightTeamUsesItsBrightColor() {
        let seahawks = look("seahawks", "#24293C", "#69BE28", "#A5ACAF")
        #expect(seahawks.bright == "#69BE28")
    }

    @Test func plainTeamsUseTheirLightColor() {
        #expect(look("colts", "#002C5F", "#A2AAAD", "#A2AAAD").bright == "#FFFFFF")
        let raiders = look("raiders", "#000000", "#A5ACAF", "#A5ACAF")
        #expect(raiders.bright == "#C4CACE")
    }

    /// The selected-tab color on each design board, whatever the kit's own colors are.
    @Test func brightColorMatchesTheBoards() {
        let boards: [(String, String, String, String, String)] = [
            ("seahawks", "#24293C", "#69BE28", "#A5ACAF", "#69BE28"),
            ("bills", "#00338D", "#C60C30", "#C60C30", "#1F5CF0"),
            ("colts", "#002C5F", "#A2AAAD", "#A2AAAD", "#FFFFFF"),
            ("raiders", "#000000", "#A5ACAF", "#A5ACAF", "#C4CACE"),
        ]
        for (id, p, s, a, expected) in boards {
            #expect(look(id, p, s, a).bright == expected, "\(id)")
        }
    }

    @Test func headerTextureKeepsWhiteTextReadable() {
        for (team, stripe) in UniformStripes.byTeam {
            for hex in stripe.segments.compactMap(\.hex) {
                for ground in ["#000000", "#1A1A1A", "#262626", "#454545"] {
                    let shown = TeamLook.scrimmed(hex, over: ground)
                    #expect(contrastRatio("#FFFFFF", shown) >= 4.5, "\(team) \(hex) on \(ground)")
                }
            }
        }
    }

    @Test func surfaceIsDarkAndKeepsTheTeamHue() {
        let dolphins = look("dolphins", "#008E97", "#FC4C02", "#FC4C02")
        #expect(relativeLuminance(dolphins.surface) <= 0.06)
        #expect(dolphins.surface != darkBackgroundHex)
    }

    @Test func whiteBodyFallsBackToTheContrastColor() {
        let awayColts = look("colts", "#FFFFFF", "#002C5F", "#A2AAAD")
        #expect(awayColts.surface == "#002C5F")
    }

    @Test func labelOnBrightIsReadable() {
        for (id, p, s, a) in [
            ("seahawks", "#24293C", "#69BE28", "#A5ACAF"),
            ("colts", "#002C5F", "#A2AAAD", "#A2AAAD"),
            ("chiefs", "#E31837", "#FFB81C", "#FFB81C"),
        ] {
            let l = look(id, p, s, a)
            #expect(contrastRatio(l.onBright, l.bright) >= 4.5)
        }
    }

    @Test func stripesComeFromTheCatalogUnits() {
        #expect(
            look("packers", "#203731", "#FFB612", "#FFB612").stripe?.totalUnits == 16 + 3 + 11 + 3
                + 16)
        #expect(look("cardinals", "#97233F", "#FFFFFF", "#000000").stripe == nil)
        #expect(look("colts", "#002C5F", "#A2AAAD", "#A2AAAD").stripe?.segments.count == 3)
    }

    @Test func everyTeamHasAStripeOrIsPlainOnPurpose() {
        let plain: Set<String> = ["bengals", "cardinals", "chargers", "jaguars", "ravens"]
        let all: Set<String> = [
            "49ers", "bears", "bengals", "bills", "broncos", "browns", "buccaneers", "cardinals",
            "chargers", "chiefs", "colts", "commanders", "cowboys", "dolphins", "eagles",
            "falcons", "giants", "jaguars", "jets", "lions", "packers", "panthers", "patriots",
            "raiders", "rams", "ravens", "saints", "seahawks", "steelers", "texans", "titans",
            "vikings",
        ]
        #expect(Set(UniformStripes.byTeam.keys) == all.subtracting(plain))
        for (team, stripe) in UniformStripes.byTeam {
            #expect(stripe.totalUnits > 0, "\(team)")
            #expect(stripe.segments.allSatisfy { $0.units > 0 }, "\(team)")
        }
    }

    @Test func panthersFanIsSilverAroundABlackWedge() {
        let panthers = UniformStripes.byTeam["panthers"]
        #expect(panthers?.segments.map(\.units) == [11, 24, 11])
        #expect(panthers?.segments.map(\.hex) == ["#A5ACAF", "#101820", "#A5ACAF"])
    }
}
