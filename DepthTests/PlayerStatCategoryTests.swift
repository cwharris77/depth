import Testing
@testable import Depth

// PlayerStatCategory drives the profile ledger's tabs, bars, and strips.

private func season(
    _ year: Int, type: PlayerSeasonType = .regular, team: String? = "SEA", games: Int? = 17,
    completions: Int? = nil, attempts: Int? = nil, passingYards: Int? = nil, passingTds: Int? = nil,
    passingInterceptions: Int? = nil, carries: Int? = nil, rushingYards: Int? = nil,
    rushingTds: Int? = nil, receptions: Int? = nil, targets: Int? = nil,
    receivingYards: Int? = nil, receivingTds: Int? = nil, tackles: Int? = nil,
    sacks: Double? = nil, interceptions: Int? = nil, fgMade: Int? = nil, fgAtt: Int? = nil,
    assists: Int? = nil, tacklesForLoss: Int? = nil, qbHits: Int? = nil, passDefended: Int? = nil,
    forcedFumbles: Int? = nil, fumbleRecoveries: Int? = nil, defensiveTds: Int? = nil,
    puntReturns: Int? = nil, puntReturnYards: Int? = nil, kickoffReturns: Int? = nil,
    kickoffReturnYards: Int? = nil, specialTeamsTds: Int? = nil, penalties: Int? = nil,
    penaltyYards: Int? = nil, patMade: Int? = nil, patAtt: Int? = nil, fgLong: Int? = nil,
    offenseSnaps: Int? = nil, offensePct: Double? = nil, specialTeamsSnaps: Int? = nil,
    specialTeamsPct: Double? = nil
) -> PlayerSeasonStats {
    PlayerSeasonStats(
        season: year, seasonType: type, teamAbbrev: team, games: games,
        completions: completions, attempts: attempts, passingYards: passingYards,
        passingTds: passingTds, passingInterceptions: passingInterceptions, carries: carries,
        rushingYards: rushingYards, rushingTds: rushingTds, receptions: receptions,
        targets: targets, receivingYards: receivingYards, receivingTds: receivingTds,
        defTacklesSolo: tackles, defSacks: sacks, defInterceptions: interceptions,
        fgMade: fgMade, fgAtt: fgAtt, defTackleAssists: assists, defTacklesForLoss: tacklesForLoss,
        defQbHits: qbHits, defPassDefended: passDefended, defFumblesForced: forcedFumbles,
        defTds: defensiveTds, defSafeties: nil, fumbleRecoveries: fumbleRecoveries,
        fumbleRecoveryTds: nil, puntReturns: puntReturns, puntReturnYards: puntReturnYards,
        kickoffReturns: kickoffReturns, kickoffReturnYards: kickoffReturnYards,
        specialTeamsTds: specialTeamsTds, penalties: penalties, penaltyYards: penaltyYards,
        patMade: patMade, patAtt: patAtt, fgLong: fgLong, offenseSnaps: offenseSnaps,
        offensePct: offensePct, defenseSnaps: nil, defensePct: nil,
        specialTeamsSnaps: specialTeamsSnaps, specialTeamsPct: specialTeamsPct
    )
}

@Test func ledgerTabsFollowPositionAndOnlyIncludeCategoriesWithData() {
    // A QB's post-interception tackle doesn't earn a defensive tab.
    let qb = [
        season(2025, attempts: 580, passingYards: 4_118, carries: 62, rushingYards: 341, tackles: 2)
    ]
    #expect(PlayerStatCategory.categories(for: qb, position: .qb) == [.passing, .rushing])

    // An RB with a trick-play pass still leads with rushing.
    let rb = [
        season(
            2025, attempts: 1, passingYards: 12, carries: 200, rushingYards: 900, receptions: 30,
            targets: 40)
    ]
    #expect(
        PlayerStatCategory.categories(for: rb, position: .rb) == [.rushing, .receiving, .passing])

    let dt = [season(2025, tackles: 44, sacks: 6.5), season(2024, tackles: 51, interceptions: 1)]
    #expect(
        PlayerStatCategory.categories(for: dt, position: .dt) == [.tackles, .passRush, .turnovers])

    let kicker = [season(2025, tackles: 2, fgMade: 30, fgAtt: 34)]
    #expect(PlayerStatCategory.categories(for: kicker, position: .k) == [.kicking])
}

