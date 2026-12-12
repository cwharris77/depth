import Foundation
import Testing
@testable import Depth

private func jobsPlayer(_ id: String, _ position: Position) -> Player {
    Player(id: id, name: id, position: position, depthRank: 1, number: 1)
}

private let jobsRoster = Roster(
    players: [
        jobsPlayer("nickel", .s), jobsPlayer("strong", .ss), jobsPlayer("corner", .cb),
        jobsPlayer("other", .cb),
    ],
    specialTeams: [],
    depthChart: [
        DepthSeat(position: .nb, depthRank: 1, playerId: "nickel"),
        DepthSeat(position: .ss, depthRank: 1, playerId: "strong"),
        DepthSeat(position: .nb, depthRank: 2, playerId: "corner"),
        DepthSeat(position: .lcb, depthRank: 1, playerId: "corner"),
        DepthSeat(position: .lcb, depthRank: 2, playerId: "other"),
    ]
)

@Test func depthJobsListOnlyThePlayersChartedAtThatJob() {
    let jobs = depthJobs(for: "nickel", in: jobsRoster)

    #expect(jobs.map(\.position) == [Position.nb])
    #expect(jobs.first?.players.map(\.id) == ["nickel", "corner"])
}

@Test func depthJobsListEveryJobBestRankFirst() {
    let jobs = depthJobs(for: "corner", in: jobsRoster)

    #expect(jobs.map(\.position) == [Position.lcb, .nb])
    #expect(jobs.map { $0.players.map(\.id) } == [["corner", "other"], ["nickel", "corner"]])
}

@Test func depthJobsAreEmptyForAPlayerWithNoSeat() {
    #expect(depthJobs(for: "missing", in: jobsRoster).isEmpty)
}

@Test func depthJobsFallBackToTheListedPositionWithoutAChart() {
    let roster = Roster(players: [jobsPlayer("a", .qb)], specialTeams: [], depthChart: nil)

    #expect(depthJobs(for: "a", in: roster).map(\.position) == [Position.qb])
}
