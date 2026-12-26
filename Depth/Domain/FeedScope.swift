import Foundation

/// Whose events the feed is showing.
enum FeedScope: Hashable, Sendable {
    case all
    case division(conference: String, name: String)
    case team(String)
    /// Several teams, sorted so that the same ones make the same scope.
    case teams([String])

    var isOneTeam: Bool { if case .team = self { true } else { false } }

    /// Whether the team's news is in it. A division doesn't know its own teams.
    func includes(_ teamId: String) -> Bool {
        switch self {
        case .all: true
        case .division: false
        case .team(let id): id == teamId
        case .teams(let ids): ids.contains(teamId)
        }
    }

    /// The teams to read, or nil for all of them.
    func teamIds(in teams: [Team]) -> [String]? {
        switch self {
        case .all: nil
        case .division(let conference, let name):
            teams.filter { $0.conference == conference && $0.division == name }.map(\.id)
        case .team(let id): [id]
        case .teams(let ids): ids
        }
    }
}
