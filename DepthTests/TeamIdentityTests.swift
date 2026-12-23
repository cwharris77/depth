import Testing

@testable import Depth

private func scoring(
    games: Int = 13, offense: Int? = 24, defense: Int? = 2, turnovers: Int? = 27,
    defenseTied: Bool = false
) -> TeamScoringSummary {
    var summary = TeamScoringSummary(
        games: games, pointsPerGame: 19.0, pointsRank: offense, pointsAllowedPerGame: 17.1,
        pointsAllowedRank: defense, rankedTeams: 32)
    summary.pointsAllowedRankTied = defenseTied
    summary.turnoverMarginPerGame = -0.6
    summary.turnoverMarginRank = turnovers
    return summary
}

@Test func identityNamesStrongestUnitFirstWithTurnoverClause() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(), prior: scoring(offense: 3, defense: 6, turnovers: 9)))
    #expect(
        identity.headline == "A top-3 defense with a bottom-10 offense that turns the ball over.")
    #expect(identity.lastSeason == "Offense: 24th in scoring, compared to 3rd in 2025.")
    #expect(identity.rows.map(\.rankText) == ["2nd", "24th", "27th"])
}

@Test(
    arguments: [
        (1, "top-3"), (3, "top-3"), (4, "top-10"), (10, "top-10"), (11, nil), (22, nil),
        (23, "bottom-10"), (29, "bottom-10"), (30, "bottom-3"), (32, "bottom-3"),
    ] as [(Int, String?)])
func tierBoundaries(rank: Int, label: String?) {
    #expect(TeamIdentityTier(rank: rank).label == label)
}

@Test func sameSideUnitsJoinWithAnd() throws {
    let both = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 5, defense: 8, turnovers: 15), prior: nil))
    #expect(both.headline == "A top-10 offense and defense.")
    let mixed = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 6, defense: 2, turnovers: 15), prior: nil))
    #expect(mixed.headline == "A top-3 defense and top-10 offense.")
}

@Test func oneNamedUnitStandsAlone() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 15, defense: 2, turnovers: 5), prior: nil))
    #expect(identity.headline == "A top-3 defense that wins the turnover battle.")
}

@Test func noIdentityForAMiddleTeamOrEarlySeason() {
    #expect(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 15, defense: 16, turnovers: 12), prior: nil)
            == nil)
    #expect(
        TeamIdentityBuilder.identity(season: 2026, scoring: scoring(games: 3), prior: nil) == nil)
}

@Test func turnoverMarginAloneIsNamed() throws {
    // Washington's shape: middling units, 1st in turnover margin after 31st.
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 18, defense: 19, turnovers: 1),
            prior: scoring(offense: 22, defense: 27, turnovers: 31)))
    #expect(identity.headline == "A top-3 turnover margin.")
    #expect(identity.lastSeason == "Turnover margin: 1st, compared to 31st in 2025.")
    #expect(identity.rows.map(\.rankText) == ["1st"])
}

@Test func bottomTurnoverMarginAloneIsNamed() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 18, defense: 19, turnovers: 27), prior: nil))
    #expect(identity.headline == "A bottom-10 turnover margin.")
}

@Test func tiedRankKeepsTierAndShowsTOnlyInRows() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(defenseTied: true), prior: nil))
    #expect(!identity.headline.contains("T-"))
    #expect(identity.rows.first?.rankText == "T-2nd")
}

@Test func lastSeasonLineNeedsTenPlacesOrATopTenCrossing() throws {
    let small = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 24, defense: 2, turnovers: 15),
            prior: scoring(offense: 20, defense: 4, turnovers: 15)))
    #expect(small.lastSeason == nil)
    let crossed = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(offense: 24, defense: 12, turnovers: 15),
            prior: scoring(offense: 20, defense: 8, turnovers: 15)))
    // Defense 12th is not named, so its crossing does not count; offense moved 4.
    #expect(crossed.lastSeason == nil)
}

@Test func priorWithoutTurnoverRankStillComposes() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(),
            prior: scoring(offense: 3, defense: 6, turnovers: nil)))
    #expect(identity.lastSeason == "Offense: 24th in scoring, compared to 3rd in 2025.")
}

@Test func subjectsCoverUnitsAndTheMove() throws {
    let identity = try #require(
        TeamIdentityBuilder.identity(
            season: 2026, scoring: scoring(), prior: scoring(offense: 3, defense: 6, turnovers: 9)))
    #expect(
        identity.subjects.isSuperset(of: [
            "points_allowed", "points_scored", "turnover_margin", "move:points_scored", "record",
        ]))
}
