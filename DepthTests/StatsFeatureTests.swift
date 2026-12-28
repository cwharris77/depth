import Foundation
import Testing
@testable import Depth

// the Stats page's "Back to current" affordance. The view model must tell the
// view when a completed past season is selected (vs. the current/upcoming tab) and
// return to the current season on demand — the same one-tap contract the roster's
// existing "Back to today" (`HistoryViewModel.selectImmediately(.current(...))`) has.

private func statsTeam() -> Team {
    Team(
        id: "bills", city: "Buffalo", name: "Bills", abbrev: "BUF",
        conference: "AFC", division: "East",
        colors: TeamColors(
            primary: "#00338d", secondary: "#d50a0a", accent: "#d50a0a"
        ),
        logo: nil, logoDark: nil
    )
}

private func statsSeason(_ season: Int) -> TeamSeasonStats {
    TeamSeasonStats(
        season: season,
        overallWins: 12, overallLosses: 4, overallTies: 0,
        homeWins: 7, homeLosses: 2,
        roadWins: 5, roadLosses: 2,
        divisionWins: 3, divisionLosses: 1,
        conferenceWins: 8, conferenceLosses: 4,
        pointsFor: 402, pointsAgainst: 291, pointDifferential: 111,
        matchupMetrics: nil
    )
}

/// The all-zero `team_stats` row ingest writes as soon as a season's schedule exists.
private func unstartedSeason(_ season: Int) -> TeamSeasonStats {
    TeamSeasonStats(
        season: season,
        overallWins: 0, overallLosses: 0, overallTies: 0,
        homeWins: 0, homeLosses: 0,
        roadWins: 0, roadLosses: 0,
        divisionWins: 0, divisionLosses: 0,
        conferenceWins: 0, conferenceLosses: 0,
        pointsFor: 0, pointsAgainst: 0, pointDifferential: 0,
        matchupMetrics: nil
    )
}

private func statsPage(
    seasons: [Int] = [2025, 2024, 2023],
    upcomingSeason: Int? = nil
) -> TeamStatsPage {
    TeamStatsPage(
        team: statsTeam(),
        seasons: seasons.map(statsSeason),
        upcomingSeason: upcomingSeason,
        currentSeason: 2025
    )
}

private actor StatsRepositoryFake: DepthRepository {
    let page: TeamStatsPage
    let leadersBySeason: [Int: RosterLeaders]

    init(page: TeamStatsPage, leadersBySeason: [Int: RosterLeaders] = [:]) {
        self.page = page
        self.leadersBySeason = leadersBySeason
    }

    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        throw DepthError.notFound
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage { page }
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }
    func rosterLeaders(teamId: String, season: Int) async throws -> RosterLeaders? {
        leadersBySeason[season]
    }
    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }
}

@Test func pastSeasonSelectionFlagsBackToCurrentAndReturnsOnDemand() async {
    let viewModel = await TeamStatsViewModel(
        teamId: "bills", repository: StatsRepositoryFake(page: statsPage()))
    await viewModel.load()

    // Defaults to the newest real season (web parity) — the current tab, no escape needed.
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.isViewingPastSeason == false)

    await viewModel.selectSeason(2024)
    #expect(await viewModel.isViewingPastSeason == true)

    await viewModel.backToCurrentSeason()
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.isViewingPastSeason == false)
}

// An unstarted season's 0-0 row sorts newest-first; Stats opens on the last season with
// games rather than an all-zero page, and "Back to current" still reaches the empty one.
@Test func emptyCurrentSeasonFallsBackToTheLastSeasonWithGames() async {
    let page = TeamStatsPage(
        team: statsTeam(),
        seasons: [unstartedSeason(2026), statsSeason(2025), statsSeason(2024)],
        upcomingSeason: 2026,
        currentSeason: 2026
    )
    let viewModel = await TeamStatsViewModel(
        teamId: "bills", repository: StatsRepositoryFake(page: page))
    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.isViewingPastSeason == true)

    await viewModel.backToCurrentSeason()
    #expect(await viewModel.selectedSeason == 2026)
    #expect(await viewModel.isViewingPastSeason == false)
}

@Test func emptyNewestSeasonWithoutUpcomingStillFallsBackAndCanReturn() async {
    let page = TeamStatsPage(
        team: statsTeam(),
        seasons: [unstartedSeason(2026), statsSeason(2025)],
        upcomingSeason: nil,
        currentSeason: 2026
    )
    let viewModel = await TeamStatsViewModel(
        teamId: "bills", repository: StatsRepositoryFake(page: page))
    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.isViewingPastSeason == true)

    await viewModel.backToCurrentSeason()
    #expect(await viewModel.selectedSeason == 2026)
}