@Test func ledgerFallsBackToGamesWhenPositionRecordsNothingElse() {
    let guardSeasons = [season(2025, games: 17), season(2024, games: 12)]
    #expect(PlayerStatCategory.categories(for: guardSeasons, position: .lg) == [.games])
    #expect(PlayerStatCategory.categories(for: [season(2025, games: 0)], position: .lg).isEmpty)
    #expect(PlayerStatCategory.games.details(guardSeasons[0]).isEmpty)
}

@Test func ledgerHeadlineSummaryAndDetailsUseStoredColumnsOnly() {
    let row = season(
        2025, completions: 401, attempts: 580, passingYards: 4_118, passingTds: 31,
        passingInterceptions: 9)
    let passing = PlayerStatCategory.passing
    #expect(passing.headline(row).value == "4,118")
    #expect(passing.summary(row).map { "\($0.value) \($0.short)" } == ["31 TD", "9 INT"])
    #expect(passing.details(row).map(\.short) == ["CMP/ATT", "CMP%", "YPA", "GP"])
    #expect(passing.details(row).map(\.value) == ["401/580", "69.1", "7.1", "17"])

    let tackles = PlayerStatCategory.tackles
    let dtRow = season(2025, games: 16, tackles: 44)
    #expect(tackles.headline(dtRow).value == "44")
    #expect(tackles.summary(dtRow).map { "\($0.value) \($0.short)" } == ["0 AST", "0 TFL"])
    #expect(tackles.details(dtRow).map(\.value) == ["2.8"])
    #expect(tackles.details(season(2025, games: nil, tackles: 3)).map(\.value) == ["—"])
}

@Test func statlessPositionsGetParticipationAndPenaltyTabsInsteadOfGamesAlone() {
    // An offensive lineman's real line is offensive snaps / share (nflverse snap counts),
    // plus penalties -- not a bare GAMES tab.
    let lineman = [
        season(2025, penalties: 8, penaltyYards: 65, offenseSnaps: 1_042, offensePct: 0.95)
    ]
    #expect(PlayerStatCategory.categories(for: lineman, position: .lg) == [.snaps, .penalties])
    #expect(PlayerStatCategory.snaps.headline(lineman[0]).value == "1,042")
    #expect(
        PlayerStatCategory.snaps.summary(lineman[0]).map { "\($0.value) \($0.short)" } == ["17 GP"])
    #expect(PlayerStatCategory.snaps.details(lineman[0]).map(\.value) == ["95.0"])
    #expect(PlayerStatCategory.penalties.headline(lineman[0]).value == "8")
    #expect(
        PlayerStatCategory.penalties.summary(lineman[0]).map { "\($0.value) \($0.short)" } == [
            "65 PEN YDS"
        ])

    // A long snapper records only special-teams snaps; the SNAPS tab reports that unit.
    let snapper = [season(2025, specialTeamsSnaps: 140, specialTeamsPct: 0.3)]
    #expect(PlayerStatCategory.categories(for: snapper, position: .ls) == [.snaps])
    #expect(PlayerStatCategory.snaps.headline(snapper[0]).value == "140")
    #expect(PlayerStatCategory.snaps.details(snapper[0]).map(\.value) == ["30.0"])
}

@Test func defensiveTabsSurfaceAssistsTflQbHitsAndTakeaways() {
    let edge = season(
        2025, tackles: 44, sacks: 6.5, interceptions: 1, assists: 21, tacklesForLoss: 9,
        qbHits: 18, passDefended: 5, forcedFumbles: 2, fumbleRecoveries: 1, defensiveTds: 1
    )
    #expect(
        PlayerStatCategory.categories(for: [edge], position: .dt) == [
            .tackles, .passRush, .turnovers,
        ])
    #expect(
        PlayerStatCategory.tackles.summary(edge).map { "\($0.value) \($0.short)" } == [
            "21 AST", "9 TFL",
        ])
    #expect(
        PlayerStatCategory.passRush.summary(edge).map { "\($0.value) \($0.short)" } == ["18 QBH"])
    #expect(
        PlayerStatCategory.turnovers.summary(edge).map { "\($0.value) \($0.short)" } == [
            "5 PBU", "2 FF",
        ])
    #expect(PlayerStatCategory.turnovers.details(edge).map(\.value) == ["0.1", "1", "1"])
}

