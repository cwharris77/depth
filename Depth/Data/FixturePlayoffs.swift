#if UITEST_FIXTURES
    import Foundation

    /// Standings late in a season, or the same field with the Wild Card round played and the
    /// Divisional round half done. Built through the real mapper.
    enum FixturePlayoffs {
        /// Team, record, and letter: d won its division, p clinched, e eliminated. In seed order.
        private static let standings: [[(id: String, record: [Int], letter: Character?)]] = [
            [
                ("bills", [13, 2], "d"), ("broncos", [11, 4], "p"), ("jaguars", [11, 4], "d"),
                ("bengals", [10, 5], nil), ("chiefs", [10, 5], nil), ("steelers", [8, 6, 1], nil),
                ("patriots", [8, 7], nil), ("browns", [8, 7], nil), ("jets", [6, 9], "e"),
                ("raiders", [6, 9], "e"), ("texans", [6, 9], "e"), ("ravens", [5, 9, 1], "e"),
                ("colts", [4, 11], "e"), ("chargers", [3, 12], "e"), ("titans", [3, 12], "e"),
                ("dolphins", [1, 14], "e"),
            ],
            [
                ("49ers", [13, 2], "d"), ("bears", [12, 3], "p"), ("giants", [8, 5, 1], nil),
                ("panthers", [9, 6], "d"), ("lions", [11, 3], "p"), ("vikings", [10, 5], nil),
                ("seahawks", [10, 5], nil), ("rams", [8, 7], nil), ("packers", [8, 7], nil),
                ("commanders", [7, 7, 1], nil), ("buccaneers", [6, 9], "e"),
                ("saints", [5, 10], "e"), ("cowboys", [5, 10], "e"), ("falcons", [4, 11], "e"),
                ("cardinals", [4, 11], "e"), ("eagles", [4, 11], "e"),
            ],
        ]

        static func picture(season: Int, teams: [Team], isUnderway: Bool) -> PlayoffPicture {
            let rows = standings.flatMap { conference in
                conference.enumerated().map { index, entry in
                    PlayoffStandingRowDTO(
                        teamId: entry.id, playoffSeed: index + 1,
                        playoffStatus: status(entry.letter),
                        overallWins: entry.record[0], overallLosses: entry.record[1],
                        overallTies: entry.record.count > 2 ? entry.record[2] : 0)
                }
            }
            return PostseasonBracketMapper.picture(
                season: season, games: isUnderway ? games(season) : [],
                teamsById: Dictionary(uniqueKeysWithValues: teams.map { ($0.id, $0) }),
                rows: rows)
        }

        /// The saved schedule with its first sixteen weeks played, or for a team without one a
        /// visit to Seattle and the last two weeks.
        static func schedule(teamId: String, saved: TeamSchedule?, teams: [Team]) -> TeamSchedule {
            func game(_ week: Int, _ date: String, _ opponent: String, isHome: Bool) -> ScheduleGame
            {
                ScheduleGame(
                    week: week, isBye: false, date: date, isHome: isHome,
                    opponent: teams.first { $0.id == opponent }, teamScore: nil,
                    opponentScore: nil, result: nil)
            }
            let games =
                saved?.games ?? [
                    game(8, "2026-11-02", "seahawks", isHome: false),
                    game(17, "2027-01-03", "packers", isHome: true),
                    game(18, "2027-01-10", "vikings", isHome: false),
                ]
            return TeamSchedule(
                season: 2026,
                games: games.map { game in
                    guard game.week < 17, !game.isBye else { return game }
                    // Every visitor in week 8 wins, so both sides of that game agree.
                    let won = game.week == 8 ? !game.isHome : game.week.isMultiple(of: 2)
                    return ScheduleGame(
                        week: game.week, isBye: false, date: game.date,
                        kickoffTime: game.kickoffTime, isHome: game.isHome,
                        opponent: game.opponent, teamScore: won ? 34 : 17,
                        opponentScore: won ? 17 : 34, result: won ? .win : .loss)
                }, conference: saved?.conference)
        }

        private static func status(_ letter: Character?) -> String? {
            switch letter {
            case "d": "division"
            case "p": "playoffs"
            case "e": "eliminated"
            default: nil
            }
        }

        private static func games(_ season: Int) -> [GameDTO] {
            [
                game("WC", season, "bears", "seahawks", (20, 24)),
                game("WC", season, "giants", "vikings", (23, 17)),
                game("WC", season, "panthers", "lions", (16, 27)),
                game("WC", season, "broncos", "patriots", (26, 13)),
                game("WC", season, "jaguars", "steelers", (24, 20)),
                game("WC", season, "bengals", "chiefs", (28, 31)),
                game("DIV", season, "bills", "chiefs", (27, 24)),
                game("DIV", season, "49ers", "seahawks", nil),
                game("DIV", season, "giants", "lions", nil),
                game("DIV", season, "broncos", "jaguars", nil),
            ]
        }

        private static func game(
            _ type: String, _ season: Int, _ home: String, _ away: String, _ score: (Int, Int)?
        ) -> GameDTO {
            GameDTO(
                gameId: "\(season)_\(type)_\(away)_\(home)", season: season, gameType: type,
                week: nil, gameday: "\(season + 1)-01-\(type == "WC" ? 17 : 24)", gametime: "15:00",
                homeTeamId: home, awayTeamId: away, homeScore: score?.0, awayScore: score?.1,
                location: "Home", awayMoneyline: nil, homeMoneyline: nil, spreadLine: nil,
                awaySpreadOdds: nil, homeSpreadOdds: nil, totalLine: nil, underOdds: nil,
                overOdds: nil, marketUpdatedAt: nil)
        }
    }
#endif