@Test func onlyEmptySeasonsKeepsTheNewestSelected() async {
    let page = TeamStatsPage(
        team: statsTeam(), seasons: [unstartedSeason(2026)], upcomingSeason: 2026,
        currentSeason: 2026)
    let viewModel = await TeamStatsViewModel(
        teamId: "bills", repository: StatsRepositoryFake(page: page))
    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2026)
}

@Test func upcomingSeasonIsTheBackToCurrentTargetDuringOffSeason() async {
    let viewModel = await TeamStatsViewModel(
        teamId: "bills", repository: StatsRepositoryFake(page: statsPage(upcomingSeason: 2026))
    )
    await viewModel.load()

    // Web parity: the newest real season is the initial tab even during the off-season,
    // so it is already a "past" selection with a back-to-current escape to the 2026 chip.
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.currentSeason == 2026)
    #expect(await viewModel.isViewingPastSeason == true)

    await viewModel.backToCurrentSeason()
    #expect(await viewModel.selectedSeason == 2026)
    #expect(await viewModel.isViewingPastSeason == false)
}

@Test func backToCurrentIsAStrictlyLocalSelectionWithNoRefetch() async {
    let repository = StatsRepositoryFake(page: statsPage())
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    await viewModel.selectSeason(2023)
    await viewModel.backToCurrentSeason()

    // Selecting "current" is pure state — it never re-reads team_stats (cheaper than
    // web, which refetches on every tab switch).
    #expect(await viewModel.selectedSeason == 2025)
    #expect(await viewModel.loadState == .loaded)
}

// The team page re-runs `load()` each time Stats reappears after a page switch; the
// chosen season must survive it.
@Test func reloadAfterPageSwitchKeepsSelectedSeason() async {
    let repository = StatsRepositoryFake(page: statsPage())
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()
    await viewModel.selectSeason(2023)

    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2023)
}

/// Roster leaders are re-derived per season tab (web parity: getRosterLeaders takes a
/// season param, not pinned to the roster's newest season). `load()` fans the read out
/// once per season up front; switching tabs afterward reads the cached-by-season result
/// with no refetch, same as `selectedSeasonStats`.
@Test func selectedSeasonLeadersFollowsTheActiveSeasonTab() async {
    let leaders2025 = RosterLeaders(
        season: 2025,
        passing: Leader(playerId: "qb1", name: "2025 Leader", line: "1/1 · 1 yds · 1 TD"),
        rushing: nil, receiving: nil
    )
    let leaders2024 = RosterLeaders(
        season: 2024,
        passing: Leader(playerId: "qb2", name: "2024 Leader", line: "2/2 · 2 yds · 2 TD"),
        rushing: nil, receiving: nil
    )
    let repository = StatsRepositoryFake(
        page: statsPage(), leadersBySeason: [2025: leaders2025, 2024: leaders2024]
    )
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    #expect(await viewModel.selectedSeasonLeaders?.passing?.name == "2025 Leader")

    await viewModel.selectSeason(2024)
    await viewModel.loadSeasonExtras()
    #expect(await viewModel.selectedSeasonLeaders?.passing?.name == "2024 Leader")

    // 2023 has no leaders row (e.g. no ingested player_stats that season) — the card
    // simply has nothing to show, not a stale prior season's leaders.
    await viewModel.selectSeason(2023)
    await viewModel.loadSeasonExtras()
    #expect(await viewModel.selectedSeasonLeaders == nil)
}

/// Serves the stats page until told to fail, and last season's schedule for the pace line.
private actor FlakyStatsRepositoryFake: DepthRepository {
    let page: TeamStatsPage
    let schedules: [Int: TeamSchedule]
    let history: TeamStatHistory?
    private var failStats = false

    init(
        page: TeamStatsPage, schedules: [Int: TeamSchedule] = [:],
        history: TeamStatHistory? = nil
    ) {
        self.page = page
        self.schedules = schedules
        self.history = history
    }

    func startFailing() { failStats = true }

    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        guard let season, let schedule = schedules[season] else { throw DepthError.notFound }
        return schedule
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage {
        if failStats { throw DepthError.server("offline") }
        return page
    }
    func rosterLeaders(teamId: String, season: Int) async throws -> RosterLeaders? {
        if failStats { throw DepthError.offline }
        return RosterLeaders(
            season: season,
            passing: Leader(playerId: "qb", name: "Leader \(season)", line: "1 yds"),
            rushing: nil, receiving: nil)
    }
    func teamSeasonStats(teamId: String, season: Int) async throws -> TeamSeasonStatsFile? {
        if failStats { throw DepthError.offline }
        guard let seasonHistory = history?.season(season) else { return nil }
        return TeamSeasonStatsFile(season: season, history: seasonHistory, ranks: nil)
    }
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }
    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }
}

