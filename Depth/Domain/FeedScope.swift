import Foundation

/// Which events a read asks for.
enum FeedEventKinds: Sendable {
    case all
    case exceptBackupMoves
    case lineupChanges

    func contains(_ event: TeamEvent) -> Bool {
        switch self {
        case .all: true
        case .exceptBackupMoves: !event.isBackupMove
        case .lineupChanges: event.isLineupChange
        }
    }
}

/// Whose events the feed is showing.
enum FeedScope: Hashable, Sendable {
    case all
    case division(conference: String, name: String)
    case team(String)

    /// Backup moves are shown for one team at a time; across several they bury the rest.
    var kinds: FeedEventKinds {
        if case .team = self { .all } else { .exceptBackupMoves }
    }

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
