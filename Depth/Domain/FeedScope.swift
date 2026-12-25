import Foundation

/// Whose events the feed is showing.
enum FeedScope: Hashable, Sendable {
    case all
    case division(conference: String, name: String)
    case team(String)

    var isOneTeam: Bool { if case .team = self { true } else { false } }

    /// The teams to read, or nil for all of them.
    func teamIds(in teams: [Team]) -> [String]? {
        switch self {
        case .all: nil
        case .division(let conference, let name):
            teams.filter { $0.conference == conference && $0.division == name }.map(\.id)
        case .team(let id): [id]
        }
    }
}
