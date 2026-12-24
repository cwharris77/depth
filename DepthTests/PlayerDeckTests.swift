import Foundation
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
        #expect(cards[1].shortYears == "2024")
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
        #expect(cards[0].shortYears == nil)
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
        #expect(cards.last?.teamName == "OAK")
    }

    @Test func aPastCardPrintsItsNewestPhotographedSeason() {
        func row(_ team: String, _ season: Int, _ number: Int, _ photo: String?)
            -> PlayerRosterSeason
        {
            PlayerRosterSeason(teamId: team, season: season, number: number, photoUrl: photo)
        }
        func past(_ rows: [PlayerRosterSeason]) -> PlayerCardModel? {
            PlayerDeck.cards(
                player: player, team: sea, kitColors: nil, standing: .charted,
                stats: [season(2022, "MIN"), season(2023, "MIN"), season(2025, "SEA")],
                teamsByAbbrev: directory, rosterSeasons: rows
            ).last
        }
        let photographed = past([
            row("vikings", 2022, 8, "a"), row("vikings", 2023, 9, nil),
            row("vikings", 2020, 7, "b"),
            row("seahawks", 2023, 14, "c"),
        ])
        #expect(photographed?.photoUrl == "a")
        #expect(photographed?.number == 8)
        let numberOnly = past([row("vikings", 2022, 8, nil), row("vikings", 2023, 9, nil)])
        #expect(numberOnly?.photoUrl == nil)
        #expect(numberOnly?.number == 9)
    }
}

@Suite struct PlayerRosterSeasonTests {
    @Test func aRowKnownByAnotherIdIsSomeoneElse() throws {
        let json = """
            [{"season":2020,"team_id":"jets","gsis_id":"00-1","espn_id":"7","name":"Josh Allen","number":1,"headshot_url":" x "},
             {"season":2021,"team_id":"jets","gsis_id":"00-2","espn_id":"8","name":"Josh Allen","number":2,"headshot_url":null},
             {"season":2022,"team_id":"jets","gsis_id":"00-1","espn_id":null,"name":"Josh Allen Jr.","number":null,"headshot_url":""}]
            """
        let rows = try JSONDecoder().decode(
            [PlayerRosterSeasonRowDTO].self, from: Data(json.utf8))
        let current = PlayerRosterSeasonRowDTO.seasons(
            rows, espnId: "7", gsisId: nil, name: "Josh Allen")
        #expect(current.map(\.season) == [2020, 2022])
        #expect(current.map(\.photoUrl) == ["x", nil])
        let historical = PlayerRosterSeasonRowDTO.seasons(
            rows, espnId: nil, gsisId: "00-2", name: "Josh Allen")
        #expect(historical.map(\.season) == [2021])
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
        #expect(PlayerNameKey.pattern("D.J. O'Neal, Jr.") == "*dj*oneal*")
        #expect(PlayerNameKey.pattern("Pelé") == nil)
        #expect(PlayerNameKey.key("Josh Allen") != PlayerNameKey.key("Kyle Allen"))
    }
}
