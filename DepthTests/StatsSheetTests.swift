import Testing

@testable import Depth

@Suite struct StatsSheetTests {
    private func season(_ year: Int, wins: Int = 10, points: Int, allowed: Int)
        -> TeamSeasonStats
    {
        TeamSeasonStats(
            season: year, overallWins: wins, overallLosses: 0, overallTies: 0, homeWins: 0,
            homeLosses: 0, roadWins: 0, roadLosses: 0, divisionWins: 0, divisionLosses: 0,
            conferenceWins: 0, conferenceLosses: 0, pointsFor: points, pointsAgainst: allowed,
            pointDifferential: points - allowed, matchupMetrics: nil, passingYards: 2000)
    }

    @Test func headlineNamesTheStatTheTeamLeads() {
        let headline = StatsHeadline.leader(
            stats: season(2025, points: 200, allowed: 150),
            prior: season(2024, points: 210, allowed: 170),
            ranks: TeamStatsRanks(pointsFor: 4, pointsAgainst: 1), isFinal: true)
        #expect(headline?.text == "Nobody gave up fewer points.")
        #expect(headline?.detail == "15.0 allowed a game, down from 17.0 in 2024.")
        #expect(headline?.lineId == "pa")
    }

    @Test func headlineReadsInTheSeasonsTenseAndSkipsAMissingPrior() {
        let headline = StatsHeadline.leader(
            stats: season(2025, points: 200, allowed: 150), prior: nil,
            ranks: TeamStatsRanks(pointsFor: 1), isFinal: false)
        #expect(headline?.text == "Nobody has scored more points.")
        #expect(headline?.detail == "20.0 scored a game.")
        #expect(
            StatsHeadline.leader(
                stats: season(2025, points: 1, allowed: 1), prior: nil,
                ranks: TeamStatsRanks(pointsFor: 2), isFinal: true) == nil)
    }

    @Test func marksTheHeadlinesLineAndTheWorstRank() {
        let sheet = StatsSheet(
            stats: season(2025, points: 200, allowed: 150),
            ranks: TeamStatsRanks(pointsFor: 2, pointsAgainst: 1, passingYards: 32),
            showRanks: true)
        #expect(sheet.best(headlineLineId: "pf")?.id == "pf")
        #expect(sheet.best(headlineLineId: nil)?.id == "pa")
        #expect(sheet.worst?.id == "py")
        #expect(StatsSheet.worstNote(place: 32) == "last of 32")
        #expect(StatsSheet.worstNote(place: 29) == "29th of 32")
    }

    @Test func marksNothingForAMiddlingOrUnrankedTeam() {
        let stats = season(2025, points: 200, allowed: 150)
        let middling = StatsSheet(
            stats: stats, ranks: TeamStatsRanks(pointsFor: 12, pointsAgainst: 20), showRanks: true)
        #expect(middling.best(headlineLineId: nil) == nil)
        #expect(middling.worst == nil)
        let unranked = StatsSheet(
            stats: stats, ranks: TeamStatsRanks(pointsFor: 1, pointsAgainst: 32), showRanks: false)
        #expect(unranked.best(headlineLineId: nil) == nil)
        #expect(unranked.worst == nil)
    }
}
