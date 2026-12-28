import Foundation
import Observation

// Feature-local state for the round-4 Stats page (spec: mirrors web's TeamStatsView —
// record, splits, PF/PA/diff, season chips, roster leaders). All seasons' records arrive in
// the one `teamStats` payload. Roster leaders, the pace line's prior schedule, and the
// slim stat file (derived block and precomputed ranks) are separate per-season reads, so
// they are read for the selected season and the one before it, when selected, and kept by
// season. A team has decades of seasons; reading them all up front costs hundreds of
// requests.
/// A player a season detail row opens, with the team and roster standing to show.
struct TeamSeasonPlayerLink: Hashable, Identifiable {
    let player: Player
    let team: Team
    let standing: PlayerRosterStanding
    var id: String { player.id }

    func hash(into hasher: inout Hasher) {
        hasher.combine(player)
        hasher.combine(team.id)
        hasher.combine(standing)
    }
}

@Observable
@MainActor
final class TeamStatsViewModel {
    enum LoadState: Equatable {
        case loading
        case loaded
        case failed(DepthError)
    }

    let teamId: String
    private(set) var loadState: LoadState = .loading
    private(set) var page: TeamStatsPage?
    /// Selected season year. The synthetic upcoming chip is the same value as
    /// `upcomingSeason`; when ingest already landed a real row for that year, selecting
    /// it means that row (web's `upcomingSeasonHasRealRow` collapses the two cases).
    private(set) var selectedSeason: Int?
    /// ROSTER LEADERS, keyed by season: the selected season and the one before it, which
    /// the passing comparison needs. A season already read is never read again.
    private(set) var leadersBySeason: [Int: RosterLeaders] = [:]
    /// Last season's schedule per season row, keyed by the season it is compared against,
    /// for the hero's "through N games" pace line. Read when the season is selected.
    private(set) var priorSchedulesBySeason: [Int: TeamSchedule] = [:]
    /// Slim team-season stat files keyed by season: the derived defense-allowed window,
    /// scoring, signals and factors, plus the precomputed league ranks. Read for the
    /// selected season and the one before it when selected, and kept by season. A season
    /// already read is never read again, and a failed read leaves what is shown in place.
    private(set) var seasonStatsBySeason: [Int: TeamSeasonStatsFile] = [:]
    /// Every team's stats per season, read on demand by the uniform look's Stats pages.
    private(set) var leagueStatsBySeason: [Int: LeagueSeasonStats] = [:]
    /// The upcoming season's schedule, for the opener line before any game is played.
    private(set) var upcomingSchedule: TeamSchedule?
    /// True when a reload failed but an earlier page is still on screen. The page keeps
    /// rendering the cached stats under a retry row instead of an error screen.
    private(set) var refreshFailed = false

    private let repository: DepthRepository
    private let slowLoadDeadline: Duration
    private var latestRequestID = 0
    /// Seasons read or being read, so overlapping loads don't repeat a request.
    @ObservationIgnored private var requestedLeaderSeasons: Set<Int> = []
    @ObservationIgnored private var requestedPaceSeasons: Set<Int> = []
    @ObservationIgnored private var requestedStatSeasons: Set<Int> = []
    @ObservationIgnored private let revalidation = RevalidationSwap<TeamStatsPage>()

    init(
        teamId: String, repository: DepthRepository,
        slowLoadDeadline: Duration = SlowLoadWatchdog.defaultDeadline
    ) {
        self.slowLoadDeadline = slowLoadDeadline
        self.teamId = teamId
        self.repository = repository
    }

    var seasons: [TeamSeasonStats] { page?.seasons ?? [] }

    var upcomingSeason: Int? { page?.upcomingSeason }

    /// A real `team_stats` row can land for the upcoming season ahead of kickoff — that
    /// row IS the upcoming season (no synthetic chip; it carries the UPCOMING badge).
    var upcomingSeasonHasRealRow: Bool {
        guard let upcoming = upcomingSeason else { return false }
        return seasons.contains { $0.season == upcoming }
    }

