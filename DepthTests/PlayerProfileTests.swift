import Foundation
import Testing
@testable import Depth

// Player-profile contract coverage starts at the DTO boundary, before presentation.

@Test func depthReorderAccessibilityBoundsAndRanks() {
    let player = Player(id: "p", name: "Test Player", position: .qb, depthRank: 3, number: 17)
    for index in 0..<5 {
        let row = DepthReorderAccessibility(player: player, index: index, count: 5)
        #expect(row.destination(offset: -1) == (index == 0 ? nil : index - 1))
        #expect(row.destination(offset: 1) == (index == 4 ? nil : index + 1))
        #expect(row.label.contains("Quarterback, rank \(index + 1) of 5"))
        #expect(row.label.contains(index == 0 ? "Starter" : index == 1 ? "Backup" : "Reserve"))
    }
    for count in [0, 1] {
        let row = DepthReorderAccessibility(player: player, index: 0, count: count)
        #expect(row.destination(offset: -1) == nil)
        #expect(row.destination(offset: 1) == nil)
    }
    let missing = DepthReorderAccessibility(player: player, index: -1, count: 5)
    #expect(missing.destination(offset: 1) == nil)
    let row = DepthReorderAccessibility(player: player, index: 1, count: 5)
    #expect(row.destination(offset: 0) == nil)
    #expect(row.destination(offset: 2) == nil)
}

@Test func depthReorderAccessibilityNamesPlayerAndMoveResult() {
    let player = Player(id: "p", name: "Test Player", position: .rb, depthRank: 3, number: 22)
    let row = DepthReorderAccessibility(player: player, index: 0, count: 4)
    #expect(row.label == "Test Player, number 22, Running Back, rank 1 of 4, Starter")
    #expect(
        row.moveAnnouncement == "Moved Test Player, number 22 to Running Back, rank 1 of 4, Starter"
    )
    let unnamed = Player(id: "unknown", position: .rb, depthRank: 3, number: 22)
    #expect(
        DepthReorderAccessibility(player: unnamed, index: 3, count: 4).label
            == "Number 22, Running Back, rank 4 of 4, Reserve")
}

@Test func playerMapperPreservesCompleteProfileFields() throws {
    let dto = PlayerDTO(
        id: "p17", teamId: "bills", name: "Jordan Example", number: 17, position: "QB",
        status: "injured", age: 27, college: "Example State", experience: 5,
        height: "6' 3\"", weight: 220, bio: "Accurate passer.",
        photoUrl: "https://example.com/player.png"
    )

    var dropped: [TeamSnapshotMapper.DroppedRow] = []
    let mapped = try #require(TeamSnapshotMapper.mapPlayer(dto, depthRank: 1, dropped: &dropped))

    #expect(mapped.status == .injured)
    #expect(mapped.age == 27)
    #expect(mapped.college == "Example State")
    #expect(mapped.experience == 5)
    #expect(mapped.height == "6' 3\"")
    #expect(mapped.weight == 220)
    #expect(mapped.bio == "Accurate passer.")
    #expect(mapped.photoUrl == "https://example.com/player.png")
}

@Test func playerMapperCarriesATrimmedInjuryDesignation() throws {
    var dto = PlayerDTO(
        id: "p17", teamId: "bills", name: "Jordan Example", number: 17, position: "QB",
        status: "injured", age: nil, college: nil, experience: nil, height: nil, weight: nil,
        bio: nil, photoUrl: nil)
    var dropped: [TeamSnapshotMapper.DroppedRow] = []
    #expect(
        TeamSnapshotMapper.mapPlayer(dto, depthRank: 1, dropped: &dropped)?.injuryDesignation == nil
    )
    dto.injuryDesignation = "  "
    #expect(
        TeamSnapshotMapper.mapPlayer(dto, depthRank: 1, dropped: &dropped)?.injuryDesignation == nil
    )
    dto.injuryDesignation = " Questionable "
    let mapped = try #require(TeamSnapshotMapper.mapPlayer(dto, depthRank: 1, dropped: &dropped))
    #expect(mapped.injuryDesignation == "Questionable")
    #expect(mapped.seated(at: .qb, depthRank: 2).injuryDesignation == "Questionable")
}

