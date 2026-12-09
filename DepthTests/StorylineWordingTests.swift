import Testing

@testable import Depth

// Season identity, storyline and factor copy states measured numbers and never a cause.

private let forbidden = [
    "because", "due to", "led to", "caused", "why", "result of", "thanks to", "blame",
]

func assertNeutral(_ text: String, _ context: String) {
    let lower = text.lowercased()
    for word in forbidden {
        #expect(!lower.contains(word), "\(context): \"\(text)\" contains \"\(word)\"")
    }
}

@Test func identityWordingNeverClaimsACause() {
    for offense in [1, 5, 15, 25, 31] {
        for defense in [2, 8, 16, 26, 32] {
            for turnovers in [1, 7, 16, 27, 32] {
                var scoring = TeamScoringSummary(
                    games: 13, pointsPerGame: 20, pointsRank: offense, pointsAllowedPerGame: 20,
                    pointsAllowedRank: defense, rankedTeams: 32)
                scoring.turnoverMarginRank = turnovers
                scoring.turnoverMarginPerGame = 0.2
                var prior = TeamScoringSummary(
                    games: 17, pointsPerGame: 20, pointsRank: 33 - offense,
                    pointsAllowedPerGame: 20, pointsAllowedRank: 33 - defense, rankedTeams: 32)
                prior.turnoverMarginRank = 33 - turnovers
                guard
                    let identity = TeamIdentityBuilder.identity(
                        season: 2026, scoring: scoring, prior: prior)
                else { continue }
                assertNeutral(identity.headline, "headline")
                identity.lastSeason.map { assertNeutral($0, "last season") }
                for row in identity.rows { assertNeutral(row.label, "row") }
            }
        }
    }
}

@Test func seasonDetailWordingNeverClaimsACause() {
    let player = TeamFactorPlayer(espnId: "1", name: "Sam Darnold")
    let starts = { (weeks: [Int]) in
        TeamSeasonFactor.quarterbackStarts(
            .init(
                player: player, weeks: weeks, wins: 1, losses: 1, ties: 0, opponentWins: 3,
                opponentLosses: 4, opponentTies: 0))
    }
    let changes = [(20, 5, 90.0), (5, 40, 90.0), (10, 20, 120.0)].map { ints, tds, rating in
        TeamSeasonFactor.starterChange(
            .init(
                player: player, attempts: 400, interceptions: ints, touchdowns: tds,
                rating: rating, priorAttempts: 400, priorInterceptions: 10,
                priorTouchdowns: 20, priorRating: 90))
    }
    let leaders = [TeamSeasonFactor.LeaderStat.rushingYards, .receivingYards, .sacks].map {
        TeamSeasonFactor.absentLeader(player: player, stat: $0, priorValue: 1000)
    }
    for change in changes {
        let detail = TeamSeasonDetailBuilder.detail(
            season: 2026, teamName: "Seattle", scoring: nil, prior: nil, recordRank: 3,
            priorRecordRank: 20,
            factors: [
                starts([1, 2]), starts([3, 4]), .priorStarter(player: player, priorStarts: 9),
            ]
                + [change] + leaders,
            coach: TeamSeasonCoach(name: "A", experience: 1),
            priorCoach: TeamSeasonCoach(name: "B", experience: 1))
        #expect(detail.factors.count == 6)
        for row in detail.factors {
            assertNeutral(row.title, "title")
            row.value.map { assertNeutral($0, "value") }
            row.detail.map { assertNeutral($0, "detail") }
        }
    }
}
