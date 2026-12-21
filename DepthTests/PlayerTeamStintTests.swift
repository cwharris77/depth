import Testing

@testable import Depth

private func row(_ season: Int, _ team: String?, games: Int = 16, type: PlayerSeasonType = .regular)
    -> PlayerSeasonStats
{
    PlayerSeasonStats(
        season: season, seasonType: type, teamAbbrev: team, games: games,
        completions: nil, attempts: nil, passingYards: nil, passingTds: nil,
        passingInterceptions: nil, carries: nil, rushingYards: nil, rushingTds: nil,
        receptions: nil, targets: nil, receivingYards: nil, receivingTds: nil,
        defTacklesSolo: nil, defSacks: nil, defInterceptions: nil, fgMade: nil, fgAtt: nil,
        defTackleAssists: nil, defTacklesForLoss: nil, defQbHits: nil, defPassDefended: nil,
        defFumblesForced: nil, defTds: nil, defSafeties: nil, fumbleRecoveries: nil,
        fumbleRecoveryTds: nil, puntReturns: nil, puntReturnYards: nil, kickoffReturns: nil,
        kickoffReturnYards: nil, specialTeamsTds: nil, penalties: nil, penaltyYards: nil,
        patMade: nil, patAtt: nil, fgLong: nil, offenseSnaps: nil, offensePct: nil,
        defenseSnaps: nil, defensePct: nil, specialTeamsSnaps: nil, specialTeamsPct: nil)
}

@Suite struct PlayerTeamStintTests {
    @Test func oneCardPerStayNewestFirst() {
        let stats = [
            row(2018, "NYJ"), row(2019, "NYJ"), row(2020, "NYJ"), row(2021, "CAR"),
            row(2022, "CAR"), row(2023, "SF"), row(2024, "MIN"), row(2025, "SEA"),
        ]
        let stints = PlayerTeamStint.stints(from: stats)
        #expect(stints.map(\.teamAbbrev) == ["SEA", "MIN", "SF", "CAR", "NYJ"])
        #expect(stints.last?.yearsLabel == "2018–2020")
        #expect(stints.first?.yearsLabel == "2025")
    }

    @Test func aReturnToATeamIsASeparateStint() {
        let stats = [row(2015, "DEN"), row(2016, "KC"), row(2017, "DEN")]
        #expect(PlayerTeamStint.stints(from: stats).map(\.teamAbbrev) == ["DEN", "KC", "DEN"])
    }

    @Test func skipsPlayoffsUnplayedSeasonsAndRowsWithoutATeam() {
        let stats = [
            row(2020, "BUF"), row(2020, "BUF", type: .postseason), row(2021, "BUF", games: 0),
            row(2021, nil), row(2022, "BUF"),
        ]
        let stints = PlayerTeamStint.stints(from: stats)
        #expect(stints.count == 1)
        #expect(stints[0].yearsLabel == "2020–2022")
        #expect(stints[0].seasons.count == 2)
    }

    @Test func aMidseasonTradeKeepsBothTeams() {
        let stats = [row(2023, "NYG"), row(2023, "SEA"), row(2024, "SEA")]
        let stints = PlayerTeamStint.stints(from: stats)
        #expect(stints.map(\.teamAbbrev) == ["SEA", "NYG"])
        #expect(stints[0].yearsLabel == "2023–2024")
        #expect(stints[1].yearsLabel == "2023")
    }

    @Test func noRowsMeansNoStints() {
        #expect(PlayerTeamStint.stints(from: []).isEmpty)
    }
}