@Test func statusLabelShowsTheInjuryDesignationOnlyForAnInjuredPlayer() {
    let questionable = Player(
        id: "a", position: .qb, depthRank: 1, number: 1, status: .injured,
        injuryDesignation: "Questionable")
    #expect(questionable.statusLabel == "Questionable")
    let injured = Player(id: "b", position: .qb, depthRank: 1, number: 1, status: .injured)
    #expect(injured.statusLabel == "injured")
    let starter = Player(
        id: "c", position: .qb, depthRank: 1, number: 1, status: .starter,
        injuryDesignation: "Probable")
    #expect(starter.statusLabel == "starter")
}

@Test(arguments: [
    (PlayerStatus.starter, nil, PlayerAvailability.healthy),
    (.backup, nil, .healthy),
    (.rookie, nil, .healthy),
    (.starter, "Questionable", .healthy),
    (.injured, "Questionable", .questionable),
    (.injured, "Day-To-Day", .questionable),
    (.injured, "Doubtful", .out),
    (.injured, "Injured Reserve", .out),
    (.injured, "Out", .out),
    (.injured, nil, .out),
])
func availabilityFollowsTheInjuryDesignation(
    status: PlayerStatus, designation: String?, expected: PlayerAvailability
) {
    let player = Player(
        id: "a", position: .qb, depthRank: 1, number: 1, status: status,
        injuryDesignation: designation)
    #expect(player.availability == expected)
}

@Test(
    arguments: [
        (PlayerStatus.starter, 1, nil, "starter", nil),
        (.backup, 2, nil, "backup", nil),
        (.rookie, 1, nil, "rookie", nil),
        (.injured, 1, "Questionable", "starter", "Questionable"),
        (.injured, 2, "Questionable", "backup", "Questionable"),
        (.injured, 1, "Doubtful", "starter", "Doubtful"),
        (.injured, 2, "Doubtful", "backup", "Doubtful"),
        (.injured, 1, "Out", nil, "Out"),
        (.injured, 1, "Injured Reserve", nil, "Injured Reserve"),
        (.injured, 1, nil, nil, "injured"),
    ] as [(PlayerStatus, Int, String?, String?, String?)])
func tagsShowTheRoleUnlessThePlayerWillNotPlay(
    status: PlayerStatus, rank: Int, designation: String?, role: String?, injury: String?
) {
    let player = Player(
        id: "a", position: .qb, depthRank: rank, number: 1, status: status,
        injuryDesignation: designation)
    #expect(player.roleLabel == role)
    #expect(player.injuryLabel == injury)
}

@Test func aCachedPlayerFromBeforeTheDesignationStillDecodes() throws {
    let stored = Player(id: "a", position: .qb, depthRank: 1, number: 1, status: .injured)
    var json = try #require(
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(stored)) as? [String: Any])
    json["injuryDesignation"] = nil
    let data = try JSONSerialization.data(withJSONObject: json)
    #expect(try JSONDecoder().decode(Player.self, from: data).injuryDesignation == nil)
}

@Test func profileDisplayUsesHumanLabelsAndMissingValueFallbacks() {
    #expect(Position.qb.fullName == "Quarterback")
    #expect(PlayerProfileDisplay.experience(0) == "Rookie")
    #expect(PlayerProfileDisplay.experience(1) == "1 yr")
    #expect(PlayerProfileDisplay.experience(4) == "4 yrs")
    #expect(PlayerProfileDisplay.age(nil) == "—")
    #expect(PlayerProfileDisplay.age(0) == "—")
    #expect(PlayerProfileDisplay.height("   ") == "—")
    #expect(PlayerProfileDisplay.weight(0) == "—")
    #expect(PlayerProfileDisplay.weight(220) == "220 lb")
    #expect(PlayerProfileDisplay.meaningful(" \n ") == nil)
    #expect(PlayerProfileDisplay.meaningful("  — \n") == nil)
}

