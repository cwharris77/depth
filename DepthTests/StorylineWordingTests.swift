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
