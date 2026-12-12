import Testing

@testable import Depth

private let darnold = TeamFactorPlayer(espnId: "1", name: "Sam Darnold")
private let lock = TeamFactorPlayer(espnId: "2", name: "Drew Lock")

private func starts(
    _ player: TeamFactorPlayer, _ weeks: [Int], _ w: Int, _ l: Int,
    opp: (Int, Int) = (0, 0)
) -> TeamSeasonFactor {
    .quarterbackStarts(
        .init(
            player: player, weeks: weeks, wins: w, losses: l, ties: 0,
            opponentWins: opp.0, opponentLosses: opp.1, opponentTies: 0))
}

private func results(_ margins: [Int]) -> [TeamGameResult] {
    margins.enumerated().map {
        TeamGameResult(week: $0 + 1, pointsFor: 20 + max($1, 0), pointsAgainst: 20 - min($1, 0))
    }
}

private func build(
    _ factors: [TeamSeasonFactor], margins: [Int] = [10, -3, 7],
    coach: String? = "Mike Macdonald", priorCoach: String? = "Mike Macdonald"
) -> TeamSeasonDetail {
    var scoring = TeamScoringSummary(
        games: margins.count, pointsPerGame: 19, pointsRank: 24,
        pointsAllowedPerGame: 17.1, pointsAllowedRank: 2, rankedTeams: 32)
    scoring.results = results(margins)
    return TeamSeasonDetailBuilder.detail(
        season: 2026, teamName: "Seattle", scoring: scoring, prior: nil,
        recordRank: 15, priorRecordRank: 4, factors: factors,
        coach: coach.map { TeamSeasonCoach(name: $0, experience: 2) },
        priorCoach: priorCoach.map { TeamSeasonCoach(name: $0, experience: 1) })
}

@Test func quarterbackStartsRowListsEveryStarter() {
    let detail = build([starts(darnold, [1, 3], 2, 0), starts(lock, [2], 0, 1, opp: (5, 1))])
    // One start is listed, but earns no opponents line.
    #expect(detail.factors.first?.detail == "Darnold 2 (2-0) · Lock 1 (0-1)")
    #expect(detail.factors.first?.playerId == "1")
    #expect(detail.starters == ["Sam Darnold", "Drew Lock"])
    #expect(detail.margins.map(\.starter) == ["Sam Darnold", "Drew Lock", "Sam Darnold"])
}

@Test func startersSortByStartsThenFirstStartAndOnlyRegularsGetOpponents() {
    let third = TeamFactorPlayer(espnId: "4", name: "Kirk Cousins")
    let detail = build([
        starts(third, [3], 1, 0, opp: (1, 1)),
        starts(darnold, [4, 5], 2, 0, opp: (9, 9)),
        starts(lock, [2], 0, 1, opp: (5, 1)),
        starts(TeamFactorPlayer(espnId: "5", name: "Shedeur Sanders"), [6, 7], 1, 1, opp: (3, 4)),
    ])
    #expect(
        detail.factors.first?.detail
            == "Darnold 2 (2-0) · Sanders 2 (1-1) · Lock 1 (0-1) · Cousins 1 (1-0)\n"
            + "Opponents in Sanders' starts: 3-4 combined")
    #expect(detail.factors.first?.playerId == nil)
}

@Test func singleStartStillMakesAQuarterbackRow() {
    let detail = build([starts(darnold, [1], 1, 0)])
    #expect(detail.factors.first?.detail == "Darnold 1 (1-0)")
    #expect(detail.factors.first?.playerId == nil)
}

@Test func possessiveDropsTheSecondSOnlyAfterAnS() {
    #expect(TeamSeasonDetailBuilder.possessive("Cousins") == "Cousins'")
    #expect(TeamSeasonDetailBuilder.possessive("Milton III") == "Milton III's")
}

@Test func oneStarterLeavesBarsUnshaded() {
    let detail = build([starts(darnold, [1, 2, 3], 2, 1)])
    #expect(detail.starters.isEmpty)
    #expect(detail.margins.allSatisfy { $0.starter == nil })
}

