import Foundation

// A player-search hit that can come from any of the 32 teams (searchPlayers), not just
// the roster already loaded on screen — so it carries its own team, unlike a plain
// roster `Player`. Mirrors backend/lib/types.ts's PlayerHit.
struct PlayerHit: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let number: Int
    let position: Position
    let college: String?
    let photoUrl: String?
    let team: Team
    /// The player is on no roster, so `team` is the last one that listed him.
    var isOffRoster = false
}

/// How the profile being shown relates to its team's depth chart.
enum PlayerRosterStanding: Hashable {
    case charted
    /// Not seated on the team's depth chart (reserve lists, practice squad).
    case offDepthChart
    /// On no roster; the profile's team is the last known one.
    case noTeam
}

/// One player read outside a team snapshot.
struct PlayerRecord: Hashable, Identifiable {
    let player: Player
    /// The team listing the player, or the last one that did.
    let teamId: String
    let isOffRoster: Bool

    var id: String { player.id }
    var standing: PlayerRosterStanding { isOffRoster ? .noTeam : .offDepthChart }
}

// Search-normalization helpers ported verbatim from backend/lib/utils/search/search.ts so the
// native cross-team search behaves identically to web's: same normalized cache key, same
// LIKE escaping, same name-prefix-first ranking, same colloquial position groups.
enum PlayerSearch {
    /// The one hit an event's name and position can mean. Namesakes are told apart by the
    /// event's team, and otherwise match nobody.
    static func match(for event: TeamEvent, in hits: [PlayerHit]) -> PlayerHit? {
        func letters(_ name: String) -> String { name.lowercased().filter(\.isLetter) }
        guard let name = event.payload.playerName.map(letters), !name.isEmpty else { return nil }
        let unit = event.payload.position.flatMap(unit)
        let named = hits.filter {
            letters($0.name) == name && (unit == nil || $0.position.unit == unit)
        }
        let ownTeam = named.filter { $0.team.id == event.teamId }
        if ownTeam.count == 1 { return ownTeam.first }
        return named.count == 1 ? named.first : nil
    }

    /// Transactions use broader codes than a depth chart does.
    private static func unit(_ code: String) -> Unit? {
        switch code.uppercased() {
        case "T", "OT", "OL", "OG", "G", "C": .offense
        case "DB", "DL", "OLB", "ILB", "MLB", "EDGE", "DE", "DT", "NT", "S": .defense
        default: Position(chartKey: code)?.unit
        }
    }

    /// The longest query worth running against Postgres (web's MAX_PLAYER_SEARCH_QUERY_LENGTH).
    static let maxQueryLength = 30

    /// Normalize a raw search input: trim, then collapse internal whitespace runs so
    /// "geno  smith" and "geno smith" are one query. Nil when empty/whitespace-only or
    /// over the length cap — search is unauthenticated, so nothing user-supplied may
    /// reach Postgres unvetted.
    static func normalizePlayerSearchQuery(_ raw: String) -> String? {
        let q =
            raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard !q.isEmpty, q.count <= maxQueryLength else { return nil }
        return q
    }

    /// Escape LIKE wildcards (`%`, `_`, `\`) so they match literally instead of acting
    /// as pattern wildcards (web's escapeLike). An input of "100%" must not match every
    /// name merely starting with "100".
    static func escapeLike(_ input: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(input.count)
        for char in input {
            if char == "\\" || char == "%" || char == "_" {
                escaped.append("\\")
            }
            escaped.append(char)
        }
        return escaped
    }

    /// Name-prefix hits rank first, then alphabetical — stable and predictable, the same
    /// order web applies after merging its separately-filtered queries.
    static func rankByNameMatch(_ hits: [PlayerHit], query: String) -> [PlayerHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return hits.sorted { a, b in
            let aStarts = a.name.lowercased().hasPrefix(q) ? 0 : 1
            let bStarts = b.name.lowercased().hasPrefix(q) ? 0 : 1
            if aStarts != bStarts { return aStarts < bStarts }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    /// Resolve a colloquial position-group query ("OL", "d-line", "secondary") to its
    /// member positions, or nil when the query isn't a known group. Keys are normalized
    /// (lowercased, spaces/hyphens stripped), matching web's POSITION_GROUPS.
    static func positionGroupPositions(_ query: String) -> [Position]? {
        let key =
            query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "")
            .filter { !$0.isWhitespace }
            .lowercased()
        return positionGroups[key]
    }

    private static let positionGroups: [String: [Position]] = {
        let offensiveLine = PositionFamily.positions(in: [.offensiveLine])
        let defensiveLine = PositionFamily.positions(in: [.edge, .interiorLine])
        let secondary = PositionFamily.positions(in: [.corner, .safety, .defensiveBack])
        let linebackers = PositionFamily.positions(in: [.linebacker])
        let offense = Position.allCases.filter { $0.unit == .offense }
        let defense = Position.allCases.filter { $0.unit == .defense }
        let specialTeams = PositionFamily.positions(in: [.kicker, .punter, .longSnapper])
        return [
            "ol": offensiveLine,
            "oline": offensiveLine,
            "offensiveline": offensiveLine,
            "dl": defensiveLine,
            "dline": defensiveLine,
            "defensiveline": defensiveLine,
            "edge": PositionFamily.positions(in: [.edge]),
            "db": secondary,
            "dbs": secondary,
            "secondary": secondary,
            "lbs": linebackers,
            "linebackers": linebackers,
            "off": offense,
            "offense": offense,
            "def": defense,
            "defense": defense,
            "st": specialTeams,
            "specialteams": specialTeams,
        ]
    }()
}
