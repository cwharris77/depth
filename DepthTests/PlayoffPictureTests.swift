import Foundation
import Testing

@testable import Depth

private func team(_ conference: String, _ seed: Int) -> Team {
    let id = "\(conference.lowercased())\(seed)"
    return Team(
        id: id, city: id, name: id.uppercased(), abbrev: id.uppercased(), conference: conference,
        division: "East",
        colors: TeamColors(primary: "#000000", secondary: "#ffffff", accent: "#ffffff"),
        logo: nil, logoDark: nil)
}

private func standings(
    count: Int = 16, status: @escaping (Int) -> PlayoffStanding.Status? = { _ in nil }
) -> [PlayoffStanding] {
    ["AFC", "NFC"].flatMap { conference in
        (1...count).map {
            PlayoffStanding(
                team: team(conference, $0), seed: $0, wins: 17 - $0, losses: $0, ties: 0,
                status: status($0))
        }
    }
}

private func game(
    _ type: String, _ home: (String, Int), _ away: (String, Int), _ score: (Int, Int)?,
    season: Int = 2026
) -> GameDTO {
    let ids = [home, away].map { "\($0.0.lowercased())\($0.1)" }
    return GameDTO(
        gameId: "\(type)-\(ids[1])-\(ids[0])", season: season, gameType: type, week: nil,
        gameday: "2027-01-16", gametime: "16:30", homeTeamId: ids[0], awayTeamId: ids[1],
        homeScore: score?.0, awayScore: score?.1, location: type == "SB" ? "Neutral" : "Home",
        awayMoneyline: nil, homeMoneyline: nil, spreadLine: nil, awaySpreadOdds: nil,
        homeSpreadOdds: nil, totalLine: nil, underOdds: nil, overOdds: nil, marketUpdatedAt: nil)
}

private func picture(
    season: Int = 2026, games: [GameDTO] = [], standings: [PlayoffStanding] = standings()
) -> PlayoffPicture {
    let teams = Dictionary(uniqueKeysWithValues: standings.map { ($0.id, $0.team) })
    let seeds = Dictionary(uniqueKeysWithValues: standings.map { ($0.id, $0.seed) })
    return PlayoffPicture(
        bracket: PostseasonBracketMapper.map(
            season: season, games: games, teamsById: teams, seeds: seeds),
        standings: standings)
}

private func pairs(
    _ picture: PlayoffPicture, _ round: PostseasonRoundKind, _ conference: String?
) -> [String] {
    (picture.bracket.rounds.first { $0.kind == round }?.matchups ?? [])
        .filter { $0.conference == conference }
        .map { "\($0.away?.team.id ?? "-")@\($0.home?.team.id ?? "-")" }
}

/// The AFC's Wild Card round with the seventh and sixth seeds winning on the road.
private let afcWildCard = [
    game("WC", ("AFC", 2), ("AFC", 7), (10, 20)),
    game("WC", ("AFC", 3), ("AFC", 6), (10, 20)),
    game("WC", ("AFC", 4), ("AFC", 5), (20, 10)),
]

@Suite struct PlayoffPictureTests {
    @Test func projectsTheFirstRoundFromTheStandings() {
        let picture = picture()
        #expect(picture.isProjected)
        #expect(pairs(picture, .wildCard, "AFC") == ["afc7@afc2", "afc6@afc3", "afc5@afc4"])
        // Only the resting team is known to be in the next round.
        #expect(pairs(picture, .divisional, "NFC") == ["-@nfc1", "-@-"])
        #expect(pairs(picture, .superBowl, nil) == ["-@-"])
        #expect(picture.bracket.byes.map(\.team.id) == ["afc1", "nfc1"])
    }

    @Test func aSixTeamFieldRestsTwoTeams() {
        let picture = picture(season: 2019)
        #expect(pairs(picture, .wildCard, "AFC") == ["afc6@afc3", "afc5@afc4"])
        #expect(pairs(picture, .divisional, "AFC") == ["-@afc1", "-@afc2"])
    }

    @Test func aPartialFieldIsNotProjected() {
        #expect(!picture(standings: standings(count: 5)).hasField)
        #expect(!picture(standings: []).hasField)
    }

