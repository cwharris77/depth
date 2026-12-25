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

@Test func anInjuryNoteSaysWhatIsHurtAndHowHePracticed() {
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
    #expect(
        EventStory.notes(hurt, report: report(.current)) == ["Ankle", "Limited in practice"])
    #expect(EventStory.notes(hurt, report: report(.stale)).isEmpty)
    let named = event("injury_change") {
        $0.designation = "Questionable"
        $0.injury = "Foot"
    }
    #expect(
        EventStory.notes(named, report: report(.current)) == ["Limited in practice"],
        "the row says it already")
    let cleared = event("injury_change") { $0.designation = "" }
    #expect(EventStory.notes(cleared, report: report(.current)).isEmpty)
    let standIn = event("starter_availability", playerId: "q") {
        $0.direction = "out"
        $0.starterId = "p"
    }
    #expect(EventStory.notes(standIn, report: report(.current)).first == "Ankle", "the starter's")
}

@Test func aReturnDayIsDroppedOncePast() {
    var payload = TeamEventPayload()
    payload.returnsOn = "2027-01-10"
    #expect(EventStory.returnDay(payload, now: now) == "Jan 10")
    #expect(EventStory.returnDay(payload, now: now.addingTimeInterval(60 * 86_400)) == nil)
}

@Test func aBigGameSaysHowTheGameWent() {
    let schedule = TeamSchedule(
        season: 2026,
        games: [
            ScheduleGame(
                week: 15, isBye: false, date: nil, isHome: false,
                opponent: team("jets", "New York", "Jets", "NYJ"), teamScore: 31,
                opponentScore: 17, result: .win)
        ])
    func game(_ season: Int, type: String = "good_week") -> TeamEvent {
        event(type) {
            $0.week = 15
            $0.season = season
        }
    }
    #expect(EventStory.notes(game(2026), schedule: schedule) == ["W 31-17 at NYJ"])
    #expect(EventStory.notes(game(2025), schedule: schedule).isEmpty)
    #expect(EventStory.notes(game(2026, type: "record_chase"), schedule: schedule).isEmpty)
}

@Test func aMoveSaysWhereHeFitsOrWhoIsLeft() {
    let trade = event("trade") { $0.direction = "in" }
    let roster = snapshot([
        player("a", "Marcus Bell", .qb, rank: 1, injury: "Out"),
        player("p", "Pat Vale", .qb, rank: 2),
    ])
    #expect(
        EventStory.notes(
            trade, snapshot: roster, otherTeam: team("jets", "New York", "Jets", "NYJ"))
            == ["From the Jets", "No. 2 quarterback"])
    let cut = event("cut", playerId: "gone") { $0.position = "QB" }
    #expect(
        EventStory.notes(cut, snapshot: snapshot([player("a", "Marcus Bell", .qb, rank: 1)]))
            == ["Left at quarterback: Marcus Bell"])
}

@Test func aMoveForABackupStandsBesideTheStarter() throws {
    let roster = snapshot([
        player("a", "Marcus Bell", .qb, rank: 1), player("p", "Pat Vale", .qb, rank: 2),
    ])
    let starterSlot = try #require(
        FeedLineup.make(event: event("signing", playerId: "a"), snapshot: roster))
    #expect(!starterSlot.isBench)
    let backup = try #require(FeedLineup.make(event: event("signing"), snapshot: roster))
    #expect(backup.isBench && backup.outgoingLabel == "VALE" && backup.benchNumber == 2)
    #expect(backup.slotKey == starterSlot.slotKey)
    let cut = event("cut", playerId: nil) {
        $0.playerName = "Lee Moss"
        $0.position = "QB"
    }
    #expect(FeedLineup.make(event: cut, snapshot: roster)?.outgoingLabel == "MOSS, CUT")
    let unknown = event("cut", playerId: nil) { $0.playerName = "Lee Moss" }
    #expect(FeedLineup.make(event: unknown, snapshot: roster) == nil)
    let change = event("starter_change") { $0.position = "QB" }
    #expect(FeedLineup.make(event: change, snapshot: roster) == nil, "a change needs its starter")
}

@Test func broadPositionCodesFindTheirSpots() {
    #expect(Position.spots(for: "DB").contains(.cb) && Position.spots(for: "DB").contains(.fs))
    #expect(Position.spots(for: "OLB").first == .wlb)
    #expect(Position.spots(for: "T") == [.lt, .rt])
    #expect(Position.spots(for: "XX").isEmpty)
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
