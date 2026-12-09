import Foundation
import Testing
@testable import Depth

// Schedule behavior translated from the web oracle: regular-season games only, one
// resolved card per week (including byes), and scores always from the selected team's
// perspective. Each expectation here is hand-derived from the fixtures below.

private func scheduleTeam(id: String, abbrev: String) -> Team {
    Team(
        id: id, city: id.capitalized, name: "Team", abbrev: abbrev,
        conference: "AFC", division: "East",
        colors: TeamColors(
            primary: "#00338d", secondary: "#d50a0a", accent: "#d50a0a"
        ),
        logo: nil, logoDark: nil
    )
}

private func scheduleGame(
    id: String,
    week: Int?,
    gameType: String = "REG",
    homeTeamId: String,
    awayTeamId: String,
    homeScore: Int? = nil,
    awayScore: Int? = nil,
    gameday: String? = "2025-09-07",
    gametime: String? = nil,
    location: String? = "Home",
    awayMoneyline: Double? = nil,
    homeMoneyline: Double? = nil,
    spreadLine: Double? = nil,
    awaySpreadOdds: Double? = nil,
    homeSpreadOdds: Double? = nil,
    totalLine: Double? = nil,
    underOdds: Double? = nil,
    overOdds: Double? = nil,
    marketUpdatedAt: String? = nil
) -> GameDTO {
    GameDTO(
        gameId: id, season: 2025, gameType: gameType, week: week, gameday: gameday,
        gametime: gametime,
        homeTeamId: homeTeamId, awayTeamId: awayTeamId, homeScore: homeScore,
        awayScore: awayScore, location: location, awayMoneyline: awayMoneyline,
        homeMoneyline: homeMoneyline, spreadLine: spreadLine,
        awaySpreadOdds: awaySpreadOdds, homeSpreadOdds: homeSpreadOdds,
        totalLine: totalLine, underOdds: underOdds, overOdds: overOdds,
        marketUpdatedAt: marketUpdatedAt
    )
}

@Test func mapsPlayedAwayGameFromSelectedTeamsPerspective() throws {
    let schedule = ScheduleDTO(teamId: "bills", season: 2025)
    let game = scheduleGame(
        id: "2025_01_BUF_NYJ", week: 1, homeTeamId: "jets", awayTeamId: "bills",
        homeScore: 17, awayScore: 24
    )

    let result = try ScheduleMapper.map(
        schedule: schedule,
        games: [game],
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
    )

    #expect(result.games.count == 1)
    #expect(result.games[0].opponent?.abbrev == "NYJ")
    #expect(result.games[0].isHome == false)
    #expect(result.games[0].teamScore == 24)
    #expect(result.games[0].opponentScore == 17)
    #expect(result.games[0].result == .win)
    #expect(result.games[0].market == nil)
}

@Test func mapsKickoffTimeFromGameDTO() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "kickoff", week: 1, homeTeamId: "bills", awayTeamId: "jets",
                gametime: "20:20"
            )
        ],
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
    )

    #expect(result.games[0].kickoffTime == "20:20")
}

@MainActor
@Test(arguments: [
    ("2025-01-12", 1_736_704_800.0, "Jan 12 · 1:00 PM ET", "Jan 12"),
    ("2025-08-10", 1_754_845_200.0, "Aug 10 · 1:00 PM ET", "Aug 10"),
])
func kickoffLabelUsesEasternTimeInWinterAndSummer(
    date: String, kickoffTimestamp: TimeInterval, upcomingLabel: String, dateOnlyLabel: String
) {
    let kickoff = Date(timeIntervalSince1970: kickoffTimestamp)
    let game = gameForDateLabel(date: date, time: "13:00")

    #expect(
        ScheduleKickoffFormatter.dateLabel(for: game, now: kickoff.addingTimeInterval(-1))
            == upcomingLabel)
    #expect(ScheduleKickoffFormatter.dateLabel(for: game, now: kickoff) == dateOnlyLabel)
}

@MainActor
@Test func dateLabelOmitsKickoffForCompletedAndPastGames() {
    let now = Date(timeIntervalSince1970: 1_735_689_600)  // Jan 1, 2025 UTC
    let completed = gameForDateLabel(date: "2025-01-12", time: "13:00", result: .win)
    let withoutResult = gameForDateLabel(date: "2024-12-30", time: "13:00")
    let sameDay = gameForDateLabel(date: "2024-12-31", time: "13:00")

    #expect(ScheduleKickoffFormatter.dateLabel(for: completed, now: now) == "Jan 12")
    #expect(ScheduleKickoffFormatter.dateLabel(for: withoutResult, now: now) == "Dec 30")
    #expect(ScheduleKickoffFormatter.dateLabel(for: sameDay, now: now) == "Dec 31")
    #expect(postseasonDateLabel(completed) == "JAN 12")
}

