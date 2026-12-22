import Foundation
import Testing

@testable import Depth

@Suite struct LeagueSeasonStatsTests {
    private func league(_ stat: LeagueStat, _ values: [(String, Double?)]) -> LeagueSeasonStats {
        LeagueSeasonStats(
            season: 2025,
            teams: values.map { id, value in
                LeagueSeasonStats.TeamValues(
                    teamId: id, abbrev: id.uppercased(),
                    values: value.map { [stat.rawValue: $0] } ?? [:])
            })
    }

    @Test func standingRunsBestFirstAndSharesATiedRank() throws {
        let stats = league(.passingYards, [("a", 10), ("b", 30), ("c", 20), ("d", 20)])
        let standing = try #require(stats.standing(.passingYards, teamId: "d"))
        #expect(standing.entries.map(\.teamId) == ["b", "d", "c", "a"])
        #expect(standing.place == 2)
        #expect(standing.team.teamId == "d")
        #expect(stats.standing(.passingYards, teamId: "c")?.place == 2)
    }

    @Test func fewestLeadsWhenLowerIsBetter() throws {
        let stats = league(.pointsAgainst, [("a", 400), ("b", 292), ("c", 350)])
        let standing = try #require(stats.standing(.pointsAgainst, teamId: "b"))
        #expect(standing.place == 1)
        #expect(standing.entries.last?.teamId == "a")
    }

    @Test func aTeamWithNoValueHasNoStandingAndIsLeftOutOfTheOthers() {
        let stats = league(.rushingEPA, [("a", nil), ("b", -4), ("c", 2)])
        #expect(stats.standing(.rushingEPA, teamId: "a") == nil)
        #expect(stats.standing(.rushingEPA, teamId: "b")?.entries.count == 2)
    }

    @Test func barsStayVisibleForNegativeAndLevelValues() throws {
        let spread = try #require(
            league(.rushingEPA, [("a", -40), ("b", 0), ("c", 40)])
                .standing(.rushingEPA, teamId: "a"))
        #expect(spread.barFractions.first == 1)
        #expect(spread.barFractions.allSatisfy { $0 > 0 && $0 <= 1 })
        let level = try #require(
            league(.rushingEPA, [("a", 3), ("b", 3)]).standing(.rushingEPA, teamId: "a"))
        #expect(level.barFractions == [1, 1])
    }

    @Test func leagueRowsMapPerTeamAndKeepMissingColumnsAbsent() throws {
        let json = """
            [{"team_id":"seahawks","season":2025,"passing_yards":4000,"attempts":500,
              "completions":350,"carries":0,"rushing_yards":0,"passing_tds":25,"passing_20":57},
             {"team_id":"unknown","season":2025,"passing_yards":1}]
            """
        let rows = try JSONDecoder().decode([TeamSeasonStatsRankDTO].self, from: Data(json.utf8))
        let stats = try #require(
            TeamStatsMapper.mapLeagueSeason(
                season: 2025, recordRows: [], metricRows: rows, lineRows: [],
                abbrevs: ["seahawks": "SEA"]))
        #expect(stats.teams.map(\.abbrev) == ["SEA"])
        let values = try #require(stats.teams.first?.values)
        #expect(values["completion-rate"] == 0.7)
        #expect(values["yards-per-throw"] == 8)
        #expect(values["pass-20"] == 57)
        #expect(values["yards-per-carry"] == nil)
        #expect(values["points-for"] == nil)
        #expect(
            TeamStatsMapper.mapLeagueSeason(
                season: 2025, recordRows: [], metricRows: [], lineRows: [], abbrevs: [:]) == nil)
    }
}
