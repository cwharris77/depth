import Foundation
import Observation

/// One query across teams, uniforms and players. Teams and player names are read through
/// `TeamListViewModel`, which already drops stale player responses.
@Observable
@MainActor
final class GlobalSearchViewModel {
    /// Uniform matches shown at most when no team or year narrows them.
    static let uniformLimit = 12

    let teamList: TeamListViewModel
    var query = "" {
        didSet {
            teamList.searchText = parsed.text
            showsAllUniforms = false
        }
    }
    /// Set by "See all" under a team's current uniforms.
    var showsAllUniforms = false
    private(set) var recents: [RecentSearch]
    private(set) var kits: [UniformListing] = []
    /// The uniform read has returned, successfully or not.
    private var areKitsSettled = false
    /// The last query whose player search has returned, so "no matches" never shows early.
    private(set) var settledQuery = ""
    private var starterPlayers: [SearchPlayer] = []
    private var starterTeamId: String?

    private let repository: CachingDepthRepository
    private let preferences: UserPreferences
    private let latestSeason: Int

    init(
        repository: CachingDepthRepository,
        events: any AppEventsRecording = NoOpAppEventsRecorder(),
        preferences: UserPreferences = UserPreferences(),
        latestSeason: Int = currentRosterSeason()
    ) {
        self.repository = repository
        self.preferences = preferences
        self.latestSeason = latestSeason
        recents = preferences.recentSearches
        teamList = TeamListViewModel(repository: repository, events: events)
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsed: SearchRules.Query {
        SearchRules.parse(query, latest: latestSeason + 1)
    }

    private var matchedTeams: [Team] {
        parsed.text.isEmpty ? [] : teamList.filteredTeams
    }

    /// Teams by name. With a year typed they appear as `seasons` instead.
    var teams: [Team] {
        parsed.year == nil ? matchedTeams : []
    }

    var seasons: [SearchSeason] {
        guard let year = parsed.year, (1999...latestSeason).contains(year) else { return [] }
        return matchedTeams.map { SearchSeason(team: $0, year: year) }
    }

    /// The one team the query names, which brings its starters and current uniforms.
    private var namedTeam: Team? {
        teams.count == 1 ? teams.first : nil
    }

    var players: [SearchPlayer] {
        guard parsed.year == nil, !parsed.text.isEmpty else { return [] }
        let hits = teamList.playerHits.map(Self.row)
        guard let team = namedTeam, starterTeamId == team.id else {
            return Array(hits.prefix(SearchRules.playerLimit))
        }
        // Name matches lead, so a player whose name is also a city isn't buried.
        let named = hits.filter { $0.name.localizedCaseInsensitiveContains(parsed.text) }
        var seen = Set<String>()
        return Array(
            (named + starterPlayers + hits).filter { seen.insert($0.id).inserted }
                .prefix(SearchRules.playerLimit))
    }

    private var matchedUniforms: [UniformListing] {
        let parsed = parsed
        guard !parsed.text.isEmpty || parsed.year != nil else { return [] }
        return
            kits
            .filter { kit in
                (parsed.year.map { SearchRules.wasWorn(kit, in: $0) } ?? true)
                    && UniformArchive.matchesQuery(
                        kit, query: parsed.text,
                        teamMatches: !parsed.text.isEmpty
                            && UniformArchive.matchesTeam(kit, query: parsed.text))
            }
            .sorted {
                $0.teamName == $1.teamName
                    ? UniformArchive.compareKits($0, $1) : $0.teamName < $1.teamName
            }
    }

    var uniforms: [UniformListing] {
        let matches = matchedUniforms
        if parsed.year != nil { return matches }
        guard namedTeam != nil else { return Array(matches.prefix(Self.uniformLimit)) }
        let current = matches.filter(\.isCurrent)
        return showsAllUniforms || current.isEmpty ? matches : current
    }

    /// A team's past uniforms are behind "See all".
    var hasMoreUniforms: Bool {
        namedTeam != nil && uniforms.count < matchedUniforms.count
    }

    /// The year the listed uniforms were worn in, when one was typed.
    var year: Int? { parsed.year }

    var hasNoMatches: Bool {
        areKitsSettled && !trimmedQuery.isEmpty && settledQuery == trimmedQuery && teams.isEmpty
            && seasons.isEmpty && players.isEmpty && uniforms.isEmpty
    }

    func team(id: String) -> Team? {
        teamList.teams.first { $0.id == id }
    }

    func record(_ recent: RecentSearch) {
        recents = SearchRules.recording(recent, into: recents)
        preferences.recentSearches = recents
    }

    /// A uniform read that fails leaves that group empty; teams and players still search.
    func load() async {
        await teamList.load()
        kits = (try? await repository.listUniforms()) ?? kits
        areKitsSettled = true
        // A query typed while teams were loading names its team only now.
        await loadStarters()
    }

    /// A recent player is opened on the team listing them today. A failed read keeps the
    /// stored team.
    func current(_ recent: RecentSearch) async -> RecentSearch {
        guard case .player(let id, let teamId) = recent.selection,
            let record = try? await repository.playerRecord(id: id), record.teamId != teamId,
            let team = team(id: record.teamId)
        else { return recent }
        let player = record.player
        return RecentSearch(
            selection: .player(id: id, teamId: team.id), title: recent.title,
            detail: "\(player.position.rawValue) · No. \(player.number) · \(team.name)",
            photoUrl: player.photoUrl, teamId: team.id, number: player.number)
    }

    func search() async {
        let searching = trimmedQuery
        await teamList.searchPlayers()
        await loadStarters()
        if searching == trimmedQuery { settledQuery = searching }
    }

    /// A failed roster read leaves the name matches on their own.
    private func loadStarters() async {
        guard let team = namedTeam, starterTeamId != team.id,
            let snapshot = try? await repository.teamSnapshot(teamId: team.id),
            namedTeam?.id == team.id
        else { return }
        starterPlayers = SearchRules.starters(
            players: snapshot.players, seats: snapshot.depthChart, limit: SearchRules.playerLimit
        ).map {
            SearchPlayer(
                id: $0.id, name: $0.name, teamId: team.id, position: $0.position,
                detail: "\($0.position.rawValue) · No. \($0.number) · \(team.name)",
                number: $0.number, photoUrl: $0.photoUrl)
        }
        starterTeamId = team.id
    }

    private static func row(_ hit: PlayerHit) -> SearchPlayer {
        SearchPlayer(
            id: hit.id, name: hit.name, teamId: hit.team.id, position: hit.position,
            detail: hit.isOffRoster
                ? "\(hit.position.rawValue) · No team · Last: \(hit.team.name)"
                : "\(hit.position.rawValue) · No. \(hit.number) · \(hit.team.name)",
            number: hit.number, photoUrl: hit.photoUrl)
    }
}
