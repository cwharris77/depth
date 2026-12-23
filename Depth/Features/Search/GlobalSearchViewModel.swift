import Foundation
import Observation

/// One query across teams, players and uniforms. Teams and players are read through
/// `TeamListViewModel`, which already drops stale player responses.
@Observable
@MainActor
final class GlobalSearchViewModel {
    /// Uniform matches shown at most, so a broad query doesn't bury the other groups.
    static let uniformLimit = 12

    let teamList: TeamListViewModel
    var query = "" {
        didSet { teamList.searchText = query }
    }
    private(set) var kits: [UniformListing] = []
    /// The uniform read has returned, successfully or not.
    private var areKitsSettled = false
    /// The last query whose player search has returned, so "no matches" never shows early.
    private(set) var settledQuery = ""

    private let repository: CachingDepthRepository

    init(
        repository: CachingDepthRepository, events: any AppEventsRecording = NoOpAppEventsRecorder()
    ) {
        self.repository = repository
        teamList = TeamListViewModel(repository: repository, events: events)
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var teams: [Team] {
        trimmedQuery.isEmpty ? [] : teamList.filteredTeams
    }

    var players: [PlayerHit] {
        trimmedQuery.isEmpty ? [] : teamList.playerHits
    }

    var uniforms: [UniformListing] {
        let query = trimmedQuery
        guard !query.isEmpty else { return [] }
        let matches = kits.filter {
            UniformArchive.matchesQuery(
                $0, query: query, teamMatches: UniformArchive.matchesTeam($0, query: query))
        }
        let ordered = matches.sorted {
            $0.teamName == $1.teamName
                ? UniformArchive.compareKits($0, $1) : $0.teamName < $1.teamName
        }
        return Array(ordered.prefix(Self.uniformLimit))
    }

    var hasNoMatches: Bool {
        areKitsSettled && !trimmedQuery.isEmpty && settledQuery == trimmedQuery && teams.isEmpty
            && players.isEmpty
            && uniforms.isEmpty
    }

    /// The 32 teams by conference then division, for browsing before anything is typed.
    var conferences: [(name: String, teams: [Team])] {
        ["AFC", "NFC"].compactMap { conference in
            let teams = teamList.teams
                .filter { $0.conference == conference }
                .sorted { ($0.division, $0.city) < ($1.division, $1.city) }
            return teams.isEmpty ? nil : (conference, teams)
        }
    }

    /// A uniform read that fails leaves that group empty; teams and players still search.
    func load() async {
        await teamList.load()
        kits = (try? await repository.listUniforms()) ?? kits
        areKitsSettled = true
    }

    func search() async {
        let searching = trimmedQuery
        await teamList.searchPlayers()
        if searching == trimmedQuery { settledQuery = searching }
    }
}
