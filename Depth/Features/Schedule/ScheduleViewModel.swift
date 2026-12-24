import Foundation
import Observation

// Feature-local state for schedule loading and season selection. It never converts a
// failed read into a blank scorecard: loading, empty, and typed failure stay distinct so
// the view can offer the right recovery action.
@Observable
@MainActor
final class ScheduleViewModel {
    enum LoadState: Equatable {
        case loading
        case loaded
        case empty
        case failed(DepthError)
    }

    let teamId: String
    private(set) var loadState: LoadState = .loading
    private(set) var schedule: TeamSchedule?
    private(set) var selectedSeason: Int?
    private(set) var defaultSeason: Int?
    /// True when a pull-to-refresh failed over content already on screen. The content stays
    /// and the view says the refresh didn't land.
    private(set) var refreshFailed = false
    /// The PRESEASON/REGULAR/PLAYOFFS tab. Held here, not in the view, so it survives the
    /// view being rebuilt by a page switch.
    var phase: SchedulePhase = .regular

    private let repository: DepthRepository
    private let slowLoadDeadline: Duration
    private var latestRequestID = 0
    @ObservationIgnored private let revalidation = RevalidationSwap<TeamSchedule>()

    init(
        teamId: String, repository: DepthRepository,
        slowLoadDeadline: Duration = SlowLoadWatchdog.defaultDeadline
    ) {
        self.slowLoadDeadline = slowLoadDeadline
        self.teamId = teamId
        self.repository = repository
    }

    func bracketViewModel(season: Int) -> PlayoffBracketViewModel {
        PlayoffBracketViewModel(season: season, repository: repository)
    }

    var seasonOptions: [Int] {
        guard let defaultSeason, defaultSeason >= TeamSchedule.earliestSeason else { return [] }
        return Array(stride(from: defaultSeason, through: TeamSchedule.earliestSeason, by: -1))
    }

    var showsSeasonPicker: Bool {
        !seasonOptions.isEmpty
    }

    var isPastSeason: Bool {
        guard let defaultSeason, let selectedSeason else { return false }
        return selectedSeason < defaultSeason
    }

    /// The PLAYOFFS phase's state. A season counts as decided once it is in the past or
    /// its regular season is fully scored (a past season can carry an unscored, cancelled
    /// game — 2022 BUF-CIN — so the date check covers it). A run with a postseason game
    /// already on it always shows, whatever the regular-season rows say.
    var playoffsState: PlayoffsState? {
        guard let schedule else { return nil }
        let isDecided = isPastSeason || schedule.isRegularSeasonComplete
        if let run = schedule.postseason,
            isDecided || run.rounds.contains(where: { $0.game != nil })
        {
            return .run(run)
        }
        return isDecided ? .missed : .notStarted
    }

    /// Holds a revalidated schedule back while the user is mid-interaction (an open sheet, a
    /// picker), applying it when the hold lifts.
    func holdRevalidation(_ held: Bool) {
        revalidation.hold(held)
    }

    /// Resolves once the revalidate started by the last cache-hit load has been applied,
    /// held back, or dropped.
    func settleRevalidation() async {
        await revalidation.settled()
    }

    /// `forceRefresh` is the pull-to-refresh path: it reads through the network instead of
    /// the cache window.
    func load(forceRefresh: Bool = false) async {
        await fetch(season: selectedSeason, forceRefresh: forceRefresh)
    }

    func selectSeason(_ season: Int) async {
        guard let defaultSeason, (TeamSchedule.earliestSeason...defaultSeason).contains(season)
        else {
            loadState = .failed(.validation("season"))
            return
        }
        selectedSeason = season
        await fetch(season: season)
    }

    private func fetch(season: Int?, forceRefresh: Bool = false) async {
        latestRequestID += 1
        let requestID = latestRequestID
        revalidation.cancel()
        // Re-fetching the season already on screen (pull-to-refresh) keeps it visible until
        // the reload resolves, and keeps it if the reload fails; a different season clears
        // to the loading state.
        let keepsContent = loadState == .loaded && schedule?.season == season
        if !keepsContent {
            schedule = nil
            loadState = .loading
            refreshFailed = false
        }
        // The request keeps running past the deadline, so a late answer still replaces
        // the error.
        let watchdog = SlowLoadWatchdog.start(after: slowLoadDeadline) { [weak self] in
            guard let self, requestID == latestRequestID, loadState == .loading else { return }
            loadState = .failed(.server("slow load"))
        }
        defer { watchdog.cancel() }
        do {
            let result: TeamSchedule
            var resolvedDefaultSeason: Int?
            if season == nil {
                let current =
                    forceRefresh
                    ? try await repository.freshTeamSchedule(teamId: teamId, season: nil)
                    : try await repository.teamSchedule(teamId: teamId, season: nil)
                guard requestID == latestRequestID else { return }
                resolvedDefaultSeason = current.season
                result = try await newestScheduleWithGames(
                    startingAt: current, requestID: requestID)
            } else {
                result =
                    forceRefresh
                    ? try await repository.freshTeamSchedule(teamId: teamId, season: season)
                    : try await repository.teamSchedule(teamId: teamId, season: season)
            }
            guard requestID == latestRequestID else { return }
            if let resolvedDefaultSeason { defaultSeason = resolvedDefaultSeason }
            selectedSeason = result.season
            schedule = result
            refreshFailed = false
            loadState = result.games.isEmpty ? .empty : .loaded
            if forceRefresh {
                await repository.refreshRelatedInBackground(teamId: teamId, after: .schedule)
            } else {
                // Only a still-current season may be swapped: a later pick bumps the request
                // id and cancels this watch, so a late result never replaces another season.
                revalidation.watch(
                    current: { [weak self] in self?.schedule },
                    apply: { [weak self] fresh in
                        guard let self, requestID == latestRequestID else { return }
                        schedule = fresh
                        loadState = fresh.games.isEmpty ? .empty : .loaded
                    },
                    revalidated: { [repository, teamId] in
                        await repository.revalidatedTeamSchedule(
                            teamId: teamId, season: season)
                    })
            }
        } catch let error as DepthError {
            guard requestID == latestRequestID else { return }
            if keepsContent {
                refreshFailed = true
                return
            }
            schedule = nil
            loadState = error == .notFound ? .empty : .failed(error)
        } catch {
            guard requestID == latestRequestID else { return }
            if keepsContent {
                refreshFailed = true
                return
            }
            schedule = nil
            loadState = .failed(.server("\(error)"))
        }
    }

    private func newestScheduleWithGames(
        startingAt current: TeamSchedule, requestID: Int
    ) async throws -> TeamSchedule {
        guard current.games.isEmpty, current.season > TeamSchedule.earliestSeason else {
            return current
        }
        for season in stride(
            from: current.season - 1, through: TeamSchedule.earliestSeason, by: -1)
        {
            do {
                let schedule = try await repository.teamSchedule(teamId: teamId, season: season)
                guard requestID == latestRequestID else { return current }
                if !schedule.games.isEmpty { return schedule }
            } catch DepthError.notFound {
                continue
            }
        }
        return current
    }
}
