import Foundation
import Testing

@testable import Depth

private func row(
    week: Int, player: String = "p1", report: String? = "out",
    updated: String = "2026-12-06T07:01:07+00:00"
) -> InjuryReportDTO {
    InjuryReportDTO(
        week: week, playerId: player, reportStatus: report, practiceStatus: "did_not_participate",
        primaryInjury: "Knee", secondaryInjury: nil, sourceUpdatedAt: updated)
}

private func game(week: Int, day: String, score: Int?, type: String = "REG")
    -> InjuryScheduleGameDTO
{
    InjuryScheduleGameDTO(week: week, gameType: type, gameday: day, homeScore: score)
}

private func date(_ value: String) -> Date { Timestamp.parseISO8601(value)! }

@Suite struct InjuryReportMapperTests {
    private let played = [
        game(week: 12, day: "2026-11-29", score: 20),
        game(week: 13, day: "2026-12-06", score: nil),
    ]

    private func map(
        _ rows: [InjuryReportDTO], games: [InjuryScheduleGameDTO]? = nil,
        now: String = "2026-12-06T12:00:00Z"
    ) throws -> InjuryReport {
        try InjuryReportMapper.map(
            teamId: "seahawks", season: 2026, rows: rows, games: games ?? played, now: date(now))
    }

    @Test func noRowsIsUnavailable() throws {
        #expect(try map([]) == .unavailable(teamId: "seahawks"))
    }

    @Test func keepsOnlyTheLatestWeekSortedByPlayer() throws {
        let report = try map([
            row(week: 12, player: "old"), row(week: 13, player: "b"), row(week: 13, player: "a"),
        ])
        #expect(report.week == 13)
        #expect(report.players.map(\.playerId) == ["a", "b"])
        #expect(report.freshness == .current)
        #expect(report.players.first?.reportStatus == .out)
        #expect(report.players.first?.practiceStatus == .didNotParticipate)
    }

    @Test func unknownStatusBecomesNilRatherThanFailing() throws {
        let report = try map([row(week: 13, report: "probable")])
        #expect(report.players.first?.reportStatus == nil)
    }

    @Test func reportBehindTheLastPlayedGameIsStale() throws {
        #expect(try map([row(week: 11)]).freshness == .stale)
    }

    @Test func sourceOlderThanTheWindowIsStale() throws {
        let report = try map([row(week: 13)], now: "2026-12-15T12:00:00Z")
        #expect(report.freshness == .stale)
    }

    @Test func playedWeekGoesStaleOnceItsGameLeavesTheWindow() throws {
        // A finished season: the file keeps republishing, but this team stopped playing.
        let rows = [row(week: 12, updated: "2026-12-13T07:00:00+00:00")]
        let games = [game(week: 12, day: "2026-11-29", score: 20)]
        #expect(try map(rows, games: games, now: "2026-12-13T12:00:00Z").freshness == .stale)
    }

    @Test func playedWeekStaysCurrentInsideTheWindow() throws {
        let report = try map([row(week: 12)], now: "2026-12-06T12:00:00Z")
        #expect(report.freshness == .current)
    }

    @Test func preseasonScoresAreIgnored() throws {
        let games = [game(week: 3, day: "2026-08-28", score: 10, type: "PRE")]
        #expect(try map([row(week: 1)], games: games).freshness == .current)
    }

    @Test func badTimestampThrows() {
        #expect(throws: DepthError.self) { try map([row(week: 13, updated: "yesterday")]) }
    }
}
