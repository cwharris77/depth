import Foundation
import Testing

@testable import Depth

private let opponent = Team(
    id: "rams", city: "Los Angeles", name: "Rams", abbrev: "LAR", conference: "NFC",
    division: "West",
    colors: TeamColors(primary: "#003594", secondary: "#FFD100", accent: "#FFD100"),
    logo: nil, logoDark: nil)

private func game(week: Int, date: String?, time: String?, result: ScheduleResult? = nil)
    -> ScheduleGame
{
    ScheduleGame(
        week: week, isBye: false, date: date, kickoffTime: time, isHome: true,
        opponent: opponent, teamScore: nil, opponentScore: nil, result: result)
}

@Suite struct KickoffCountdownTests {
    @Test func kickoffIsTheEasternClockOnTheGameDay() {
        // 8:15 PM Eastern in December is 01:15 UTC the next day.
        let kickoff = game(week: 16, date: "2026-12-25", time: "20:15").kickoff
        #expect(kickoff == Date(timeIntervalSince1970: 1_798_247_700))
    }

    @Test func aDayAloneCannotMakeAKickoff() {
        #expect(game(week: 1, date: "2026-12-25", time: nil).kickoff == nil)
        #expect(game(week: 1, date: nil, time: "20:15").kickoff == nil)
        #expect(game(week: 1, date: "bad", time: "20:15").kickoff == nil)
    }

    @Test func countdownSplitsIntoDaysHoursMinutes() throws {
        let kickoff = Date(timeIntervalSince1970: 1_000_000)
        let now = kickoff.addingTimeInterval(-(2 * 86_400 + 6 * 3_600 + 34 * 60 + 20))
        let countdown = try #require(KickoffCountdown(until: kickoff, now: now))
        #expect(countdown.days == 2)
        #expect(countdown.hours == 6)
        #expect(countdown.minutes == 34)
        #expect(countdown.spoken == "2 days, 6 hours, 34 minutes")
    }

    @Test func countdownIsNilOnceKickoffArrives() {
        let kickoff = Date(timeIntervalSince1970: 1_000_000)
        #expect(KickoffCountdown(until: kickoff, now: kickoff) == nil)
        #expect(KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(60)) == nil)
    }

    @Test func spokenCountdownDropsALeadingZeroUnit() throws {
        let kickoff = Date(timeIntervalSince1970: 1_000_000)
        let soon = try #require(
            KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(-61)))
        #expect(soon.spoken == "1 minute")
        let hours = try #require(
            KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(-3 * 3_600 - 60)))
        #expect(hours.spoken == "3 hours, 1 minute")
    }

    @Test func unitLabelsAreSingularForExactlyOne() throws {
        let kickoff = Date(timeIntervalSince1970: 1_000_000)
        let one = try #require(
            KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(-90_000)))
        #expect(one.dayUnit == "day")
        #expect(one.hourUnit == "hour")
        let many = try #require(
            KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(-180_000)))
        #expect(many.dayUnit == "days")
        #expect(many.hourUnit == "hours")
        let none = try #require(
            KickoffCountdown(until: kickoff, now: kickoff.addingTimeInterval(-60)))
        #expect(none.dayUnit == "days")
        #expect(none.hourUnit == "hours")
    }

    @Test func nextGameIsTheFirstUnplayedOneNotYetKickedOff() {
        let schedule = TeamSchedule(
            season: 2026,
            games: [
                game(week: 14, date: "2026-12-07", time: "13:00", result: .win),
                game(week: 15, date: "2026-12-14", time: "13:00"),
                game(week: 16, date: "2026-12-25", time: "20:15"),
            ])
        let now = Date(timeIntervalSince1970: 1_796_947_200)  // 2026-12-11 UTC
        #expect(schedule.nextGame(now: now)?.week == 15)
        let later = Date(timeIntervalSince1970: 1_797_984_000)  // 2026-12-23 UTC
        #expect(schedule.nextGame(now: later)?.week == 16)
        #expect(schedule.nextGame(now: Date(timeIntervalSince1970: 1_798_675_200)) == nil)
    }

    @Test func aGameWithOnlyADateCountsThroughItsEasternDay() {
        let schedule = TeamSchedule(
            season: 2026, games: [game(week: 17, date: "2027-01-03", time: nil)])
        // 2027-01-03 23:00 Eastern is still that day; 2027-01-04 05:30 Eastern is not.
        #expect(schedule.nextGame(now: Date(timeIntervalSince1970: 1_799_035_200)) != nil)
        #expect(schedule.nextGame(now: Date(timeIntervalSince1970: 1_799_058_600)) == nil)
    }
}

@Test func aGameWithNoKickoffTimeCountsCalendarDays() throws {
    let game = ScheduleGame(
        week: 16, isBye: false, date: "2026-12-25", kickoffTime: nil, isHome: true,
        opponent: nil, teamScore: nil, opponentScore: nil, result: nil)
    let format = ISO8601DateFormatter()
    // Late on the 24th in New York is already the 25th in UTC.
    let eve = try #require(format.date(from: "2026-12-25T04:30:00Z"))
    #expect(game.daysUntil(now: eve) == 1)
    #expect(game.daysUntil(now: eve.addingTimeInterval(3600)) == 0)
    #expect(game.daysUntil(now: eve.addingTimeInterval(86_400 + 3600)) == nil)
}

@Test func recordSummarySaysHowFarTheSeasonHasRun() {
    func game(_ week: Int, _ result: ScheduleResult?) -> ScheduleGame {
        ScheduleGame(
            week: week, isBye: false, date: nil, kickoffTime: nil, isHome: true,
            opponent: nil, teamScore: nil, opponentScore: nil, result: result)
    }
    #expect(TeamSchedule(season: 2026, games: [game(1, nil)]).recordSummary == nil)
    #expect(
        TeamSchedule(season: 2026, games: [game(1, .win), game(2, .loss), game(3, nil)])
            .recordSummary == "1-1 after Week 2")
    #expect(
        TeamSchedule(season: 2026, games: [game(1, .win), game(2, .win)]).recordSummary == "2-0")
}
