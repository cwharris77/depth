import Foundation
import Testing
import UIKit

@testable import Depth

private func passer(
    _ year: Int, _ team: String = "SEA", yards: Int, rushing: Int? = nil, sacks: Int? = nil
) throws -> PlayerSeasonStats {
    // Most of the row's fields are absent for a passer, so it is decoded rather than built.
    var json: [String: Any] = [
        "season": year, "seasonType": "REG", "teamAbbrev": team, "games": 10,
        "completions": 60, "attempts": 100, "passingYards": yards, "passingTds": 5,
        "passingInterceptions": 2,
    ]
    json["rushingYards"] = rushing
    json["rushingTds"] = rushing.map { _ in 1 }
    json["carries"] = rushing.map { _ in 10 }
    json["sacksSuffered"] = sacks
    return try JSONDecoder().decode(
        PlayerSeasonStats.self, from: JSONSerialization.data(withJSONObject: json))
}

@Suite struct PlayerCardTableTests {
    @Test func seasonsRunOldestFirstOverACareerRow() throws {
        let seasons = try [passer(2025, yards: 900), passer(2024, "MIN", yards: 1200, rushing: 40)]
        let table = PlayerCardTable(seasons: seasons, career: seasons, position: .qb)
        #expect(table.columns.map(\.title) == ["Comp %", "Yards", "TD", "INT"])
        #expect(table.rows.map(\.label) == ["2024", "2025", "Career"])
        #expect(table.rows.map(\.team) == ["MIN", "SEA", nil])
        #expect(table.rows.last?.values == ["60.0", "2,100", "10", "4"])
        #expect(table.rows.map(\.isBest) == [true, false, false])
        #expect(table.marks.map(\.text) == ["1,200 yards in 2024", "40 rushing yards"])
        #expect(table.marks.last?.detail == "Career, with 1 touchdown")
    }

    @Test func aPastStayEndsWithItsOwnTotalAndTheCareer() throws {
        let stay = try [passer(2023, "MIN", yards: 800), passer(2024, "MIN", yards: 1200)]
        let career = try stay + [passer(2025, yards: 900)]
        let table = PlayerCardTable(
            seasons: stay, career: career, position: .qb, stayLabel: "With MIN")
        #expect(table.rows.map(\.label) == ["2023", "2024", "With MIN", "Career"])
        #expect(table.rows.map { $0.values[1] } == ["800", "1,200", "2,000", "2,900"])
    }

    @Test func aLongCareerRollsItsOldestSeasonsIntoOneRow() throws {
        let seasons = try (2010...2025).map { try passer($0, yards: 100) }
        let table = PlayerCardTable(seasons: seasons, career: seasons, position: .qb)
        #expect(table.rows.count == PlayerCardTable.rowLimit + 1)
        #expect(table.rows.first?.label == "2010–17")
        #expect(table.rows.first?.values[1] == "800")
        #expect(table.rows[1].label == "2018")
    }

    @Test func aPlayerWithNoSeasonsHasAnEmptyTable() {
        let table = PlayerCardTable(seasons: [], career: [], position: .wr)
        #expect(table.rows.isEmpty)
        #expect(table.marks.isEmpty)
    }
}

@Suite struct CardStockTests {
    @Test func inkReadsOnThePaperAndTheTab() {
        for ground in [CardStock.paperHex, CardStock.tabHex] {
            #expect(contrastRatio(CardStock.inkHex, ground) >= 7)
            #expect(contrastRatio(CardStock.mutedHex, ground) >= 4.5)
        }
    }
}

@Suite struct PlayerSeasonSheetTests {
    @Test func setsTheNewestSeasonAgainstTheOneBefore() throws {
        let sheet = try #require(
            PlayerSeasonSheet(
                stats: [passer(2025, yards: 4048, sacks: 27), passer(2023, yards: 900)],
                position: .qb, pinned: nil))
        #expect(sheet.season == 2025)
        #expect(sheet.priorSeason == 2023)
        let tables = sheet.tables(for: .passing)
        #expect(tables.map(\.title) == ["Production", "Accuracy", "Mistakes and value"])
        #expect(tables[0].lines.first == .init(label: "Yards", current: "4,048", prior: "900"))
        // First downs aren't in this source, so the row is left out rather than shown as zero.
        #expect(!tables[0].lines.contains { $0.label == "First downs" })
        #expect(tables[2].lines.last == .init(label: "Sacks taken", current: "27", prior: nil))
    }

    @Test func addsATradedPlayersStaysTogether() throws {
        let sheet = try #require(
            PlayerSeasonSheet(
                stats: [passer(2025, "MIN", yards: 500), passer(2025, "SEA", yards: 700)],
                position: .qb, pinned: nil))
        #expect(sheet.games == 20)
        #expect(sheet.priorSeason == nil)
        #expect(sheet.tables(for: .passing)[0].lines[0].current == "1,200")
    }

    @Test func aPinnedSeasonWithNoGamesHasNoSheet() throws {
        let stats = try [passer(2025, yards: 500)]
        #expect(PlayerSeasonSheet(stats: stats, position: .qb, pinned: 2022) == nil)
    }
}