    /// Synthetic chip shown for all teams during the off-season, unless a real row for
    /// that year exists (web's `hasUpcomingChip = !!upcomingSeason && !upcomingSeasonHasRealRow`).
    var hasUpcomingChip: Bool {
        upcomingSeason != nil && !upcomingSeasonHasRealRow
    }

    var selectedSeasonStats: TeamSeasonStats? {
        guard let selectedSeason else { return nil }
        return seasons.first { $0.season == selectedSeason }
    }

    /// The derived history block read for one season, when its slim file has loaded.
    func seasonHistory(_ season: Int) -> TeamSeasonHistory? {
        seasonStatsBySeason[season]?.history
    }

    /// The precomputed league ranks read for one season, when its slim file has loaded.
    func ranks(for season: Int) -> TeamStatsRanks? {
        seasonStatsBySeason[season]?.ranks
    }

    private var historyBySeason: [Int: TeamSeasonHistory] {
        seasonStatsBySeason.compactMapValues(\.history)
    }

    private var ranksBySeason: [Int: TeamStatsRanks] {
        seasonStatsBySeason.compactMapValues(\.ranks)
    }

    /// The overview's one story: this season's, or last season's while this one has
    /// fewer than two games to rank.
    var selectedStory: TeamStatsOverviewStory? {
        guard let page, let selectedSeason else { return nil }
        return TeamSeasonStoryBuilder.overviewStory(
            page: page, selectedSeason: selectedSeason, historyBySeason: historyBySeason,
            ranksBySeason: ranksBySeason)
    }

    /// The selected season told from its stat file's signals. Nil below the two-game sample
    /// or when no signal can be worded, which leaves `selectedStory` as the story.
    var selectedStoryline: TeamStoryline? {
        guard let page, let stats = selectedSeasonStats,
            TeamSeasonStoryBuilder.games(stats) >= TeamSeasonStoryBuilder.minimumGamesForRanks,
            let history = seasonHistory(stats.season)
        else { return nil }
        let ranks = ranks(for: stats.season)
        return TeamStorylineBuilder.storyline(
            season: stats.season,
            signals: history.signals,
            scoring: history.scoring,
            isFinal: isFinal(stats, in: page),
            recordRank: ranks?.winPercent.map {
                TeamStorylineRecordRank(
                    rank: $0, tied: ranks?.tiedMetrics.contains("winPercent") ?? false,
                    games: TeamSeasonStoryBuilder.games(stats))
            })
    }

    /// Signals cover the regular season only, so it reads as complete as soon as that is
    /// played out, before the season itself rolls over.
    private func isFinal(_ stats: TeamSeasonStats, in page: TeamStatsPage) -> Bool {
        stats.season < page.currentSeason
            || TeamSeasonStoryBuilder.games(stats) >= TeamSeasonStoryBuilder.regularSeasonGames
    }

    /// The selected season described from its unit ranks. Nil below the identity's game
    /// minimum or with no notable offense or defense.
    var selectedIdentity: TeamIdentity? {
        guard let selectedSeason, let history = seasonHistory(selectedSeason) else {
            return nil
        }
        return TeamIdentityBuilder.identity(
            season: selectedSeason, scoring: history.scoring,
            prior: seasonHistory(selectedSeason - 1)?.scoring)
    }

    /// The selected identity season set against the one before it.
    func seasonDetail(for season: Int) -> TeamSeasonDetail? {
        guard let page, let history = seasonHistory(season) else { return nil }
        let prior = seasonHistory(season - 1)
        let seasonRanks = ranks(for: season)
        let team = page.team
        // Two cities have two teams each, where the city alone would not say which.
        let teamName =
            ["New York", "Los Angeles"].contains(team.city)
            ? "the \(team.name)" : team.city
        return TeamSeasonDetailBuilder.detail(
            season: season, teamName: teamName, scoring: history.scoring, prior: prior?.scoring,
            recordRank: seasonRanks?.winPercent,
            recordRankTied: seasonRanks?.tiedMetrics.contains("winPercent") ?? false,
            priorRecordRank: ranks(for: season - 1)?.winPercent,
            factors: history.factors,
            coach: seasons.first { $0.season == season }?.coach,
            priorCoach: seasons.first { $0.season == season - 1 }?.coach)
    }

