import Testing
@testable import Depth

// A request the backend never answers must not leave a screen on placeholders, and a
// slow one that does answer must still fill it.

private let page = TeamStatsPage(
    team: Team(
        id: "bills", city: "Buffalo", name: "Bills", abbrev: "BUF", conference: "AFC",
        division: "East",
        colors: TeamColors(primary: "#00338d", secondary: "#d50a0a", accent: "#d50a0a"),
        logo: nil, logoDark: nil),
    seasons: [], upcomingSeason: nil, currentSeason: 2025)

private let schedule = TeamSchedule(
    season: 2025,
    games: [
        ScheduleGame(
            week: 1, isBye: false, date: nil, isHome: true, opponent: nil, teamScore: nil,
            opponentScore: nil, result: nil)
    ])

/// Holds every schedule and stats read until the test answers it.
private actor GatedRepository: DepthRepository {
    private var scheduleReads: [CheckedContinuation<TeamSchedule, any Error>] = []
    private var statsReads: [CheckedContinuation<TeamStatsPage, any Error>] = []

    var pendingSchedules: Int { scheduleReads.count }
    var pendingStats: Int { statsReads.count }

    func answerSchedule(_ result: Result<TeamSchedule, DepthError>) {
        scheduleReads.removeFirst().resume(with: result.mapError { $0 })
    }
    func answerStats(_ result: Result<TeamStatsPage, DepthError>, at index: Int = 0) {
        statsReads.remove(at: index).resume(with: result.mapError { $0 })
    }

    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        try await withCheckedThrowingContinuation { scheduleReads.append($0) }
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage {
        try await withCheckedThrowingContinuation { statsReads.append($0) }
    }
    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] { [] }
    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }
}

@MainActor
private func eventually(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<200 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}

@MainActor
@Test func slowScheduleLoadShowsAnErrorAndStillFillsWhenItAnswers() async {
    let repository = GatedRepository()
    let viewModel = ScheduleViewModel(
        teamId: "bills", repository: repository, slowLoadDeadline: .milliseconds(20))
    let load = Task { await viewModel.load() }

    #expect(await eventually { viewModel.loadState == .failed(.server("slow load")) })
    #expect(await eventually { await repository.pendingSchedules == 1 })
    await repository.answerSchedule(.success(schedule))
    await load.value

    #expect(viewModel.loadState == .loaded)
    #expect(viewModel.schedule == schedule)
}

@MainActor
@Test func slowStatsLoadShowsAnErrorAndStillFillsWhenItAnswers() async {
    let repository = GatedRepository()
    let viewModel = TeamStatsViewModel(
        teamId: "bills", repository: repository, slowLoadDeadline: .milliseconds(20))
    let load = Task { await viewModel.load() }

    #expect(await eventually { viewModel.loadState == .failed(.server("slow load")) })
    #expect(await eventually { await repository.pendingStats == 1 })
    await repository.answerStats(.success(page))
    await load.value

    #expect(viewModel.loadState == .loaded)
    #expect(viewModel.page == page)
}

@MainActor
@Test func supersededStatsLoadThatFailsLateLeavesTheRetriedPageAlone() async {
    let repository = GatedRepository()
    let viewModel = TeamStatsViewModel(
        teamId: "bills", repository: repository, slowLoadDeadline: .milliseconds(20))
    let first = Task { await viewModel.load() }
    #expect(await eventually { await repository.pendingStats == 1 })
    let retry = Task { await viewModel.load() }
    #expect(await eventually { await repository.pendingStats == 2 })

    await repository.answerStats(.success(page), at: 1)
    await retry.value
    await repository.answerStats(.failure(.offline))
    await first.value

    #expect(viewModel.loadState == .loaded)
    #expect(!viewModel.refreshFailed)
}
