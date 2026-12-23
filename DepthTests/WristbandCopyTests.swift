import Foundation
import Testing

@testable import Depth

@Test func personnelCodesReadAsWords() {
    #expect(WristbandCopy.personnel("11", unit: .offense) == "1 back, 1 tight end")
    #expect(WristbandCopy.personnel("22", unit: .offense) == "2 backs, 2 tight ends")
    #expect(WristbandCopy.personnel("02", unit: .offense) == "no backs, 2 tight ends")
    #expect(WristbandCopy.personnel("4-2-5", unit: .defense) == "5 defensive backs")
}

@Test func unknownPersonnelCodesHaveNoWords() {
    #expect(WristbandCopy.personnel("", unit: .offense) == nil)
    #expect(WristbandCopy.personnel("1x", unit: .offense) == nil)
    #expect(WristbandCopy.personnel("4-2", unit: .defense) == nil)
    #expect(WristbandCopy.personnel("4-2-x", unit: .defense) == nil)
    #expect(WristbandCopy.personnel("11", unit: .special) == nil)
}

private func opponent(_ abbrev: String) -> Team {
    let colors = TeamColors(primary: "#000000", secondary: "#ffffff", accent: "#ffffff")
    return Team(
        id: abbrev.lowercased(), city: "City", name: "Name", abbrev: abbrev, conference: "AFC",
        division: "West", colors: colors, logo: nil, logoDark: nil)
}

private func game(
    week: Int, date: String?, isHome: Bool, result: ScheduleResult? = nil
) -> ScheduleGame {
    ScheduleGame(
        week: week, isBye: false, date: date, isHome: isHome, opponent: opponent("DEN"),
        teamScore: result == nil ? nil : 20, opponentScore: result == nil ? nil : 10,
        result: result)
}

private let december20 = Date(timeIntervalSince1970: 1_797_768_000)

@Test func scheduleNoteNamesTheNextGame() {
    let away = TeamSchedule(
        season: 2026,
        games: [
            game(week: 15, date: "2026-12-13", isHome: true, result: .win),
            game(week: 16, date: "2026-12-25", isHome: false),
        ])
    #expect(WristbandCopy.schedule(away, now: december20) == "at DEN, Dec 25")
    #expect(WristbandCopy.record(away) == "1-0")

    let home = TeamSchedule(season: 2026, games: [game(week: 16, date: "2027-01-03", isHome: true)])
    #expect(WristbandCopy.schedule(home, now: december20) == "vs DEN, Jan 3")
    #expect(WristbandCopy.record(home) == "2026 season")
}

@Test func scheduleNoteFallsBackToTheSeason() {
    let done = TeamSchedule(
        season: 2026, games: [game(week: 1, date: "2026-09-13", isHome: true, result: .loss)])
    #expect(WristbandCopy.schedule(done, now: december20) == "2026 season")
}

@Test func wristbandColorsAreReadable() {
    for ground in [WristbandStyle.card, WristbandStyle.highlight, WristbandStyle.sky] {
        #expect(contrastRatio(WristbandStyle.ink, ground) >= 4.5)
    }
    #expect(contrastRatio(WristbandStyle.note, WristbandStyle.card) >= 4.5)
    #expect(contrastRatio(WristbandStyle.pen, WristbandStyle.card) >= 4.5)
    #expect(contrastRatio("#ffffff", WristbandStyle.rib) >= 4.5)
}

@Test func selectedTabFillStandsOutFromTheSurface() {
    let bills = TeamLook(
        colors: JerseyColors(primary: "#00338D", secondary: "#C60C30", accent: "#FFFFFF"),
        teamId: "bills")
    #expect(bills.underline == "#FFFFFF")
    #expect(contrastRatio(bills.onUnderline, bills.underline) >= 4.5)
}
