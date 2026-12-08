import Foundation

// Maps a decoded team file onto `TeamStatHistory`. Newest season first; games in the file's
// order (regular season, then postseason). A window with no games is dropped rather than
// shown as a zero line.
enum TeamStatFilesMapper {
    static func map(_ file: TeamSeasonsFileDTO) -> TeamStatHistory {
        TeamStatHistory(
            seasons: file.seasons.sorted { $0.season > $1.season }.map(mapSeason))
    }

    private static func mapSeason(_ entry: TeamSeasonEntryDTO) -> TeamSeasonHistory {
        let derived = entry.derived
        return TeamSeasonHistory(
            season: entry.season,
            allowed: derived.flatMap {
                window(
                    games: $0.games, throughWeek: nil, rates: $0.allowedPerGame,
                    ranks: $0.ranks, rankedTeams: $0.rankedTeams)
            },
            recent: derived?.recent.flatMap {
                window(
                    games: $0.games, throughWeek: $0.throughWeek, rates: $0.allowedPerGame,
                    ranks: $0.ranks, rankedTeams: $0.rankedTeams)
            },
            games: (entry.games ?? []).compactMap { game in
                guard game.seasonType != "PRE", let opponent = game.opponent else { return nil }
                return TeamGameLine(
                    id: game.gameId ?? "\(entry.season)-\(game.week)-\(opponent)",
                    week: game.week, isPostseason: game.seasonType == "POST",
                    opponentId: opponent, offense: side(game.offense),
                    allowed: side(game.allowed))
            },
            scoring: derived?.scoring?.value.map(scoring),
            signals: (derived?.signals?.value ?? []).compactMap { $0.value.flatMap(signal) },
            factors: (derived?.factors?.value ?? []).compactMap { $0.value.flatMap(factor) })
    }

    private static func scoring(_ dto: TeamScoringDTO) -> TeamScoringSummary {
        TeamScoringSummary(
            games: dto.games, pointsPerGame: dto.pointsPerGame, pointsRank: dto.pointsRank,
            pointsAllowedPerGame: dto.pointsAllowedPerGame,
            pointsAllowedRank: dto.pointsAllowedRank, rankedTeams: dto.rankedTeams,
            pointsRankTied: dto.pointsRankTied == 1,
            pointsAllowedRankTied: dto.pointsAllowedRankTied == 1,
            turnoverMarginPerGame: dto.turnoverMarginPerGame,
            turnoverMarginRank: dto.turnoverMarginRank,
            turnoverMarginRankTied: dto.turnoverMarginRankTied == 1,
            results: (dto.results?.value ?? []).compactMap { entry in
                entry.value.map {
                    TeamGameResult(
                        week: $0.week, pointsFor: $0.pointsFor, pointsAgainst: $0.pointsAgainst)
                }
            })
    }

    /// Nil for a kind this build has no wording for, or a record missing a number it needs.
    private static func factor(_ dto: TeamFactorDTO) -> TeamSeasonFactor? {
        let values = (dto.values ?? [:]).compactMapValues(\.value)
        let int = { (key: String) in values[key].map { Int($0) } }
        guard let playerDTO = dto.player else { return nil }
        let player = TeamFactorPlayer(espnId: playerDTO.espnId, name: playerDTO.name)
        switch dto.kind {
        case "qb-starts":
            guard let weeks = dto.weeks, let wins = int("wins"), let losses = int("losses"),
                let ties = int("ties"), let ow = int("opponent_wins"),
                let ol = int("opponent_losses"), let ot = int("opponent_ties")
            else { return nil }
            return .quarterbackStarts(
                .init(
                    player: player, weeks: weeks, wins: wins, losses: losses, ties: ties,
                    opponentWins: ow, opponentLosses: ol, opponentTies: ot))
        case "prior-starter":
            guard let starts = int("prior_starts") else { return nil }
            return .priorStarter(player: player, priorStarts: starts)
        case "starter-change":
            guard let att = int("attempts"), let ints = int("interceptions"),
                let tds = int("touchdowns"), let rating = values["rating"],
                let pAtt = int("prior_attempts"), let pInts = int("prior_interceptions"),
                let pTds = int("prior_touchdowns"), let pRating = values["prior_rating"]
            else { return nil }
            return .starterChange(
                .init(
                    player: player, attempts: att, interceptions: ints, touchdowns: tds,
                    rating: rating,
                    priorAttempts: pAtt, priorInterceptions: pInts, priorTouchdowns: pTds,
                    priorRating: pRating))
        case "absent-leader":
            guard let stat = dto.stat.flatMap(TeamSeasonFactor.LeaderStat.init(rawValue:)),
                let value = values["prior_value"]
            else { return nil }
            return .absentLeader(player: player, stat: stat, priorValue: value)
        default:
            return nil
        }
    }

    /// Nil for a kind this build has no wording for.
    private static func signal(_ dto: TeamSignalDTO) -> TeamSignal? {
        guard let kind = TeamSignal.Kind(rawValue: dto.kind) else { return nil }
        var terms: [String: String] = [:]
        var numbers: [String: Double] = [:]
        for (key, entry) in dto.comparison ?? [:] {
            switch entry.value {
            case .text(let text): terms[key] = text
            case .number(let number): numbers[key] = number
            case nil: continue
            }
        }
        return TeamSignal(
            kind: kind, family: dto.family, score: dto.score, games: dto.games,
            values: (dto.values ?? [:]).compactMapValues(\.value), terms: terms,
            numbers: numbers, evidence: dto.evidence ?? [])
    }

    private static func window(
        games: Int?, throughWeek: Int?, rates: StatLineDTO?, ranks: StatLineDTO?,
        rankedTeams: Int?
    ) -> TeamAllowedWindow? {
        guard let games, games > 0, let rates else { return nil }
        // Ranks only mean something with their denominator.
        let ranked = rankedTeams != nil ? ranks : nil
        return TeamAllowedWindow(
            games: games, throughWeek: throughWeek,
            rates: TeamAllowedRates(
                passingYards: rates.double("passing_yards"),
                rushingYards: rates.double("rushing_yards"),
                totalYards: rates.double("total_yards"),
                passingEpa: rates.double("passing_epa"),
                rushingEpa: rates.double("rushing_epa"),
                passingEpaPerDropback: rates.double("passing_epa_per_dropback"),
                rushingEpaPerCarry: rates.double("rushing_epa_per_carry")),
            ranks: ranked.map {
                TeamAllowedRanks(
                    passingYards: $0.int("passing_yards"),
                    rushingYards: $0.int("rushing_yards"),
                    totalYards: $0.int("total_yards"),
                    passingEpa: $0.int("passing_epa"),
                    rushingEpa: $0.int("rushing_epa"),
                    passingEpaPerDropback: $0.int("passing_epa_per_dropback"),
                    rushingEpaPerCarry: $0.int("rushing_epa_per_carry"))
            },
            rankedTeams: ranked == nil ? nil : rankedTeams)
    }

    private static func side(_ line: StatLineDTO?) -> TeamGameSide? {
        guard let line else { return nil }
        return TeamGameSide(
            passingYards: line.double("passing_yards"),
            rushingYards: line.double("rushing_yards"),
            passingEpa: line.double("passing_epa"),
            rushingEpa: line.double("rushing_epa"))
    }
}