@Test func returnersAndKickersGetTheirSeasonFigure() {
    let returner = season(
        2025, puntReturns: 30, puntReturnYards: 280, kickoffReturns: 12, kickoffReturnYards: 300,
        specialTeamsTds: 1
    )
    #expect(PlayerStatCategory.categories(for: [returner], position: .pr) == [.returns])
    #expect(PlayerStatCategory.returns.headline(returner).value == "580")
    #expect(
        PlayerStatCategory.returns.summary(returner).map { "\($0.value) \($0.short)" } == [
            "30 PR", "12 KR",
        ])
    #expect(PlayerStatCategory.returns.details(returner).map(\.value) == ["280", "300", "1", "17"])

    let kicker = season(2025, fgMade: 30, fgAtt: 34, patMade: 40, patAtt: 42, fgLong: 57)
    #expect(
        PlayerStatCategory.kicking.summary(kicker).map { "\($0.value) \($0.short)" } == [
            "34 ATT", "40 PAT",
        ])
    #expect(PlayerStatCategory.kicking.details(kicker).map(\.value) == ["88", "57", "17"])

    // A defensive back who returns kicks earns a RETURNS tab after his own-side tabs.
    let corner = season(2025, tackles: 60, puntReturns: 4, puntReturnYards: 44)
    #expect(PlayerStatCategory.categories(for: [corner], position: .cb) == [.tackles, .returns])
}

@Test func ledgerBarScalesToCareerBest() {
    let seasons = [
        season(2025, rushingYards: 341), season(2024, rushingYards: 404),
        season(2023, rushingYards: 0),
    ]
    #expect(PlayerStatCategory.rushing.barFraction(seasons[1], among: seasons) == 1)
    #expect(
        abs(PlayerStatCategory.rushing.barFraction(seasons[0], among: seasons) - 341.0 / 404.0)
            < 0.0001)
    #expect(PlayerStatCategory.rushing.barFraction(seasons[2], among: seasons) == 0)
    #expect(PlayerStatCategory.passing.barFraction(seasons[0], among: seasons) == 0)
}

@Test func ledgerCareerBestIsTheNewestSeasonHoldingTheTopMark() {
    let seasons = [
        season(2025, rushingYards: 404), season(2024, rushingYards: 404),
        season(2023, rushingYards: 120),
    ]
    #expect(PlayerStatCategory.rushing.careerBest(among: seasons)?.season == 2025)
    // A category nobody recorded a positive mark in has no best to scale against.
    #expect(PlayerStatCategory.passing.careerBest(among: seasons) == nil)
    #expect(PlayerStatCategory.rushing.careerBest(among: []) == nil)
}

@Test func ledgerSeasonIsInProgressUntilItsScheduleIsPlayedOut() {
    func game(_ week: Int, bye: Bool = false, result: ScheduleResult?) -> ScheduleGame {
        ScheduleGame(
            week: week, isBye: bye, date: nil, isHome: true, opponent: nil, teamScore: nil,
            opponentScore: nil, result: result)
    }
    let midSeason = TeamSchedule(
        season: 2026, games: [game(1, result: .win), game(2, result: nil)])
    #expect(PlayerStatLedger.inProgressSeason(midSeason) == 2026)
    // A remaining bye is not a game left to play.
    let finished = TeamSchedule(
        season: 2026,
        games: [game(1, result: .win), game(2, result: .loss), game(3, bye: true, result: nil)])
    #expect(PlayerStatLedger.inProgressSeason(finished) == nil)
    #expect(PlayerStatLedger.inProgressSeason(TeamSchedule(season: 2026, games: [])) == nil)
    #expect(PlayerStatLedger.inProgressSeason(nil) == nil)
}