@Test func gameWithoutAStarterIsCountedOut() {
    let detail = build([starts(darnold, [1, 3], 2, 0), starts(lock, [], 0, 0)])
    #expect(detail.factors.first?.value == "in 2 of 3 games")
    #expect(detail.margins[1].starter == nil)
}

@Test func priorStarterNoteAppendsToStarts() {
    let detail = build([
        starts(darnold, [1, 2, 3], 2, 1),
        .priorStarter(player: TeamFactorPlayer(espnId: "9", name: "Geno Smith"), priorStarts: 17),
    ])
    #expect(detail.factors.first?.detail == "Darnold 3 (2-1) · 2025 starter: 0 starts")
}

@Test func starterChangeShowsOnlyLargeChanges() {
    let big = TeamSeasonFactor.starterChange(
        .init(
            player: darnold, attempts: 380, interceptions: 11,
            touchdowns: 12, rating: 84.1, priorAttempts: 550, priorInterceptions: 10,
            priorTouchdowns: 35, priorRating: 102.0))
    let row = build([big]).factors.first
    // TD rate fell from 6.4% to 3.2% (3.2 points), the largest change.
    #expect(row?.title == "Darnold touchdowns")
    let small = TeamSeasonFactor.starterChange(
        .init(
            player: darnold, attempts: 400, interceptions: 8,
            touchdowns: 20, rating: 92.0, priorAttempts: 400, priorInterceptions: 7,
            priorTouchdowns: 21, priorRating: 94.0))
    #expect(build([small]).factors.isEmpty)
}

@Test func absentLeaderAboveFloorUsesNeutralWording() {
    let walker = TeamFactorPlayer(espnId: "3", name: "Kenneth Walker III")
    let detail = build([
        .absentLeader(player: walker, stat: .rushingYards, priorValue: 1027),
        .absentLeader(player: walker, stat: .sacks, priorValue: 4),
    ])
    #expect(detail.factors.map(\.title) == ["2025 rushing leader"])
    #expect(
        detail.factors.first?.detail
            == "Kenneth Walker III · 1,027 yds in 2025 · hasn't played for Seattle in 2026")
}

@Test func rushingAndReceivingLeadersNeed700Yards() {
    let player = TeamFactorPlayer(espnId: "3", name: "Kareem Hunt")
    let detail = build([
        .absentLeader(player: player, stat: .rushingYards, priorValue: 699),
        .absentLeader(player: player, stat: .receivingYards, priorValue: 699),
        .absentLeader(player: player, stat: .receivingYards, priorValue: 700),
    ])
    #expect(detail.factors.map(\.title) == ["2025 receiving leader"])
}

@Test func playerWithoutAnEspnIdGetsNoLink() {
    let rookie = TeamFactorPlayer(espnId: "gsis:00-0039999", name: "Rookie Back")
    let detail = build([.absentLeader(player: rookie, stat: .rushingYards, priorValue: 900)])
    #expect(detail.factors.count == 1)
    #expect(detail.factors.first?.playerId == nil)
    #expect(TeamFactorPlayer(espnId: "4431452", name: "Sam Darnold").linkId == "4431452")
}

@Test func newHeadCoachOnlyWhenTheNameChanges() {
    #expect(build([], coach: "A", priorCoach: "B").factors.map(\.title) == ["New head coach"])
    #expect(build([], coach: "A", priorCoach: "A").factors.isEmpty)
    #expect(build([], coach: "A", priorCoach: nil).factors.isEmpty)
}

@Test func neutralBarsGoToTheStarterWithMostGamesNotTheFirst() {
    let detail = build([starts(darnold, [2, 3], 2, 0), starts(lock, [1], 0, 1)])
    #expect(detail.starters == ["Drew Lock", "Sam Darnold"])
    #expect(detail.primaryStarter == "Sam Darnold")
}

@Test func rankRowImprovementIsNilWhenUnchanged() {
    #expect(TeamSeasonRankRow(label: "", rank: 3, priorRank: 3, tied: false).improved == nil)
    #expect(TeamSeasonRankRow(label: "", rank: 3, priorRank: 9, tied: false).improved == true)
}
