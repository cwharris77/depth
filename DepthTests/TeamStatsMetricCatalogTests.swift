import Foundation
import Testing
@testable import Depth

// The Stats page's metric catalog: the rank copy, the drop-don't-zero filtering, and the
// thin-sample gate. Mirrors web's METRIC_SECTIONS/rankLabel tests.

private func metrics(
    season: Int = 2025,
    offensiveEPAPerPlay: Double? = nil,
    sackRate: Double? = nil,
    passingEPA: Double? = nil,
    defensiveSacks: Double? = nil,
    fieldGoalPercentage: Double? = nil
) -> TeamMatchupMetrics {
    TeamMatchupMetrics(
        source: .nflverse, season: season, updatedAt: "2026-08-27T00:00:00Z",
        games: nil, passingEPA: passingEPA, rushingEPA: nil, passAttempts: nil,
        rushAttempts: nil, sacksSuffered: nil, offensiveEPA: nil, offensivePlays: nil,
        offensiveEPAPerPlay: offensiveEPAPerPlay, sackRate: sackRate,
        passingInterceptions: nil, fumblesLost: nil, giveaways: nil, turnoverMargin: nil,
        defensiveSacks: defensiveSacks, quarterbackHits: nil, quarterbackHitsPerGame: nil,
        defensiveInterceptions: nil, defensiveFumbleRecoveries: nil,
        defensiveFumblesForced: nil, defensiveTakeaways: nil, defensiveTakeawaysPerGame: nil,
        fieldGoalsMade: nil, fieldGoalsAttempted: nil,
        fieldGoalPercentage: fieldGoalPercentage, puntAttempts: nil, netPuntYards: nil,
        netPuntYardsPerAttempt: nil, puntReturns: nil, puntReturnYards: nil,
        puntReturnYardsPerAttempt: nil, kickoffReturns: nil, kickoffReturnYards: nil,
        kickoffReturnYardsPerAttempt: nil, specialTeamsTouchdowns: nil
    )
}

@Suite struct TeamStatsRankLabelTests {
    @Test func namesFirstAndLastRatherThanNumberingThem() {
        #expect(teamStatsRankLabel(1, lastRank: 32, qualifier: .most) == "First in NFL")
        #expect(teamStatsRankLabel(32, lastRank: 32, qualifier: .most) == "Last in NFL")
    }

    @Test func carriesTheQualifierForEveryOtherPosition() {
        #expect(teamStatsRankLabel(3, lastRank: 32, qualifier: .most) == "3rd most")
        #expect(teamStatsRankLabel(6, lastRank: 32, qualifier: .least) == "6th least")
        #expect(teamStatsRankLabel(4, lastRank: 32, qualifier: .overall) == "4th overall")
    }

    @Test func usesThOnTheElevenToThirteenTeens() {
        // 11th, not 11st — the mod-10 rule's exception, matching web's `ordinal`.
        #expect(teamStatsRankLabel(11, lastRank: 32, qualifier: .most) == "11th most")
        #expect(teamStatsRankLabel(12, lastRank: 32, qualifier: .most) == "12th most")
        #expect(teamStatsRankLabel(13, lastRank: 32, qualifier: .most) == "13th most")
        #expect(teamStatsRankLabel(21, lastRank: 32, qualifier: .most) == "21st most")
    }

    @Test func rendersNoCaptionWithoutARank() {
        // A missing rank leaves the value standing alone rather than implying a position.
        #expect(teamStatsRankLabel(nil, lastRank: 32, qualifier: .most) == nil)
        #expect(teamStatsRankLabel(0, lastRank: 32, qualifier: .most) == nil)
    }

    @Test func prefixesATiedRankWithT() {
        #expect(teamStatsRankLabel(1, lastRank: 32, qualifier: .most, tied: true) == "T-1st in NFL")
        #expect(teamStatsRankLabel(3, lastRank: 32, qualifier: .most, tied: true) == "T-3rd most")
        #expect(
            teamStatsRankLabel(4, lastRank: 32, qualifier: .overall, tied: true)
                == "T-4th overall")
        #expect(
            teamStatsRankLabel(1, lastRank: 32, qualifier: .most, qualifiedTeams: 29, tied: true)
                == "T-1st of 29 qualified teams")
    }

    @Test func leavesAnUntiedRankUnprefixed() {
        #expect(
            teamStatsRankLabel(1, lastRank: 32, qualifier: .most, tied: false) == "First in NFL")
    }
}

@Suite struct TeamLeagueRankTieTests {
    private func record(_ teamId: String, _ winPercent: Double?)
        -> TeamSeasonRecordRankValues
    {
        TeamSeasonRecordRankValues(
            teamId: teamId, season: 2026, winPercent: winPercent, pointsFor: nil,
            pointsAgainst: nil, pointDifferential: nil)
    }

