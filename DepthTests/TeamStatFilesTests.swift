import Foundation
import Testing

@testable import Depth

// The slim per-team-season stat files: lenient wire decoding, the mapping onto
// `TeamSeasonStatsFile`, and the client's status handling. A missing value is nil
// throughout, never zero.

private let teamFileJSON = """
    {
      "schema_version": 1,
      "team_id": "bills",
      "season": 2025,
      "future_top_level": { "x": 1 },
      "derived": {
        "games": 17,
        "ranked_teams": 32,
        "allowed_per_game": {
          "passing_yards": 170.2353, "rushing_yards": 136.1765, "total_yards": 306.4118,
          "passing_epa": -3.0609, "rushing_epa": 2.4416,
          "passing_epa_per_dropback": -0.1041, "rushing_epa_per_carry": 0.0922,
          "future_metric": 9
        },
        "ranks": { "passing_yards": 1, "rushing_yards": 28, "total_yards": 7 },
        "recent": {
          "games": 3, "through_week": 18, "ranked_teams": 32,
          "allowed_per_game": { "passing_yards": 109, "rushing_yards": 103.6667 },
          "ranks": { "passing_yards": 2, "rushing_yards": 11 }
        }
      },
      "league_ranks": {
        "win_percent": 2,
        "points_for": 4,
        "points_against": 1,
        "point_differential": 3,
        "passing_yards": 5,
        "rushing_yards": 7,
        "turnover_margin": 9,
        "offensive_epa_per_play": 11,
        "sack_rate": 13,
        "passing_epa": 15,
        "rushing_epa": 17,
        "passing_interceptions": 19,
        "fumbles_lost": 21,
        "defensive_sacks": 23,
        "quarterback_hits_per_game": 25,
        "defensive_takeaways": 27,
        "defensive_interceptions": 29,
        "field_goal_percentage": 30,
        "net_punt_yards_per_attempt": 31,
        "punt_return_yards_per_attempt": 32,
        "kickoff_return_yards_per_attempt": 6,
        "adjusted_line_yards": 8,
        "stuffed_rate": 10,
        "power_success_rate": 12,
        "second_level_yards_per_rush": 14,
        "open_field_yards_per_rush": 16,
        "line_sack_rate": 18,
        "pressure_rate": 20,
        "avg_time_to_throw": 22,
        "avg_pass_rushers": 24,
        "tied": ["win_percent", "adjusted_line_yards", "future_metric"],
        "line_rank_population": {
          "adjusted_line_yards": 28, "pressure_rate": 30, "future_metric": 12
        },
        "future_metric": 999
      }
    }
    """

private func decodeTeamFile(_ json: String = teamFileJSON) throws -> TeamSeasonStatsFileDTO {
    try JSONDecoder().decode(TeamSeasonStatsFileDTO.self, from: Data(json.utf8))
}

@Test func teamFileMapsDerivedRatesAndRanks() throws {
    let file = TeamStatFilesMapper.map(try decodeTeamFile())
    #expect(file.season == 2025)

    let history = try #require(file.history)
    #expect(history.games.isEmpty)
    let allowed = try #require(history.allowed)
    #expect(allowed.games == 17)
    #expect(allowed.rankedTeams == 32)
    #expect(allowed.rates.passingYards == 170.2353)
    #expect(allowed.rates.rushingEpaPerCarry == 0.0922)
    #expect(allowed.ranks?.rushingYards == 28)
    #expect(allowed.ranks?.passingEpa == nil)
}

