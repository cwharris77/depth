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

@Test func otherNewsLightsAPlayerWhoIsOnTheField() {
    let event = TeamEvent(
        id: "i", type: "injury_change", tier: "everything", teamId: "seahawks", playerId: "b",
        headline: "", detail: nil, source: "espn_injuries", occurredAt: .now)
    let starter = snapshot([player("b", "Theo Garland", .qb, rank: 1)])
    let lineup = FeedLineup.make(event: event, snapshot: starter)
    #expect(lineup?.incomingName == "GARLAND")
    #expect(lineup?.outgoingLabel == nil)
    let backup = snapshot([
        player("a", "Marcus Bell", .qb, rank: 1), player("b", "Theo Garland", .qb, rank: 2),
    ])
    #expect(FeedLineup.make(event: event, snapshot: backup)?.isBench == true)
}

@Test func availabilitySpotlightRequiresTheCurrentReplacementPair() {
    let starter = Player(
        id: "a", name: "Listed", position: .qb, depthRank: 1, number: 1,
        status: .injured, injuryDesignation: "Out")
    let field = demotingOutPlayers(snapshot([starter, player("b", "Backup", .qb, rank: 2)]))
    var payload = TeamEventPayload()
    payload.direction = "out"
    payload.position = "QB"
    payload.starterId = "a"
    let event = TeamEvent(
        id: "e", type: "starter_availability", tier: "big_moments", teamId: "bills",
        playerId: "b", headline: "", detail: nil, payload: payload, source: "espn_injuries",
        occurredAt: .now)
    #expect(
        FeedLineup.make(event: event, snapshot: field, showsAvailability: true)?.slotKey
            == "off-qb-0")
    #expect(
        FeedLineup.seat(
            of: "b", in: [.offense], snapshot: field, showsAvailability: true, event: event)?.unit
            == .offense)
    #expect(
        FeedLineup.seat(
            of: "b", in: [.offense], snapshot: field, showsAvailability: true,
            event: out(position: "QB")) == nil)
    #expect(
        FeedLineup.make(event: out(position: "QB"), snapshot: field, showsAvailability: true) == nil
    )
}
