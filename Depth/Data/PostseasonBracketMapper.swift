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

        func bracketTeam(_ id: String) -> BracketTeam? {
            teamsById[id].map { BracketTeam(team: $0, seed: realSeeds[id]) }
        }

        let postseason: [(PostseasonRoundKind, GameDTO)] = games.compactMap { game in
            guard game.season == season,
                let kind = PostseasonRoundKind.from(gameType: game.gameType)
            else { return nil }
            return (kind, game)
        }

        // `playoff_seed` is only a standings position until the field is set, so seeds
        // and byes appear only once postseason games exist.
        let realSeeds =
            postseason.isEmpty
            ? [:] : seeds.filter { isPlayoffSeed($0.value, season: season) }

        let spots = playoffSpotsPerConference(season: season)
        let byeCount = (1...spots).filter { earnsFirstRoundBye(seed: $0, season: season) }.count
        let perConference: [PostseasonRoundKind: Int] = [
            .wildCard: (spots - byeCount) / 2, .divisional: 2, .conference: 1, .superBowl: 1,
        ]

        let rounds = PostseasonRoundKind.allCases.map { kind -> PostseasonBracketRound in
            // Host seed first (1 before 2), so slots keep a stable position; unseeded hosts
            // follow, then kickoff date.
            let roundGames = postseason.filter { $0.0 == kind }.map(\.1)
                .sorted {
                    (realSeeds[$0.homeTeamId] ?? .max, $0.gameday ?? "", $0.gameId)
                        < (realSeeds[$1.homeTeamId] ?? .max, $1.gameday ?? "", $1.gameId)
                }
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

    /// The bracket and the standings behind it. A team with no seed yet, or one the team list
    /// doesn't name, is left out.
    static func picture(
        season: Int, games: [GameDTO], teamsById: [String: Team], rows: [PlayoffStandingRowDTO]
    ) -> PlayoffPicture {
        let standings = rows.compactMap { row -> PlayoffStanding? in
            guard let team = teamsById[row.teamId], let seed = row.playoffSeed, seed > 0 else {
                return nil
            }
            return PlayoffStanding(
                team: team, seed: seed, wins: row.overallWins ?? 0,
                losses: row.overallLosses ?? 0, ties: row.overallTies ?? 0,
                status: row.playoffStatus.flatMap(PlayoffStanding.Status.init(rawValue:)))
        }
        let seeds = Dictionary(standings.map { ($0.id, $0.seed) }, uniquingKeysWith: { a, _ in a })
        return PlayoffPicture(
            bracket: map(season: season, games: games, teamsById: teamsById, seeds: seeds),
            standings: standings)
    }

    private static func matchup(
        id: String, conference: String?, game: GameDTO?,
        bracketTeam: (String) -> BracketTeam?
    ) -> BracketMatchup {
        guard let game else {
            return BracketMatchup(
                id: id, gameId: nil, conference: conference, home: nil, away: nil, homeScore: nil,
                awayScore: nil, date: nil, isNeutralSite: false)
        }
        return BracketMatchup(
            id: id, gameId: game.gameId, conference: conference,
            home: bracketTeam(game.homeTeamId),
            away: bracketTeam(game.awayTeamId), homeScore: game.homeScore,
            awayScore: game.awayScore, date: game.gameday, kickoffTime: game.gametime,
            isNeutralSite: game.location?.lowercased() == "neutral")
    }
}