    /// The profiles factor rows can open, keyed by ESPN id. A player who can't be read
    /// leaves that row unlinked.
    func detailPlayers(ids: Set<String>) async -> [String: TeamSeasonPlayerLink] {
        guard !ids.isEmpty, let team = page?.team else { return [:] }
        let current = try? await repository.teamSnapshot(teamId: teamId)
        var links: [String: TeamSeasonPlayerLink] = [:]
        for id in ids {
            if let player = current?.players.first(where: { $0.id == id }) {
                links[id] = TeamSeasonPlayerLink(player: player, team: team, standing: .charted)
            } else if let record = try? await repository.playerRecord(id: id) {
                if record.teamId == teamId || record.isOffRoster {
                    links[id] = TeamSeasonPlayerLink(
                        player: record.player, team: team, standing: record.standing)
                } else if let other = try? await repository.teams()
                    .first(where: { $0.id == record.teamId })
                {
                    links[id] = TeamSeasonPlayerLink(
                        player: record.player, team: other, standing: .charted)
                }
            }
        }
        return links
    }

    /// Up to two storyline lines that add something the identity does not already state.
    func identityThreads(_ identity: TeamIdentity, _ storyline: TeamStoryline?) -> [String] {
        guard let storyline else { return [] }
        return ([storyline.lead] + storyline.threads)
            .filter { !$0.subjects.isSubset(of: identity.subjects) }
            .prefix(2)
            .map(\.line)
    }

    /// The identity block's footnote: its threads, then the games and teams the ranks cover.
    func identityFootnote(_ identity: TeamIdentity) -> String {
        let storyline = selectedStoryline
        var parts = identityThreads(identity, storyline)
        if let storyline {
            parts.append(storyline.scope)
        } else if let page, let stats = selectedSeasonStats,
            let scoring = seasonHistory(stats.season)?.scoring
        {
            parts.append(
                TeamStoryline.scope(
                    season: stats.season, games: scoring.games,
                    rankedTeams: scoring.rankedTeams ?? TeamSeasonStoryBuilder.leagueSize,
                    isFinal: isFinal(stats, in: page)))
        }
        return parts.joined(separator: " · ")
    }

    /// The defense over its last few games, when that window ranks top or bottom five.
    var selectedRecentForm: TeamRecentForm? {
        guard let selectedSeason, let season = seasonHistory(selectedSeason) else {
            return nil
        }
        return TeamRecentFormBuilder.recentForm(season)
    }

    /// The upcoming season's first game, while that season has none played.
    var selectedSeasonOpener: TeamSeasonOpener? {
        guard let selectedSeason, selectedSeason == upcomingSeason,
            selectedSeasonStats.map({ TeamSeasonStoryBuilder.games($0) == 0 }) ?? true,
            upcomingSchedule?.season == selectedSeason
        else { return nil }
        return TeamSeasonOpener.first(in: upcomingSchedule)
    }

    var selectedSeasonPace: TeamSeasonPace? {
        guard let stats = selectedSeasonStats else { return nil }
        return TeamSeasonPace.compare(stats, priorSchedule: priorSchedulesBySeason[stats.season])
    }

    var selectedSeasonLeaders: RosterLeaders? {
        guard let selectedSeason else { return nil }
        return leadersBySeason[selectedSeason]
    }

    func passingLeaderComparison(for season: Int) -> TeamPassingLeaderComparison? {
        TeamPassingLeaderComparison.compare(
            current: leadersBySeason[season], prior: leadersBySeason[season - 1])
    }