@Test func teamFileMapsAllThirtyPrecomputedRanks() throws {
    let ranks = try #require(TeamStatFilesMapper.map(try decodeTeamFile()).ranks)
    #expect(ranks.winPercent == 2)
    #expect(ranks.pointsFor == 4)
    #expect(ranks.pointsAgainst == 1)
    #expect(ranks.pointDifferential == 3)
    #expect(ranks.passingYards == 5)
    #expect(ranks.rushingYards == 7)
    #expect(ranks.turnoverMargin == 9)
    #expect(ranks.offensiveEPAPerPlay == 11)
    #expect(ranks.sackRate == 13)
    #expect(ranks.passingEPA == 15)
    #expect(ranks.rushingEPA == 17)
    #expect(ranks.passingInterceptions == 19)
    #expect(ranks.fumblesLost == 21)
    #expect(ranks.defensiveSacks == 23)
    #expect(ranks.quarterbackHitsPerGame == 25)
    #expect(ranks.defensiveTakeaways == 27)
    #expect(ranks.defensiveInterceptions == 29)
    #expect(ranks.fieldGoalPercentage == 30)
    #expect(ranks.netPuntYardsPerAttempt == 31)
    #expect(ranks.puntReturnYardsPerAttempt == 32)
    #expect(ranks.kickoffReturnYardsPerAttempt == 6)
    #expect(ranks.adjustedLineYards == 8)
    #expect(ranks.stuffedRate == 10)
    #expect(ranks.powerSuccessRate == 12)
    #expect(ranks.secondLevelYardsPerRush == 14)
    #expect(ranks.openFieldYardsPerRush == 16)
    #expect(ranks.lineSackRate == 18)
    #expect(ranks.pressureRate == 20)
    #expect(ranks.avgTimeToThrow == 22)
    #expect(ranks.avgPassRushers == 24)
}

@Test func teamFileTranslatesTieAndPopulationKeysToPropertyNames() throws {
    let ranks = try #require(TeamStatFilesMapper.map(try decodeTeamFile()).ranks)
    #expect(ranks.tiedMetrics == ["winPercent", "adjustedLineYards"])
    #expect(ranks.lineRankPopulation == ["adjustedLineYards": 28, "pressureRate": 30])
}

@Test func teamFileIgnoresAnUnknownMetricKey() throws {
    let json = """
        { "season": 2025, "league_ranks": {
          "win_percent": 2, "future_metric": 999,
          "tied": ["future_metric"], "line_rank_population": { "future_metric": 12 }
        } }
        """
    let file = TeamStatFilesMapper.map(try decodeTeamFile(json))
    #expect(file.ranks?.winPercent == 2)
    #expect(file.ranks?.tiedMetrics == [])
    #expect(file.ranks?.lineRankPopulation == [:])
}

@Test func teamFileMapsTheRecentWindow() throws {
    let history = try #require(TeamStatFilesMapper.map(try decodeTeamFile()).history)
    let recent = try #require(history.recent)
    #expect(recent.games == 3)
    #expect(recent.throughWeek == 18)
    #expect(recent.rates.rushingYards == 103.6667)
    #expect(recent.rates.totalYards == nil)
    #expect(recent.ranks?.passingYards == 2)
}

@Test func aFileWithOnlyRanksHasNoHistoryBlock() throws {
    let json = #"{ "season": 2024, "league_ranks": { "win_percent": 9 } }"#
    let file = TeamStatFilesMapper.map(try decodeTeamFile(json))
    #expect(file.season == 2024)
    #expect(file.history == nil)
    #expect(file.ranks?.winPercent == 9)
}

@Test func aFileWithOnlyDerivedHasNoRanks() throws {
    let json = #"{ "season": 2024, "derived": { "games": 5 } }"#
    let file = TeamStatFilesMapper.map(try decodeTeamFile(json))
    #expect(file.history?.season == 2024)
    #expect(file.ranks == nil)
}

