import Foundation

// Builds the league bracket from every postseason game of a season. Slot counts follow
// the NFL field of the era (six playoff teams per conference with two byes through 2019,
// seven with one bye from 2020); a game is never invented, so unplayed rounds stay TBD.
enum PostseasonBracketMapper {
    static func map(
        season: Int,
        games: [GameDTO],
        teamsById: [String: Team],
        seeds: [String: Int]
    ) -> PostseasonBracket {
        let realSeeds = seeds.filter { isPlayoffSeed($0.value, season: season) }

        func bracketTeam(_ id: String) -> BracketTeam? {
            teamsById[id].map { BracketTeam(team: $0, seed: realSeeds[id]) }
        }

        let postseason: [(PostseasonRoundKind, GameDTO)] = games.compactMap { game in
            guard game.season == season,
                let kind = PostseasonRoundKind.from(gameType: game.gameType)
            else { return nil }
            return (kind, game)
        }

        let spots = playoffSpotsPerConference(season: season)
        let byeCount = (1...spots).filter { earnsFirstRoundBye(seed: $0, season: season) }.count
        let perConference: [PostseasonRoundKind: Int] = [
            .wildCard: (spots - byeCount) / 2, .divisional: 2, .conference: 1, .superBowl: 1,
        ]

        let rounds = PostseasonRoundKind.allCases.map { kind -> PostseasonBracketRound in
            let roundGames = postseason.filter { $0.0 == kind }.map(\.1)
                .sorted { ($0.gameday ?? "", $0.gameId) < ($1.gameday ?? "", $1.gameId) }
            guard kind != .superBowl else {
                let game = roundGames.first
                return PostseasonBracketRound(
                    kind: kind,
                    matchups: [
                        matchup(
                            id: "\(kind.rawValue)-0", conference: nil, game: game,
                            bracketTeam: bracketTeam)
                    ])
            }
            var matchups: [BracketMatchup] = []
            for conference in ["AFC", "NFC"] {
                let confGames = roundGames.filter {
                    teamsById[$0.homeTeamId]?.conference == conference
                }
                let slots = max(confGames.count, perConference[kind] ?? 0)
                for index in 0..<slots {
                    matchups.append(
                        matchup(
                            id: "\(kind.rawValue)-\(conference)-\(index)", conference: conference,
                            game: index < confGames.count ? confGames[index] : nil,
                            bracketTeam: bracketTeam))
                }
            }
            return PostseasonBracketRound(kind: kind, matchups: matchups)
        }

        let byes =
            realSeeds
            .filter { earnsFirstRoundBye(seed: $0.value, season: season) }
            .compactMap { id, _ in bracketTeam(id).map { (id, $0) } }
            .sorted { lhs, rhs in
                let (l, r) = (lhs.1, rhs.1)
                if l.team.conference != r.team.conference {
                    return l.team.conference < r.team.conference
                }
                return (l.seed ?? 0, lhs.0) < (r.seed ?? 0, rhs.0)
            }
            .map(\.1)

        return PostseasonBracket(season: season, rounds: rounds, byes: byes)
    }

    private static func matchup(
        id: String, conference: String?, game: GameDTO?,
        bracketTeam: (String) -> BracketTeam?
    ) -> BracketMatchup {
        guard let game else {
            return BracketMatchup(
                id: id, conference: conference, home: nil, away: nil, homeScore: nil,
                awayScore: nil, date: nil, isNeutralSite: false)
        }
        return BracketMatchup(
            id: id, conference: conference, home: bracketTeam(game.homeTeamId),
            away: bracketTeam(game.awayTeamId), homeScore: game.homeScore,
            awayScore: game.awayScore, date: game.gameday,
            isNeutralSite: game.location == "Neutral")
    }
}
