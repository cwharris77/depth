import Foundation
import Testing

@testable import Depth

private func bracketTeam(_ id: String, conference: String) -> Team {
    Team(
        id: id, city: id.capitalized, name: "Team", abbrev: id.uppercased(),
        conference: conference, division: "East",
        colors: TeamColors(primary: "#000000", secondary: "#ffffff", accent: "#ffffff"),
        logo: nil, logoDark: nil
    )
}

private func postGame(
    _ type: String, id: String, home: String, away: String, homeScore: Int? = nil,
    awayScore: Int? = nil, season: Int = 2025, day: String = "2026-01-10"
) -> GameDTO {
    GameDTO(
        gameId: id, season: season, gameType: type, week: nil, gameday: day, gametime: nil,
        homeTeamId: home, awayTeamId: away, homeScore: homeScore, awayScore: awayScore,
        location: type == "SB" ? "Neutral" : "Home", awayMoneyline: nil, homeMoneyline: nil,
        spreadLine: nil, awaySpreadOdds: nil, homeSpreadOdds: nil, totalLine: nil,
        underOdds: nil, overOdds: nil, marketUpdatedAt: nil
    )
}

private let bracketTeams: [String: Team] = Dictionary(
    uniqueKeysWithValues: (["a1", "a2", "a3", "a4", "a5", "a6", "a7"].map {
        ($0, bracketTeam($0, conference: "AFC"))
    } + ["n1", "n2", "n3", "n4", "n5", "n6", "n7"].map { ($0, bracketTeam($0, conference: "NFC")) })
)

@Suite struct PostseasonBracketTests {
    @Test func noGamesYieldsAnEmptyBracketWithFullTBDStructure() {
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: [], teamsById: bracketTeams, seeds: [:])