/// A failed refresh over a page already on screen keeps that page and flags the retry row;
/// only a first load with nothing to show becomes the error state.
@Test func failedRefreshKeepsTheCachedPageOnScreen() async {
    let repository = FlakyStatsRepositoryFake(page: statsPage())
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()
    #expect(await viewModel.refreshFailed == false)

    await repository.startFailing()
    await viewModel.load()
    #expect(await viewModel.loadState == .loaded)
    #expect(await viewModel.page != nil)
    #expect(await viewModel.refreshFailed)
    // Leaders already shown survive the failed refresh rather than blanking.
    #expect(await viewModel.selectedSeasonLeaders?.passing?.name == "Leader 2025")

    let cold = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await cold.load()
    #expect(await cold.loadState == .failed(.server("offline")))
}

/// The pace line compares against last season's schedule through the same number of games.
@Test func loadFetchesLastSeasonsScheduleForThePaceLine() async {
    let prior = TeamSchedule(
        season: 2024,
        games: (1...16).map { week in
            ScheduleGame(
                week: week, isBye: false, date: nil, isHome: true, opponent: nil,
                teamScore: nil, opponentScore: nil, result: week <= 10 ? .win : .loss)
        }
    )
    let repository = FlakyStatsRepositoryFake(page: statsPage(), schedules: [2024: prior])
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    let pace = await viewModel.selectedSeasonPace
    #expect(pace?.priorSeason == 2024)
    #expect(pace?.priorRecord == "10-6")
    #expect(pace?.winDelta == 2)
}

/// The team's stat file feeds recent form, and the upcoming schedule feeds the opener line.
@Test func loadReadsTheTeamFileAndTheUpcomingOpener() async {
    func window(games: Int, through: Int?, rushRank: Int) -> TeamAllowedWindow {
        TeamAllowedWindow(
            games: games, throughWeek: through,
            rates: TeamAllowedRates(rushingYards: 151),
            ranks: TeamAllowedRanks(
                passingYards: 16, rushingYards: rushRank, totalYards: 16),
            rankedTeams: 32)
    }
    let history = TeamStatHistory(seasons: [
        TeamSeasonHistory(
            season: 2025, allowed: window(games: 17, through: nil, rushRank: 20),
            recent: window(games: 4, through: 18, rushRank: 31), games: [])
    ])
    let opener = TeamSchedule(
        season: 2026,
        games: [
            ScheduleGame(
                week: 1, isBye: false, date: "2026-09-13", isHome: true, opponent: statsTeam(),
                teamScore: nil, opponentScore: nil, result: nil)
        ])
    let repository = FlakyStatsRepositoryFake(
        page: statsPage(upcomingSeason: 2026), schedules: [2026: opener], history: history)
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    #expect(await viewModel.selectedSeason == 2025)
    #expect(
        await viewModel.selectedRecentForm?.headline
            == "Allowed the 2nd-most rushing yards in the NFL")
    #expect(await viewModel.selectedSeasonOpener == nil)

    await viewModel.selectSeason(2026)
    #expect(await viewModel.selectedSeasonOpener?.summary == "Opens Sep 13 vs. Bills")

    // A refresh that can't reach the file keeps what it already showed.
    await repository.startFailing()
    await viewModel.load()
    #expect(await viewModel.seasonHistory(2025) != nil)
}

/// The storyline comes from the selected season's signals, and only once that season has the
/// two games ranks need.
@Test func selectedStorylineFollowsTheSelectedSeasonsSignals() async {
    let streak = TeamSignal(
        kind: .streak, family: "early-season", score: 2, games: 17, values: ["length": 5],
        terms: ["result": "win"], numbers: [:], evidence: ["streak"])
    let history = TeamStatHistory(seasons: [
        TeamSeasonHistory(
            season: 2025, allowed: nil, recent: nil, games: [], signals: [streak]),
        TeamSeasonHistory(
            season: 2026, allowed: nil, recent: nil, games: [], signals: [streak]),
    ])
    let repository = FlakyStatsRepositoryFake(
        page: statsPage(upcomingSeason: 2026), history: history)
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    #expect(await viewModel.selectedStoryline?.season == 2025)
    #expect(await viewModel.selectedStoryline?.lead.kind == .streak)

    await viewModel.selectSeason(2024)
    #expect(await viewModel.selectedStoryline == nil)

    // No games yet: the page keeps last season's carried-over story instead.
    await viewModel.selectSeason(2026)
    #expect(await viewModel.selectedStoryline == nil)
}

