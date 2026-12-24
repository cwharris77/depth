import Foundation
import Testing

@testable import Depth

private let now = Date(timeIntervalSince1970: 1_798_070_400)  // 2026-12-24

private func player(
    _ id: String, _ name: String, _ position: Position, rank: Int, injury: String? = nil
) -> Player {
    Player(
        id: id, name: name, position: position, depthRank: rank, number: rank,
        status: injury == nil ? .backup : .injured, injuryDesignation: injury)
}

private func team(_ id: String, _ city: String, _ name: String, _ abbrev: String) -> Team {
    Team(
        id: id, city: city, name: name, abbrev: abbrev, conference: "NFC", division: "West",
        colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#69BE28"),
        logo: nil, logoDark: nil)
}

private func snapshot(_ players: [Player]) -> TeamSnapshot {
    TeamSnapshot(
        team: team("seahawks", "Seattle", "Seahawks", "SEA"), players: players, specialTeams: [],
        uniforms: [], formations: [])
}

private func event(
    _ type: String, playerId: String? = "p", _ fill: (inout TeamEventPayload) -> Void = { _ in }
) -> TeamEvent {
    var payload = TeamEventPayload()
    fill(&payload)
    return TeamEvent(
        id: type, type: type, tier: "everything", teamId: "seahawks", playerId: playerId,
        headline: "", detail: nil, payload: payload, source: "espn_injuries", occurredAt: now)
}

private func facts(_ story: EventStory) -> [String] {
    story.facts.map { "\($0.label): \($0.value)" }
}

@Test func anInjurySaysWhatIsHurtAndWhenHeIsBack() {
    let hurt = event("injury_change") {
        $0.designation = "Out"
        $0.injury = "Knee"
        $0.returnsOn = "2027-01-10"
        $0.replacementName = "Theo Garland"
    }
    #expect(
        facts(.make(event: hurt, now: now))
            == ["Injury: Knee", "Expected back: Jan 10", "Next up: Theo Garland"])
    let later = now.addingTimeInterval(60 * 86_400)
    #expect(!facts(.make(event: hurt, now: later)).contains { $0.hasPrefix("Expected") })
}

@Test func thePracticeReportIsCreditedAndOnlyUsedWhileCurrent() {
    func report(_ freshness: InjuryReportFreshness) -> InjuryReport {
        InjuryReport(
            teamId: "seahawks", freshness: freshness, season: 2026, week: 16, sourceUpdatedAt: nil,
            players: [
                PlayerInjuryReport(
                    playerId: "p", reportStatus: .questionable, practiceStatus: .limited,
                    primaryInjury: "Ankle", secondaryInjury: nil)
            ])
    }
    let hurt = event("injury_change") { $0.designation = "Questionable" }
    let story = EventStory.make(event: hurt, report: report(.current), now: now)
    #expect(facts(story) == ["Injury: Ankle", "Practice: Limited"])
    #expect(story.credit == "Practice report from nflverse")
    #expect(EventStory.make(event: hurt, report: report(.stale), now: now) == EventStory())
    let cleared = event("injury_change") { $0.designation = "" }
    #expect(EventStory.make(event: cleared, report: report(.current), now: now) == EventStory())
}

@Test func aBigGameSaysHowTheGameWent() {
    let jets = team("jets", "New York", "Jets", "NYJ")
    let schedule = TeamSchedule(
        season: 2026,
        games: [
            ScheduleGame(
                week: 15, isBye: false, date: nil, isHome: false, opponent: jets, teamScore: 31,
                opponentScore: 17, result: .win)
        ])
    let game = event("good_week") {
        $0.week = 15
        $0.season = 2026
        $0.statLine = "240 passing yards"
    }
    #expect(
        facts(.make(event: game, schedule: schedule))
            == ["Week 15: W 31-17 at NYJ", "Stat line: 240 passing yards"])
    let lastYear = event("good_week") {
        $0.week = 15
        $0.season = 2025
    }
    #expect(EventStory.make(event: lastYear, schedule: schedule).facts.isEmpty)
}

@Test func anArrivalSaysWhatHeCostAndWhereHeFits() {
    let trade = event("trade") {
        $0.direction = "in"
        $0.received = "Pat Vale"
        $0.sent = "2027 sixth-round pick"
    }
    let roster = snapshot([
        player("a", "Marcus Bell", .qb, rank: 1, injury: "Out"),
        player("p", "Pat Vale", .qb, rank: 2),
    ])
    #expect(
        facts(
            .make(
                event: trade, snapshot: roster,
                otherTeam: team("jets", "New York", "Jets", "NYJ")))
            == [
                "Came from: New York Jets", "Got: Pat Vale", "Gave up: 2027 sixth-round pick",
                "Where he fits: No. 2 quarterback, behind Marcus Bell",
                "Out at quarterback: Marcus Bell",
            ])
}

@Test func aDepartureSaysWhoIsLeft() {
    let cut = event("cut", playerId: "gone") { $0.position = "QB" }
    let roster = snapshot([player("a", "Marcus Bell", .qb, rank: 1)])
    #expect(facts(.make(event: cut, snapshot: roster)) == ["Left at quarterback: Marcus Bell"])
}

@Test func theFieldTagSaysWhyHeIsLit() {
    let out = event("starter_availability") {
        $0.direction = "out"
        $0.designation = "Out"
        $0.playerName = "Marcus Bell"
    }
    #expect(FieldHighlight(out)?.label == "Filling in")
    #expect(FieldHighlight(out)?.outgoingLabel == "BELL, OUT")
    #expect(
        FieldHighlight(event("injury_change") { $0.designation = "Doubtful" })?.label == "Doubtful")
    #expect(FieldHighlight(event("trade", playerId: nil)) == nil)
}

@Test func aBackupHasNoSeatAndAStarterDoes() {
    let roster = snapshot([
        player("a", "Marcus Bell", .qb, rank: 1), player("p", "Pat Vale", .qb, rank: 2),
    ])
    #expect(FeedLineup.seat(of: "a", in: [.defense, .offense], snapshot: roster)?.unit == .offense)
    #expect(FeedLineup.seat(of: "p", in: [.offense, .defense, .special], snapshot: roster) == nil)
    #expect(FeedLineup.seat(of: "a", in: [], snapshot: roster) == nil)
}