@Suite struct PlayerFactTests {
    @Test func factsReadAsFiguresWithTheFirstCollege() {
        let facts = PlayerProfileDisplay.facts(
            age: 29, experience: 1, height: "6' 3\"", weight: 225,
            college: "West Alabama; Oklahoma State")
        #expect(facts.map(\.value) == ["29", "1 year", "6′3″", "225 lb", "West Alabama"])
        #expect(facts.last?.spoken == "College, West Alabama; Oklahoma State")
    }

    @Test func draftAndBirthplace() {
        let pick = DraftPick(season: 2018, round: 1, pick: 3, teamAbbrev: "NYJ")
        #expect(
            PlayerProfileDisplay.draftFact(pick, experience: 9, teamName: "Jets")
                == "2018, round 1, pick 3 (Jets)")
        #expect(
            PlayerProfileDisplay.draftFact(nil, experience: 9, teamName: nil) == "Undrafted")
        #expect(PlayerProfileDisplay.draftFact(nil, experience: 0, teamName: nil) == nil)
        #expect(PlayerProfileDisplay.birthplace("Born in Salem, NJ") == "Salem, NJ")
        #expect(PlayerProfileDisplay.birthplace("Two-time captain") == nil)
    }

    @Test func namesSplitAfterTheFirstWord() {
        #expect(PlayerProfileDisplay.splitName("James Cook III") == ("James", "Cook III"))
        #expect(PlayerProfileDisplay.splitName("Pelé") == ("", "Pelé"))
    }

    @Test func aPastCardNeverShowsTheCurrentJersey() throws {
        let player = Player(
            id: "p", name: "Sam Darnold", position: .qb, depthRank: 1, number: 14,
            photoUrl: "https://example.com/now.png")
        let stats = try [passer(2025, "SEA", yards: 1), passer(2024, "MIN", yards: 1)]
        let team = Team(
            id: "seahawks", city: "Seattle", name: "Seahawks", abbrev: "SEA", conference: "NFC",
            division: "West",
            colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#A5ACAF"),
            logo: nil, logoDark: nil)
        let cards = PlayerDeck.cards(
            player: player, team: team, kitColors: nil, standing: .charted, stats: stats,
            teamsByAbbrev: [:])
        #expect(cards[0].photoUrl == player.photoUrl)
        #expect(cards[1].photoUrl == nil)
        #expect(cards[1].number == nil)
    }
}

@Test func onlyTheFrontRestsWithACurledCorner() {
    let front = FlipPose(turns: 0)
    #expect(front.showsFront)
    #expect(front.curlAngle == FlipPose.restAngle)
    let back = FlipPose(turns: 1)
    #expect(!back.showsFront)
    #expect(back.curlAngle == 0)
    #expect(FlipPose(turns: 2) == front)
}

@Test func theCardTurnsPastEdgeOnWithTheSameCornerHeld() {
    let before = FlipPose(turns: 0.49)
    let after = FlipPose(turns: 0.51)
    #expect(before.showsFront && !after.showsFront)
    #expect(before.angle < -80 && after.angle > 80)
    #expect(before.curl == .trailing)
    #expect(after.curl == .leading)
}

@MainActor
@Test func aCurledCornerIsDrawnInTowardItsCrease() {
    let curl = CornerCurl(
        size: CGSize(width: 300, height: 420), side: .trailing, reach: 90, angle: 1.05)
    #expect(curl.seen(90) < 90)
    // A point on the crease stays put.
    let crease = CGPoint(x: 300 - 90 / 2.0.squareRoot(), y: 420 - 90 / 2.0.squareRoot())
    let moved = crease.applying(curl.transform(0))
    #expect(abs(moved.x - crease.x) < 0.001)
    #expect(abs(moved.y - crease.y) < 0.001)
}

@Test func aPhotoIsDecodedAtTheSizeItIsDrawn() throws {
    let size = CGSize(width: 800, height: 600)
    let data = UIGraphicsImageRenderer(size: size).pngData { context in
        UIColor.red.setFill()
        context.fill(CGRect(origin: .zero, size: size))
    }
    let image = try #require(PlayerPhotoCache.downsample(data: data, maxPixel: 200))
    #expect(max(image.size.width, image.size.height) <= 200)
    #expect(PlayerPhotoCache.downsample(data: Data(), maxPixel: 200) == nil)
}
