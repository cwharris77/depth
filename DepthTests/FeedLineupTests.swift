import Foundation
import Testing

@testable import Depth

private func player(_ id: String, _ name: String, _ position: Position, rank: Int) -> Player {
    Player(id: id, name: name, position: position, depthRank: rank, number: rank)
}

private func snapshot(_ players: [Player], formations: [TeamFormation] = []) -> TeamSnapshot {
    TeamSnapshot(
        team: Team(
            id: "seahawks", city: "Seattle", name: "Seahawks", abbrev: "SEA", conference: "NFC",
            division: "West",
            colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#69BE28"),
            logo: nil, logoDark: nil),
        players: players, specialTeams: [], uniforms: [], formations: formations)
}

private func out(playerId: String? = "b", position: String = "LT") -> TeamEvent {
    var payload = TeamEventPayload()
    payload.position = position
    payload.direction = "out"
    payload.designation = "Out"
    payload.playerName = "Marcus Bell"
    payload.replacementName = "Theo Garland"
    return TeamEvent(
        id: "e", type: "starter_availability", tier: "big_moments", teamId: "seahawks",
        playerId: playerId, headline: "Marcus Bell is out. Theo Garland is up at left tackle.",
        detail: "Marcus Bell is listed as Out.", payload: payload, source: "espn_injuries",
        occurredAt: .now)
}

@Test func theReplacementIsLitWhereTheFieldSeatsHim() {
    let lineup = FeedLineup.make(
        event: out(),
        snapshot: snapshot([
            player("b", "Theo Garland", .lt, rank: 1), player("a", "Marcus Bell", .lt, rank: 2),
        ]))
    #expect(lineup?.unit == .offense)
    #expect(lineup?.incomingName == "GARLAND")
    #expect(lineup?.outgoingLabel == "BELL, OUT")
}

@Test func aStarterWhoLeftOrMovedIsAHeadline() {
    #expect(FeedLineup.make(event: out(playerId: "gone"), snapshot: snapshot([])) == nil)
    let moved = snapshot([player("b", "Theo Garland", .rg, rank: 1)])
    #expect(FeedLineup.make(event: out(), snapshot: moved) == nil)
}

@Test func theCopyNamesTheSpotInWords() {
    let copy = FeedLineupCopy(event: out(), incoming: nil)
    #expect(copy.headline == "Theo Garland steps in at left tackle")
    #expect(copy.reason == "Marcus Bell is listed as Out.")
}