    /// Mirrors web's `isViewingCurrentSeason`/`isViewingUpcomingSeason` (lines 277-281):
    /// the next-game card only renders on the current/upcoming tab, never a past season.
    /// With no upcoming season, "current" is the newest real season row.
    var isViewingCurrentOrUpcomingSeason: Bool {
        guard let page, let selectedSeason else { return false }
        if page.upcomingSeason != nil {
            return selectedSeason == page.upcomingSeason
        }
        return selectedSeason == page.seasons.first?.season
    }

    /// True while a completed past season's chip is selected — the only state
    /// that needs a "Back to current" escape (the current/upcoming tab needs none).
    /// Web parity quirk included: during the off-season the newest real season row is a
    /// past selection even when it is the initial tab, because "current" is the upcoming
    /// chip (`isViewingCurrentOrUpcomingSeason`).
    var isViewingPastSeason: Bool {
        guard selectedSeason != nil else { return false }
        return !isViewingCurrentOrUpcomingSeason
    }

    /// The season "Back to current" returns to: the upcoming season when one exists
    /// (real row or synthetic off-season chip), else the newest real season row.
    var currentSeason: Int? {
        page?.upcomingSeason ?? page?.seasons.first?.season
    }

    /// One-tap return to the current season, mirroring the roster's existing
    /// "Back to today" path (`selectImmediately(.current(...))`). Pure local state —
    /// no refetch, same as any other season selection here.
    func backToCurrentSeason() {
        guard let currentSeason else { return }
        selectedSeason = currentSeason
    }

    /// Holds a revalidated page back while the user is mid-interaction (an open sheet, a
    /// picker), applying it when the hold lifts.
    func holdRevalidation(_ held: Bool) {
        revalidation.hold(held)
    }

    /// Resolves once the revalidate started by the last cache-hit load has been applied,
    /// held back, or dropped.
    func settleRevalidation() async {
        await revalidation.settled()
    }

    /// `forceRefresh` is the pull-to-refresh path: the stats page and the upcoming schedule
    /// read through the network instead of the cache window.
    func load(forceRefresh: Bool = false) async {
        if forceRefresh { revalidation.cancel() }
        if page == nil { loadState = .loading }
        latestRequestID += 1
        let requestID = latestRequestID
        // The request keeps running past the deadline, so a late answer still replaces
        // the error.
        let watchdog = SlowLoadWatchdog.start(after: slowLoadDeadline) { [weak self] in
            guard let self, requestID == latestRequestID, loadState == .loading else { return }
            loadState = .failed(.server("slow load"))
        }
        defer { watchdog.cancel() }
        do {
            let page =
                forceRefresh
                ? try await repository.freshTeamStats(teamId: teamId)
                : try await repository.teamStats(teamId: teamId)
            guard requestID == latestRequestID else { return }
            self.page = page
            refreshFailed = false
            if forceRefresh {
                await repository.refreshRelatedInBackground(teamId: teamId, after: .stats)
            } else {
                revalidation.watch(
                    current: { [weak self] in self?.page },
                    apply: { [weak self] fresh in self?.applyRevalidated(fresh) },
                    revalidated: { [repository, teamId] in
                        await repository.revalidatedTeamStats(teamId: teamId)
                    })
            }
            if selectedSeason == nil {
                selectedSeason = Self.openingSeason(in: page)
            }
            loadState = .loaded
        } catch {
            guard requestID == latestRequestID else { return }
            // A failed refresh over a page already on screen keeps that page: cached stats
            // under a retry row beat an error screen.
            if page != nil {
                refreshFailed = true
            } else {
                loadState = .failed(error as? DepthError ?? .server("\(error)"))
            }
        }
        if forceRefresh {
            requestedLeaderSeasons = []
            requestedPaceSeasons = []
            requestedStatSeasons = []
        }
        async let extras: Void = loadSeasonExtras()
        async let opener: Void = loadUpcomingSchedule(forceRefresh: forceRefresh)
        _ = await (extras, opener)
    }