    @Test func flagsAMetricWhenAnotherTeamSharesTheValue() {
        let ranks = TeamLeagueRanks.build(
            teamId: "SEA",
            record: [record("SEA", 1.0), record("LAR", 1.0), record("NE", 0.5)],
            nflverse: []
        )[2026]
        #expect(ranks?.winPercent == 1)
        #expect(ranks?.tiedMetrics.contains("winPercent") == true)
    }

    @Test func doesNotFlagASoleLeader() {
        let ranks = TeamLeagueRanks.build(
            teamId: "SEA",
            record: [record("SEA", 1.0), record("LAR", 0.5), record("NE", 0.5)],
            nflverse: []
        )[2026]
        #expect(ranks?.winPercent == 1)
        #expect(ranks?.tiedMetrics.contains("winPercent") == false)
    }

    @Test func catalogCaptionCarriesTheTiePrefix() {
        var ranks = TeamStatsRanks()
        ranks.offensiveEPAPerPlay = 1
        ranks.tiedMetrics = ["offensiveEPAPerPlay"]
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(offensiveEPAPerPlay: 0.09), ranks: ranks, lastRank: 32,
            showRanks: true)
        #expect(groups.first?.metrics.first?.rankCaption == "T-1st in NFL")
    }
}

@Suite struct TeamStatsMetricCatalogTests {
    @Test func rendersNothingWithoutANflverseRow() {
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: nil, ranks: nil, lastRank: 32, showRanks: true
        )
        #expect(groups.isEmpty)
    }

    @Test func dropsMetricsWhoseSourceColumnIsMissing() {
        // Only EPA/play is present, so OFFENSE renders exactly one row and the other two
        // groups render no heading at all.
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(offensiveEPAPerPlay: 0.09), ranks: nil, lastRank: 32,
            showRanks: true
        )
        #expect(groups.count == 1)
        #expect(groups.first?.title == "OFFENSE")
        #expect(groups.first?.metrics.map(\.label) == ["EPA / PLAY"])
    }

    @Test func groupsWithNothingToShowRenderNoHeading() {
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(defensiveSacks: 44), ranks: nil, lastRank: 32, showRanks: true
        )
        #expect(groups.map(\.title) == ["DEFENSE"])
    }

    @Test func formatsEachMetricInItsOwnUnits() {
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(
                offensiveEPAPerPlay: 0.09, sackRate: 0.051, passingEPA: 88.4,
                defensiveSacks: 44, fieldGoalPercentage: 0.875
            ),
            ranks: nil, lastRank: 32, showRanks: true
        )
        let byLabel = Dictionary(
            uniqueKeysWithValues: groups.flatMap(\.metrics).map { ($0.label, $0.display) }
        )
        // EPA is signed, per play to 2dp and totals to 1dp; rates as percentages even
        // though they are stored 0-1.
        #expect(byLabel["EPA / PLAY"] == "+0.09")
        #expect(byLabel["SACK RATE"] == "5.1%")
        #expect(byLabel["PASS EPA"] == "+88.4")
        #expect(byLabel["SACKS"] == "44.0")
        #expect(byLabel["FIELD GOAL %"] == "87.5%")
    }

    @Test func attachesTheRankCaptionFromTheMatchingRank() {
        var ranks = TeamStatsRanks()
        ranks.offensiveEPAPerPlay = 4
        ranks.sackRate = 6
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(offensiveEPAPerPlay: 0.09, sackRate: 0.051),
            ranks: ranks, lastRank: 32, showRanks: true
        )
        let captions = groups.flatMap(\.metrics).map(\.rankCaption)
        // EPA/play reads "overall", sack rate "least" — fewer sacks is better.
        #expect(captions == ["4th overall", "6th least"])
    }

    @Test func suppressesEveryRankOnAThinSample() {
        var ranks = TeamStatsRanks()
        ranks.offensiveEPAPerPlay = 4
        let groups = TeamStatsMetricCatalog.resolve(
            metrics: metrics(offensiveEPAPerPlay: 0.09), ranks: ranks, lastRank: 32,
            showRanks: false
        )
        // The value still shows; only the league position is withheld.
        #expect(groups.first?.metrics.first?.display == "+0.09")
        #expect(groups.first?.metrics.first?.rankCaption == nil)
    }
}

// The offensive-line catalog (team_line_stats). Same drop-don't-zero and rank-caption
// rules as the unit catalog, plus the source attribution the metrics require.
private func lineStats(
    adjustedLineYards: Double? = nil,
    stuffedRate: Double? = nil,
    pressureRate: Double? = nil,
    sackRate: Double? = nil
) -> TeamLineStats {
    TeamLineStats(
        source: .nflverse, season: 2025, updatedAt: "2026-08-27T00:00:00Z",
        rushes: nil, lineYards: nil, adjustedLineYards: adjustedLineYards,
        stuffedRate: stuffedRate, powerSuccessRate: nil, secondLevelYards: nil,
        secondLevelYardsPerRush: nil, openFieldYards: nil, openFieldYardsPerRush: nil,
        dropbacks: nil, sacksAllowed: nil, sackRate: sackRate, pressuresAllowed: nil,
        pressureRate: pressureRate, avgTimeToThrow: nil, avgPassRushers: nil
    )
}