@MainActor
@Test func dateLabelFallsBackWhenKickoffIsMissingOrInvalid() {
    let now = Date(timeIntervalSince1970: 1_735_689_600)  // Jan 1, 2025 UTC
    let missing = gameForDateLabel(date: "2025-01-12", time: nil)
    let invalid = gameForDateLabel(date: "2025-01-12", time: "invalid")
    let invalidDate = gameForDateLabel(date: "invalid", time: "13:00")

    #expect(ScheduleKickoffFormatter.dateLabel(for: missing, now: now) == "Jan 12")
    #expect(ScheduleKickoffFormatter.dateLabel(for: invalid, now: now) == "Jan 12")
    #expect(ScheduleKickoffFormatter.dateLabel(for: invalidDate, now: now) == nil)
    #expect(postseasonDateLabel(invalidDate) == "DATE TBD")
}

private func gameForDateLabel(
    date: String, time: String?, result: ScheduleResult? = nil
) -> ScheduleGame {
    ScheduleGame(
        week: 1, isBye: false, date: date, kickoffTime: time, isHome: true,
        opponent: nil, teamScore: nil, opponentScore: nil, result: result
    )
}

@Test func scheduleInitiallySelectsNewestSeasonWithRegularSeasonGames() async {
    let current = TeamSchedule(season: 2026, games: [])
    let prior = testSchedule(season: 2025)
    let repository = ScheduleRepositoryFake(
        schedules: [nil: .success(current), 2025: .success(prior)]
    )
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)

    await viewModel.load()

    #expect(await viewModel.defaultSeason == 2026)
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.schedule?.season == 2025)
    #expect(await viewModel.isPastSeason)
}

@Test func decodesScheduleAndGameDTOsFromSnakeCasePayloads() throws {
    let scheduleData = Data(
        """
        { "team_id": "bills", "season": 2025 }
        """.utf8)
    let gameData = Data(
        """
        {
          "game_id": "2025_01_BUF_NYJ", "season": 2025, "game_type": "REG", "week": 1,
          "gameday": "2025-09-07", "gametime": "13:00",
          "home_team_id": "bills", "away_team_id": "jets",
          "home_score": 20, "away_score": 20, "location": "Neutral",
          "away_moneyline": 110, "home_moneyline": -130, "spread_line": 2.5,
          "away_spread_odds": -108, "home_spread_odds": -112, "total_line": 44.5,
          "under_odds": -105, "over_odds": -115,
          "market_updated_at": "2026-08-24T20:00:00.000Z"
        }
        """.utf8)

    let schedule = try JSONDecoder().decode(ScheduleDTO.self, from: scheduleData)
    let game = try JSONDecoder().decode(GameDTO.self, from: gameData)

    #expect(schedule.teamId == "bills")
    #expect(schedule.season == 2025)
    #expect(game.gameId == "2025_01_BUF_NYJ")
    #expect(game.gameType == "REG")
    #expect(game.gametime == "13:00")
    #expect(game.homeTeamId == "bills")
    #expect(game.awayTeamId == "jets")
    #expect(game.homeScore == 20)
    #expect(game.awayScore == 20)
    #expect(game.location == "Neutral")
    #expect(game.awayMoneyline == 110)
    #expect(game.homeMoneyline == -130)
    #expect(game.spreadLine == 2.5)
    #expect(game.marketUpdatedAt == "2026-08-24T20:00:00.000Z")
}

@Test func mapsMarketFromSelectedAwayTeamsPerspectiveAndRemovesVig() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "market", week: 1, homeTeamId: "jets", awayTeamId: "bills",
                location: "Neutral", awayMoneyline: 110, homeMoneyline: -130,
                spreadLine: 2.5, awaySpreadOdds: -108, homeSpreadOdds: -112,
                totalLine: 44.5, underOdds: -105, overOdds: -115,
                marketUpdatedAt: "2026-08-24T20:00:00.000Z"
            )
        ],
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
    )

    let market = try #require(result.games[0].market)
    #expect(market.teamMoneyline == 110)
    #expect(market.opponentMoneyline == -130)
    #expect(market.teamSpread == 2.5)
    #expect(market.teamSpreadOdds == -108)
    #expect(market.opponentSpreadOdds == -112)
    #expect(market.totalLine == 44.5)
    #expect(market.underOdds == -105)
    #expect(market.overOdds == -115)
    #expect(abs(try #require(market.impliedWinProbability) - 0.457256) < 0.000001)
    #expect(market.favoriteTeamId == "jets")
    #expect(market.isPickEm == false)
    #expect(market.isNeutralSite == true)
    #expect(market.source == .nflverse)
    #expect(market.updatedAt == "2026-08-24T20:00:00.000Z")
}

