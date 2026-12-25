import Foundation
import Observation

// Feature-local observable state for the team selector. Owns the
// list-loading lifecycle only; search filtering is a pure computed property so there's
// nothing to keep in sync by hand.
@Observable
@MainActor
final class TeamListViewModel {
    enum LoadState: Equatable {
        case loading
        case loaded
        case failed(DepthError)
    }

    private(set) var loadState: LoadState = .loading
    private(set) var teams: [Team] = []
    /// True when a pull-to-refresh failed over content already on screen. The content stays
    /// and the view says the refresh didn't land.
    private(set) var refreshFailed = false
    private(set) var playerHits: [PlayerHit] = []
    var searchText: String = ""

    private let repository: CachingDepthRepository
    private let events: any AppEventsRecording
    @ObservationIgnored private let revalidation = RevalidationSwap<[Team]>()
    /// Monotonic id so a late search response from an earlier keystroke can never
    /// overwrite the hits for the query the user is actually looking at (same
    /// request-invalidation pattern as PlayerProfileViewModel).
    private var searchRequestID = 0
    private let searchDebounce: Duration

    init(
        repository: CachingDepthRepository,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        searchDebounce: Duration = .milliseconds(250)
    ) {
        self.repository = repository
        self.events = events
        self.searchDebounce = searchDebounce
    }

    var filteredTeams: [Team] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return teams }
        return teams.filter {
            $0.name.lowercased().contains(query)
                || $0.city.lowercased().contains(query)
                || $0.abbrev.lowercased().contains(query)
                || "\($0.city) \($0.name)".lowercased().contains(query)
        }
    }

    /// Holds a revalidated list back while the user is mid-interaction (an open sheet, a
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
    /// the cached list.
    func load(forceRefresh: Bool = false) async {
        if forceRefresh { revalidation.cancel() }
        // A refresh over loaded content keeps it on screen until the reload resolves, and
        // keeps it if the reload fails.
        let keepsContent = loadState == .loaded
        if !keepsContent { loadState = .loading }
        do {
            teams =
                forceRefresh
                ? try await repository.freshTeams()
                : try await repository.teams()
            loadState = .loaded
            refreshFailed = false
            if forceRefresh {
                await repository.refreshRelatedInBackground(teamId: nil, after: .teams)
            } else {
                revalidation.watch(
                    current: { [weak self] in self?.teams },
                    apply: { [weak self] fresh in self?.teams = fresh },
                    revalidated: { [repository] in await repository.revalidatedTeams() })
            }
        } catch let error as DepthError {
            if keepsContent {
                refreshFailed = true
            } else {
                loadState = .failed(error)
            }
            events.record(.error(category: error.telemetryCategory))
        } catch {
            if keepsContent {
                refreshFailed = true
            } else {
                loadState = .failed(.server("\(error)"))
            }
            events.record(.error(category: "server"))
        }
    }

    /// Cross-team player search (web NavSwitcher parity): fires per keystroke and clears
    /// on an empty query. A failed search surfaces as no player hits (the team results
    /// above are unaffected) rather than blocking the switcher.
    func searchPlayers() async {
        searchRequestID += 1
        let requestID = searchRequestID
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            playerHits = []
            return
        }
        // The caller cancels this task on the next keystroke, so only a pause sends the query.
        try? await Task.sleep(for: searchDebounce)
        guard !Task.isCancelled, requestID == searchRequestID else { return }
        do {
            let hits = try await repository.searchPlayers(query: query)
            guard requestID == searchRequestID else { return }
            playerHits = hits
        } catch let error as DepthError {
            guard requestID == searchRequestID else { return }
            playerHits = []
            events.record(.error(category: error.telemetryCategory))
        } catch {
            guard requestID == searchRequestID else { return }
            playerHits = []
            events.record(.error(category: "server"))
        }
    }
}