@Test func careerTotalsSumSeasonsAndKeepUnrecordedColumnsNil() {
    let career = PlayerStatLedger.careerTotals([
        season(
            2025, games: 17, passingYards: 4_118, sacks: 1.5, offenseSnaps: 500, offensePct: 0.9),
        season(2024, games: 16, passingYards: 3_702, sacks: 2, offenseSnaps: 600, offensePct: 0.8),
    ])
    #expect(career.games == 33)
    #expect(career.passingYards == 7_820)
    #expect(career.defSacks == 3.5)
    #expect(career.rushingYards == nil)
    #expect(career.offenseSnaps == 1_100)
    // A summed share is meaningless; the career row leaves it absent.
    #expect(career.offensePct == nil)
    #expect(PlayerStatLedger.seasonCountLabel(1) == "REG · 1 SEASON")
    #expect(PlayerStatLedger.seasonCountLabel(5) == "REG · 5 SEASONS")
}

@Test func ledgerHighlightsTheOpenSeasonNotTheNewest() {
    // Newest first, as the ledger renders it; 2007 has a row per team after a trade.
    let rows = [season(2010), season(2007, team: "BUF"), season(2007, team: "MIA"), season(2005)]
    func highlighted(_ open: Int?) -> [Int] {
        rows.enumerated().compactMap { index, row in
            PlayerStatLedger.isHighlighted(row, index: index, highlightedSeason: open)
                ? index : nil
        }
    }
    #expect(highlighted(nil) == [0])
    #expect(highlighted(2005) == [3])
    #expect(highlighted(2007) == [1, 2])
    // A season the player has no row for highlights nothing rather than a wrong year.
    #expect(highlighted(2006).isEmpty)
}

@Test func playoffLedgerUsesItsOwnBestBarScaleAndCareerTotals() throws {
    let rows = [
        season(2025, passingYards: 4_000),
        season(2025, type: .postseason, games: 2, passingYards: 300),
        season(2024, passingYards: 3_200),
        season(2024, type: .postseason, games: 3, passingYards: 600),
        season(2023, type: .postseason, games: 0, passingYards: 9_000),
    ]
    let regular = PlayerStatLedger.playedSeasons(rows, in: .regular)
    let playoffs = PlayerStatLedger.playedSeasons(rows, in: .postseason)
    let passing = PlayerStatCategory.passing
    let firstPlayoff = try #require(playoffs.first)

    #expect(passing.careerBest(among: regular)?.season == 2025)
    #expect(passing.careerBest(among: playoffs)?.season == 2024)
    #expect(passing.barFraction(firstPlayoff, among: playoffs) == 0.5)
    #expect(PlayerStatLedger.careerTotals(regular).passingYards == 7_200)
    #expect(PlayerStatLedger.careerTotals(playoffs).passingYards == 900)
    #expect(PlayerStatLedger.careerTotals(playoffs).games == 5)
    #expect(
        PlayerStatLedger.rowLabel(
            for: firstPlayoff, category: passing, isCareerBest: true, isInProgress: true
        ).hasPrefix("2025 career-best playoffs, SEA, "))
}

@Test func puntingCareerTotalsUseTheSelectedRows() {
    var first = season(2025, type: .postseason, games: 2)
    first.punts = 3
    first.puntYards = 135
    var second = season(2024, type: .postseason, games: 1)
    second.punts = 2
    second.puntYards = 100

    let career = PlayerStatLedger.careerTotals([first, second])
    #expect(career.punts == 5)
    #expect(career.puntYards == 235)
    #expect(career.seasonType == .postseason)
}

@Test func ledgerRowLabelPairsEveryNumberWithItsStat() {
    let row = season(2025, passingYards: 4_118, passingTds: 31, passingInterceptions: 9)
    #expect(
        PlayerStatLedger.rowLabel(for: row, category: .passing)
            == "2025 season, SEA, Passing yards 4,118, 31 touchdowns, 9 interceptions")
    // Season status rides in the first segment so every later segment stays a stat.
    #expect(
        PlayerStatLedger.rowLabel(for: row, category: .passing, isCareerBest: true)
            .hasPrefix("2025 career-best season, SEA, "))
    #expect(
        PlayerStatLedger.rowLabel(for: row, category: .passing, isInProgress: true)
            .hasPrefix("2025 season in progress, SEA, "))
    #expect(
        PlayerStatLedger.rowLabel(
            for: row, category: .passing, isCareerBest: true, isInProgress: true
        )
        .hasPrefix("2025 career-best season in progress, SEA, "))
}

