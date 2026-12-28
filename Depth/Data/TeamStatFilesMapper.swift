import Foundation

// Maps a decoded slim team-season file onto the domain history block and the precomputed
// league ranks. Both blocks are optional: a file may carry only one of them, and a missing
// value stays nil throughout, never zero. The file carries no per-game lines, so the
// mapped history's `games` is empty.
enum TeamStatFilesMapper {
    static func map(_ file: TeamSeasonStatsFileDTO) -> TeamSeasonStatsFile {
        TeamSeasonStatsFile(
            season: file.season,
            history: history(season: file.season, derived: file.derived),
            ranks: file.leagueRanks?.value.map(ranks))
    }

    /// The wire spellings of `tied` and `line_rank_population` keys, mapped to the
    /// camelCase property names existing consumers look up. An unknown key is ignored so a
    /// newer pipeline's metric cannot invent a mention the app cannot read.
    private static let propertyNamesByMetricKey: [String: String] = [
        "win_percent": "winPercent",
        "points_for": "pointsFor",
        "points_against": "pointsAgainst",
        "point_differential": "pointDifferential",
        "passing_yards": "passingYards",
        "rushing_yards": "rushingYards",
        "turnover_margin": "turnoverMargin",
        "offensive_epa_per_play": "offensiveEPAPerPlay",
        "sack_rate": "sackRate",
        "passing_epa": "passingEPA",
        "rushing_epa": "rushingEPA",
        "passing_interceptions": "passingInterceptions",
        "fumbles_lost": "fumblesLost",
        "defensive_sacks": "defensiveSacks",
        "quarterback_hits_per_game": "quarterbackHitsPerGame",
        "defensive_takeaways": "defensiveTakeaways",
        "defensive_interceptions": "defensiveInterceptions",
        "field_goal_percentage": "fieldGoalPercentage",
        "net_punt_yards_per_attempt": "netPuntYardsPerAttempt",
        "punt_return_yards_per_attempt": "puntReturnYardsPerAttempt",
        "kickoff_return_yards_per_attempt": "kickoffReturnYardsPerAttempt",
        "adjusted_line_yards": "adjustedLineYards",
        "stuffed_rate": "stuffedRate",
        "power_success_rate": "powerSuccessRate",
        "second_level_yards_per_rush": "secondLevelYardsPerRush",
        "open_field_yards_per_rush": "openFieldYardsPerRush",
        "line_sack_rate": "lineSackRate",
        "pressure_rate": "pressureRate",
        "avg_time_to_throw": "avgTimeToThrow",
        "avg_pass_rushers": "avgPassRushers",
    ]

    private static func ranks(_ dto: TeamLeagueRanksDTO) -> TeamStatsRanks {
        var ranks = TeamStatsRanks(
            winPercent: dto.winPercent,
            pointsFor: dto.pointsFor,
            pointsAgainst: dto.pointsAgainst,
            pointDifferential: dto.pointDifferential,
            passingYards: dto.passingYards,
            rushingYards: dto.rushingYards,
            turnoverMargin: dto.turnoverMargin,
            offensiveEPAPerPlay: dto.offensiveEPAPerPlay,
            sackRate: dto.sackRate,
            passingEPA: dto.passingEPA,
            rushingEPA: dto.rushingEPA,
            passingInterceptions: dto.passingInterceptions,
            fumblesLost: dto.fumblesLost,
            defensiveSacks: dto.defensiveSacks,
            quarterbackHitsPerGame: dto.quarterbackHitsPerGame,
            defensiveTakeaways: dto.defensiveTakeaways,
            defensiveInterceptions: dto.defensiveInterceptions,
            fieldGoalPercentage: dto.fieldGoalPercentage,
            netPuntYardsPerAttempt: dto.netPuntYardsPerAttempt,
            puntReturnYardsPerAttempt: dto.puntReturnYardsPerAttempt,
            kickoffReturnYardsPerAttempt: dto.kickoffReturnYardsPerAttempt,
            adjustedLineYards: dto.adjustedLineYards,
            stuffedRate: dto.stuffedRate,
            powerSuccessRate: dto.powerSuccessRate,
            secondLevelYardsPerRush: dto.secondLevelYardsPerRush,
            openFieldYardsPerRush: dto.openFieldYardsPerRush,
            lineSackRate: dto.lineSackRate,
            pressureRate: dto.pressureRate,
            avgTimeToThrow: dto.avgTimeToThrow,
            avgPassRushers: dto.avgPassRushers
        )
        ranks.tiedMetrics = Set((dto.tied ?? []).compactMap { propertyNamesByMetricKey[$0] })
        ranks.lineRankPopulation = (dto.lineRankPopulation ?? [:]).reduce(into: [:]) {
            result, entry in
            guard let name = propertyNamesByMetricKey[entry.key], let population = entry.value.value
            else { return }
            result[name] = population
        }
        return ranks
    }

    private static func history(season: Int, derived: TeamDerivedDTO?) -> TeamSeasonHistory? {
        guard let derived else { return nil }
        return TeamSeasonHistory(
            season: season,
            allowed: window(
                games: derived.games, throughWeek: nil, rates: derived.allowedPerGame,
                ranks: derived.ranks, rankedTeams: derived.rankedTeams),
            recent: derived.recent.flatMap {
                window(
                    games: $0.games, throughWeek: $0.throughWeek, rates: $0.allowedPerGame,
                    ranks: $0.ranks, rankedTeams: $0.rankedTeams)
            },
            games: [],
            scoring: derived.scoring?.value.map(scoring),
            signals: (derived.signals?.value ?? []).compactMap { $0.value.flatMap(signal) },
            factors: (derived.factors?.value ?? []).compactMap { $0.value.flatMap(factor) })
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
}
