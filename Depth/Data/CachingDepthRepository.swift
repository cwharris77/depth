import Foundation

// Wraps a `DepthRepository` with cache-first behavior without touching
// `SupabaseDepthRepository`/`DepthRepository` themselves — this is
// purely a decorator over the existing seam. Concrete type (not the bare protocol) is
// what `DepthEnvironment` hands to Features/, so views get cache-first reads through the
// same repository call they'd make anyway, plus the extra cache-age accessors Features
// needs for stale labels — all without ever touching SwiftData or Supabase directly.
//
// Cache policy by operation:
//   teams()          cache-first + background refresh (team list is stable, 32 rows)
//   teamSnapshot()   cache-first + background refresh (depth chart is the launch surface)
//   teamStats()      TTL-bounded, same as teamSchedule() (originally serve-any-age like
//                    the snapshot — a stale W-L record must not be served indefinitely;
//                    stats carries the same "scores finalize
//                    on a different cadence than rosters" problem schedule already
//                    accounted for, so it earns the same statsTTL treatment)
//   teamSchedule()   TTL-bounded: cache-first within scheduleTTL, network-first beyond —
//                    scores finalize on a different cadence than rosters, so never serve
//                    a stale week
//   teamSeason()     straight delegate — historical rosters are immutable, unpersisted
//                    on-demand reads; caching dozens of rarely-opened seasons isn't worth it
//   playerStats()    straight delegate — separate on-demand read; snapshot-cache
//                    restructuring would add stale payload to every depth-chart launch
//   recentParticipation() straight delegate — bounded live Compare evidence; no cache,
//                    TTL, or in-flight state belongs in this decorator
//   postseasonBracket() straight delegate — league-wide read, uncached
//   playoffPicture() straight delegate — PlayoffPictureStore shares the current season's
//   searchPlayers()  straight delegate — per-keystroke read; caching would serve stale hits
//   playerRecord()   straight delegate — one-off read behind a search pick
//   rosterLeaders()  straight delegate — bounded per-season-tab read; no cache, TTL, or
//                    in-flight state belongs in this decorator
//   listUniforms()   cache-first + background refresh (uniform archive is stable, ~105 rows)
//   appConfig()      network-first, cache-fallback — a stale cached minimum build is
//                    exactly wrong for the update gate
actor CachingDepthRepository: DepthRepository {
    private let underlying: DepthRepository
    private let store: CachedSnapshotStore

    /// 24-hour stale label threshold.
    static let staleAfter: TimeInterval = 24 * 3600

    /// Schedules finalize on a different cadence than rosters
    /// (weekly game results, not the snapshot's lineup updates), so the schedule cache
    /// is deliberately TTL-bounded rather than the snapshot's serve-any-age pattern:
    /// within this window a revisit is a cache hit (instant), beyond it the read goes
    /// network-first so a week-old schedule is never served. 12h keeps same-day revisits
    /// instant while capping staleness at half a slate.
    static let scheduleTTL: TimeInterval = 12 * 3600

    /// Same window and same reasoning as `scheduleTTL` — team stats (W-L record, PF/PA)
    /// is score data, not roster data, so it gets the schedule's TTL-bounded treatment
    /// instead of the snapshot's serve-any-age one.
    static let statsTTL: TimeInterval = 12 * 3600

    private var inFlightListFetch: Task<[Team], Error>?
    private var inFlightSnapshotFetches: [String: Task<TeamSnapshot, Error>] = [:]
    private var inFlightStatsFetches: [String: Task<TeamStatsPage, Error>] = [:]
    private var inFlightScheduleFetches: [String: Task<TeamSchedule, Error>] = [:]
    private var inFlightUniformListFetch: Task<[UniformListing], Error>?

    // The background revalidate a cache hit started, kept so the screen that was served the
    // cached value can wait for the fresh one (see the `revalidated*` reads). One slot per
    // key, replaced by the next cache hit and cleared once read; a failed fetch resolves nil.
    private var teamListRevalidation: Task<[Team]?, Never>?
    private var snapshotRevalidations: [String: Task<TeamSnapshot?, Never>] = [:]
    private var statsRevalidations: [String: Task<TeamStatsPage?, Never>] = [:]
    private var scheduleRevalidations: [String: Task<TeamSchedule?, Never>] = [:]
    private var uniformListRevalidation: Task<[UniformListing]?, Never>?

    init(underlying: DepthRepository, store: CachedSnapshotStore) {
        self.underlying = underlying
        self.store = store
    }

    // MARK: - Launch preload

    // A preloaded value is new from the network, so the first read of it doesn't fetch again.
    private var isTeamListPreloaded = false
    private var preloadedSnapshotIds: Set<String> = []

    /// Fetches what the first chart needs where nothing is cached for it yet.
    func preloadStartupChart(teamId: String) async {
        async let list: Void = preloadTeamList()
        async let chart: Void = preloadSnapshot(teamId: teamId)
        _ = await (list, chart)
    }

    private func preloadTeamList() async {
        guard (try? await store.teamList())?.teams.isEmpty != false else { return }
        isTeamListPreloaded = true
        _ = try? await refreshTeamList()
    }

    private func preloadSnapshot(teamId: String) async {
        guard (try? await store.teamSnapshot(teamId: teamId)) == nil else { return }
        preloadedSnapshotIds.insert(teamId)
        _ = try? await refreshSnapshot(teamId: teamId)
    }

    // MARK: - Team list

    func teams() async throws -> [Team] {
        let isPreloaded = isTeamListPreloaded
        isTeamListPreloaded = false
        if let cached = try? await store.teamList(), !cached.teams.isEmpty {
            if !isPreloaded { trackTeamListRevalidation() }
            return cached.teams
        }
        return try await refreshTeamList()
    }

    @discardableResult
    private func refreshTeamList() async throws -> [Team] {
        if let existing = inFlightListFetch {
            return try await existing.value
        }
        let task = Task { try await self.underlying.teams() }
        inFlightListFetch = task
        defer { inFlightListFetch = nil }
        let teams = try await task.value
        try? await store.saveTeamList(teams, cachedAt: Date())
        return teams
    }

    private func refreshTeamListInBackground() {
        guard inFlightListFetch == nil else { return }
        Task { try? await self.refreshTeamList() }
    }

    private func trackTeamListRevalidation() {
        guard inFlightListFetch == nil else { return }
        teamListRevalidation = Task { try? await self.refreshTeamList() }
    }

    func revalidatedTeams() async -> [Team]? {
        guard let task = teamListRevalidation else { return nil }
        let teams = await task.value
        if teamListRevalidation == task { teamListRevalidation = nil }
        return teams
    }

    // MARK: - Team snapshot

    func teamSnapshot(teamId: String) async throws -> TeamSnapshot {
        let isPreloaded = preloadedSnapshotIds.remove(teamId) != nil
        if let cached = try? await store.teamSnapshot(teamId: teamId) {
            if !isPreloaded { trackSnapshotRevalidation(teamId: teamId) }
            return cached
        }
        return try await refreshSnapshot(teamId: teamId)
    }

    func revalidatedTeamSnapshot(teamId: String) async -> TeamSnapshot? {
        guard let task = snapshotRevalidations[teamId] else { return nil }
        let snapshot = await task.value
        if snapshotRevalidations[teamId] == task { snapshotRevalidations[teamId] = nil }
        return snapshot
    }

    func teamSnapshotCachedAt(teamId: String) async -> Date? {
        try? await store.teamSnapshotCachedAt(teamId: teamId)
    }

    /// Historical rosters are immutable on-demand reads. Delegating avoids persisting
    /// dozens of rarely opened seasons in the current snapshot cache.
    func teamSeason(teamId: String, season: Int) async throws -> TeamSnapshot {
        try await underlying.teamSeason(teamId: teamId, season: season)
    }

    func playerRosterSeasons(playerId: String, name: String) async throws -> [PlayerRosterSeason] {
        try await underlying.playerRosterSeasons(playerId: playerId, name: name)
    }

    /// Schedules use a TTL-bounded cache (their own SwiftData rows, not
    /// the snapshot payload). Within `scheduleTTL` a revisit is a cache hit with a
    /// background refresh (same cache-first shape as `teamSnapshot`/`teamStats`); beyond
    /// the TTL the read goes network-first so a stale week of results is never served,
    /// falling back to the last good row if the refresh fails (retain-on-failure).
    func teamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        if let cached = try? await store.teamSchedule(teamId: teamId, season: season),
            let cachedAt = try? await store.teamScheduleCachedAt(teamId: teamId, season: season),
            !isScheduleExpired(cachedAt)
        {
            // A finished season doesn't change between visits; the TTL still picks up a
            // backfilled correction. The roster season rolls over before the last game is
            // played, so the one just ended isn't finished yet.
            if season.map({ $0 >= currentRosterSeason() - 1 }) ?? true {
                trackScheduleRevalidation(teamId: teamId, season: season)
            }
            return cached
        }
        do {
            return try await refreshSchedule(teamId: teamId, season: season)
        } catch {
            if let cached = try? await store.teamSchedule(teamId: teamId, season: season) {
                return cached
            }
            throw error
        }
    }

    private func isScheduleExpired(_ cachedAt: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(cachedAt) > Self.scheduleTTL
    }

    @discardableResult
    private func refreshSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        let dedupKey = scheduleCacheKey(teamId: teamId, season: season)
        if let existing = inFlightScheduleFetches[dedupKey] {
            return try await existing.value
        }
        let task = Task { try await self.underlying.teamSchedule(teamId: teamId, season: season) }
        inFlightScheduleFetches[dedupKey] = task
        defer { inFlightScheduleFetches[dedupKey] = nil }
        let schedule = try await task.value
        if let season {
            try? await store.saveTeamSchedule(
                schedule, teamId: teamId, season: season, cachedAt: Date())
        } else {
            // Prime the nil/default row AND the resolved concrete-season row so both the
            // first-visit path and a later explicit-season read are warm.
            try? await store.saveDefaultSeasonSchedule(schedule, teamId: teamId, cachedAt: Date())
        }
        return schedule
    }

    private func refreshScheduleInBackground(teamId: String, season: Int?) {
        let dedupKey = scheduleCacheKey(teamId: teamId, season: season)
        guard inFlightScheduleFetches[dedupKey] == nil else { return }
        Task { try? await self.refreshSchedule(teamId: teamId, season: season) }
    }

    private func trackScheduleRevalidation(teamId: String, season: Int?) {
        let key = scheduleCacheKey(teamId: teamId, season: season)
        guard inFlightScheduleFetches[key] == nil else { return }
        scheduleRevalidations[key] = Task {
            try? await self.refreshSchedule(teamId: teamId, season: season)
        }
    }

    func revalidatedTeamSchedule(teamId: String, season: Int?) async -> TeamSchedule? {
        let key = scheduleCacheKey(teamId: teamId, season: season)
        guard let task = scheduleRevalidations[key] else { return nil }
        let schedule = await task.value
        if scheduleRevalidations[key] == task { scheduleRevalidations[key] = nil }
        return schedule
    }

    // MARK: - Team stats (round-4 Stats page)

    /// TTL-bounded, same shape as `teamSchedule` (see the cache policy above):
    /// audit): within `statsTTL` a revisit is a cache hit with a background refresh;
    /// beyond it the read goes network-first so a stale W-L record/PF/PA is never served
    /// indefinitely, falling back to the last good row if the refresh fails
    /// (retain-on-failure).
    func teamStats(teamId: String) async throws -> TeamStatsPage {
        if let cached = try? await store.teamStats(teamId: teamId),
            let cachedAt = try? await store.teamStatsCachedAt(teamId: teamId),
            !isStatsExpired(cachedAt)
        {
            trackStatsRevalidation(teamId: teamId)
            return cached
        }
        do {
            return try await refreshStats(teamId: teamId)
        } catch {
            if let cached = try? await store.teamStats(teamId: teamId) {
                return cached
            }
            throw error
        }
    }

    func teamStatsCachedAt(teamId: String) async -> Date? {
        try? await store.teamStatsCachedAt(teamId: teamId)
    }

    private func isStatsExpired(_ cachedAt: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(cachedAt) > Self.statsTTL
    }

    @discardableResult
    private func refreshStats(teamId: String) async throws -> TeamStatsPage {
        if let existing = inFlightStatsFetches[teamId] {
            return try await existing.value
        }
        let task = Task { try await self.underlying.teamStats(teamId: teamId) }
        inFlightStatsFetches[teamId] = task
        defer { inFlightStatsFetches[teamId] = nil }
        let page = try await task.value
        try? await store.saveTeamStats(page, teamId: teamId, cachedAt: Date())
        return page
    }

    private func refreshStatsInBackground(teamId: String) {
        guard inFlightStatsFetches[teamId] == nil else { return }
        Task { try? await self.refreshStats(teamId: teamId) }
    }

    private func trackStatsRevalidation(teamId: String) {
        guard inFlightStatsFetches[teamId] == nil else { return }
        statsRevalidations[teamId] = Task { try? await self.refreshStats(teamId: teamId) }
    }

    func revalidatedTeamStats(teamId: String) async -> TeamStatsPage? {
        guard let task = statsRevalidations[teamId] else { return nil }
        let page = await task.value
        if statsRevalidations[teamId] == task { statsRevalidations[teamId] = nil }
        return page
    }

    /// Player stats are a separate on-demand read; snapshot-cache restructuring would
    /// add stale, unused payload to every depth-chart launch.
    func playerStats(playerId: String, teamId: String?) async throws -> [PlayerSeasonStats] {
        try await underlying.playerStats(playerId: playerId, teamId: teamId)
    }

    /// The files' own Cache-Control/ETag headers drive revalidation through URLCache, so this
    /// decorator keeps no copy of its own.
    func teamSeasonStats(teamId: String, season: Int) async throws -> TeamSeasonStatsFile? {
        try await underlying.teamSeasonStats(teamId: teamId, season: season)
    }

    func playerHighlights(playerId: String, teamId: String?) async throws -> PlayerHighlights? {
        try await underlying.playerHighlights(playerId: playerId, teamId: teamId)
    }

    func draftPick(playerId: String) async throws -> DraftPick? {
        try await underlying.draftPick(playerId: playerId)
    }

    func leagueRecords(stat: RecordStat) async throws -> LeagueRecords? {
        try await underlying.leagueRecords(stat: stat)
    }

    /// The database query is already season-bounded, and Compare needs the newest
    /// ingest window. Delegate directly without adding SwiftData, TTL, or dedup state.
    func recentParticipation(teamId: String) async throws -> RecentParticipation? {
        try await underlying.recentParticipation(teamId: teamId)
    }

    /// Freshness depends on the time of the read, so the report is never cached.
    func injuryReport(teamId: String) async throws -> InjuryReport {
        try await underlying.injuryReport(teamId: teamId)
    }

    /// Cross-team search is a per-keystroke read; caching it would serve stale hits.
    func postseasonBracket(season: Int) async throws -> PostseasonBracket {
        try await underlying.postseasonBracket(season: season)
    }

    func playoffPicture(season: Int) async throws -> PlayoffPicture {
        try await underlying.playoffPicture(season: season)
    }

    func searchPlayers(query: String) async throws -> [PlayerHit] {
        try await underlying.searchPlayers(query: query)
    }

    func playerRecord(id: String) async throws -> PlayerRecord? {
        try await underlying.playerRecord(id: id)
    }

    /// Re-derived per season tab, like teamSchedule's per-season reads — no cache, TTL,
    /// or in-flight dedup state belongs in this decorator for a read this bounded.
    func rosterLeaders(teamId: String, season: Int) async throws -> RosterLeaders? {
        try await underlying.rosterLeaders(teamId: teamId, season: season)
    }

    func leagueSeasonStats(season: Int) async throws -> LeagueSeasonStats? {
        try await underlying.leagueSeasonStats(season: season)
    }

    // MARK: - Uniform archive list

    /// Not stored: the art it points at is only reachable online, and the shared
    /// `URLCache` already revalidates the manifest.
    func uniformCombinations() async throws -> [String: [UniformCombination]] {
        try await underlying.uniformCombinations()
    }

    /// Cache-first exactly like the team list — the all-32-kits read is stable and small.
    func listUniforms() async throws -> [UniformListing] {
        if let cached = try? await store.uniformList() {
            trackUniformListRevalidation()
            return cached
        }
        return try await refreshUniformList()
    }

    @discardableResult
    private func refreshUniformList() async throws -> [UniformListing] {
        if let existing = inFlightUniformListFetch {
            return try await existing.value
        }
        let task = Task { try await self.underlying.listUniforms() }
        inFlightUniformListFetch = task
        defer { inFlightUniformListFetch = nil }
        let listings = try await task.value
        try? await store.saveUniformList(listings, cachedAt: Date())
        return listings
    }

    private func refreshUniformListInBackground() {
        guard inFlightUniformListFetch == nil else { return }
        Task { try? await self.refreshUniformList() }
    }

    private func trackUniformListRevalidation() {
        guard inFlightUniformListFetch == nil else { return }
        uniformListRevalidation = Task { try? await self.refreshUniformList() }
    }

    func revalidatedUniforms() async -> [UniformListing]? {
        guard let task = uniformListRevalidation else { return nil }
        let listings = await task.value
        if uniformListRevalidation == task { uniformListRevalidation = nil }
        return listings
    }

    // MARK: - User-initiated refresh

    // Each of these goes straight to the underlying repository and stores the result,
    // sharing the in-flight dedup of the background refreshes. A failure throws without
    // touching the stored row, so a pull-to-refresh that fails keeps the last good data.

    func freshTeams() async throws -> [Team] {
        try await refreshTeamList()
    }

    func freshTeamSnapshot(teamId: String) async throws -> TeamSnapshot {
        try await refreshSnapshot(teamId: teamId)
    }

    func freshTeamStats(teamId: String) async throws -> TeamStatsPage {
        try await refreshStats(teamId: teamId)
    }

    func freshTeamSchedule(teamId: String, season: Int?) async throws -> TeamSchedule {
        try await refreshSchedule(teamId: teamId, season: season)
    }

    /// Also evicts the HTTP-cached art for every kit: the art is served with an hour-long
    /// lifetime, so a refresh the user asked for has to drop it explicitly.
    func freshUniforms() async throws -> [UniformListing] {
        let listings = try await refreshUniformList()
        await UniformArtworkLoader.shared.invalidate(
            listings.flatMap {
                [UniformArt.jerseyURL(for: $0.id), UniformArt.fullURL(for: $0.id)].compactMap { $0 }
            })
        UniformArt.removeCachedArt(for: listings.map(\.id))
        return listings
    }

    /// The uniform archive is warmed without evicting its art: only a refresh pulled on the
    /// archive itself should cost a re-download of every kit.
    func refreshRelatedInBackground(teamId: String?, after refreshed: RefreshedRead) async {
        if refreshed != .teams { refreshTeamListInBackground() }
        if refreshed != .uniforms { refreshUniformListInBackground() }
        guard let teamId else { return }
        if refreshed != .snapshot { refreshSnapshotInBackground(teamId: teamId) }
        if refreshed != .stats { refreshStatsInBackground(teamId: teamId) }
        if refreshed != .schedule { refreshScheduleInBackground(teamId: teamId, season: nil) }
    }

    static func isStale(_ cachedAt: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(cachedAt) > staleAfter
    }

    @discardableResult
    private func refreshSnapshot(teamId: String) async throws -> TeamSnapshot {
        if let existing = inFlightSnapshotFetches[teamId] {
            return try await existing.value
        }
        let task = Task { try await self.underlying.teamSnapshot(teamId: teamId) }
        inFlightSnapshotFetches[teamId] = task
        defer { inFlightSnapshotFetches[teamId] = nil }
        let snapshot = try await task.value
        try? await store.saveTeamSnapshot(snapshot, teamId: teamId, cachedAt: Date())
        return snapshot
    }

    /// Fire-and-forget, deduplicated background refresh — cache-first reads return
    /// immediately with the value on disk; this keeps it from going stale without
    /// blocking or blanking the caller's render (refresh in the
    /// background... retain the last good snapshot on failure": a failed refresh here
    /// just leaves the existing cached row in place, since `saveTeamSnapshot` only runs
    /// after a successful fetch).
    private func refreshSnapshotInBackground(teamId: String) {
        guard inFlightSnapshotFetches[teamId] == nil else { return }
        Task { try? await self.refreshSnapshot(teamId: teamId) }
    }

    private func trackSnapshotRevalidation(teamId: String) {
        guard inFlightSnapshotFetches[teamId] == nil else { return }
        snapshotRevalidations[teamId] = Task { try? await self.refreshSnapshot(teamId: teamId) }
    }

    /// Never cached: see the protocol.
    func latestBigMoment(teamId: String) async throws -> TeamEvent? {
        try await underlying.latestBigMoment(teamId: teamId)
    }

    func teamEvents(teamId: String) async throws -> [TeamEvent] {
        try await underlying.teamEvents(teamId: teamId)
    }

    func postgameStories() async throws -> [PostgameStory] {
        try await underlying.postgameStories()
    }

    func feedEvents(
        teamIds: [String]?, kinds: FeedEventKinds, highlights: Bool, offset: Int, limit: Int
    ) async throws -> [TeamEvent] {
        try await underlying.feedEvents(
            teamIds: teamIds, kinds: kinds, highlights: highlights, offset: offset,
            limit: limit)
    }

    // MARK: - App config (update gate)

    /// Unlike team data, this tries the network first — a stale cached minimum-build
    /// value is exactly wrong for a gate whose entire point is catching builds the
    /// *current* config just marked unsupported (the
    /// update gate": "cache the last known minimum... if the fetch fails, use the cached
    /// value").
    func appConfig() async throws -> AppConfig {
        do {
            let fresh = try await underlying.appConfig()
            try? await store.saveAppConfig(fresh, cachedAt: Date())
            return fresh
        } catch {
            if let cached = try? await store.appConfig() {
                return cached
            }
            throw error
        }
    }

    /// Cache-only read, no network. The launch fast path: the gate has to resolve
    /// *before* any other fetch starts, and awaiting a round trip on every cold launch
    /// would put a network stall in front of first render. This returns the last known
    /// config synchronously-ish so the gate can make a provisional decision immediately,
    /// while `appConfig()` above runs concurrently and corrects it.
    ///
    /// Deliberately does not weaken the network-first rule: a cached value only ever
    /// *decides earlier*, never overrides a successful live read. Because the minimum
    /// build is monotonic, the one direction this can be wrong in is cached-allows /
    /// server-blocks, which the live check then corrects a moment later — strictly
    /// better than mounting every tab and starting
    /// fetching before the gate had resolved at all.
    func cachedAppConfig() async -> AppConfig? {
        try? await store.appConfig()
    }
}
