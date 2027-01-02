import Foundation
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
    @MainActor @Test func pastTeamLookSurvivesSubpageChangesAndRestoresOnBack() {
        let store = CurrentTeamStore()
        let ravens = look("ravens", "#241773", "#000000", "#9E7C0C")
        let patriots = look("patriots", "#002244", "#C60C30", "#B0B7BC")
        let profile = UUID()
        let pastTeam = UUID()
        let stats = UUID()

        store.showPage(look: ravens, from: profile)
        store.showPage(look: nil, from: pastTeam)
        store.updatePage(look: patriots, from: pastTeam)
        #expect(store.visiblePageLook == patriots)

        store.showPage(look: patriots, from: stats)
        store.updatePage(look: ravens, from: profile)
        #expect(store.visiblePageLook == patriots)
        store.hidePage(from: stats)
        #expect(store.visiblePageLook == patriots)

        // A delayed disappearance or color update cannot overwrite the returning page.
        store.showPage(look: ravens, from: profile)
        store.hidePage(from: pastTeam)
        store.updatePage(look: patriots, from: pastTeam)
        #expect(store.visiblePageLook == ravens)
        store.hidePage(from: profile)
        #expect(store.visiblePageLook == nil)
    }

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

    /// Every team's home colors, as the team list carries them.
    static let homeColors: [(String, String, String, String)] = [
        ("cardinals", "#97233F", "#000000", "#FFB612"),
        ("falcons", "#A71930", "#000000", "#000000"),
        ("ravens", "#241773", "#000000", "#9E7C0C"),
        ("bills", "#00338D", "#C60C30", "#C60C30"),
        ("panthers", "#0085CA", "#101820", "#101820"),
        ("bears", "#0B162A", "#C83803", "#C83803"),
        ("bengals", "#FB4F14", "#000000", "#000000"),
        ("browns", "#311D00", "#FF3C00", "#FF3C00"),
        ("cowboys", "#003594", "#869397", "#869397"),
        ("broncos", "#FB4F14", "#002244", "#002244"),
        ("lions", "#0076B6", "#B0B7BC", "#B0B7BC"),
        ("packers", "#203731", "#FFB612", "#FFB612"),
        ("texans", "#03202F", "#A71930", "#A71930"),
        ("colts", "#002C5F", "#A2AAAD", "#A2AAAD"),
        ("jaguars", "#006778", "#D7A22A", "#D7A22A"),
        ("chiefs", "#E31837", "#FFB81C", "#FFB81C"),
        ("raiders", "#000000", "#A5ACAF", "#A5ACAF"),
        ("rams", "#003594", "#FFA300", "#FFA300"),
        ("chargers", "#0080C6", "#FFC20E", "#FFC20E"),
        ("dolphins", "#008E97", "#FC4C02", "#FC4C02"),
        ("vikings", "#4F2683", "#FFC62F", "#FFC62F"),
        ("patriots", "#002244", "#C60C30", "#B0B7BC"),
        ("saints", "#D3BC8D", "#101820", "#101820"),
        ("giants", "#0B2265", "#A71930", "#A71930"),
        ("jets", "#125740", "#FFFFFF", "#FFFFFF"),
        ("eagles", "#004C54", "#A5ACAF", "#A5ACAF"),
        ("steelers", "#FFB612", "#101820", "#101820"),
        ("49ers", "#AA0000", "#B3995D", "#B3995D"),
        ("seahawks", "#002244", "#69BE28", "#A5ACAF"),
        ("buccaneers", "#D50A0A", "#34302B", "#FF7900"),
        ("titans", "#0C2340", "#4B92DB", "#4B92DB"),
        ("commanders", "#5A1414", "#FFB612", "#FFB612"),
    ]

    /// White, primary and unselected text all read on the lightest point of the header, and
    /// the app's faint text reads on the page below it.
    @Test func textReadsOnEveryTeamsGround() {
        #expect(Self.homeColors.count == 32)
        for (id, p, s, a) in Self.homeColors {
            let l = look(id, p, s, a)
            for text in ["#FFFFFF", "#F0F4FF", l.mutedText] {
                for ground in [l.lightestGround, l.highlight, l.surface, l.page] {
                    #expect(contrastRatio(text, ground) >= 4.5, "\(id) \(text) on \(ground)")
                }
            }
            for glyph in [p, s, a].map(l.headerGlyph) {
                #expect(contrastRatio(glyph, l.surface) >= 3, "\(id) \(glyph)")
            }
            for glyph in [p, s, a].map(l.artGlyph) {
                #expect(contrastRatio(glyph, TeamLook.lightestArt) >= 3, "\(id) \(glyph) on art")
            }
            #expect(contrastRatio("#8A9199", l.page) >= 4.5, "\(id) faint text on \(l.page)")
            #expect(contrastRatio(l.underline, l.surface) >= 3, "\(id) underline")
        }
    }

    /// The colors the sheets, settings and archive are built from read on both of their grounds.
    @Test func chromeReadsOnEveryTeamsPageAndCard() {
        for (id, p, s, a) in Self.homeColors {
            let l = look(id, p, s, a)
            for ground in [l.page, l.card] {
                #expect(contrastRatio(l.brightMark, ground) >= 4.5, "\(id) mark on \(ground)")
                #expect(contrastRatio(l.mutedText, ground) >= 4.5, "\(id) text on \(ground)")
            }
            for text in ["#DFE5F0", l.ownRowMark] {
                #expect(contrastRatio(text, l.ownRow) >= 4.5, "\(id) \(text) on its own row")
            }
            #expect(contrastRatio(l.onBright, l.bright) >= 4.5, "\(id) label on bright")
            #expect(contrastRatio(l.brightOnSurface, l.surface) >= 4.5, "\(id) card number")
            for (other, p, s, a) in Self.homeColors {
                let mark = l.readable(look(other, p, s, a).brightMark)
                #expect(contrastRatio(mark, l.card) >= 4.5, "\(other) on \(id)")
            }
            #expect(contrastRatio("#FFFFFF", l.switchOn) >= 2, "\(id) knob on \(l.switchOn)")
            #expect(contrastRatio(l.switchOn, l.card) >= 1.5, "\(id) switch on \(l.card)")
        }
    }

    /// Status reds read on the page, a card and a striped table row over the lightest art, and
    /// the header's own version reads on its lit corner.
    @Test func resultsReadOnTeamArt() {
        for status in ["#30D158", "#EF5350"] {
            #expect(contrastRatio(TeamLook.neutral.artText(status), TeamLook.lightestArt) >= 4.5)
        }
    }

    /// The gray figures of an inset table read on its stripes and stay apart from the white ones.
    @Test func insetFiguresReadAndStaySecondary() {
        #expect(contrastRatio(TeamLook.insetMutedText, TeamLook.stripedInset) >= 4.5)
        #expect(contrastRatio(TeamLook.insetMutedText, "#F0F4FF") >= 1.8)
    }

    @Test func statusTextReadsOnEveryTeamsPanels() {
        for (id, p, s, a) in Self.homeColors {
            let l = look(id, p, s, a)
            for red in ["#FF6B6B", "#EF5350"] {
                for ground in [l.page, l.card, TeamLook.stripedInset] {
                    #expect(contrastRatio(l.statusText(red), ground) >= 4.5, "\(id) on \(ground)")
                }
                #expect(contrastRatio(l.headerText(red), l.lightestGround) >= 4.5, "\(id) header")
            }
            #expect(contrastRatio(l.mutedText, TeamLook.stripedInset) >= 4.5, "\(id) table row")
        }
    }

    /// Game cards are painted in the opponent's raw color, and the next game in it darkened.
    @Test func gameCardLabelsReadOnEveryOpponent() {
        for (id, p, _, _) in Self.homeColors {
            #expect(contrastRatio(TeamLook.label(on: p), p) >= 4.5, "\(id) label on \(p)")
            #expect(contrastRatio("#FFFFFF", TeamLook.groundForWhiteText(p)) >= 4.5, "\(id)")
        }
    }

    @Test func neutralLookIsNavyAndWhiteWithRedControls() {
        let look = TeamLook.neutral
        #expect(look.page == "#01264F")
        #expect(look.bright == "#FFFFFF")
        #expect(look.underline == "#FFFFFF")
        #expect(contrastRatio(look.onBright, look.bright) >= 4.5)
        #expect(look.leagueRed == "#D50A0A")
        #expect(look.switchOn == look.leagueRed)
        #expect(contrastRatio("#FFFFFF", look.switchOn) >= 3)
        let team = TeamLook(
            colors: JerseyColors(primary: "#002244", secondary: "#69BE28", accent: "#A5ACAF"),
            teamId: nil)
        #expect(team.leagueRed == nil)
    }

    /// With the look off, every chrome color is the token the screens used before it.
    @Test func chromeWithoutALookIsTheClassicTokens() {
        let chrome = DepthChrome(look: nil)
        #expect(chrome.ground == DesignTokens.Colors.bg)
        #expect(chrome.card == DesignTokens.Colors.surfaceCard)
        #expect(chrome.fill == DesignTokens.Colors.accent)
        #expect(chrome.onFill == DesignTokens.Colors.onAccent)
        #expect(chrome.mark == DesignTokens.Colors.accent)
        #expect(chrome.switchOn == DesignTokens.Colors.switchOn)
        #expect(chrome.mutedText == DesignTokens.Colors.textMuted)
        #expect(chrome.faintText == DesignTokens.Colors.textFaint)
        #expect(chrome.faintestText == DesignTokens.Colors.textFaintest)
        #expect(chrome.artMutedText == DesignTokens.Colors.textMuted)
        #expect(chrome.artFaintText == DesignTokens.Colors.textFaint)
        #expect(chrome.insetMutedText == DesignTokens.Colors.textMuted)
        #expect(chrome.artWin == DesignTokens.Colors.statusWin)
        #expect(chrome.artInjured == DesignTokens.Colors.statusInjured)
        #expect(chrome.danger == DesignTokens.Colors.danger)
        #expect(chrome.headerDanger == DesignTokens.Colors.danger)
        #expect(chrome.injured == DesignTokens.Colors.statusInjured)
        #expect(chrome.listRow == nil)
    }

    /// The ground on each design board, whichever kit is picked.
    @Test func surfaceMatchesTheBoards() {
        #expect(look("seahawks", "#24293C", "#69BE28", "#A5ACAF").surface == "#0B2545")
        #expect(look("seahawks", "#FFFFFF", "#002244", "#69BE28").surface == "#0B2545")
        #expect(look("bills", "#00338D", "#C60C30", "#C60C30").surface == "#0A3A96")
        #expect(look("colts", "#002C5F", "#A2AAAD", "#A2AAAD").surface == "#002C5F")
        #expect(look("raiders", "#000000", "#A5ACAF", "#A5ACAF").surface == "#0B0C0E")
    }

    /// Buffalo's white is edged in red; Seattle's green runs above silver.
    @Test func trimPairsTwoUniformColors() {
        #expect(
            look("bills", "#00338D", "#C60C30", "#C60C30").trim.segments.map(\.hex)
                == ["#C60C30", "#FFFFFF", "#C60C30"])
        #expect(
            look("seahawks", "#002244", "#69BE28", "#A5ACAF").trim.segments.map(\.hex)
                == ["#69BE28", nil, "#A5ACAF"])
        for (id, p, s, a) in Self.homeColors {
            #expect(look(id, p, s, a).trim.totalUnits > 0, "\(id)")
        }
    }

    @Test func headerIconsKeepTheKitColorWhenItReads() {
        let seahawks = look("seahawks", "#002244", "#69BE28", "#A5ACAF")
        #expect(seahawks.headerGlyph("#69BE28") == "#69BE28")
        let bills = look("bills", "#00338D", "#C60C30", "#C60C30")
        #expect(bills.headerGlyph("#C60C30") != "#C60C30")
    }

    @Test func surfaceIsTheTeamsOwnDarkColor() {
        // Dark enough already: used as it is.
        #expect(look("packers", "#203731", "#FFB612", "#FFB612").surface == "#203731")
        // Too bright to be a ground: the kit's dark color, not a brown.
        #expect(look("broncos", "#FB4F14", "#002244", "#002244").surface == "#002244")
        // Too bright, with no dark color in the kit: the body, darkened.
        let dolphins = look("dolphins", "#008E97", "#FC4C02", "#FC4C02")
        #expect(relativeLuminance(dolphins.surface) <= 0.10)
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
}
