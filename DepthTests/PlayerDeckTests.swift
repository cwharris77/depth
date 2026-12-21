import Testing

@testable import Depth

private func team(_ id: String, _ abbrev: String) -> Team {
    Team(
        id: id, city: id.capitalized, name: id.capitalized, abbrev: abbrev, conference: "NFC",
        division: "West",
        colors: TeamColors(primary: "#002244", secondary: "#69BE28", accent: "#A5ACAF"),
        logo: nil, logoDark: nil)
}

private func season(_ year: Int, _ abbrev: String) -> PlayerSeasonStats {
    PlayerSeasonStats.empty(season: year, games: 16).with(team: abbrev)
}

private extension PlayerSeasonStats {
    func with(team: String) -> PlayerSeasonStats {
        PlayerSeasonStats(
            season: season, seasonType: seasonType, teamAbbrev: team, games: games,
            completions: nil, attempts: nil, passingYards: nil, passingTds: nil,
            passingInterceptions: nil, carries: nil, rushingYards: nil, rushingTds: nil,
            receptions: nil, targets: nil, receivingYards: nil, receivingTds: nil,
            defTacklesSolo: nil, defSacks: nil, defInterceptions: nil, fgMade: nil, fgAtt: nil,
            defTackleAssists: nil, defTacklesForLoss: nil, defQbHits: nil, defPassDefended: nil,
            defFumblesForced: nil, defTds: nil, defSafeties: nil, fumbleRecoveries: nil,
            fumbleRecoveryTds: nil, puntReturns: nil, puntReturnYards: nil, kickoffReturns: nil,
            kickoffReturnYards: nil, specialTeamsTds: nil, penalties: nil, penaltyYards: nil,
            patMade: nil, patAtt: nil, fgLong: nil, offenseSnaps: nil, offensePct: nil,
            defenseSnaps: nil, defensePct: nil, specialTeamsSnaps: nil, specialTeamsPct: nil)
    }
}

private let player = Player(id: "p1", name: "Sam Darnold", position: .qb, depthRank: 1, number: 14)

@Suite struct PlayerDeckTests {
    private let sea = team("seahawks", "SEA")
    private let min = team("vikings", "MIN")
    private var directory: [String: Team] { ["SEA": sea, "MIN": min] }

    @Test func currentTeamLeadsAndFoldsItsOwnStay() {
        let cards = PlayerDeck.cards(
            player: player, team: sea, kitColors: nil, standing: .charted,
            stats: [season(2024, "MIN"), season(2025, "SEA")], teamsByAbbrev: directory)
        #expect(cards.map(\.teamAbbrev) == ["SEA", "MIN"])
        #expect(cards[0].isCurrent)
        #expect(cards[0].stint?.yearsLabel == "2025")
        #expect(!cards[1].isCurrent)
        #expect(cards[1].stripText == "Vikings 2024")
    }

    @Test func aOneTeamPlayerHasOneCard() {
        let cards = PlayerDeck.cards(
            player: player, team: sea, kitColors: nil, standing: .charted,
            stats: [season(2024, "SEA"), season(2025, "SEA")], teamsByAbbrev: directory)
        #expect(cards.count == 1)
        #expect(cards[0].stint?.yearsLabel == "2024–2025")
    }

    @Test func aPlayerWithNoStatsStillGetsTheirTeamsCard() {
        let cards = PlayerDeck.cards(
            player: player, team: sea, kitColors: nil, standing: .charted, stats: [],
            teamsByAbbrev: directory)
        #expect(cards.count == 1)
        #expect(cards[0].stint == nil)
        #expect(cards[0].stripText == "Seahawks")
    }

    @Test func aPlayerWithNoTeamLeadsWithTheirLastStay() {
        let cards = PlayerDeck.cards(
            player: player, team: min, kitColors: nil, standing: .noTeam,
            stats: [season(2023, "SEA"), season(2024, "MIN")], teamsByAbbrev: directory)
        #expect(cards.map(\.teamAbbrev) == ["MIN", "SEA"])
        #expect(cards.allSatisfy { !$0.isCurrent })
    }

    @Test func anUnknownPastTeamStillGetsACard() {
        let cards = PlayerDeck.cards(
            player: player, team: sea, kitColors: nil, standing: .charted,
            stats: [season(2019, "OAK"), season(2025, "SEA")], teamsByAbbrev: directory)
        #expect(cards.last?.team == nil)
        #expect(cards.last?.stripText == "OAK 2019")
    }
}

@Suite struct PlayerNameKeyTests {
    @Test func ignoresSuffixesPunctuationAndCase() {
        #expect(PlayerNameKey.key("Gardner Minshew II") == PlayerNameKey.key("Gardner Minshew"))
        #expect(PlayerNameKey.key("D.J. Ivey") == PlayerNameKey.key("DJ Ivey"))
        #expect(PlayerNameKey.key("Kenneth Murray Jr.") == PlayerNameKey.key("Kenneth Murray, Jr."))
        #expect(PlayerNameKey.key("Tre' Harris") == PlayerNameKey.key("Tre Harris"))
    }

    @Test func keepsDifferentPlayersApart() {
        #expect(PlayerNameKey.key("Josh Allen") != PlayerNameKey.key("Kyle Allen"))
    }
}