@Test func quarterbackStatColumnsMatchWebVocabularyAndFormatting() {
    let stats = PlayerSeasonStats(
        season: 2025, seasonType: .regular, teamAbbrev: "BUF", games: 17,
        completions: 401, attempts: 580, passingYards: 4_321, passingTds: 32,
        passingInterceptions: 9, carries: nil, rushingYards: nil, rushingTds: nil,
        receptions: nil, targets: nil, receivingYards: nil, receivingTds: nil,
        defTacklesSolo: nil, defSacks: nil, defInterceptions: nil, fgMade: nil, fgAtt: nil,
        defTackleAssists: nil, defTacklesForLoss: nil, defQbHits: nil, defPassDefended: nil,
        defFumblesForced: nil, defTds: nil, defSafeties: nil, fumbleRecoveries: nil,
        fumbleRecoveryTds: nil, puntReturns: nil, puntReturnYards: nil, kickoffReturns: nil,
        kickoffReturnYards: nil, specialTeamsTds: nil, penalties: nil, penaltyYards: nil,
        patMade: nil, patAtt: nil, fgLong: nil, offenseSnaps: nil, offensePct: nil,
        defenseSnaps: nil, defensePct: nil, specialTeamsSnaps: nil, specialTeamsPct: nil
    )

    let columns = playerStatColumns(for: .qb)

    #expect(columns.map(\.header) == ["CMP/ATT", "YDS", "TD", "INT", "YPA"])
    #expect(columns.map { $0.value(for: stats) } == ["401/580", "4,321", "32", "9", "7.5"])
}

@Test func statColumnsExposeSpokenNamesDistinctFromCompactHeaders() {
    #expect(PlayerStatColumn.passingYards.accessibleName == "Passing yards")
    #expect(PlayerStatColumn.passingYardsPerAttempt.accessibleName == "Yards per attempt")
    #expect(PlayerStatColumn.completionsAttempts.accessibleName == "Completions of attempts")
    #expect(PlayerStatColumn.fieldGoalPercentage.accessibleName == "Field goal percentage")
    // Every column must differ from its compact header, or the spoken name adds
    // nothing over the letter-string VoiceOver already reads badly.
    for column in PlayerStatColumn.allCases {
        #expect(column.accessibleName != column.header, "\(column.header) needs a spoken name")
    }
}

@Test func statsRowAccessibilityLabelPairsEverySpokenNameWithItsValue() {
    let stats = PlayerSeasonStats(
        season: 2025, seasonType: .regular, teamAbbrev: "BUF", games: 17,
        completions: 401, attempts: 580, passingYards: 4_321, passingTds: 32,
        passingInterceptions: 9, carries: nil, rushingYards: nil, rushingTds: nil,
        receptions: nil, targets: nil, receivingYards: nil, receivingTds: nil,
        defTacklesSolo: nil, defSacks: nil, defInterceptions: nil, fgMade: nil, fgAtt: nil,
        defTackleAssists: nil, defTacklesForLoss: nil, defQbHits: nil, defPassDefended: nil,
        defFumblesForced: nil, defTds: nil, defSafeties: nil, fumbleRecoveries: nil,
        fumbleRecoveryTds: nil, puntReturns: nil, puntReturnYards: nil, kickoffReturns: nil,
        kickoffReturnYards: nil, specialTeamsTds: nil, penalties: nil, penaltyYards: nil,
        patMade: nil, patAtt: nil, fgLong: nil, offenseSnaps: nil, offensePct: nil,
        defenseSnaps: nil, defensePct: nil, specialTeamsSnaps: nil, specialTeamsPct: nil
    )

    let label = PlayerStatsAccessibility.rowLabel(for: stats, columns: playerStatColumns(for: .qb))

    #expect(
        label == "2025 season, BUF, Completions of attempts 401/580, Passing yards 4,321, "
            + "Passing touchdowns 32, Interceptions thrown 9, Yards per attempt 7.5"
    )
}

@Test func statsRowAccessibilityLabelOmitsAnAbsentTeamAndSurvivesNoColumns() {
    let stats = PlayerSeasonStats.empty(season: 2024, games: 3)

    #expect(PlayerStatsAccessibility.rowLabel(for: stats, columns: []) == "2024 season")
    #expect(
        PlayerStatsAccessibility.rowLabel(for: stats, columns: [.games])
            == "2024 season, Games played 3"
    )
}

@Test func profileViewModelDropsNoGameRowsAfterSuccessfulLoad() async {
    let repository = PlayerStatsRepositoryFake(results: [
        .success([
            PlayerSeasonStats.empty(season: 2025),
            PlayerSeasonStats.empty(season: 2024, games: 14),
        ])
    ])
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil, repository: repository)

    await viewModel.load()

    #expect(await viewModel.statsState == .loaded)
    #expect(await viewModel.stats.map(\.season) == [2024])
}