/// The current season reads as complete once its regular season is played out, so a playoff
/// run can't leave a regular-season streak worded as current.
@Test(arguments: [(11, 5, false), (11, 6, true)])
func storylineIsFinalOnceTheRegularSeasonIsPlayed(wins: Int, losses: Int, isFinal: Bool) async {
    let streak = TeamSignal(
        kind: .streak, family: "early-season", score: 2, games: wins + losses,
        values: ["length": 5], terms: ["result": "win"], numbers: [:], evidence: ["streak"])
    let history = TeamStatHistory(seasons: [
        TeamSeasonHistory(season: 2025, allowed: nil, recent: nil, games: [], signals: [streak])
    ])
    let season = TeamSeasonStats(
        season: 2025, overallWins: wins, overallLosses: losses, overallTies: 0,
        homeWins: 0, homeLosses: 0, roadWins: 0, roadLosses: 0, divisionWins: 0,
        divisionLosses: 0, conferenceWins: 0, conferenceLosses: 0, pointsFor: 402,
        pointsAgainst: 291, pointDifferential: 111, matchupMetrics: nil)
    let page = TeamStatsPage(
        team: statsTeam(), seasons: [season], upcomingSeason: nil, currentSeason: 2025)
    let repository = FlakyStatsRepositoryFake(page: page, history: history)
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    #expect(await viewModel.selectedStoryline?.isFinal == isFinal)
}

private func identityScoring(
    games: Int, offense: Int, defense: Int, turnovers: Int
) -> TeamScoringSummary {
    TeamScoringSummary(
        games: games, pointsPerGame: 19, pointsRank: offense, pointsAllowedPerGame: 17.1,
        pointsAllowedRank: defense, rankedTeams: 32, turnoverMarginPerGame: -0.6,
        turnoverMarginRank: turnovers)
}

private func identityHistory(games: Int, signals: [TeamSignal]) -> TeamStatHistory {
    TeamStatHistory(seasons: [
        TeamSeasonHistory(
            season: 2025, allowed: nil, recent: nil, games: [],
            scoring: identityScoring(games: games, offense: 24, defense: 2, turnovers: 27),
            signals: signals),
        TeamSeasonHistory(
            season: 2024, allowed: nil, recent: nil, games: [],
            scoring: identityScoring(games: 17, offense: 3, defense: 6, turnovers: 9)),
    ])
}

@Test func identityAppearsFromFourGamesAndDropsRepeatedThreads() async throws {
    let oneScore = TeamSignal(
        kind: .oneScore, family: "league", score: 2, games: 7,
        values: [
            "wins": 2, "losses": 5, "overall_win_pct": 0.46, "overall_wins": 6,
            "overall_losses": 7,
        ],
        terms: [:], numbers: [:], evidence: ["one-score"])
    let scoringMove = TeamSignal(
        kind: .bigMove, family: "prior-season", score: 3, games: 13,
        values: ["rank": 24, "value": 19, "prior_rank": 3, "prior_value": 27.4],
        terms: ["metric": "points_scored"], numbers: ["prior_season": 2024],
        evidence: ["points-for"])
    let repository = FlakyStatsRepositoryFake(
        page: statsPage(),
        history: identityHistory(games: 13, signals: [scoringMove, oneScore]))
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    let identity = try #require(await viewModel.selectedIdentity)
    #expect(identity.headline.hasPrefix("A top-3 defense"))
    let threads = await viewModel.identityThreads(identity, viewModel.selectedStoryline)
    // The scoring move is already the last-season line.
    #expect(threads.count == 1)
    #expect(threads.first?.contains("one-score") == true)
    #expect(await viewModel.identityFootnote(identity).hasSuffix("Through 13 games"))
}

@Test func noIdentityBelowFourGames() async {
    let repository = FlakyStatsRepositoryFake(
        page: statsPage(), history: identityHistory(games: 3, signals: []))
    let viewModel = await TeamStatsViewModel(teamId: "bills", repository: repository)
    await viewModel.load()

    #expect(await viewModel.selectedIdentity == nil)
}