    /// Swaps the revalidated page in and keeps the selected season; a season that is new in
    /// the payload gets its leaders and pace line read like the rest.
    private func applyRevalidated(_ fresh: TeamStatsPage) {
        page = fresh
        Task { await loadSeasonExtras() }
    }

    /// Reads the selected season's league-wide stats once. A failed read leaves the rows that
    /// need it out and is tried again the next time the season is opened.
    func loadLeagueStats() async {
        guard let season = selectedSeason, leagueStatsBySeason[season] == nil else { return }
        if let stats = try? await repository.leagueSeasonStats(season: season) {
            leagueStatsBySeason[season] = stats
        }
    }

    private func loadUpcomingSchedule(forceRefresh: Bool) async {
        guard let upcoming = page?.upcomingSeason else { return }
        let schedule =
            forceRefresh
            ? try? await repository.freshTeamSchedule(teamId: teamId, season: upcoming)
            : try? await repository.teamSchedule(teamId: teamId, season: upcoming)
        if let schedule {
            upcomingSchedule = schedule
        }
    }

    /// Reads what only the selected season's page shows. Safe to call repeatedly.
    func loadSeasonExtras() async {
        guard let season = selectedSeason else { return }
        async let current: Void = loadLeaders(season: season)
        async let prior: Void = loadLeaders(season: season - 1)
        async let pace: Void = loadPriorSchedule(season: season)
        async let currentStats: Void = loadSeasonStats(season: season)
        async let priorStats: Void = loadSeasonStats(season: season - 1)
        _ = await (current, prior, pace, currentStats, priorStats)
    }

    /// Reads one season's slim stat file once. A 404 is a permanent absence (a season
    /// before coverage, or one not yet published) and is not retried; a failed read leaves
    /// what is already shown and is tried again the next time the season is selected.
    private func loadSeasonStats(season: Int) async {
        guard seasons.contains(where: { $0.season == season }),
            requestedStatSeasons.insert(season).inserted
        else { return }
        do {
            if let file = try await repository.teamSeasonStats(teamId: teamId, season: season) {
                seasonStatsBySeason[season] = file
            }
        } catch {
            requestedStatSeasons.remove(season)
        }
    }

    /// Last season's schedule, for the pace line. A missing schedule drops that line only.
    private func loadPriorSchedule(season: Int) async {
        guard let stats = seasons.first(where: { $0.season == season }),
            TeamSeasonStoryBuilder.games(stats) > 0,
            requestedPaceSeasons.insert(season).inserted
        else { return }
        if let schedule = try? await repository.teamSchedule(teamId: teamId, season: season - 1) {
            priorSchedulesBySeason[season] = schedule
        } else {
            requestedPaceSeasons.remove(season)
        }
    }

    /// A failed read leaves what is already shown and is retried the next time.
    private func loadLeaders(season: Int) async {
        guard seasons.contains(where: { $0.season == season }),
            requestedLeaderSeasons.insert(season).inserted
        else { return }
        if let leaders = try? await repository.rosterLeaders(teamId: teamId, season: season) {
            leadersBySeason[season] = leaders
        } else {
            requestedLeaderSeasons.remove(season)
        }
    }

    /// The season the page opens on: the newest row with a game played. Ingest writes an
    /// all-zero row as soon as a season's schedule exists, and that stub sorts first, so
    /// taking `seasons.first` opened an all-zero page before kickoff. Same rule as Compare's
    /// default season (newest season with real data, else the newest row); the empty season
    /// stays one tap away through "Back to current".
    private static func openingSeason(in page: TeamStatsPage) -> Int? {
        let played = page.seasons.first { TeamSeasonStoryBuilder.games($0) > 0 }
        return (played ?? page.seasons.first)?.season ?? page.upcomingSeason
    }

    /// Every season's record is already in the `teamStats` payload; the view follows a
    /// selection with `loadSeasonExtras()`.
    func selectSeason(_ season: Int) {
        selectedSeason = season
    }
}
