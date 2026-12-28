import Testing

@testable import Depth

private func team(_ conference: String, _ seed: Int) -> BracketTeam {
    let id = "\(conference.lowercased())\(seed)"
    return BracketTeam(
        team: Team(
            id: id, city: id.uppercased(), name: "Team", abbrev: id.uppercased(),
            conference: conference, division: "East",
            colors: TeamColors(primary: "#000000", secondary: "#ffffff", accent: "#ffffff"),
            logo: nil, logoDark: nil),
        seed: seed)
}

private func game(
    _ id: String, _ conference: String?, home: BracketTeam?, away: BracketTeam?,
    score: (home: Int, away: Int)? = nil
) -> BracketMatchup {
    BracketMatchup(
        id: id, gameId: home == nil ? nil : id, conference: conference, home: home, away: away,
        homeScore: score?.home, awayScore: score?.away, date: nil, isNeutralSite: false)
}

private func empty(_ id: String, _ conference: String?) -> BracketMatchup {
    game(id, conference, home: nil, away: nil)
}

/// An AFC side played through the Divisional round, with an upset that reseeds the field.
private func playedBracket() -> PostseasonBracket {
    let seeds = (1...7).map { team("AFC", $0) }
    let wildCard = [
        game("w0", "AFC", home: seeds[1], away: seeds[6], score: (10, 20)),
        game("w1", "AFC", home: seeds[2], away: seeds[5], score: (30, 3)),
        game("w2", "AFC", home: seeds[3], away: seeds[4], score: (24, 21)),
    ]
    let divisional = [
        game("d0", "AFC", home: seeds[0], away: seeds[6], score: (27, 7)),
        game("d1", "AFC", home: seeds[2], away: seeds[3]),
    ]
    return PostseasonBracket(
        season: 2025,
        rounds: [
            PostseasonBracketRound(kind: .wildCard, matchups: wildCard),
            PostseasonBracketRound(kind: .divisional, matchups: divisional),
            PostseasonBracketRound(kind: .conference, matchups: [empty("c0", "AFC")]),
            PostseasonBracketRound(kind: .superBowl, matchups: [empty("sb", nil)]),
        ],
        byes: [seeds[0]])
}

@Suite struct BracketLayoutTests {
    @Test func conferencesFaceEachOtherAroundTheSuperBowl() {
        let layout = BracketLayout(bracket: playedBracket())

        #expect(
            layout.columns.map(\.conference) == ["AFC", "AFC", "AFC", nil, "NFC", "NFC", "NFC"])
        #expect(
            layout.columns.map(\.round) == [
                .wildCard, .divisional, .conference, .superBowl, .conference, .divisional,
                .wildCard,
            ])
    }

    @Test func wildCardGamesLineUpWithTheGameTheirWinnerReached() {
        let layout = BracketLayout(bracket: playedBracket())

        #expect(layout.columns[0].tiles.map(\.id) == ["bye-afc1", "w0", "w1", "w2"])
    }

    @Test func linesFollowOnlyDecidedTeams() {
        let layout = BracketLayout(bracket: playedBracket())
        let lines = layout.advances.map { "\($0.fromID)>\($0.toID)" }

        #expect(lines == ["bye-afc1>d0", "w0>d0", "w1>d1", "w2>d1"])
        #expect(layout.advances.allSatisfy { !$0.isMirrored })
    }
}

@MainActor
@Test func bracketShowsTheWholeTreeOnlyWhenSevenColumnsFit() {
    #expect(!PlayoffBracketGrid.showsWholeTree(width: 402))
    #expect(!PlayoffBracketGrid.showsWholeTree(width: 743))
    #expect(PlayoffBracketGrid.showsWholeTree(width: 744))
}

@Test func bracketPagesRunInFromEachConferenceToTheSuperBowl() {
    #expect(BracketPart.allCases == [.afc, .afcTitle, .superBowl, .nfcTitle, .nfc])
    #expect(BracketPart.title(of: "AFC") == .afcTitle)
    #expect(BracketPart.title(of: "NFC") == .nfcTitle)
}