@Test func mapsPickEmWithoutFavoriteAndMissingSideWithoutProbability() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "pick-em", week: 1, homeTeamId: "bills", awayTeamId: "jets",
                homeMoneyline: -110, spreadLine: 0, awaySpreadOdds: -110,
                homeSpreadOdds: -110, totalLine: 42.5,
                marketUpdatedAt: "2026-08-24T20:00:00.000Z"
            )
        ],
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
    )

    let market = try #require(result.games[0].market)
    #expect(market.teamSpread == 0)
    #expect(market.favoriteTeamId == nil)
    #expect(market.isPickEm == true)
    #expect(market.impliedWinProbability == nil)
}

@Test func mapsHomeTieFromSelectedTeamsPerspective() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "home-tie", week: 1, homeTeamId: "bills", awayTeamId: "jets",
                homeScore: 20, awayScore: 20
            )
        ],
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
    )

    #expect(result.games[0].isHome == true)
    #expect(result.games[0].teamScore == 20)
    #expect(result.games[0].opponentScore == 20)
    #expect(result.games[0].result == .tie)
}

@Test func resolutionFillsMissingRegularSeasonWeekAsByeAndExcludesPostseason() throws {
    let schedule = ScheduleDTO(teamId: "bills", season: 2025)
    let games = [
        scheduleGame(id: "week-1", week: 1, homeTeamId: "bills", awayTeamId: "jets"),
        scheduleGame(id: "week-3", week: 3, homeTeamId: "bills", awayTeamId: "dolphins"),
        scheduleGame(
            id: "wild-card", week: 2, gameType: "WC", homeTeamId: "bills", awayTeamId: "jets"
        ),
    ]

    let result = try ScheduleMapper.map(
        schedule: schedule,
        games: games,
        teamsById: [
            "jets": scheduleTeam(id: "jets", abbrev: "NYJ"),
            "dolphins": scheduleTeam(id: "dolphins", abbrev: "MIA"),
        ]
    )

    #expect(result.games.map(\.week) == [1, 2, 3])
    #expect(result.games[1].isBye == true)
    #expect(result.games[1].opponent == nil)
}

@Test func mapsPostseasonRoundsIntoACompleteRunWithTerminalLoss() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "wild-card", week: nil, gameType: "WC", homeTeamId: "bills", awayTeamId: "jets",
                homeScore: 27, awayScore: 20, gameday: "2026-01-11"
            ),
            scheduleGame(
                id: "divisional", week: nil, gameType: "DIV", homeTeamId: "eagles",
                awayTeamId: "bills",
                homeScore: 24, awayScore: 17, gameday: "2026-01-18"
            ),
        ],
        teamsById: [
            "jets": scheduleTeam(id: "jets", abbrev: "NYJ"),
            "eagles": scheduleTeam(id: "eagles", abbrev: "PHI"),
        ],
        playoffSeed: 5
    )

    let postseason = try #require(result.postseason)
    #expect(postseason.seed == 5)
    #expect(postseason.rounds.map(\.kind) == [.wildCard, .divisional, .conference, .superBowl])
    #expect(postseason.rounds[0].game?.result == .win)
    #expect(postseason.rounds[1].game?.result == .loss)
    #expect(postseason.terminalRound == .divisional)
    #expect(postseason.rounds[2].game == nil)
}

@Test func invalidWeekProducesTypedDecodingError() {
    #expect(throws: DepthError.decoding("game bad-week: invalid week 0")) {
        try ScheduleMapper.map(
            schedule: ScheduleDTO(teamId: "bills", season: 2025),
            games: [scheduleGame(id: "bad-week", week: 0, homeTeamId: "bills", awayTeamId: "jets")],
            teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")]
        )
    }
}

