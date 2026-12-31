import Foundation
import Testing

@testable import Depth

private func quarterback(
    _ id: String, rank: Int, designation: String? = nil
) -> Player {
    Player(
        id: id, position: .qb, depthRank: rank, number: rank,
        status: designation != nil ? .injured : rank == 1 ? .starter : .backup,
        injuryDesignation: designation)
}

private func snapshot(_ players: [Player], specialTeams: [SpecialSlot] = []) -> TeamSnapshot {
    TeamSnapshot(
        team: Team(
            id: "bills", city: "Buffalo", name: "Bills", abbrev: "BUF", conference: "AFC",
            division: "East",
            colors: TeamColors(primary: "#00338D", secondary: "#C60C30", accent: "#C60C30"),
            logo: nil, logoDark: nil),
        players: players, specialTeams: specialTeams, uniforms: [],
        depthChart: players.map {
            DepthSeat(position: $0.position, depthRank: $0.depthRank, playerId: $0.id)
        })
}

private func order(_ snapshot: TeamSnapshot, at position: Position = .qb) -> [String] {
    let roster = Roster(players: snapshot.players, depthChart: snapshot.depthChart)
    return getPlayers(in: roster, at: position).sorted(by: byDepthOrder).map(\.id)
}

@Test(arguments: ["Injured Reserve", "Out"])
func anOutStarterDropsBehindTheBackup(designation: String) throws {
    let result = demotingOutPlayers(
        snapshot([
            quarterback("a", rank: 1, designation: designation), quarterback("b", rank: 2),
            quarterback("c", rank: 3),
        ]))
    #expect(order(result) == ["b", "c", "a"])
    let next = try #require(result.players.first { $0.id == "b" })
    #expect(next.roleLabel == "starter")
    #expect(next.depthRank == 1)
}

@Test(arguments: ["Questionable", "Doubtful"])
func aStarterWhoMightPlayKeepsTheSpot(designation: String) {
    let original = snapshot([
        quarterback("a", rank: 1, designation: designation), quarterback("b", rank: 2),
    ])
    #expect(demotingOutPlayers(original) == original)
}

@Test func aPositionWithNobodyAvailableIsLeftAlone() {
    let original = snapshot([
        quarterback("a", rank: 1, designation: "Out"),
        quarterback("b", rank: 2, designation: "Injured Reserve"),
    ])
    #expect(demotingOutPlayers(original) == original)
}

@Test func anOutKickerHandsTheSpecialTeamsSlotToTheBackup() {
    let players = [
        Player(
            id: "a", position: .k, depthRank: 1, number: 1, status: .injured,
            injuryDesignation: "Out"),
        Player(id: "b", position: .k, depthRank: 2, number: 2),
    ]
    let slot = SpecialSlot(id: "st-k", playerId: "a", x: 38, y: 80, label: "K")
    let result = demotingOutPlayers(snapshot(players, specialTeams: [slot]))
    #expect(result.specialTeams.map(\.playerId) == ["b"])
    #expect(result.listedSnapshot.specialTeams.first?.playerId == "a")
    let personal = applyingDepthOverrides(to: result.listedSnapshot, orders: [.k: ["b", "a"]])
    #expect(personal.specialTeams.first?.playerId == "b")
}

// The demotion is derived from the source ranks on every mapping, never written back, so a
// player who is no longer out returns to the listed spot with no separate promotion step.
@Test(arguments: ["Questionable", "Doubtful", nil])
func aPlayerNoLongerOutReturnsToTheListedSpot(designation: String?) {
    let listed = { (status: String?) in
        snapshot([
            quarterback("a", rank: 1, designation: status), quarterback("b", rank: 2),
        ])
    }
    #expect(order(demotingOutPlayers(listed("Out"))) == ["b", "a"])
    #expect(order(demotingOutPlayers(listed(designation))) == ["a", "b"])
}

@Test func savedChartUsesListedSeatsAfterCacheRoundTrip() throws {
    let original = snapshot([
        quarterback("a", rank: 1, designation: "Out"), quarterback("b", rank: 2),
        quarterback("c", rank: 3),
    ])
    let data = try JSONEncoder().encode(demotingOutPlayers(original))
    let field = try JSONDecoder().decode(TeamSnapshot.self, from: data)
    #expect(field.listedSnapshot == original)
    #expect(order(field) == ["b", "c", "a"])
    let personal = applyingDepthOverrides(to: field.listedSnapshot, orders: [.qb: ["a", "c", "b"]])
    #expect(order(personal) == ["a", "c", "b"])
    #expect(personal.players.first { $0.id == "a" }?.injuryDesignation == "Out")
}

@Test func fieldProjectionSkipsTwoSidelinedPlayersAndKeepsTheListedSeat() {
    let source = snapshot([
        quarterback("a", rank: 1, designation: "Out"),
        quarterback("b", rank: 2, designation: "Injured Reserve"),
        quarterback("c", rank: 3, designation: "Doubtful"),
    ])
    let roster = Roster(players: source.players, depthChart: source.depthChart)
    let slots = fieldProjection(
        listed: resolveUnit(roster: roster, unit: .offense), roster: roster, unit: .offense)
    let qb = slots.first { $0.label == "QB" }
    #expect(qb?.player?.id == "c")
    #expect(qb?.player?.fieldDesignation == "D")
    #expect(qb?.replaced?.id == "a")
    #expect(qb?.replaced?.fieldDesignation == "Out")
}

@Test func fieldProjectionReservesOtherStartersAndUsesEachBackupOnce() {
    let players = [
        quarterback("a", rank: 1, designation: "Out"),
        quarterback("b", rank: 2, designation: "Out"),
        quarterback("c", rank: 3, designation: "Questionable"),
        quarterback("d", rank: 4),
    ].map { $0.seated(at: .wr, depthRank: $0.depthRank) }
    let roster = Roster(players: players)
    let listed = players.prefix(3).map {
        RenderSlot(key: $0.id, x: 0, y: 0, label: "WR", player: $0, onLine: false)
    }
    let slots = fieldProjection(listed: listed, roster: roster, unit: .offense)
    #expect(slots.map { $0.player?.id } == ["d", "b", "c"])
    #expect(slots[2].player?.fieldDesignation == "Q")
    #expect(slots[1].replaced == nil)
    #expect(quarterback("x", rank: 1, designation: "Unknown").fieldDesignation == nil)
}

@Test func injuryReportPairsTheListedStarterAndCountsDesignations() {
    let players = [
        quarterback("a", rank: 1, designation: "Out"),
        quarterback("b", rank: 2),
        quarterback("c", rank: 3, designation: "Questionable"),
    ]
    let slots = [
        RenderSlot(
            key: "1", x: 0, y: 0, label: "QB", player: players[1], onLine: false,
            replaced: players[0]),
        RenderSlot(key: "2", x: 0, y: 0, label: "RB", player: players[2], onLine: false),
        RenderSlot(key: "3", x: 0, y: 0, label: "TE", player: players[1], onLine: false),
    ]
    let rows = injuryReport(slots)
    #expect(rows.map(\.listed.id) == ["a", "c"])
    #expect(rows.map(\.movedUp?.id) == ["b", nil])
    #expect(injurySummary(rows) == "1 out · 1 Q")

    let both = injuryReport([
        RenderSlot(key: "kr", x: 0, y: 0, label: "KR", player: players[2], onLine: false),
        RenderSlot(key: "pr", x: 0, y: 0, label: "PR", player: players[2], onLine: false),
    ])
    #expect(both.map(\.spot) == ["KR/PR"])
    #expect(injurySummary(both) == "1 Q")
}
