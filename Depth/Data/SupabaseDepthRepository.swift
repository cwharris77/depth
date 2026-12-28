import Foundation
import Supabase

// One projected nested query loads a team snapshot —
// team + depth-chart entries + special-teams slots + uniforms in a single round trip,
// replacing the web app's four-parallel-reads-plus-a-player-read pattern
// (fetchTeamRoster). Column list is explicit; `select(*)` is
// avoided so payload size stays bounded to what the app renders.
actor SupabaseDepthRepository: DepthRepository {
    private let client: SupabaseClient
    private let statFiles: StatFilesClient
    /// Team id -> abbreviation, read once: the stat files name teams by id.
    private var teamAbbrevs: [String: String]?

    /// The last team list read, which names a schedule's or bracket's opponents without
    /// downloading all 32 teams and their kits again for each one.
    private var knownTeams: [Team]?
    private var teamsRead: Task<[Team], Error>?

    /// Every team's rank inputs for every season. The same rows rank any team, so they are
    /// shared across stats pages for a few minutes.
    private var leagueRankRead: (startedAt: Date, rows: Task<LeagueRankRows, Error>)?
    private static let leagueRankLifetime: TimeInterval = 10 * 60

    /// Whether a historical roster reads its players' roles (nickel seat, returners).
    private let rosterRolesEnabled: @Sendable () async -> Bool
    private let historicalFormationsEnabled: @Sendable () async -> Bool

    init(
        client: SupabaseClient,
        statFiles: StatFilesClient = DepthEnvironment.statFilesClient,
        rosterRolesEnabled: @escaping @Sendable () async -> Bool = { false },
        historicalFormationsEnabled: @escaping @Sendable () async -> Bool = { false }
    ) {
        self.client = client
        self.statFiles = statFiles
        self.rosterRolesEnabled = rosterRolesEnabled
        self.historicalFormationsEnabled = historicalFormationsEnabled
    }

    private static let teamSnapshotSelect = """
        id, abbrev, city, name, conference, division, \
        logo_url, logo_dark_url, \
        depth_chart_entries(team_id, position, depth_rank, player_id, \
        player:players(id, team_id, name, number, position, status, age, college, experience, height, weight, bio, photo_url, injury_designation)), \
        special_teams_slots(id, team_id, label, player_id, x, y, \
        player:players(id, team_id, name, number, position, status, age, college, experience, height, weight, bio, photo_url, injury_designation)), \
        uniforms(id, team_id, kind, name, year_start, year_end, is_current, \
        color_primary, color_secondary, color_accent, image_path), \
        team_formations(season, rank, unit, alignment, personnel, pct)
        """

    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        // Signpost interval around the network query and JSON decode so query/decode latency
        // can be measured against the app's network budget.
        let signpostID = DepthSignposts.signposter.makeSignpostID()
        let state = DepthSignposts.signposter.beginInterval(
            DepthSignposts.teamSnapshotQuery, id: signpostID)
        defer { DepthSignposts.signposter.endInterval(DepthSignposts.teamSnapshotQuery, state) }
        do {
            let dto: TeamDTO =
                try await client
                .from("teams")
                .select(Self.teamSnapshotSelect)
                .eq("id", value: teamId)
                // Only the latest charted season is shown. The roster season rolls over in
                // February, before charting for the season just ended is published, so the
                // floor reaches two seasons back.
                .gte("team_formations.season", value: currentRosterSeason() - 2)
                .single()
                .execute()
                .value
            return try TeamSnapshotMapper.map(dto)
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    private static let teamListSelect = """
        id, abbrev, city, name, conference, division, logo_url, logo_dark_url, \
        uniforms(kind, is_current, color_primary, color_secondary, color_accent)
        """

    private static let teamStatsSelect =
        "season, overall_wins, overall_losses, overall_ties, win_percent, streak, playoff_seed, home_wins, home_losses, road_wins, road_losses, division_wins, division_losses, conference_wins, conference_losses, points_for, points_against, point_differential"
    private static let teamStatsTeamSelect =
        "id, abbrev, city, name, conference, division, logo_url, logo_dark_url, coach_name, coach_experience, uniforms(kind, is_current, color_primary, color_secondary, color_accent)"
    private static let teamMatchupMetricsSelect =
        "season, updated_at, passing_yards, rushing_yards, games, attempts, carries, sacks_suffered, passing_epa, rushing_epa, passing_interceptions, fumbles_lost_total, def_sacks, def_qb_hits, def_interceptions, fumble_recovery_opp, def_fumbles_forced, fg_made, fg_att, pt_att, pt_net_yards, punt_returns, punt_return_yards, kickoff_returns, kickoff_return_yards, special_teams_tds"
    private static let teamCoachSeasonsSelect = "season, coach_name, coach_experience"
    /// Matches web's RANK_QUERY_PAGE_SIZE — see `fetchAllRankRows` below for why paging
    /// these reads is required rather than defensive.
    private static let rankQueryPageSize = 500
    // The two league-wide rank reads (web: TEAM_STATS_RANK_SELECT /
    // TEAM_SEASON_STATS_RANK_SELECT). Unscoped by team on purpose — a rank needs all 32.
    // Keep each in sync with its DTO's CodingKeys.
    private static let teamStatsRankSelect =
        "team_id, season, win_percent, points_for, points_against, point_differential"
    private static let teamSeasonStatsRankSelect =
        "team_id, season, passing_yards, rushing_yards, games, attempts, carries, sacks_suffered, passing_epa, rushing_epa, passing_interceptions, fumbles_lost_total, def_sacks, def_qb_hits, def_interceptions, fumble_recovery_opp, fg_made, fg_att, pt_att, pt_net_yards, punt_returns, punt_return_yards, kickoff_returns, kickoff_return_yards"
    private static let leagueSeasonStatsSelect =
        teamSeasonStatsRankSelect
        + ", passing_tds, completions, passing_first_downs, passing_20, rushing_tds, rushing_first_downs"
    // The offensive-line value read (team_line_stats) and its league-wide rank read.
    // Keep each in sync with TeamLineStatsRowDTO / TeamLineStatsRankDTO.
    private static let teamLineStatsSelect =
        "season, updated_at, rushes, line_yards, adjusted_line_yards, stuffed_rate, power_success_rate, second_level_yards, second_level_yards_per_rush, open_field_yards, open_field_yards_per_rush, dropbacks, sacks_allowed, sack_rate, pressures_allowed, pressure_rate, avg_time_to_throw, avg_pass_rushers"
    private static let teamLineStatsRankSelect =
        "team_id, season, adjusted_line_yards, stuffed_rate, power_success_rate, second_level_yards_per_rush, open_field_yards_per_rush, sack_rate, pressure_rate, avg_time_to_throw, avg_pass_rushers"
    private static let recentParticipationSelect =
        "team_id, season, player_id, window_start_week, window_end_week, window_game_ids, games, offense_snaps, offense_pct, defense_snaps, defense_pct, special_teams_snaps, special_teams_pct, source, updated_at"
    private static let playoffStandingSelect =
        "team_id, playoff_seed, playoff_status, overall_wins, overall_losses, overall_ties"
    private static let scheduleSelect = "team_id, season"
    private static let gameSelect =
        "game_id, season, game_type, week, gameday, gametime, home_team_id, away_team_id, home_score, away_score, location, away_moneyline, home_moneyline, spread_line, away_spread_odds, home_spread_odds, total_line, under_odds, over_odds, market_updated_at"
    // The full player row, not just the name: a leader can be off the depth chart (injured,
    // inactive) and so absent from the team snapshot, yet still opens the player profile.
    private static let rosterLeaderPlayersSelect =
        "id, team_id, name, number, position, status, age, college, experience, height, weight, bio, photo_url, injury_designation"
    private static let rosterLeaderStatsSelect =
        "player_id, season, completions, attempts, passing_yards, passing_tds, carries, rushing_yards, rushing_tds, receptions, receiving_yards, receiving_tds"
    private static let historicalRosterSelect =
        "season, team_id, gsis_id, name, number, position, college, height, weight, depth_rank, player_order, headshot_url, roles"
    private static let playerSearchSelect = """
        id, name, number, position, college, photo_url, off_roster_at, \
        teams(id, abbrev, city, name, conference, division, logo_url, logo_dark_url, \
        uniforms(kind, is_current, color_primary, color_secondary, color_accent))
        """

    private static let uniformListingSelect =
        "id, team_id, kind, name, year_start, year_end, is_current, color_primary, color_secondary, color_accent, image_path"

    func teams() async throws -> [Team] {
        do {
            let rows: [TeamListRowDTO] =
                try await client
                .from("teams")
                .select(Self.teamStatsTeamSelect)
                .order("city")
                .execute()
                .value
            let teams = rows.map(TeamSnapshotMapper.mapTeamListRow)
            knownTeams = teams
            return teams
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    private func opponentTeams() async throws -> [Team] {
        if let knownTeams { return knownTeams }
        if let teamsRead { return try await teamsRead.value }
        let read = Task { try await self.teams() }
        teamsRead = read
        defer { teamsRead = nil }
        return try await read.value
    }

    /// The manifest is served with the uniform art, so the shared `URLCache` revalidates it
    /// with the same headers.
    func uniformCombinations() async throws -> [String: [UniformCombination]] {
        guard let url = UniformArt.manifestURL else { return [:] }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [:] }
            return try UniformManifestMapper.combinations(from: data)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        }
    }

    func listUniforms() async throws -> [UniformListing] {
        do {
            async let teamsResult: [TeamListRowDTO] =
                client
                .from("teams")
                .select(Self.teamListSelect)
                .order("city")
                .execute()
                .value
            async let uniformRows: [UniformListingRowDTO] =
                client
                .from("uniforms")
                .select(Self.uniformListingSelect)
                .order("team_id")
                .execute()
                .value
            let (teamRows, uniRows) = try await (teamsResult, uniformRows)
            let teamsById = Dictionary(uniqueKeysWithValues: teamRows.map { ($0.id, $0) })
            // Dangling team refs are skipped (untrusted input degrades), matching web's
            // listUniforms flatMap skip (invariant 6).
            var listings: [UniformListing] = []
            for row in uniRows {
                guard let team = teamsById[row.teamId] else { continue }
                listings.append(
                    try TeamSnapshotMapper.mapUniformListing(
                        row, team: TeamSnapshotMapper.mapTeamListRow(team)))
            }
            return listings
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        if let season, season < TeamSchedule.earliestSeason {
            throw DepthError.validation("season")
        }
        do {
            async let scheduleRows: [ScheduleDTO] =
                client
                .from("schedules")
                .select(Self.scheduleSelect)
                .eq("team_id", value: teamId)
                .order("season", ascending: false)
                .execute()
                .value
            let requestedSeason: Int
            if let season {
                requestedSeason = season
            } else if let latest = try await scheduleRows.first?.season {
                requestedSeason = latest
            } else {
                throw DepthError.notFound
            }

            async let homeGames: [GameDTO] =
                client
                .from("games")
                .select(Self.gameSelect)
                .eq("season", value: requestedSeason)
                .eq("home_team_id", value: teamId)
                .execute()
                .value
            async let awayGames: [GameDTO] =
                client
                .from("games")
                .select(Self.gameSelect)
                .eq("season", value: requestedSeason)
                .eq("away_team_id", value: teamId)
                .execute()
                .value
            async let seeds: [PlayoffSeedRowDTO] =
                client
                .from("team_stats")
                .select("team_id, playoff_seed")
                .eq("team_id", value: teamId)
                .eq("season", value: requestedSeason)
                .execute()
                .value
            guard
                let selectedSchedule = try await scheduleRows.first(where: {
                    $0.season == requestedSeason
                })
            else { throw DepthError.notFound }
            let (home, away, seedRows) = try await (homeGames, awayGames, seeds)
            let allTeams = try await opponentTeams()
            return try ScheduleMapper.map(
                schedule: selectedSchedule,
                games: home + away,
                teamsById: Dictionary(uniqueKeysWithValues: allTeams.map { ($0.id, $0) }),
                playoffSeed: seedRows.first?.playoffSeed
            )
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func postseasonBracket(season: Int) async throws -> PostseasonBracket {
        guard season >= TeamSchedule.earliestSeason else { throw DepthError.validation("season") }
        do {
            async let games: [GameDTO] =
                client
                .from("games")
                .select(Self.gameSelect)
                .eq("season", value: season)
                .in("game_type", values: ["WC", "DIV", "CON", "SB"])
                .execute()
                .value
            async let seeds: [PlayoffSeedRowDTO] =
                client
                .from("team_stats")
                .select("team_id, playoff_seed")
                .eq("season", value: season)
                .execute()
                .value
            let (postseasonGames, seedRows) = try await (games, seeds)
            let allTeams = try await opponentTeams()
            return PostseasonBracketMapper.map(
                season: season,
                games: postseasonGames,
                teamsById: Dictionary(uniqueKeysWithValues: allTeams.map { ($0.id, $0) }),
                seeds: Dictionary(
                    seedRows.compactMap { row in row.playoffSeed.map { (row.teamId, $0) } },
                    uniquingKeysWith: { first, _ in first })
            )
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func playoffPicture(season: Int) async throws -> PlayoffPicture {
        guard season >= TeamSchedule.earliestSeason else { throw DepthError.validation("season") }
        do {
            async let games: [GameDTO] =
                client
                .from("games")
                .select(Self.gameSelect)
                .eq("season", value: season)
                .in("game_type", values: ["WC", "DIV", "CON", "SB"])
                .execute()
                .value
            async let standings: [PlayoffStandingRowDTO] =
                client
                .from("team_stats")
                .select(Self.playoffStandingSelect)
                .eq("season", value: season)
                .execute()
                .value
            let (postseasonGames, rows) = try await (games, standings)
            let allTeams = try await opponentTeams()
            return PostseasonBracketMapper.picture(
                season: season, games: postseasonGames,
                teamsById: Dictionary(uniqueKeysWithValues: allTeams.map { ($0.id, $0) }),
                rows: rows)
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        guard (1999...currentRosterSeason()).contains(season) else {
            throw DepthError.validation("season")
        }
        do {
            async let team: TeamListRowDTO =
                client
                .from("teams")
                .select(Self.teamListSelect)
                .eq("id", value: teamId)
                .single()
                .execute()
                .value
            async let formations = historicalFormations(teamId: teamId, season: season)
            let rows: [HistoricalRosterRowDTO] =
                try await client
                .from("roster_history")
                .select(Self.historicalRosterSelect)
                .eq("team_id", value: teamId)
                .eq("season", value: season)
                .order("position")
                .order("player_order")
                .execute()
                .value
            guard !rows.isEmpty else { throw DepthError.notFound }
            let snapshot = try HistoricalRosterMapper.map(
                team: TeamSnapshotMapper.mapTeamListRow(try await team), rows: rows,
                includeRoles: await rosterRolesEnabled(), formations: await formations)
            try Task.checkCancellation()
            return snapshot
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    /// One read across every season, in place of a whole roster per season.
    func playerRosterSeasons(playerId: String, name: String) async throws -> [PlayerRosterSeason] {
        let gsisId = parseHistoricalPlayerReference(playerId)?.gsisId
        let id = gsisId ?? playerId
        // The filter is assembled as text, so an id goes in only when it cannot end it early.
        let isPlainId =
            !id.isEmpty
            && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        var filters = isPlainId ? ["\(gsisId == nil ? "espn_id" : "gsis_id").eq.\(id)"] : []
        if let pattern = PlayerNameKey.pattern(name) { filters.append("name.ilike.\(pattern)") }
        guard !filters.isEmpty else { return [] }
        do {
            let rows: [PlayerRosterSeasonRowDTO] =
                try await client
                .from("roster_history")
                .select("season, team_id, gsis_id, espn_id, name, number, headshot_url")
                .or(filters.joined(separator: ","))
                .execute()
                .value
            return PlayerRosterSeasonRowDTO.seasons(
                rows, espnId: gsisId == nil ? playerId : nil, gsisId: gsisId, name: name)
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    // This optional charting is independent of the historical roster's availability.
    private func historicalFormations(teamId: String, season: Int) async -> [TeamFormation] {
        guard season >= 2016, await historicalFormationsEnabled() else { return [] }
        let rows: [TeamFormationDTO]? =
            try? await client
            .from("team_formations")
            .select("season, rank, unit, alignment, personnel, pct, ngs_formation")
            .eq("team_id", value: teamId)
            .eq("season", value: season)
            .execute().value
        return TeamSnapshotMapper.mapFormations(rows ?? [])
    }

    /// Stats/Compare data contract: team identity, season records, and the bounded
    /// nflverse matchup projection are fetched concurrently through the repository seam.
    /// An unknown team id surfaces as `.notFound` (the `.single()` PGRST116 path); an
    /// empty `team_stats` result is a valid page (web's "no stats available yet" / 0-0
    /// states), not an error.
    func teamStats(teamId: String) async throws -> TeamStatsPage {
        do {
            async let teamResult: TeamListRowDTO =
                client
                .from("teams")
                .select(Self.teamStatsTeamSelect)
                .eq("id", value: teamId)
                .single()
                .execute()
                .value
            async let statsResult: [TeamStatsRowDTO] =
                client
                .from("team_stats")
                .select(Self.teamStatsSelect)
                .eq("team_id", value: teamId)
                .order("season", ascending: false)
                .execute()
                .value
            async let matchupResult: [TeamMatchupMetricsDTO] =
                client
                .from("team_season_stats")
                .select(Self.teamMatchupMetricsSelect)
                .eq("season_type", value: "REG")
                .eq("team_id", value: teamId)
                .order("season", ascending: false)
                .execute()
                .value
            async let coachResult: [TeamCoachSeasonDTO] =
                client
                .from("team_coach_seasons")
                .select(Self.teamCoachSeasonsSelect)
                .eq("team_id", value: teamId)
                .order("season", ascending: false)
                .execute()
                .value
            async let lineResult: [TeamLineStatsRowDTO] =
                client
                .from("team_line_stats")
                .select(Self.teamLineStatsSelect)
                .eq("team_id", value: teamId)
                .order("season", ascending: false)
                .execute()
                .value
            async let rankResult = leagueRankRows()
            let (team, rows, matchupRows, coachRows, lineRows, ranks) = try await (
                teamResult, statsResult, matchupResult, coachResult, lineResult, rankResult
            )
            return TeamStatsMapper.map(
                team: TeamSnapshotMapper.mapTeamListRow(team),
                rows: rows,
                matchupRows: matchupRows,
                coachRows: coachRows,
                lineRows: lineRows,
                incomingCoach: team.coachName.flatMap { name in
                    team.coachExperience == 0 ? TeamIncomingCoach(name: name) : nil
                },
                recordRankRows: ranks.record,
                metricRankRows: ranks.metrics,
                lineRankRows: ranks.line,
                teamId: teamId
            )
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    private struct LeagueRankRows: Sendable {
        let record: [TeamStatsRankDTO]
        let metrics: [TeamSeasonStatsRankDTO]
        let line: [TeamLineStatsRankDTO]
    }

    private func leagueRankRows() async throws -> LeagueRankRows {
        if let read = leagueRankRead,
            Date().timeIntervalSince(read.startedAt) < Self.leagueRankLifetime
        {
            return try await read.rows.value
        }
        let rows = Task {
            async let record: [TeamStatsRankDTO] =
                self.fetchAllRankRows(from: "team_stats", select: Self.teamStatsRankSelect)
            async let metrics: [TeamSeasonStatsRankDTO] =
                self.fetchAllRankRows(
                    from: "team_season_stats", select: Self.teamSeasonStatsRankSelect)
            async let line: [TeamLineStatsRankDTO] =
                self.fetchAllRankRows(
                    from: "team_line_stats", select: Self.teamLineStatsRankSelect)
            return try await LeagueRankRows(record: record, metrics: metrics, line: line)
        }
        leagueRankRead = (Date(), rows)
        do {
            return try await rows.value
        } catch {
            leagueRankRead = nil
            throw error
        }
    }

    /// Pages a league-wide rank read, mirroring web's `fetchAllRankRows`. These queries
    /// are unscoped by team (32 teams × every ingested season back to 2002), so they
    /// already sit near PostgREST's default 1000-row cap and will cross it — an
    /// unbounded select would silently return a subset and produce confidently wrong
    /// ranks with no error. Ordered by (team_id, season) so page boundaries are stable:
    /// PostgREST guarantees no row order without an explicit sort, so paging an
    /// unordered query can repeat or skip rows.
    private func fetchAllRankRows<T: Decodable>(from table: String, select: String) async throws
        -> [T]
    {
        var rows: [T] = []
        var offset = 0
        while true {
            var query = client.from(table).select(select)
            if table == "team_season_stats" {
                query = query.eq("season_type", value: "REG")
            }
            let page: [T] =
                try await query
                .order("team_id")
                .order("season")
                .range(from: offset, to: offset + Self.rankQueryPageSize - 1)
                .execute()
                .value
            rows.append(contentsOf: page)
            if page.count < Self.rankQueryPageSize { break }
            offset += Self.rankQueryPageSize
        }
        return rows
    }

    /// Mirrors web's bounded player_recent_snaps read: only the current source season
    /// and its predecessor cross the wire, then the pure mapper selects one complete
    /// winning ingest window and excludes stale rows.
    func recentParticipation(teamId: String) async throws -> RecentParticipation? {
        let state = TeamStatsMapper.nflSeasonState()
        let currentSeason = state.isOffseason ? state.upcomingSeason : state.upcomingSeason - 1
        do {
            let rows: [RecentParticipationDTO] =
                try await client
                .from("player_recent_snaps")
                .select(Self.recentParticipationSelect)
                .eq("team_id", value: teamId)
                .in("season", values: [currentSeason, currentSeason - 1])
                .execute()
                .value
            return try RecentParticipationMapper.map(rows)
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    /// The season whose injury reports are current. It turns over a month after the roster
    /// season, so the Super Bowl teams keep their reports through February.
    static func injuryReportSeason(at date: Date = Date()) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let monthEarlier = calendar.date(byAdding: .month, value: -1, to: date) ?? date
        return currentRosterSeason(at: monthEarlier, calendar: calendar)
    }

    /// Current season only. The table holds each team's latest week, and the team's games
    /// come along so the mapper can tell a current report from one the schedule has passed.
    func injuryReport(teamId: String) async throws -> InjuryReport {
        let currentSeason = Self.injuryReportSeason()
        do {
            async let rows: [InjuryReportDTO] =
                client
                .from("player_injury_reports")
                .select(
                    "week, player_id, report_status, practice_status, primary_injury, secondary_injury, source_updated_at"
                )
                .eq("team_id", value: teamId)
                .eq("season", value: currentSeason)
                .execute()
                .value
            async let games: [InjuryScheduleGameDTO] =
                client
                .from("games")
                .select("week, game_type, gameday, home_score")
                .eq("season", value: currentSeason)
                .or("home_team_id.eq.\(teamId),away_team_id.eq.\(teamId)")
                .execute()
                .value
            return try await InjuryReportMapper.map(
                teamId: teamId, season: currentSeason, rows: rows, games: games, now: Date())
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] {
        try await mappingStatFileErrors {
            guard let resolvedId = try await resolveStatFilesPlayerId(playerId, teamId: teamId)
            else { return [] }
            async let file = statFiles.playerSeasons(espnId: resolvedId)
            async let abbrevs = teamAbbrevLookup()
            guard let file = try await file else { return [] }
            return StatFilesMapper.map(file, teamAbbrevs: try await abbrevs)
        }
    }

    func playerHighlights(playerId: String, teamId: String?) async throws -> PlayerHighlights? {
        try await mappingStatFileErrors {
            guard let resolvedId = try await resolveStatFilesPlayerId(playerId, teamId: teamId),
                let file = try await statFiles.playerHighlights(espnId: resolvedId)
            else { return nil }
            return RecordStatFilesMapper.map(file)
        }
    }

    func leagueRecords(stat: RecordStat) async throws -> LeagueRecords? {
        guard let file = try await statFiles.leagueRecords(stat: stat) else { return nil }
        return RecordStatFilesMapper.map(file)
    }

    /// The ESPN id naming the player's stat files, or nil when a historical id cannot be
    /// resolved. A historical roster entry resolves through `roster_history`.
    private func resolveStatFilesPlayerId(_ playerId: String, teamId: String?) async throws
        -> String?
    {
        switch playerStatsLookup(for: playerId, teamId: teamId) {
        case .current(let playerId):
            return playerId
        case .historical(let reference, let teamId):
            struct HistoricalStatsPlayerDTO: Decodable {
                let espnId: String?

                enum CodingKeys: String, CodingKey { case espnId = "espn_id" }
            }
            let row: HistoricalStatsPlayerDTO? =
                try await client
                .from("roster_history")
                .select("espn_id")
                .eq("gsis_id", value: reference.gsisId)
                .eq("season", value: reference.season)
                .eq("team_id", value: teamId)
                .maybeSingle()
                .execute()
                .value
            guard let espnId = row?.espnId, !espnId.isEmpty else { return nil }
            return espnId
        case .invalidHistorical:
            return nil
        }
    }

    private func mappingStatFileErrors<Value>(_ body: () async throws -> Value) async throws
        -> Value
    {
        do {
            return try await body()
        } catch let error as DepthError {
            throw error
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func teamStatHistory(teamId: String) async throws -> TeamStatHistory? {
        guard let file = try await statFiles.teamSeasons(teamId: teamId) else { return nil }
        return TeamStatFilesMapper.map(file)
    }

    private func teamAbbrevLookup() async throws -> [String: String] {
        if let teamAbbrevs { return teamAbbrevs }
        struct TeamAbbrevDTO: Decodable {
            let id: String
            let abbrev: String
        }
        let rows: [TeamAbbrevDTO] =
            try await client
            .from("teams")
            .select("id, abbrev")
            .execute()
            .value
        let lookup = Dictionary(
            rows.map { ($0.id, $0.abbrev) }, uniquingKeysWith: { first, _ in first })
        teamAbbrevs = lookup
        return lookup
    }

    /// All 32 teams for one season, in one round trip.
    func leagueSeasonStats(season: Int) async throws -> LeagueSeasonStats? {
        do {
            async let records: [TeamStatsRankDTO] =
                client.from("team_stats").select(Self.teamStatsRankSelect)
                .eq("season", value: season).execute().value
            async let metrics: [TeamSeasonStatsRankDTO] =
                client.from("team_season_stats").select(Self.leagueSeasonStatsSelect)
                .eq("season_type", value: "REG").eq("season", value: season).execute().value
            async let lines: [TeamLineStatsRankDTO] =
                client.from("team_line_stats").select(Self.teamLineStatsRankSelect)
                .eq("season", value: season).execute().value
            async let abbrevs = teamAbbrevLookup()
            return try await TeamStatsMapper.mapLeagueSeason(
                season: season, recordRows: records, metricRows: metrics, lineRows: lines,
                abbrevs: abbrevs)
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    /// Team passing/rushing/receiving leaders for one season (Stats page's ROSTER
    /// LEADERS card), mirrors web's getRosterLeaders: the team's current players (for id
    /// -> name) and their REG player_stats rows for that season, merged in memory — no
    /// user input touches PostgREST filter syntax (invariant 8). Degrades to nil for an
    /// unknown team, a season with no ingested stats, or any query error (skip, don't
    /// throw — the page renders without the card, same posture as teamStats' try/catch).
    func rosterLeaders(teamId: String, season: Int) async throws -> RosterLeaders? {
        do {
            let players: [PlayerDTO] =
                try await client
                .from("players")
                .select(Self.rosterLeaderPlayersSelect)
                .eq("team_id", value: teamId)
                .execute()
                .value
            guard !players.isEmpty else { return nil }

            let stats: [RosterLeaderStatsDTO] =
                try await client
                .from("player_stats")
                .select(Self.rosterLeaderStatsSelect)
                .in("player_id", values: players.map(\.id))
                .eq("season_type", value: "REG")
                .eq("season", value: season)
                .execute()
                .value

            return selectRosterLeaders(RosterLeadersMapper.map(players: players, stats: stats))
        } catch {
            return nil
        }
    }

    /// Web parity (searchAllPlayers): fan the normalized query across match kinds — name
    /// substring, college substring, exact position, exact number, and colloquial
    /// position groups ("OL", "secondary") — as separate queries, then merge by id and
    /// rank name-prefix-first. Each match kind runs as its own ILIKE filter rather than
    /// building one OR'd string, so user input never gets interpolated into PostgREST
    /// filter syntax.
    func searchPlayers(query: String) async throws -> [PlayerHit] {
        guard let normalized = PlayerSearch.normalizePlayerSearchQuery(query) else { return [] }
        let escaped = PlayerSearch.escapeLike(normalized)
        let limit = 8

        var searches: [Task<[PlayerSearchRowDTO], Error>] = [
            Task<[PlayerSearchRowDTO], Error> {
                try await self.playersByName(escaped, limit: limit)
            },
            Task<[PlayerSearchRowDTO], Error> {
                try await self.playersByCollege(escaped, limit: limit)
            },
            Task<[PlayerSearchRowDTO], Error> {
                try await self.playersByPosition(escaped, limit: limit)
            },
        ]
        if let number = Int(normalized) {
            searches.append(
                Task<[PlayerSearchRowDTO], Error> {
                    try await self.playersByNumber(number, limit: limit)
                })
        }
        if let group = PlayerSearch.positionGroupPositions(normalized) {
            searches.append(
                Task<[PlayerSearchRowDTO], Error> {
                    try await self.playersByPositions(group, limit: limit)
                })
        }

        do {
            // The Tasks are created up front so the queries already run in parallel;
            // collecting sequentially just waits on each in turn.
            var all: [[PlayerSearchRowDTO]] = []
            for search in searches {
                all.append(try await search.value)
            }
            var byID: [String: PlayerSearchRowDTO] = [:]
            for rows in all {
                for row in rows where byID[row.id] == nil {
                    byID[row.id] = row
                }
            }
            let hits = byID.values.compactMap(TeamSnapshotMapper.mapPlayerHit)
            return Array(PlayerSearch.rankByNameMatch(hits, query: normalized).prefix(limit))
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func playerRecord(id: String) async throws -> PlayerRecord? {
        do {
            let rows: [PlayerDTO] =
                try await client
                .from("players")
                .select("\(Self.rosterLeaderPlayersSelect), off_roster_at")
                .eq("id", value: id)
                .limit(1)
                .execute()
                .value
            return rows.first.flatMap(TeamSnapshotMapper.mapPlayerRecord)
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    private func playersByName(_ pattern: String, limit: Int) async throws -> [PlayerSearchRowDTO] {
        try await client
            .from("players")
            .select(Self.playerSearchSelect)
            .ilike("name", pattern: "%\(pattern)%")
            .limit(limit)
            .execute()
            .value
    }

    private func playersByCollege(_ pattern: String, limit: Int) async throws
        -> [PlayerSearchRowDTO]
    {
        try await client
            .from("players")
            .select(Self.playerSearchSelect)
            .ilike("college", pattern: "%\(pattern)%")
            .limit(limit)
            .execute()
            .value
    }

    private func playersByPosition(_ pattern: String, limit: Int) async throws
        -> [PlayerSearchRowDTO]
    {
        try await client
            .from("players")
            .select(Self.playerSearchSelect)
            .ilike("position", pattern: pattern)
            .limit(limit)
            .execute()
            .value
    }

    private func playersByNumber(_ number: Int, limit: Int) async throws -> [PlayerSearchRowDTO] {
        try await client
            .from("players")
            .select(Self.playerSearchSelect)
            .eq("number", value: number)
            .limit(limit)
            .execute()
            .value
    }

    private func playersByPositions(_ positions: [Position], limit: Int) async throws
        -> [PlayerSearchRowDTO]
    {
        try await client
            .from("players")
            .select(Self.playerSearchSelect)
            .in("position", values: positions.map(\.rawValue))
            .limit(limit)
            .execute()
            .value
    }

    func draftPick(playerId: String) async throws -> DraftPick? {
        do {
            let rows: [DraftPick] =
                try await client
                .from("draft_picks")
                .select("season, round, pick, team_abbrev")
                .eq("player_id", value: playerId)
                .limit(1)
                .execute()
                .value
            return rows.first
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        }
    }

    func latestBigMoment(teamId: String) async throws -> TeamEvent? {
        do {
            let rows: [TeamEventDTO] =
                try await client
                .from("team_events")
                .select("id, event_type, tier, team_id, headline, detail, source, occurred_at")
                .eq("team_id", value: teamId)
                .eq("tier", value: "big_moments")
                .order("occurred_at", ascending: false)
                .limit(1)
                .execute()
                .value
            return rows.first?.toDomain()
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    private static let teamEventColumns =
        "id, event_type, tier, team_id, player_id, headline, detail, payload, source, occurred_at, created_at"

    func teamEvents(teamId: String) async throws -> [TeamEvent] {
        try await Self.teamEvents(
            client.from("team_events")
                .select(Self.teamEventColumns)
                .eq("team_id", value: teamId)
                .order("occurred_at", ascending: false)
                .limit(50))
    }

    func feedEvents(
        teamIds: [String]?, kinds: FeedEventKinds, offset: Int, limit: Int
    ) async throws -> [TeamEvent] {
        let now = Date.now
        let long = FeedRetention.start(days: FeedRetention.longDays, now: now).ISO8601Format()
        let short = FeedRetention.start(days: FeedRetention.shortDays, now: now).ISO8601Format()
        let lasting = FeedRetention.lastingTypes.joined(separator: ",")
        var query = client.from("team_events")
            .select(Self.teamEventColumns)
            .gte("created_at", value: long)
            .or("created_at.gte.\(short),event_type.in.(\(lasting))")
        if let teamIds { query = query.in("team_id", values: teamIds) }
        switch kinds {
        case .all: break
        case .only(let types): query = query.in("event_type", values: types)
        case .except(let types): query = query.notIn("event_type", values: types)
        }
        return try await Self.teamEvents(
            query
                .order("created_at", ascending: false)
                .order("id", ascending: false)
                .range(from: offset, to: offset + limit - 1))
    }

    private static func teamEvents(_ query: PostgrestTransformBuilder) async throws
        -> [TeamEvent]
    {
        do {
            let rows: [TeamEventDTO] = try await query.execute().value
            return rows.map { $0.toDomain() }
        } catch let error as PostgrestError {
            throw mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    func appConfig() async throws -> AppConfig {
        do {
            let dto: AppConfigDTO =
                try await client
                .from("app_config")
                .select("minimum_supported_build, maintenance_message")
                .single()
                .execute()
                .value
            return TeamSnapshotMapper.mapAppConfig(dto)
        } catch let error as PostgrestError {
            throw Self.mapPostgrestError(error)
        } catch let error as DecodingError {
            throw DepthError.decoding("\(error)")
        } catch let error as URLError {
            throw error.isNetworkUnavailable ? DepthError.offline : DepthError.server("\(error)")
        } catch {
            throw DepthError.server("\(error)")
        }
    }

    /// PostgREST error codes seen with `.single()` and RLS-restricted tables — see
    /// https://postgrest.org/en/stable/references/errors.html. Anything unrecognized
    /// maps to `.server` rather than being silently swallowed.
    private static func mapPostgrestError(_ error: PostgrestError) -> DepthError {
        switch error.code {
        case "PGRST116":  // single() matched zero (or more than one) row
            return .notFound
        case "42501":  // insufficient_privilege — RLS denied
            return .permissionDenied
        default:
            return .server(error.message)
        }
    }
}
