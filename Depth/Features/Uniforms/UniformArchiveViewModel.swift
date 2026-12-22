import Foundation
import Observation

// Feature-local state for the uniform archive tab. Loads the all-32-kits list through the
// repository seam once, then derives every surface the v2 archive design (Uniform Archive
// v2, 2026-08-27) shows — the team-card grid, the decade timeline, the team page,
// and the summary/empty copy — from one filtered pass. The rules themselves are pure and
// live in UniformArchive (Domain/UniformListing.swift); this type only owns the mutable
// screen state (query, view mode, filters) and the load lifecycle.
//
// LoadState keeps loading/loaded/failed distinct so the view can offer the right recovery
// action — never a flash-then-jump.
@Observable
@MainActor
final class UniformArchiveViewModel {
    enum LoadState: Equatable {
        case loading
        case loaded
        case failed(DepthError)
    }

    /// The segmented control's two bodies. v2 replaced the single-decade era *filter*
    /// with this whole-view switch, so a decade is now something you browse rather than
    /// something you narrow to.
    enum ViewMode: String, Hashable {
        case team
        case era
    }

    private(set) var loadState: LoadState = .loading
    private(set) var listings: [UniformListing] = []
    /// True when a pull-to-refresh failed over content already on screen. The content stays
    /// and the view says the refresh didn't land.
    private(set) var refreshFailed = false
    /// Bumped each time a forced load lands, so art already on screen re-fetches after the
    /// image cache is evicted instead of keeping the old picture until its cell is rebuilt.
    private(set) var artRefreshToken = 0
    /// Each design's extra verified combinations. Empty until the manifest loads, and left
    /// empty if it can't: a uniform page then shows only the design's own figure.
    private(set) var combinations: [String: [UniformCombination]] = [:]

    var query = ""
    var viewMode: ViewMode = .team
    var filters = UniformArchive.Filters()

    private let repository: DepthRepository
    @ObservationIgnored private let revalidation = RevalidationSwap<[UniformListing]>()

    init(repository: DepthRepository) {
        self.repository = repository
    }

    /// Holds a revalidated archive back while the user is mid-interaction (an open sheet, a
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
    /// the cached archive, and a failed read keeps the archive already on screen.
    func load(forceRefresh: Bool = false) async {
        if forceRefresh { revalidation.cancel() }
        // A refresh over loaded content keeps it on screen until the reload resolves.
        let keepsContent = loadState == .loaded
        if !keepsContent { loadState = .loading }
        do {
            listings =
                forceRefresh
                ? try await repository.freshUniforms()
                : try await repository.listUniforms()
            loadState = .loaded
            refreshFailed = false
            if forceRefresh {
                artRefreshToken += 1
                await repository.refreshRelatedInBackground(teamId: nil, after: .uniforms)
            } else {
                revalidation.watch(
                    current: { [weak self] in self?.listings },
                    apply: { [weak self] fresh in self?.listings = fresh },
                    revalidated: { [repository] in await repository.revalidatedUniforms() })
            }
        } catch let error as DepthError {
            if keepsContent {
                refreshFailed = true
            } else {
                loadState = .failed(error)
            }
        } catch {
            if keepsContent {
                refreshFailed = true
            } else {
                loadState = .failed(.server("\(error)"))
            }
        }
    }

    /// Reads the combinations once per screen; a failure leaves them empty.
    func loadCombinations() async {
        guard combinations.isEmpty else { return }
        combinations = (try? await repository.uniformCombinations()) ?? [:]
    }

    // MARK: - Derived content

    /// A kit by id from the whole archive, regardless of search or filters, so a pushed
    /// uniform page outlives a filter change made behind it.
    func kit(id: String) -> UniformListing? {
        listings.first { $0.id == id }
    }

    func combinationOptions(for kit: UniformListing) -> [UniformCombination] {
        UniformArchive.combinationOptions(for: kit, extra: combinations[kit.id] ?? [])
    }

    /// Every kit surviving the filters *and* the query, with a team-level query match
    /// keeping all of that team's kits (searching "Seahawks" returns the team, not just
    /// its kits whose names contain "Seahawks").
    private var visibleKits: [UniformListing] {
        listings.filter { kit in
            guard UniformArchive.matchesFilters(kit, filters) else { return false }
            let teamMatches = UniformArchive.matchesTeam(kit, query: query)
            return UniformArchive.matchesQuery(kit, query: query, teamMatches: teamMatches)
        }
    }

    var groups: [UniformArchive.DivisionGroup] {
        UniformArchive.groupByDivision(visibleKits).map { group in
            var group = group
            group.teams = group.teams.map { team in
                var team = team
                team.kits = UniformArchive.sortKits(team.kits, by: filters.sort)
                return team
            }
            return group
        }
    }

    var decades: [UniformArchive.DecadeGroup] {
        UniformArchive.groupByDecade(visibleKits, sort: filters.sort)
    }

    /// One team's kits for its page, re-derived from `groups` (not captured at tap
    /// time) so a filter or search change made while that page is open is reflected
    /// there rather than leaving a stale snapshot on screen.
    func team(id: String) -> UniformArchive.TeamGroup? {
        groups.lazy.flatMap(\.teams).first { $0.teamId == id }
    }

    /// The colors a team's uniform look is cut from. Read from the whole archive, so a filter
    /// that leaves only a throwback doesn't repaint the team.
    func lookColors(teamId: String) -> JerseyColors? {
        let kits = listings.filter { $0.teamId == teamId }
        return (UniformArchive.newestHomeKit(in: kits) ?? kits.first)?.colors.jersey
    }

    var shownKitCount: Int { visibleKits.count }

    var shownTeamCount: Int { Set(visibleKits.map(\.teamId)).count }

    var isEmpty: Bool { loadState == .loaded && visibleKits.isEmpty }

    /// Live counts for the Filters sheet's kind chips. Deliberately counted against the
    /// *unfiltered* archive: a chip that reported its own filtered count would read "0"
    /// the moment a different kind was selected, making the archive look empty.
    var kindCounts: [UniformKind: Int] {
        Dictionary(grouping: listings, by: \.kind).mapValues(\.count)
    }

    /// "105 kits · 32 teams · tap a team" while untouched, a plain count once narrowed —
    /// the hint only earns its space when there is nothing else to say, and it names
    /// whichever thing the current view mode actually makes tappable.
    var summary: String {
        let kits = "\(shownKitCount) \(shownKitCount == 1 ? "kit" : "kits")"
        let teams = "\(shownTeamCount) \(shownTeamCount == 1 ? "team" : "teams")"
        guard isPristine else { return "\(kits) · \(teams)" }
        return "\(kits) · \(teams) · tap a \(viewMode == .team ? "team" : "kit")"
    }

    /// The Filters sheet's primary button, which states what applying it leaves you with.
    var applyLabel: String {
        let count = shownKitCount
        let noun = count == 1 ? "kit" : "kits"
        return isPristine ? "Show all \(count) \(noun)" : "Show \(count) \(noun)"
    }

    var hasQuery: Bool { !query.isEmpty }

    /// No search text and no non-default filter — the archive as it first loads.
    private var isPristine: Bool { filters.isDefault && !hasQuery }

    // MARK: - Actions

    func resetFilters() {
        filters = UniformArchive.Filters()
    }

    /// The empty state's one button: search *and* filters, since either could be what
    /// emptied the screen and the user shouldn't have to work out which.
    func resetAll() {
        resetFilters()
        query = ""
    }
}