    @Test func namesNoOpponentUntilTheRoundIsDone() {
        let picture = picture(games: Array(afcWildCard.dropLast()))
        #expect(!picture.isProjected)
        #expect(pairs(picture, .divisional, "AFC") == ["-@afc1", "-@-"])
    }

    @Test func reseedsOnceEveryWinnerIsKnown() {
        #expect(
            pairs(picture(games: afcWildCard), .divisional, "AFC") == ["afc7@afc1", "afc6@afc4"])
    }

    @Test func fillsInAroundAPartlyPublishedRound() {
        // The second and third seeds are sure to meet while the last game is still to be played.
        let published = picture(games: [
            game("WC", ("AFC", 2), ("AFC", 7), (20, 10)),
            game("WC", ("AFC", 3), ("AFC", 6), (20, 10)),
            game("DIV", ("AFC", 2), ("AFC", 3), nil),
        ])
        #expect(pairs(published, .wildCard, "AFC") == ["afc7@afc2", "afc6@afc3", "afc5@afc4"])
        #expect(pairs(published, .divisional, "AFC") == ["afc3@afc2", "-@afc1"])
        // One published game leaves the rest of the first round as the standings have it.
        let first = picture(games: [game("WC", ("NFC", 3), ("NFC", 6), nil)])
        #expect(
            Set(pairs(first, .wildCard, "NFC")) == ["nfc7@nfc2", "nfc6@nfc3", "nfc5@nfc4"])
        #expect(pairs(first, .wildCard, "AFC") == ["afc7@afc2", "afc6@afc3", "afc5@afc4"])
        #expect(first.bracket.byes.count == 2)
    }

    @Test func carriesWinnersToTheTitleGameAndSuperBowl() {
        let divisional = [
            game("DIV", ("AFC", 1), ("AFC", 7), (10, 20)),
            game("DIV", ("AFC", 4), ("AFC", 6), (20, 10)),
        ]
        let title = picture(games: afcWildCard + divisional)
        #expect(pairs(title, .conference, "AFC") == ["afc7@afc4"])
        let champions = picture(
            games: afcWildCard + divisional + [game("CON", ("AFC", 4), ("AFC", 7), (3, 6))])
        #expect(pairs(champions, .superBowl, nil) == ["afc7@-"])
        #expect(champions.latestGame(of: "afc7")?.round == .superBowl)
        #expect(champions.latestGame(of: "afc4")?.round == .conference)
        #expect(champions.latestGame(of: "afc9") == nil)
    }

    @Test func splitsTheTeamsOutsideTheField() {
        let picture = picture(standings: standings { $0 > 10 ? .eliminated : nil })
        #expect(picture.inTheRace("AFC").map(\.seed) == [8, 9, 10])
        #expect(picture.eliminated("NFC").map(\.seed) == Array(11...16))
    }

    @Test func mapsStatusesLeniently() {
        let rows = [("division", 1), ("something new", 2), (nil, 3)].map { status, seed in
            PlayoffStandingRowDTO(
                teamId: "afc\(seed)", playoffSeed: seed, playoffStatus: status, overallWins: 9,
                overallLosses: 5, overallTies: seed == 3 ? 1 : 0)
        }
        let teams = Dictionary(
            uniqueKeysWithValues: (1...3).map { ("afc\($0)", team("AFC", $0)) })
        let standings = PostseasonBracketMapper.picture(
            season: 2026, games: [], teamsById: teams, rows: rows
        ).standings
        #expect(standings.map(\.status) == [.division, nil, nil])
        #expect(standings.map(\.record) == ["9-5", "9-5", "9-5-1"])
    }

    @Test(arguments: [
        (PostseasonRoundKind.wildCard, "Jan 16–18"), (.divisional, "Jan 23–24"),
        (.conference, "Jan 31"), (.superBowl, "Feb 14"),
    ])
    func datesTheRounds(round: PostseasonRoundKind, dates: String) {
        #expect(PostseasonCalendar.dates(of: round, season: 2026) == dates)
        #expect(PostseasonCalendar.dates(of: round, season: 2019) == nil)
    }

    @Test(arguments: [
        (11, 14, 2026, false), (11, 15, 2026, true), (12, 28, 2026, true), (1, 10, 2025, true),
        (2, 20, 2025, true), (3, 1, 2026, false),
    ])
    func knowsItsSeason(month: Int, day: Int, season: Int, isActive: Bool) throws {
        let date = try #require(
            Calendar(identifier: .gregorian).date(
                from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
        #expect(PostseasonCalendar.season(at: date) == season)
        #expect(PostseasonCalendar.isActive(at: date) == isActive)
    }
}