@Test func profileDisplayJerseyNameInitialsAndVitals() {
    #expect(PlayerProfileDisplay.jerseyName("Marcus Ellery") == "ELLERY")
    #expect(PlayerProfileDisplay.jerseyName("Marvin Harrison Jr.") == "HARRISON")
    #expect(PlayerProfileDisplay.jerseyName("") == nil)
    #expect(PlayerProfileDisplay.initials("Marcus Ellery") == "ME")
    #expect(PlayerProfileDisplay.initials("Marvin Harrison Jr.") == "MH")
    #expect(PlayerProfileDisplay.initials("Pelé") == "P")
    #expect(PlayerProfileDisplay.initials("") == nil)

    #expect(
        PlayerProfileDisplay.vitals(age: 27, experience: 5, height: "6' 4\"", weight: 218).map(
            \.text)
            == ["AGE 27", "EXP 5 YRS", "6' 4\"", "218 LB"])
    #expect(
        PlayerProfileDisplay.vitals(age: 0, experience: 0, height: "", weight: 0).map(\.text) == [
            "ROOKIE"
        ])
}

// Historical rows carry no experience; their placeholder 0 must not read as ROOKIE.
@Test func historicalProfileLeavesExperienceOutOfVitals() {
    #expect(PlayerProfileDisplay.shownExperience(0, isHistorical: true) == nil)
    #expect(PlayerProfileDisplay.shownExperience(0, isHistorical: false) == 0)
    #expect(PlayerProfileDisplay.shownExperience(6, isHistorical: false) == 6)
    let historical = PlayerProfileDisplay.vitals(
        age: 0, experience: PlayerProfileDisplay.shownExperience(0, isHistorical: true),
        height: "6' 2\"", weight: 212
    )
    #expect(historical.map(\.text) == ["6' 2\"", "212 LB"])
}

@Test func profileDisplayVitalsAppendCollegeLast() {
    let parts = PlayerProfileDisplay.vitals(
        age: 27, experience: 5, height: "6' 4\"", weight: 218, college: "Alabama"
    )
    #expect(parts.map(\.text) == ["AGE 27", "EXP 5 YRS", "6' 4\"", "218 LB", "ALABAMA"])
    #expect(parts.last?.spoken == "College, Alabama")
    // ESPN's em-dash placeholder and blank strings mean "no college", not a part.
    #expect(
        PlayerProfileDisplay.vitals(
            age: nil, experience: nil, height: nil, weight: nil, college: " — "
        )
        .isEmpty
    )
    #expect(
        PlayerProfileDisplay.vitals(
            age: nil, experience: nil, height: nil, weight: nil, college: nil
        )
        .isEmpty
    )
}

/// ESPN records a transfer's schools as one ";"-separated string, and the vitals strip is a
/// single line whose parts share layout priority — so a 44-character college would shrink
/// AGE/EXP/height/weight with it. The strip shows the first school; VoiceOver still reads
/// every one.
@Test func profileDisplayVitalsShowFirstCollegeAndSpeakAllOfThem() {
    let schools = "West Alabama; Garden City CC; Oklahoma State"
    let parts = PlayerProfileDisplay.vitals(
        age: 27, experience: 5, height: "6' 4\"", weight: 218, college: schools
    )
    #expect(parts.map(\.text) == ["AGE 27", "EXP 5 YRS", "6' 4\"", "218 LB", "WEST ALABAMA"])
    #expect(parts.last?.spoken == "College, \(schools)")

    // A single school is unchanged by the split — display and spoken both keep the whole value.
    let single = PlayerProfileDisplay.vitals(
        age: nil, experience: nil, height: nil, weight: nil, college: "Alabama"
    )
    #expect(single.map(\.text) == ["ALABAMA"])
    #expect(single.last?.spoken == "College, Alabama")

    // Degenerate leading separator: there is no first school, so the strip shows the raw
    // value rather than silently promoting the second one as if it were first. Not reachable
    // with real ESPN data — this pins the `omittingEmptySubsequences: false` guard.
    let leadingEmpty = PlayerProfileDisplay.vitals(
        age: nil, experience: nil, height: nil, weight: nil, college: ";Oklahoma State"
    )
    #expect(leadingEmpty.map(\.text) == [";OKLAHOMA STATE"])
    #expect(leadingEmpty.last?.spoken == "College, ;Oklahoma State")
}