@Test func aSparseTeamFileStillDecodes() throws {
    let file = TeamStatFilesMapper.map(try decodeTeamFile(#"{ "season": 1999 }"#))
    #expect(file.season == 1999)
    #expect(file.history == nil)
    #expect(file.ranks == nil)
}

@Test func anUnreadableLeagueRanksBlockDecodesAsNoRanks() throws {
    let json = #"{ "season": 2025, "league_ranks": "n/a" }"#
    let file = TeamStatFilesMapper.map(try decodeTeamFile(json))
    #expect(file.ranks == nil)
}

@Test func ranksWithoutTheirDenominatorAreDropped() throws {
    let json = """
        { "season": 2025, "derived": {
            "games": 5, "allowed_per_game": { "passing_yards": 200 },
            "ranks": { "passing_yards": 3 }
        } }
        """
    let allowed = try #require(
        TeamStatFilesMapper.map(try decodeTeamFile(json)).history?.allowed)
    #expect(allowed.rates.passingYards == 200)
    #expect(allowed.ranks == nil)
    #expect(allowed.rankedTeams == nil)
}

// MARK: client

private func teamClient(
    status: Int = 200, body: String = teamFileJSON, error: Error? = nil,
    seen: LockedBox<[URL]> = LockedBox([])
) -> StatFilesClient {
    StatFilesClient(baseURL: URL(string: "https://stats.example/v1")!) { request in
        let url = try #require(request.url)
        seen.mutate { $0.append(url) }
        if let error { throw error }
        let response = try #require(
            HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
        return (Data(body.utf8), response)
    }
}

@Test func clientFetchesTheSlimTeamSeasonFileForATeamAndSeason() async throws {
    let seen = LockedBox<[URL]>([])
    let file = try await teamClient(seen: seen).teamSeasonStats(teamId: "49ers", season: 2025)
    #expect(file?.season == 2025)
    #expect(
        seen.current.map(\.absoluteString) == [
            "https://stats.example/v1/teams/49ers/stats/2025.json"
        ])
}

@Test func clientTreatsATeamSeason404AsNoFile() async throws {
    #expect(
        try await teamClient(status: 404, body: "")
            .teamSeasonStats(teamId: "bills", season: 2025) == nil)
}

@Test func clientMapsTeamSeasonServerErrorsOfflineAndBadBodies() async {
    await #expect(throws: DepthError.server("stat files returned HTTP 503")) {
        try await teamClient(status: 503, body: "")
            .teamSeasonStats(teamId: "bills", season: 2025)
    }
    await #expect(throws: DepthError.offline) {
        try await teamClient(error: URLError(.notConnectedToInternet))
            .teamSeasonStats(teamId: "bills", season: 2025)
    }
    await #expect(throws: DepthError.self) {
        try await teamClient(body: "not json").teamSeasonStats(teamId: "bills", season: 2025)
    }
}

@Test func clientNeverBuildsAPathFromANonSlugTeamIdOrSeason() async throws {
    let seen = LockedBox<[URL]>([])
    for id in ["", "../manifest", "Bills", "bills/../x", "bills.json"] {
        #expect(try await teamClient(seen: seen).teamSeasonStats(teamId: id, season: 2025) == nil)
    }
    #expect(try await teamClient(seen: seen).teamSeasonStats(teamId: "bills", season: 0) == nil)
    #expect(seen.current.isEmpty)
}

extension TeamRankTieTests {
    private func mappedRanks(_ leagueRanks: String) throws -> TeamStatsRanks? {
        let json = #"{"season":2026,"league_ranks":\#(leagueRanks)}"#
        let file = try JSONDecoder().decode(TeamSeasonStatsFileDTO.self, from: Data(json.utf8))
        return TeamStatFilesMapper.map(file).ranks
    }

    @Test func flagsAMetricWhenAnotherTeamSharesTheValue() throws {
        let ranks = try #require(try mappedRanks(#"{"win_percent":1,"tied":["win_percent"]}"#))
        #expect(ranks.winPercent == 1)
        #expect(ranks.tiedMetrics.contains("winPercent") == true)
    }

    @Test func doesNotFlagASoleLeader() throws {
        let ranks = try #require(try mappedRanks(#"{"win_percent":1}"#))
        #expect(ranks.winPercent == 1)
        #expect(ranks.tiedMetrics.contains("winPercent") == false)
    }
}