@Test func missingOpponentProducesTypedDecodingError() {
    #expect(throws: DepthError.decoding("game missing-opponent: missing opponent jets")) {
        try ScheduleMapper.map(
            schedule: ScheduleDTO(teamId: "bills", season: 2025),
            games: [
                scheduleGame(
                    id: "missing-opponent", week: 1, homeTeamId: "bills", awayTeamId: "jets")
            ],
            teamsById: [:]
        )
    }
}

@Test func viewModelMarksASelectedEarlierSeasonAsPastForNullResults() async {
    let current = TeamSchedule(
        season: 2025,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "2025-09-07", isHome: true,
                opponent: scheduleTeam(id: "jets", abbrev: "NYJ"), teamScore: nil,
                opponentScore: nil, result: nil
            )
        ]
    )
    let past = TeamSchedule(
        season: 2024,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "2024-09-08", isHome: false,
                opponent: scheduleTeam(id: "jets", abbrev: "NYJ"), teamScore: nil,
                opponentScore: nil, result: nil
            )
        ]
    )
    let repository = ScheduleRepositoryFake(
        schedules: [nil: .success(current), 2024: .success(past)]
    )
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)

    await viewModel.load()
    #expect(await viewModel.isPastSeason == false)

    await viewModel.selectSeason(2024)
    #expect(await viewModel.loadState == .loaded)
    #expect(await viewModel.isPastSeason == true)
    #expect(await viewModel.schedule?.games[0].result == nil)
}

@Test func failedHistoricalLoadKeepsSeasonPickerVisibleAndCanRecover() async {
    let current = testSchedule(season: 2025)
    let repository = ScheduleRepositoryFake(
        schedules: [
            nil: .success(current),
            2024: .failure(.offline),
            2025: .success(current),
        ]
    )
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)

    await viewModel.load()
    await viewModel.selectSeason(2024)

    #expect(await viewModel.loadState == .failed(.offline))
    #expect(await viewModel.selectedSeason == 2024)
    #expect(await viewModel.showsSeasonPicker == true)

    await viewModel.selectSeason(2025)

    #expect(await viewModel.loadState == .loaded)
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.schedule?.season == 2025)
}

@Test func delayedOlderSeasonCannotOverwriteNewerSelection() async {
    let current = testSchedule(season: 2025)
    let older = testSchedule(season: 2024)
    let newer = testSchedule(season: 2023)
    let repository = DelayedScheduleRepository(defaultSchedule: current)
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)

    await viewModel.load()
    let firstSelection = Task { @MainActor in await viewModel.selectSeason(2024) }
    await repository.waitForRequest(season: 2024)

    let secondSelection = Task { @MainActor in await viewModel.selectSeason(2023) }
    await repository.waitForRequest(season: 2023)
    await repository.complete(season: 2023, with: newer)
    await secondSelection.value

    await repository.complete(season: 2024, with: older)
    await firstSelection.value

    #expect(await viewModel.selectedSeason == 2023)
    #expect(await viewModel.schedule?.season == 2023)
}

// the view already tracks whether a past season is selected and exposes
// selectSeason(_:) — the "Back to current" button's contract is that isPastSeason flips
// true once a past season is chosen and that selecting defaultSeason is the one-tap
// return, the same path the picker itself uses.
@Test func backToCurrentReturnsToTheDefaultSeason() async {
    let current = testSchedule(season: 2025)
    let past = testSchedule(season: 2024)
    let repository = ScheduleRepositoryFake(
        schedules: [nil: .success(current), 2024: .success(past), 2025: .success(current)]
    )
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)

    await viewModel.load()
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.isPastSeason == false)

    guard let defaultSeason = await viewModel.defaultSeason else {
        Issue.record("defaultSeason should resolve from the first load")
        return
    }

    await viewModel.selectSeason(2024)
    #expect(await viewModel.isPastSeason == true)
    #expect(await viewModel.schedule?.season == 2024)

    // The button calls exactly this: selectSeason(defaultSeason) — same path the picker
    // uses, so it refetches that year's schedule.
    await viewModel.selectSeason(defaultSeason)

    #expect(await viewModel.selectedSeason == defaultSeason)
    #expect(await viewModel.isPastSeason == false)
    #expect(await viewModel.schedule?.season == 2025)
}

// No postseason run means "missed" only once the
// season is decided. An upcoming or in-progress season says the playoffs haven't started,
// even when team_stats' standings position currently reads as a playoff seed.
private func playoffsSchedule(season: Int, result: ScheduleResult?, postseason: PostseasonRun?)
    -> TeamSchedule
{
    TeamSchedule(
        season: season,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "\(season)-09-07", isHome: true,
                opponent: scheduleTeam(id: "jets", abbrev: "NYJ"),
                teamScore: result == nil ? nil : 24, opponentScore: result == nil ? nil : 17,
                result: result
            )
        ],
        postseason: postseason
    )
}