@Test func profileViewModelLeadsWithARareCareerHigh() async {
    let highlight = PlayerHighlight(
        value: 520, season: 2011, week: 17, teamId: "lions", gameId: nil, opponentId: "packers",
        allTimeRank: 4, playersAtOrAbove: 4, teamRank: nil, teamPlayersAtOrAbove: nil)
    let repository = PlayerStatsRepositoryFake(
        results: [.success([PlayerSeasonStats.empty(season: 2024, games: 14)])],
        highlights: PlayerHighlights(
            coverage: RecordCoverage(fromSeason: 1999, toSeason: 2026),
            entries: [.passingYards: [.singleGame: highlight]]))
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil, repository: repository)

    await viewModel.load()

    #expect(
        await viewModel.knownFor?.headline == "The 4th-most passing yards in a game since 1999.")

    let plain = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil,
        repository: PlayerStatsRepositoryFake(results: [.success([])]))
    await plain.load()
    #expect(await plain.knownFor == nil)
}

@Test func profileViewModelTakesTheInProgressSeasonFromTheTeamSchedule() async {
    let unplayed = ScheduleGame(
        week: 6, isBye: false, date: nil, isHome: true, opponent: nil, teamScore: nil,
        opponentScore: nil, result: nil)
    let schedule = TeamSchedule(season: 2026, games: [unplayed])
    let stats: [PlayerSeasonStats] = [.empty(season: 2026, games: 5)]
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: "seahawks",
        repository: PlayerStatsRepositoryFake(results: [.success(stats)], schedule: schedule))
    await viewModel.load()
    #expect(await viewModel.inProgressSeason == 2026)

    // Without a team there is no schedule to read, so no season is marked live.
    let teamless = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil,
        repository: PlayerStatsRepositoryFake(results: [.success(stats)], schedule: schedule))
    await teamless.load()
    #expect(await teamless.inProgressSeason == nil)
    #expect(await teamless.statsState == .loaded)
}

@Test func profileViewModelShowsEmptyAfterAResolvedNoStatsRead() async {
    let repository = PlayerStatsRepositoryFake(results: [
        .success([PlayerSeasonStats.empty(season: 2025)])
    ])
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil, repository: repository)

    await viewModel.load()

    #expect(await viewModel.statsState == .empty)
}

@Test func profileViewModelForwardsDisplayedTeamForHistoricalStats() async {
    let repository = PlayerStatsRepositoryFake(results: [.success([])])
    let viewModel = await PlayerProfileViewModel(
        playerID: "gsis:00-0031234@2013", teamID: "seahawks", repository: repository
    )

    await viewModel.load()

    #expect(
        await repository.requests == [
            PlayerStatsRequest(playerID: "gsis:00-0031234@2013", teamID: "seahawks")
        ])
}

@Test func profileViewModelRetainsProfileAndRecoversWithRetryAfterStatsFailure() async {
    let repository = PlayerStatsRepositoryFake(results: [
        .failure(.offline),
        .success([PlayerSeasonStats.empty(season: 2025, games: 17)]),
    ])
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil, repository: repository)

    await viewModel.load()
    #expect(await viewModel.statsState == .failed(.offline))

    await viewModel.retry()
    #expect(await viewModel.statsState == .loaded)
    #expect(await viewModel.stats.map(\.season) == [2025])
}

@Test func staleProfileStatsResponseCannotOverwriteANewerLoad() async {
    let repository = DelayedPlayerStatsRepository()
    let viewModel = await PlayerProfileViewModel(
        playerID: "p1", teamID: nil, repository: repository)

    let firstLoad = Task { @MainActor in await viewModel.load() }
    await repository.waitForRequest(1)
    let secondLoad = Task { @MainActor in await viewModel.load() }
    await repository.waitForRequest(2)

    await repository.complete(2, with: .success([PlayerSeasonStats.empty(season: 2025, games: 17)]))
    await secondLoad.value
    await repository.complete(1, with: .success([PlayerSeasonStats.empty(season: 2024, games: 17)]))
    await firstLoad.value

    #expect(await viewModel.stats.map(\.season) == [2025])
}

@Test func draftLineReadsRoundPickSeasonAndTeam() {
    let pick = DraftPick(season: 2019, round: 1, pick: 12, teamAbbrev: "ATL")
    #expect(PlayerProfileDisplay.draftLine(pick, experience: 5) == "Drafted R1 P12 · 2019 (ATL)")
    let bare = DraftPick(season: 2019, round: nil, pick: nil, teamAbbrev: nil)
    #expect(PlayerProfileDisplay.draftLine(bare, experience: 5) == "Drafted · 2019")
}