        #expect(bracket.isEmpty)
        #expect(bracket.rounds.map(\.kind) == [.wildCard, .divisional, .conference, .superBowl])
        #expect(bracket.rounds.map { $0.matchups.count } == [6, 4, 2, 1])
        #expect(bracket.rounds.flatMap(\.matchups).allSatisfy { $0.home == nil && $0.away == nil })
        #expect(bracket.byes.isEmpty)
    }

    @Test func sixTeamEraHasFourWildCardSlots() {
        let bracket = PostseasonBracketMapper.map(
            season: 2019, games: [], teamsById: bracketTeams, seeds: [:])
        #expect(bracket.rounds.map { $0.matchups.count } == [4, 4, 2, 1])
    }

    @Test func resolvesPlayedGamesWithWinnerAndSeedsPerConference() {
        let games = [
            postGame("WC", id: "wc1", home: "a2", away: "a7", homeScore: 20, awayScore: 24),
            postGame("WC", id: "wc2", home: "n2", away: "n7", homeScore: 31, awayScore: 10),
            postGame("SB", id: "sb", home: "a7", away: "n2", homeScore: 17, awayScore: 21),
        ]
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: games, teamsById: bracketTeams,
            seeds: ["a2": 2, "a7": 7, "n2": 2, "n7": 7])

        #expect(!bracket.isEmpty)
        let wildCard = bracket.rounds[0].matchups
        let afc = wildCard.filter { $0.conference == "AFC" }
        let nfc = wildCard.filter { $0.conference == "NFC" }
        #expect(afc.count == 3 && nfc.count == 3)
        #expect(afc[0].home?.team.id == "a2")
        #expect(afc[0].home?.seed == 2)
        #expect(afc[0].away?.seed == 7)
        #expect(afc[0].winnerId == "a7")
        #expect(nfc[0].winnerId == "n2")
        #expect(afc[1].home == nil)

        let superBowl = bracket.rounds[3].matchups[0]
        #expect(superBowl.conference == nil)
        #expect(superBowl.winnerId == "n2")
    }

    @Test func unplayedAndTiedGamesHaveNoWinner() {
        let games = [
            postGame("DIV", id: "d1", home: "a1", away: "a4"),
            postGame("DIV", id: "d2", home: "a2", away: "a3", homeScore: 20, awayScore: 20),
        ]
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: games, teamsById: bracketTeams, seeds: [:])
        let divisional = bracket.rounds[1].matchups.filter { $0.conference == "AFC" }
        #expect(divisional.count == 2)
        #expect(divisional.allSatisfy { $0.winnerId == nil })
    }

    @Test func byesComeFromTopSeedsAndIgnoreNonPlayoffStandings() {
        let seeds = ["a1": 1, "n1": 1, "a2": 2, "a9": 9, "n8": 8]
        let seven = PostseasonBracketMapper.map(
            season: 2025, games: [postGame("WC", id: "wc", home: "a2", away: "a7")],
            teamsById: bracketTeams, seeds: seeds)
        #expect(seven.byes.map(\.team.id) == ["a1", "n1"])

        let six = PostseasonBracketMapper.map(
            season: 2019, games: [postGame("WC", id: "wc", home: "a3", away: "a6", season: 2019)],
            teamsById: bracketTeams, seeds: seeds)
        #expect(six.byes.map(\.team.id) == ["a1", "a2", "n1"])
    }

    @Test func ignoresNonPostseasonGamesAndUnknownTeamsWithoutThrowing() {
        let games = [
            postGame("REG", id: "r", home: "a1", away: "a2", homeScore: 1, awayScore: 0),
            postGame("WC", id: "wc", home: "ghost", away: "a7", homeScore: 3, awayScore: 0),
        ]
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: games, teamsById: bracketTeams, seeds: [:])
        #expect(bracket.rounds[0].matchups.allSatisfy { $0.home == nil && $0.away == nil })
        #expect(bracket.isEmpty)
    }

    @Test func morePostseasonGamesThanSlotsAreKeptNotDropped() {
        let games = (0..<5).map {
            postGame("WC", id: "wc\($0)", home: "a\($0 + 1)", away: "a7", day: "2026-01-1\($0)")
        }
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: games, teamsById: bracketTeams, seeds: [:])
        #expect(bracket.rounds[0].matchups.filter { $0.conference == "AFC" }.count == 5)
    }

    @Test func seedsAndByesStayHiddenUntilPostseasonGamesExist() {
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: [], teamsById: bracketTeams, seeds: ["a1": 1, "n1": 1])
        #expect(bracket.byes.isEmpty)
    }

    @Test func slotsAreOrderedByHostSeedAndCarryGameIds() {
        let games = [
            postGame("DIV", id: "late", home: "a2", away: "a3", day: "2026-01-17"),
            postGame("DIV", id: "early", home: "a1", away: "a4", day: "2026-01-18"),
        ]
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: games, teamsById: bracketTeams, seeds: ["a1": 1, "a2": 2])
        let afc = bracket.rounds[1].matchups.filter { $0.conference == "AFC" }
        #expect(afc.map(\.gameId) == ["early", "late"])
        #expect(bracket.rounds[1].matchups.last?.gameId == nil)
    }

    @Test func neutralSiteMatchesCaseInsensitively() {
        var game = postGame("SB", id: "sb", home: "a1", away: "n1")
        game = GameDTO(
            gameId: game.gameId, season: 2025, gameType: "SB", week: nil, gameday: nil,
            gametime: nil, homeTeamId: "a1", awayTeamId: "n1", homeScore: nil, awayScore: nil,
            location: "NEUTRAL", awayMoneyline: nil, homeMoneyline: nil, spreadLine: nil,
            awaySpreadOdds: nil, homeSpreadOdds: nil, totalLine: nil, underOdds: nil,
            overOdds: nil, marketUpdatedAt: nil)
        let bracket = PostseasonBracketMapper.map(
            season: 2025, games: [game], teamsById: bracketTeams, seeds: [:])
        #expect(bracket.rounds[3].matchups[0].isNeutralSite)
    }
}

@Test func halfPlayedWildCardRoundKeepsKickoffsAndLeavesLaterRoundsOpen() {
    var games = [
        postGame("WC", id: "final", home: "a2", away: "a7", homeScore: 20, awayScore: 24)
    ]
    games.append(
        GameDTO(
            gameId: "next", season: 2025, gameType: "WC", week: nil, gameday: "2026-01-11",
            gametime: "16:30", homeTeamId: "a3", awayTeamId: "a6", homeScore: nil,
            awayScore: nil, location: "Home", awayMoneyline: nil, homeMoneyline: nil,
            spreadLine: nil, awaySpreadOdds: nil, homeSpreadOdds: nil, totalLine: nil,
            underOdds: nil, overOdds: nil, marketUpdatedAt: nil))
    let bracket = PostseasonBracketMapper.map(
        season: 2025, games: games, teamsById: bracketTeams,
        seeds: ["a1": 1, "a2": 2, "a3": 3, "a6": 6, "a7": 7])
    let layout = BracketLayout(bracket: bracket)

    let scheduled = bracket.rounds[0].matchups[1]
    #expect(scheduled.date == "2026-01-11")
    #expect(scheduled.kickoffTime == "16:30")
    #expect(scheduled.winnerId == nil)
    #expect(bracket.rounds.dropFirst().flatMap(\.matchups).allSatisfy { $0.gameId == nil })
    // No later game exists yet, so nothing has anywhere to advance to.
    #expect(layout.advances.isEmpty)
}