private let emptyRun = PostseasonRun(
    seed: 3,
    rounds: PostseasonRoundKind.allCases.map { PostseasonRound(kind: $0, game: nil) }
)

@Test func upcomingSeasonWithoutARunSaysThePlayoffsHaveNotStarted() async {
    let current = playoffsSchedule(season: 2026, result: nil, postseason: nil)
    let viewModel = await ScheduleViewModel(
        teamId: "bills", repository: ScheduleRepositoryFake(schedules: [nil: .success(current)])
    )

    await viewModel.load()

    #expect(await viewModel.playoffsState == .notStarted)
}

@Test func inProgressSeasonHidesAStandingsPositionThatLooksLikeASeed() async {
    let current = playoffsSchedule(season: 2026, result: nil, postseason: emptyRun)
    let viewModel = await ScheduleViewModel(
        teamId: "bills", repository: ScheduleRepositoryFake(schedules: [nil: .success(current)])
    )

    await viewModel.load()

    #expect(await viewModel.playoffsState == .notStarted)
}

@Test func completedCurrentSeasonWithoutARunIsAMissedPostseason() async {
    let current = playoffsSchedule(season: 2025, result: .loss, postseason: nil)
    let viewModel = await ScheduleViewModel(
        teamId: "bills", repository: ScheduleRepositoryFake(schedules: [nil: .success(current)])
    )

    await viewModel.load()

    #expect(await viewModel.playoffsState == .missed)
}

@Test func pastSeasonWithAnUnscoredGameStillResolvesItsPlayoffs() async {
    let current = playoffsSchedule(season: 2026, result: nil, postseason: nil)
    let missed = playoffsSchedule(season: 2022, result: nil, postseason: nil)
    let qualified = playoffsSchedule(season: 2021, result: nil, postseason: emptyRun)
    let viewModel = await ScheduleViewModel(
        teamId: "bills",
        repository: ScheduleRepositoryFake(
            schedules: [nil: .success(current), 2022: .success(missed), 2021: .success(qualified)]
        )
    )

    await viewModel.load()
    await viewModel.selectSeason(2022)
    #expect(await viewModel.playoffsState == .missed)

    await viewModel.selectSeason(2021)
    #expect(await viewModel.playoffsState == .run(emptyRun))
}

@Test func regularSeasonRecordAndConferenceFeedThePostseasonHeader() throws {
    let result = try ScheduleMapper.map(
        schedule: ScheduleDTO(teamId: "bills", season: 2025),
        games: [
            scheduleGame(
                id: "w1", week: 1, homeTeamId: "bills", awayTeamId: "jets", homeScore: 24,
                awayScore: 17),
            scheduleGame(
                id: "w2", week: 2, homeTeamId: "jets", awayTeamId: "bills", homeScore: 20,
                awayScore: 20),
            scheduleGame(
                id: "w3", week: 3, homeTeamId: "jets", awayTeamId: "bills", homeScore: 30,
                awayScore: 10),
        ],
        teamsById: [
            "bills": scheduleTeam(id: "bills", abbrev: "BUF"),
            "jets": scheduleTeam(id: "jets", abbrev: "NYJ"),
        ]
    )

    #expect(result.conference == "AFC")
    #expect(result.regularSeasonRecord == "1-1-1")
    #expect(result.isRegularSeasonComplete)
}

@Test func superBowlTitleCarriesItsGameNumber() {
    #expect(PostseasonRoundKind.superBowl.title(season: 2025) == "SUPER BOWL LX")
    #expect(PostseasonRoundKind.superBowl.title(season: 2013) == "SUPER BOWL XLVIII")
    #expect(PostseasonRoundKind.superBowl.title(season: 2015) == "SUPER BOWL 50")
    #expect(PostseasonRoundKind.superBowl.title(season: 1966) == "SUPER BOWL I")
    #expect(PostseasonRoundKind.divisional.title(season: 2025) == "DIVISIONAL")
}

@Test func firstRoundByeFollowsTheFieldSize() {
    #expect(earnsFirstRoundBye(seed: 1, season: 2025))
    #expect(!earnsFirstRoundBye(seed: 2, season: 2025))
    #expect(earnsFirstRoundBye(seed: 2, season: 2019))
    #expect(!earnsFirstRoundBye(seed: 3, season: 2019))
    #expect(!earnsFirstRoundBye(seed: 0, season: 2019))
}