@Test func profileDisplayBioHidesEmptyAndHistoricalBios() {
    #expect(PlayerProfileDisplay.bio("Accurate passer.", isHistorical: false) == "Accurate passer.")
    #expect(PlayerProfileDisplay.bio("  \n", isHistorical: false) == nil)
    // HistoricalRosterMapper fills bio with "{season} · {city} {name}" filler.
    #expect(PlayerProfileDisplay.bio("2019 · Buffalo Bills", isHistorical: true) == nil)
}

@Test func compactLineIsTheLeadCategoryHeadlineThenSummary() {
    let qb = [
        season(
            2025, attempts: 580, passingYards: 4_118, passingTds: 31, passingInterceptions: 9,
            carries: 62, rushingYards: 341)
    ]
    let line = PlayerStatLedger.compactLine(for: qb, position: .qb, season: 2025, teamAbbrev: "SEA")
    #expect(line?.figures.map { "\($0.value) \($0.short)" } == ["4,118 YDS", "31 TD", "9 INT"])
    #expect(
        line?.accessibilityLabel
            == "2025 season, Passing yards 4,118, 31 touchdowns, 9 interceptions")

    let receiver = [
        season(2025, receptions: 88, targets: 120, receivingYards: 1_150, receivingTds: 8)
    ]
    #expect(
        PlayerStatLedger.compactLine(for: receiver, position: .wr, season: nil, teamAbbrev: nil)?
            .figures.map { "\($0.value) \($0.short)" } == ["1,150 YDS", "88 REC", "8 TD"])
}

@Test func compactLineReadsTheRequestedSeasonOnly() {
    let rows = [
        season(2025, carries: 200, rushingYards: 900),
        season(2024, carries: 150, rushingYards: 610),
    ]
    #expect(
        PlayerStatLedger.compactLine(for: rows, position: .rb, season: 2024, teamAbbrev: nil)?
            .figures.first?.value == "610")
    // No season pinned: the newest played season, regardless of row order.
    #expect(
        PlayerStatLedger.compactLine(
            for: rows.reversed(), position: .rb, season: nil, teamAbbrev: nil)?
            .figures.first?.value == "900")
    // A season the player has no row for is absent, never a neighbouring year's line.
    #expect(
        PlayerStatLedger.compactLine(for: rows, position: .rb, season: 2023, teamAbbrev: nil) == nil
    )
}

@Test func compactLineIsAbsentWithoutPlayedGames() {
    #expect(
        PlayerStatLedger.compactLine(for: [], position: .qb, season: nil, teamAbbrev: nil) == nil)
    let unplayed = [season(2025, games: 0, passingYards: 0)]
    #expect(
        PlayerStatLedger.compactLine(for: unplayed, position: .qb, season: 2025, teamAbbrev: nil)
            == nil)
}

@Test func compactLinePrefersTheStintWithTheComparedTeam() {
    let traded = [
        season(2025, team: "SEA", games: 8, receptions: 20, targets: 30, receivingYards: 240),
        season(2025, team: "DEN", games: 9, receptions: 35, targets: 50, receivingYards: 512),
    ]
    #expect(
        PlayerStatLedger.compactLine(for: traded, position: .wr, season: 2025, teamAbbrev: "DEN")?
            .figures.first?.value == "512")
    #expect(
        PlayerStatLedger.compactLine(for: traded, position: .wr, season: 2025, teamAbbrev: "KC")?
            .figures.first?.value == "240")
}

@Test func compactLineForParticipationOnlyPositions() {
    let guardRow = [season(2025, offenseSnaps: 1_050, offensePct: 0.98)]
    #expect(
        PlayerStatLedger.compactLine(for: guardRow, position: .lg, season: 2025, teamAbbrev: nil)?
            .figures.map { "\($0.value) \($0.short)" } == ["1,050 OFF", "17 GP"])
    // The games fallback's headline and summary are the same figure; it appears once.
    let gamesOnly = [season(2025, games: 17)]
    #expect(
        PlayerStatLedger.compactLine(for: gamesOnly, position: .lg, season: 2025, teamAbbrev: nil)?
            .figures.map { "\($0.value) \($0.short)" } == ["17 GP"])
}
