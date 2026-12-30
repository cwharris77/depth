import Foundation
import Testing
@testable import Depth

// RosterLeadersMapper joins a team's players to the season leaders file by player id.

private func playerDTO(
    id: String, name: String, position: String, status: String? = nil
) -> PlayerDTO {
    PlayerDTO(
        id: id, teamId: "seahawks", name: name, number: 30, position: position, status: status,
        age: 22, college: "Notre Dame", experience: 0, height: "5' 11\"", weight: 203, bio: nil,
        photoUrl: nil)
}

private func leadersFile(_ json: String) throws -> SeasonLeadersFileDTO {
    try JSONDecoder().decode(SeasonLeadersFileDTO.self, from: Data(json.utf8))
}

@Test func rosterLeadersMapperKeepsOnlyRosteredPlayersWithALine() throws {
    let players = [
        playerDTO(id: "1", name: "S. Darnold", position: "QB"),
        playerDTO(id: "2", name: "K. Walker III", position: "RB"),
        playerDTO(id: "3", name: "No Line", position: "WR"),
    ]
    let file = try leadersFile(
        """
        {"schema_version":1,"season":2026,"players":{
          "1":{"completions":312,"attempts":478,"passing_yards":3624,"passing_tds":26},
          "2":{"carries":223,"rushing_yards":1041,"rushing_tds":9},
          "9":{"rushing_yards":2000}}}
        """)

    let entries = RosterLeadersMapper.map(players: players, file: file)

    #expect(entries.map(\.playerId) == ["1", "2"])
    #expect(entries.first?.name == "S. Darnold")
    #expect(entries.first?.stats.season == 2026)
    #expect(entries.first?.stats.passingYards == 3624)
    #expect(selectRosterLeaders(entries)?.rushing?.name == "K. Walker III")
    #expect(selectRosterLeaders(entries)?.receiving == nil)
}

@Test func rosterLeadersMapperYieldsNoLeadersForASeasonWithNoRows() throws {
    let file = try leadersFile(#"{"season":2027,"players":{}}"#)
    let entries = RosterLeadersMapper.map(
        players: [playerDTO(id: "1", name: "S. Darnold", position: "QB")], file: file)

    #expect(selectRosterLeaders(entries) == nil)
}

/// A leader off the depth chart (injured, so absent from the team snapshot) still carries
/// the player its row opens.
@Test func rosterLeadersMapperAttachesThePlayerForAnOffChartLeader() throws {
    let file = try leadersFile(
        #"{"season":2026,"players":{"2":{"carries":40,"rushing_yards":210,"rushing_tds":2}}}"#)
    let entries = RosterLeadersMapper.map(
        players: [playerDTO(id: "2", name: "J. Price", position: "RB", status: "injured")],
        file: file)

    let player = entries.first?.player
    #expect(player?.id == "2")
    #expect(player?.status == .injured)
    #expect(selectRosterLeaders(entries)?.rushing?.player == player)
}
