import Foundation

/// The season a "team + year" search offers.
struct SearchSeason: Identifiable, Equatable {
    let team: Team
    let year: Int
    var id: String { "\(team.id)-\(year)" }
}

/// A player row in search, from a name match or a team's starters.
struct SearchPlayer: Identifiable, Equatable {
    let id: String
    let name: String
    let teamId: String
    let position: Position
    let detail: String
    let number: Int
    let photoUrl: String?
}

/// Something picked from search, shown again before anything is typed.
struct RecentSearch: Codable, Equatable, Identifiable {
    let selection: GlobalSearchSelection
    let title: String
    var detail: String? = nil
    var photoUrl: String? = nil
    var teamId: String? = nil
    var number: Int? = nil

    /// A player stays one pick when they change teams.
    var id: String {
        switch selection {
        case .team(let id): "team-\(id)"
        case .player(let id, _): "player-\(id)"
        case .uniform(let id): "uniform-\(id)"
        }
    }
}

enum SearchRules {
    static let playerLimit = 10
    static let recentLimit = 8
    /// The first year a season query is read as one, so a jersey number never is.
    static let firstYear = 1920

    struct Query: Equatable {
        let text: String
        let year: Int?
    }

    /// Splits one four-digit year out of the query; the rest matches names as usual.
    static func parse(_ raw: String, latest: Int) -> Query {
        var words = raw.split(whereSeparator: \.isWhitespace).map(String.init)
        let index = words.firstIndex { word in
            word.count == 4 && Int(word).map { (firstYear...latest).contains($0) } == true
        }
        let year = index.flatMap { Int(words.remove(at: $0)) }
        return Query(text: words.joined(separator: " "), year: year)
    }

    /// A kit with no end year runs to today only while it is current.
    static func wasWorn(_ kit: UniformListing, in year: Int) -> Bool {
        guard let start = kit.yearStart, start <= year else { return false }
        if let end = kit.yearEnd { return year <= end }
        return kit.isCurrent || year == start
    }

    /// The depth chart's first string: skill positions, then defense, then the line and
    /// kickers. Three receivers start; every other position takes one player per seat.
    static func starters(players: [Player], seats: [DepthSeat]?, limit: Int) -> [Player] {
        let byId = Dictionary(players.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let seats =
            seats
            ?? players.map {
                DepthSeat(position: $0.position, depthRank: $0.depthRank, playerId: $0.id)
            }
        let first =
            seats
            .filter { $0.depthRank <= ($0.position == .wr ? 3 : 1) }
            .sorted {
                (order($0.position), $0.depthRank, $0.position.rawValue)
                    < (order($1.position), $1.depthRank, $1.position.rawValue)
            }
        var seen = Set<String>()
        return Array(
            first.compactMap { seat in
                seen.insert(seat.playerId).inserted ? byId[seat.playerId] : nil
            }
            .prefix(limit))
    }

    private static func order(_ position: Position) -> Int {
        switch position.family {
        case .quarterback: 0
        case .backfield: position == .fb ? 12 : 1
        case .receiver: position == .wr ? 2 : 3
        case .edge: 4
        case .linebacker: 5
        case .corner: 6
        case .safety, .defensiveBack: 7
        case .interiorLine: 8
        case .offensiveLine: 9
        case .kicker: 10
        case .punter: 11
        case .longSnapper: 13
        case .returner: 14
        }
    }

    /// Newest first, without repeats.
    static func recording(_ recent: RecentSearch, into recents: [RecentSearch]) -> [RecentSearch] {
        Array(
            ([recent] + recents.filter { $0.id != recent.id }).prefix(recentLimit))
    }
}