@Suite @MainActor struct PlayoffHeadlineTests {
    private let before = Date(timeIntervalSince1970: 1_798_000_000)

    private func headline(
        _ picture: PlayoffPicture, _ teamId: String?, isOwn: Bool = true, now: Date? = nil
    ) -> [String] {
        let headline = PlayoffHeadline(
            picture: picture, teamId: teamId, isOwn: isOwn, now: now ?? before)
        return [headline.title, headline.detail]
    }

    @Test func speaksToTheProjection() {
        let picture = picture(standings: standings { $0 > 10 ? .eliminated : nil })
        #expect(
            headline(picture, "nfc7") == ["7th in the NFC", "Right now, you’d play at the NFC2"])
        #expect(
            headline(picture, "nfc2", isOwn: false)
                == ["2nd in the NFC", "Right now, they’d host the NFC7"])
        #expect(headline(picture, "nfc1") == ["1st in the NFC", "Right now, you’d get the bye"])
        #expect(headline(picture, "nfc8") == ["8th in the NFC", "Outside the field, still alive"])
        #expect(headline(picture, "nfc12") == ["Out of the playoffs", "See who’s in"])
        #expect(headline(picture, nil) == ["Playoff picture", "See who’s in"])
    }

    @Test func followsTheGames() {
        let picture = picture(games: afcWildCard + [game("DIV", ("AFC", 1), ("AFC", 7), nil)])
        #expect(headline(picture, "afc2") == ["Lost the Wild Card round", "AFC7 20, AFC2 10"])
        #expect(
            headline(picture, "afc7")
                == ["At the AFC1", "Divisional · Jan 16 · 4:30 PM ET"])
        #expect(headline(picture, "afc12") == ["Out of the playoffs", "See who’s left"])
        // 5:30 PM Eastern, an hour after kickoff.
        let during = Date(timeIntervalSince1970: 1_800_138_600)
        #expect(headline(picture, "afc1", now: during).last == "Divisional · Playing now")
    }
}

@Suite struct PlayoffPictureStoreTests {
    private actor Counter: DepthRepository {
        private(set) var reads = 0
        private var fails: Bool
        init(fails: Bool = false) { self.fails = fails }
        func recover() { fails = false }

        func playoffPicture(season: Int) async throws -> PlayoffPicture {
            reads += 1
            if fails { throw DepthError.offline }
            return picture(season: season)
        }
        func teams() async throws -> [Team] { [] }
        func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.offline }
        func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
            throw DepthError.offline
        }
        func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
            throw DepthError.offline
        }
        func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] {
            []
        }
        func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.offline }
        func latestBigMoment(teamId: String) async throws -> TeamEvent? { nil }
        func teamEvents(teamId: String) async throws -> [TeamEvent] { [] }
        func appConfig() async throws -> AppConfig { throw DepthError.offline }
    }

    @Test @MainActor func sharesOneReadUntilItIsOld() async {
        let repository = Counter()
        var now = Date(timeIntervalSince1970: 1_798_000_000)
        let store = PlayoffPictureStore(
            repository: repository, isActive: { _ in true }, now: { now })
        async let first: Void = store.refresh()
        async let second: Void = store.refresh()
        _ = await (first, second)
        await store.refresh()
        #expect(await repository.reads == 1)
        #expect(store.picture?.season == 2026)
        now += 11 * 60
        await store.refresh()
        #expect(await repository.reads == 2)
        await store.refresh(force: true)
        #expect(await repository.reads == 3)
    }

    @Test @MainActor func readsNothingOutOfSeasonAndRetriesAFailure() async {
        let resting = Counter()
        await PlayoffPictureStore(repository: resting, isActive: { _ in false }).refresh()
        #expect(await resting.reads == 0)

        let failing = Counter(fails: true)
        let store = PlayoffPictureStore(repository: failing, isActive: { _ in true })
        await store.refresh()
        #expect(store.picture == nil)
        await failing.recover()
        await store.refresh()
        #expect(store.picture != nil)
    }
}