@Test func draftLineSaysUndraftedOnlyForVeterans() {
    #expect(PlayerProfileDisplay.draftLine(nil, experience: 2) == "Undrafted")
    #expect(PlayerProfileDisplay.draftLine(nil, experience: 0) == nil)
    #expect(PlayerProfileDisplay.draftLine(nil, experience: nil) == nil)
}

@MainActor
@Test func profileShowsTheDraftLineForTheCurrentPlayer() async {
    let repository = PlayerStatsRepositoryFake(
        results: [.success([])],
        draft: .success(DraftPick(season: 2019, round: 1, pick: 12, teamAbbrev: "ATL")))
    let viewModel = PlayerProfileViewModel(
        playerID: "1", teamID: nil, repository: repository, experience: 5)
    await viewModel.load()
    #expect(viewModel.draftLine == "Drafted R1 P12 · 2019 (ATL)")
}

@MainActor
@Test func profileHidesTheDraftLineWhenTheReadFailsOrTheProfileIsHistorical() async {
    let failing = PlayerProfileViewModel(
        playerID: "1", teamID: nil,
        repository: PlayerStatsRepositoryFake(results: [.success([])], draft: .failure(.offline)),
        experience: 5)
    await failing.load()
    #expect(failing.draftLine == nil)
    #expect(failing.statsState == .empty)

    let historical = PlayerProfileViewModel(
        playerID: "1", teamID: nil,
        repository: PlayerStatsRepositoryFake(results: [.success([])], draft: .success(nil)),
        experience: 5, isHistorical: true)
    await historical.load()
    #expect(historical.draftLine == nil)
}

private struct PlayerStatsRequest: Equatable {
    let playerID: String
    let teamID: String?
}

private actor PlayerStatsRepositoryFake: DepthRepository {
    private var results: [Result<[PlayerSeasonStats], DepthError>]
    private(set) var requests: [PlayerStatsRequest] = []
    let highlights: PlayerHighlights?
    let schedule: TeamSchedule?

    let draft: Result<DraftPick?, DepthError>

    init(
        results: [Result<[PlayerSeasonStats], DepthError>], highlights: PlayerHighlights? = nil,
        schedule: TeamSchedule? = nil, draft: Result<DraftPick?, DepthError> = .success(nil)
    ) {
        self.draft = draft
        self.results = results
        self.highlights = highlights
        self.schedule = schedule
    }

    func playerHighlights(playerId: String, teamId: String?) async throws -> PlayerHighlights? {
        highlights
    }

    func draftPick(playerId: String) async throws -> DraftPick? { try draft.get() }

    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        guard let schedule else { throw DepthError.notFound }
        return schedule
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }
    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] {
        requests.append(PlayerStatsRequest(playerID: playerId, teamID: teamId))
        guard !results.isEmpty else { throw DepthError.notFound }
        return try results.removeFirst().get()
    }
}

private actor DelayedPlayerStatsRepository: DepthRepository {
    private var requestCount = 0
    private var requestWaiters: [Int: CheckedContinuation<Void, Never>] = [:]
    private var responseWaiters: [Int: CheckedContinuation<[PlayerSeasonStats], Error>] = [:]

    func teams() async throws -> [Team] { [] }
    func teamSnapshot(teamId: String) async throws -> TeamSnapshot { throw DepthError.notFound }
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        throw DepthError.notFound
    }
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        throw DepthError.notFound
    }
    func teamStats(teamId: String) async throws -> TeamStatsPage { throw DepthError.notFound }
    func appConfig() async throws -> AppConfig {
        AppConfig(minimumSupportedBuild: 1, maintenanceMessage: nil)
    }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] {
        requestCount += 1
        let request = requestCount
        requestWaiters.removeValue(forKey: request)?.resume()
        return try await withCheckedThrowingContinuation { continuation in
            responseWaiters[request] = continuation
        }
    }

    func waitForRequest(_ request: Int) async {
        if requestCount >= request { return }
        await withCheckedContinuation { continuation in
            requestWaiters[request] = continuation
        }
    }

    func complete(_ request: Int, with result: Result<[PlayerSeasonStats], DepthError>) {
        switch result {
        case .success(let stats):
            responseWaiters.removeValue(forKey: request)?.resume(returning: stats)
        case .failure(let error):
            responseWaiters.removeValue(forKey: request)?.resume(throwing: error)
        }
    }
}