private func testSchedule(season: Int) -> TeamSchedule {
    TeamSchedule(
        season: season,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "\(season)-09-07", isHome: true,
                opponent: scheduleTeam(id: "jets", abbrev: "NYJ"), teamScore: nil,
                opponentScore: nil, result: nil
            )
        ]
    )
}

private actor ScheduleRepositoryFake: DepthRepository {
    let schedules: [Int?: Result<TeamSchedule, DepthError>]

    init(schedules: [Int?: Result<TeamSchedule, DepthError>]) {
        self.schedules = schedules
    }

    func teams() async throws -> [Team] { [] }

    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }

    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }

    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        guard let result = schedules[season] else { throw DepthError.notFound }
        return try result.get()
    }

    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }

    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }
}

private actor DelayedScheduleRepository: DepthRepository {
    private let defaultSchedule: TeamSchedule
    private var requests = Set<Int>()
    private var requestWaiters: [Int: CheckedContinuation<Void, Never>] = [:]
    private var responseWaiters: [Int: CheckedContinuation<TeamSchedule, Error>] = [:]

    init(defaultSchedule: TeamSchedule) {
        self.defaultSchedule = defaultSchedule
    }

    func teams() async throws -> [Team] { [] }

    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }

    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }

    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        guard let season else { return defaultSchedule }
        requests.insert(season)
        requestWaiters.removeValue(forKey: season)?.resume()
        return try await withCheckedThrowingContinuation { continuation in
            responseWaiters[season] = continuation
        }
    }

    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }

    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }

    func waitForRequest(season: Int) async {
        if requests.contains(season) { return }
        await withCheckedContinuation { continuation in
            requestWaiters[season] = continuation
        }
    }

    func complete(season: Int, with schedule: TeamSchedule) {
        responseWaiters.removeValue(forKey: season)?.resume(returning: schedule)
    }
}

@Test func mixedScheduleKeepsPreseasonOutOfRegularSeasonRecord() throws {
    let schedule = ScheduleDTO(teamId: "bills", season: 2025)
    let games = [
        scheduleGame(
            id: "preseason", week: 3, gameType: "PRE", homeTeamId: "bills",
            awayTeamId: "jets", homeScore: 99, awayScore: 0),
        scheduleGame(
            id: "regular-win", week: 1, homeTeamId: "bills",
            awayTeamId: "jets", homeScore: 24, awayScore: 17),
        scheduleGame(
            id: "regular-loss", week: 2, homeTeamId: "bills",
            awayTeamId: "jets", homeScore: 10, awayScore: 20),
    ]
    let result = try ScheduleMapper.map(
        schedule: schedule, games: games,
        teamsById: ["jets": scheduleTeam(id: "jets", abbrev: "NYJ")])
    #expect(result.regularSeasonRecord == "1-1")
    #expect(result.games.map(\.teamScore) == [24, 10])
    #expect(result.preseason.map(\.teamScore) == [99])
    #expect(result.preseason.map(\.result) == [.win])
}

@Test func preseasonHallOfFameGameIsTitledByNameNotWeekZero() throws {
    let schedule = ScheduleDTO(teamId: "cardinals", season: 2026)
    let games = [
        scheduleGame(
            id: "2026_PRE_401873271", week: 0, gameType: "PRE", homeTeamId: "cardinals",
            awayTeamId: "panthers", homeScore: 30, awayScore: 33, gameday: "2026-08-06",
            location: "Neutral"
        ),
        scheduleGame(
            id: "2026_PRE_401873640", week: 1, gameType: "PRE", homeTeamId: "raiders",
            awayTeamId: "cardinals", homeScore: 14, awayScore: 27, gameday: "2026-08-13"
        ),
    ]

    let result = try ScheduleMapper.map(
        schedule: schedule,
        games: games,
        teamsById: [
            "panthers": scheduleTeam(id: "panthers", abbrev: "CAR"),
            "raiders": scheduleTeam(id: "raiders", abbrev: "LV"),
        ]
    )

    #expect(result.preseason.map(\.weekTitle) == ["Hall of Fame", "Week 1"])
    #expect(result.games.isEmpty)
}