@Suite struct TeamLineMetricCatalogTests {
    @Test func rendersNothingWithoutALineRow() {
        let groups = TeamLineMetricCatalog.resolve(
            line: nil, ranks: nil, lastRank: 32, showRanks: true)
        #expect(groups.isEmpty)
    }

    @Test func dropsMetricsWhoseSourceColumnIsMissing() {
        let groups = TeamLineMetricCatalog.resolve(
            line: lineStats(adjustedLineYards: 3.9), ranks: nil, lastRank: 32, showRanks: true)
        #expect(groups.count == 1)
        #expect(groups.first?.title == "OFFENSIVE LINE")
        #expect(groups.first?.metrics.map(\.label) == ["ADJ LINE YDS"])
    }

    @Test func formatsALYAndPressureRateInTheirOwnUnits() {
        let groups = TeamLineMetricCatalog.resolve(
            line: lineStats(adjustedLineYards: 3.93, pressureRate: 0.25),
            ranks: nil, lastRank: 32, showRanks: true)
        let byLabel = Dictionary(
            uniqueKeysWithValues: groups.flatMap(\.metrics).map { ($0.label, $0.display) })
        #expect(byLabel["ADJ LINE YDS"] == "3.93")
        #expect(byLabel["PRESSURE RATE"] == "25.0%")
    }

    @Test func attachesTheRankCaptionAndTheSourceAttribution() {
        var ranks = TeamStatsRanks()
        ranks.adjustedLineYards = 4
        ranks.pressureRate = 6
        let groups = TeamLineMetricCatalog.resolve(
            line: lineStats(adjustedLineYards: 3.93, pressureRate: 0.25),
            ranks: ranks, lastRank: 32, showRanks: true)
        let captions = groups.flatMap(\.metrics).map(\.rankCaption)
        // ALY reads "most"; pressure rate "least" — fewer pressures is better.
        #expect(captions == ["4th most", "6th least"])
        #expect(groups.first?.sourceNote == "nflverse · pressure by FTN charting")
    }

    @Test func namesTheQualifiedPopulationWhenCoverageDropsTeams() {
        var ranks = TeamStatsRanks()
        ranks.adjustedLineYards = 1
        ranks.lineRankPopulation = ["adjustedLineYards": 29]
        let groups = TeamLineMetricCatalog.resolve(
            line: lineStats(adjustedLineYards: 3.93), ranks: ranks, lastRank: 32, showRanks: true)

        #expect(groups.first?.metrics.first?.rankCaption == "1st of 29 qualified teams")
    }

    @Test func suppressesEveryRankOnAThinSample() {
        var ranks = TeamStatsRanks()
        ranks.adjustedLineYards = 4
        let groups = TeamLineMetricCatalog.resolve(
            line: lineStats(adjustedLineYards: 3.93), ranks: ranks, lastRank: 32, showRanks: false)
        #expect(groups.first?.metrics.first?.display == "3.93")
        #expect(groups.first?.metrics.first?.rankCaption == nil)
    }
}

// ESPN's playoffseed is a conference standings position, not a playoff seed. These are
// the Swift twins of backend/lib/utils/team/playoff-seed.test.ts.
@Suite struct PlayoffSeedAndStreakTests {
    @Test func sevenPlayoffSpotsFrom2020AndSixBefore() {
        #expect(playoffSpotsPerConference(season: 2019) == 6)
        #expect(playoffSpotsPerConference(season: 2020) == 7)
        #expect(playoffSpotsPerConference(season: 2002) == 6)
    }

    @Test func rejectsAStandingsPositionOutsideTheBracket() {
        #expect(isPlayoffSeed(1, season: 2025))
        #expect(isPlayoffSeed(7, season: 2025))
        #expect(!isPlayoffSeed(8, season: 2025))
        // A 5-12 Browns team must not be treated as a valid playoff seed.
        #expect(!isPlayoffSeed(13, season: 2025))
    }

    @Test func respectsThePre2020SixTeamField() {
        #expect(isPlayoffSeed(6, season: 2019))
        #expect(!isPlayoffSeed(7, season: 2019))
        #expect(isPlayoffSeed(7, season: 2020))
    }

    @Test func treatsAnAbsentOrZeroSeedAsNotASeed() {
        #expect(!isPlayoffSeed(nil, season: 2025))
        #expect(!isPlayoffSeed(0, season: 2025))
    }

    @Test func dropsESPNsNoStreakPlaceholders() {
        #expect(displayStreak("W3") == "W3")
        #expect(displayStreak("-") == nil)
        #expect(displayStreak(" - ") == nil)
        #expect(displayStreak("") == nil)
        #expect(displayStreak(nil) == nil)
    }
}
