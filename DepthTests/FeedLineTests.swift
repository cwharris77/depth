import Foundation
import Testing

@testable import Depth

private func line(
    _ type: String, headline: String = "Seahawks: server text",
    _ fill: (inout TeamEventPayload) -> Void = { _ in }
) -> FeedLine {
    var payload = TeamEventPayload()
    payload.playerName = "Rashid Shaheed"
    fill(&payload)
    return FeedLine(
        TeamEvent(
            id: "e", type: type, tier: "everything", teamId: "seahawks", headline: headline,
            detail: nil, payload: payload, source: "espn_injuries", occurredAt: .now),
        teamName: "Seahawks")
}

@Test(arguments: [
    ("Questionable", "Rashid Shaheed is questionable"),
    ("Out", "Rashid Shaheed is out"),
    ("Injured Reserve", "Rashid Shaheed is on injured reserve"),
    ("", "Rashid Shaheed is off the injury report"),
    ("Out, Questionable", "server text"),
])
func anInjuryIsOneShortLine(designation: String, text: String) {
    let result = line("injury_change") {
        $0.designation = designation
        $0.position = "WR"
    }
    #expect(result.text == text)
    #expect(result.kind == "Injury")
    #expect(result.note == "Wide receiver")
}

@Test func aLineupChangeNamesTheSpotInWords() {
    let out = line("starter_availability") {
        $0.position = "LT"
        $0.direction = "out"
        $0.designation = "Injured Reserve"
        $0.playerName = "Marcus Bell Jr."
        $0.replacementName = "Theo Garland"
    }
    #expect(
        out.text
            == "Theo Garland is next on the chart at left tackle. Bell Jr. is on injured reserve.")
    let back = line("starter_availability") {
        $0.position = "LT"
        $0.direction = "back"
    }
    #expect(back.text == "Rashid Shaheed is no longer listed out at left tackle")
    let new = line("starter_change") { $0.position = "QB" }
    #expect(new.text == "Rashid Shaheed is now listed first at quarterback")
}

@Test(
    arguments: [
        (3, 2, "Rashid Shaheed moves up to No. 2 running back"),
        (1, 2, "Rashid Shaheed drops to No. 2 running back"),
        (nil, 3, "Rashid Shaheed is now No. 3 running back"),
        (3, nil, "Rashid Shaheed is no longer listed at running back"),
        (nil, nil, "server text"),
    ] as [(Int?, Int?, String)])
func aBackupMoveSaysWhichWay(old: Int?, new: Int?, text: String) {
    let result = line("depth_change") {
        $0.position = "RB"
        $0.previousDepthRank = old
        $0.depthRank = new
    }
    #expect(result.text == text)
}

@Test func aRecordClaimKeepsItsSeasons() {
    func chase(_ value: Double) -> FeedLine {
        line("record_chase") {
            $0.stat = "rushing_yards"
            $0.value = value
            $0.record = 2105
            $0.fromSeason = 1999
        }
    }
    #expect(chase(1900).text == "Rashid Shaheed has 1,900 rushing yards")
    #expect(chase(1900).note == "205 short of most in a season since 1999")
    #expect(chase(2105).note == "Tied for most in a season since 1999")
    #expect(chase(2110).note == "Most in a season since 1999")
    let week = line("historic_week") {
        $0.stat = "rushing_yards"
        $0.value = 251
        $0.rank = 9
        $0.week = 4
        $0.fromSeason = 1999
    }
    #expect(week.text == "Rashid Shaheed had 251 rushing yards")
    #expect(week.kind == "Week 4")
    #expect(week.note == "9th-most in a game since 1999")
}

@Test func anythingElseKeepsTheServersText() {
    #expect(line("something_new").text == "server text")
    #expect(line("something_new").kind == nil)
    #expect(line("trade", headline: "Seahawks traded WR A").text == "Seahawks traded WR A")
}

@Test func aSwitchNamesBothPositions() {
    var payload = TeamEventPayload()
    payload.playerName = "Keondre Jackson"
    payload.position = "FS"
    payload.depthRank = 3
    var event = TeamEvent(
        id: "e", type: "depth_change", tier: "everything", teamId: "ravens", headline: "",
        detail: nil, payload: payload, source: "espn_depth", occurredAt: .now)
    event.leftSpot = .init(eventId: "left", position: "SS")
    #expect(
        FeedLine(event, teamName: "Ravens").text
            == "Keondre Jackson moves from strong safety to No. 3 free safety")
}

@Test(arguments: [
    ("Questionable", "Elbow", "Rashid Shaheed marked questionable with an elbow injury"),
    ("Out", "Knee", "Rashid Shaheed is out with a knee injury"),
    ("Injured Reserve", "Concussion", "Rashid Shaheed is on injured reserve with a concussion"),
    ("Questionable", "Knee - ACL", "Rashid Shaheed is questionable"),
])
func anInjuryIsNamedWhereItReadsAsOne(designation: String, injury: String, text: String) {
    let result = line("injury_change") {
        $0.designation = designation
        $0.injury = injury
        $0.position = "WR"
    }
    #expect(result.text == text)
    #expect(result.note?.contains("Wide receiver") == true)
}

@Test func aClearedPlayerSaysWhatHeIsBackFrom() {
    let result = line("injury_change") {
        $0.designation = ""
        $0.injury = "Elbow"
        $0.position = "WR"
    }
    #expect(result.text == "Rashid Shaheed is off the injury report")
    #expect(result.note == "Back from an elbow injury · Wide receiver")
}

@Test(arguments: [
    ("cut", "from the practice squad", "Practice squad release"),
    ("signing", "to the practice squad", "Practice squad signing"),
    ("signing", "from the practice squad to the active roster", "Practice squad promotion"),
])
func aPracticeSquadMoveIsLabelled(type: String, scope: String, note: String) {
    #expect(line(type) { $0.scope = scope }.note == note)
}