// The team page re-runs `load()` each time Schedule reappears after a page switch. The
// chosen past season and phase must survive that rather than resetting to the defaults.
@Test func reloadAfterPageSwitchKeepsSelectedSeasonAndPhase() async {
    let current = testSchedule(season: 2025)
    let past = testSchedule(season: 2024)
    let repository = ScheduleRepositoryFake(
        schedules: [nil: .success(current), 2024: .success(past)]
    )
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)
    #expect(await viewModel.phase == .regular)

    await viewModel.load()
    await viewModel.selectSeason(2024)
    await MainActor.run { viewModel.phase = .playoffs }

    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2024)
    #expect(await viewModel.schedule?.season == 2024)
    #expect(await viewModel.phase == .playoffs)
}

@Test func refreshKeepsTheLoadedScheduleOnScreenUntilTheReloadResolves() async {
    let current = testSchedule(season: 2025)
    let repository = DelayedScheduleRepository(defaultSchedule: current)
    let viewModel = await ScheduleViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    let refresh = Task { @MainActor in await viewModel.load() }
    await repository.waitForRequest(season: 2025)

    #expect(await viewModel.loadState == .loaded)
    #expect(await viewModel.schedule?.season == 2025)

    await repository.complete(season: 2025, with: current)
    await refresh.value
    #expect(await viewModel.loadState == .loaded)
}

// MARK: - Super Bowl emphasis

private func postseasonGame(
    isHome: Bool = false, isNeutralSite: Bool = false, result: ScheduleResult?, team: Int? = nil,
    opponent: Int? = nil
) -> ScheduleGame {
    ScheduleGame(
        week: 22, isBye: false, date: "2026-02-08", isHome: isHome, isNeutralSite: isNeutralSite,
        opponent: scheduleTeam(id: "chiefs", abbrev: "KC"), teamScore: team,
        opponentScore: opponent, result: result)
}

@Test func onlyADecidedSuperBowlShowsTheTrophy() {
    let won = PostseasonRound(
        kind: .superBowl, game: postseasonGame(result: .win, team: 31, opponent: 24))
    let lost = PostseasonRound(
        kind: .superBowl, game: postseasonGame(result: .loss, team: 20, opponent: 24))
    let upcoming = PostseasonRound(kind: .superBowl, game: postseasonGame(result: nil))
    let empty = PostseasonRound(kind: .superBowl, game: nil)
    #expect(won.showsTrophy && lost.showsTrophy)
    #expect(!upcoming.showsTrophy && !empty.showsTrophy)
    for kind in PostseasonRoundKind.allCases where kind != .superBowl {
        let round = PostseasonRound(
            kind: kind, game: postseasonGame(result: .win, team: 31, opponent: 24))
        #expect(!round.showsTrophy && !round.emphasizesResult && !round.isChampionship)
    }
}

@Test func superBowlEmphasisFollowsTheGameNotTheResult() {
    #expect(PostseasonRound(kind: .superBowl, game: postseasonGame(result: nil)).emphasizesResult)
    #expect(!PostseasonRound(kind: .superBowl, game: nil).emphasizesResult)
}

@Test func onlyAWonSuperBowlIsAChampionship() {
    #expect(
        PostseasonRound(
            kind: .superBowl, game: postseasonGame(result: .win, team: 31, opponent: 24)
        ).isChampionship)
    #expect(
        !PostseasonRound(
            kind: .superBowl, game: postseasonGame(result: .loss, team: 20, opponent: 24)
        ).isChampionship)
    #expect(!PostseasonRound(kind: .superBowl, game: postseasonGame(result: nil)).isChampionship)
}

@Test func championshipLabelEndsInChampions() {
    let won = PostseasonRound(
        kind: .superBowl, game: postseasonGame(result: .win, team: 31, opponent: 24))
    #expect(
        won.accessibilityLabel(season: 2025, dateText: "FEB 8")
            == "SUPER BOWL LX, at KC, W 31-24, FEB 8, champions")
    let lost = PostseasonRound(
        kind: .superBowl, game: postseasonGame(isHome: true, result: .loss, team: 20, opponent: 24))
    #expect(
        lost.accessibilityLabel(season: 2025, dateText: "FEB 8")
            == "SUPER BOWL LX, vs KC, L 20-24, FEB 8")
    let neutral = PostseasonRound(
        kind: .superBowl,
        game: postseasonGame(isNeutralSite: true, result: .win, team: 29, opponent: 13))
    #expect(
        neutral.accessibilityLabel(season: 2025, dateText: "FEB 8")
            == "SUPER BOWL LX, vs KC, W 29-13, FEB 8, champions")
}

@Test func opponentPrefixIsVsAtHomeOrANeutralSiteAndAtOtherwise() {
    let kc = scheduleTeam(id: "chiefs", abbrev: "KC")
    #expect(postseasonGame(isHome: true, result: .win).opponentLine(for: kc) == "vs KC")
    #expect(postseasonGame(isNeutralSite: true, result: .win).opponentLine(for: kc) == "vs KC")
    #expect(postseasonGame(result: .win).opponentLine(for: kc) == "at KC")
}

@Test func scheduleGameDecodesWithoutANeutralSiteFlagAsNotNeutral() throws {
    let game = postseasonGame(isNeutralSite: true, result: .win, team: 29, opponent: 13)
    let encoded = try JSONEncoder().encode(game)
    #expect(try JSONDecoder().decode(ScheduleGame.self, from: encoded).isNeutralSite)
    var object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    object.removeValue(forKey: "isNeutralSite")
    let legacy = try JSONSerialization.data(withJSONObject: object)
    #expect(try JSONDecoder().decode(ScheduleGame.self, from: legacy).isNeutralSite == false)
}

@MainActor
@Test func celebrationPlaysOncePerTeamAndSeasonPerLaunch() {
    let ledger = SuperBowlCelebrationLedger(replaysEveryVisit: false)
    #expect(!ledger.hasPlayed(teamId: "seahawks", season: 2025))
    #expect(ledger.claim(teamId: "seahawks", season: 2025))
    #expect(ledger.hasPlayed(teamId: "seahawks", season: 2025))
    #expect(!ledger.claim(teamId: "seahawks", season: 2025))
    #expect(ledger.claim(teamId: "seahawks", season: 2024))
    #expect(ledger.claim(teamId: "bills", season: 2025))
    ledger.reset()
    #expect(!ledger.hasPlayed(teamId: "seahawks", season: 2025))
    #expect(ledger.claim(teamId: "seahawks", season: 2025))
}

@MainActor
@Test func replayHookTreatsEveryVisitAsTheFirst() {
    let ledger = SuperBowlCelebrationLedger(replaysEveryVisit: true)
    #expect(ledger.claim(teamId: "seahawks", season: 2025))
    #expect(!ledger.hasPlayed(teamId: "seahawks", season: 2025))
    #expect(ledger.claim(teamId: "seahawks", season: 2025))
}

@Test func superBowlTextReadsOnEveryFill() {
    // Seahawks navy takes white; Steelers gold takes near-black.
    let navy = SuperBowlPalette(
        colors: JerseyColors(primary: "#002244", secondary: "#69BE28", accent: "#A5ACAF"))
    #expect(navy.fillHex == "#002244" && navy.accentHex == "#69BE28" && navy.inkHex == "#ffffff")
    let gold = SuperBowlPalette(
        colors: JerseyColors(primary: "#FFB612", secondary: "#101820", accent: "#101820"))
    #expect(gold.inkHex == darkBackgroundHex)
    #expect(contrastRatio(gold.inkHex, gold.fillHex) >= 4.5)
    #expect(contrastRatio(navy.inkHex, navy.fillHex) >= 4.5)
}

@Test func confettiFallsAndFadesOutByTheEndOfTheBurst() {
    let fleck = ConfettiFleck(
        velocity: CGVector(dx: 100, dy: -600), spin: 3, phase: 0, colorIndex: 0)
    #expect(fleck.offset(at: 0.3).y < 0)
    #expect(fleck.offset(at: 1.7).y > fleck.offset(at: 0.6).y)
    #expect(ConfettiFleck.opacity(at: 0.2) == 1)
    #expect(ConfettiFleck.opacity(at: SuperBowlTiming.confettiDuration) == 0)
    #expect(ConfettiFleck.burst().count == 48)
}

@Test func scoreSummaryWaitsForAResultAndBothScores() {
    #expect(postseasonGame(result: .win, team: 29, opponent: 13).scoreSummary == "W 29-13")
    #expect(postseasonGame(result: nil).scoreSummary == "Upcoming")
    #expect(postseasonGame(result: .win, team: 29, opponent: nil).scoreSummary == "Upcoming")
}

@Test func championsBeatLandsAfterTheBarSweep() {
    let timing = PostseasonLadderTiming(terminalIndex: 3)
    #expect(
        abs(timing.championsDelay - (timing.sweepDelay + PostseasonLadderTiming.sweepDuration))
            < 1e-9)
    #expect(
        abs(timing.championsBeatDelay - (timing.championsDelay + SuperBowlTiming.sweepDuration))
            < 1e-9)
}
