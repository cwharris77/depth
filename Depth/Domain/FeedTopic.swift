import Foundation

/// The kind of news an event is. A day in the feed is divided by these, in this order.
enum FeedKind: Int, CaseIterable, Sendable {
    /// `other` holds types this build doesn't know, above only backup moves.
    case lineups, trades, records, injuries, transactions, games, other, depth

    init(type: String) {
        self =
            switch type {
            case "starter_change", "starter_availability": .lineups
            case "trade": .trades
            case "record_chase", "historic_week": .records
            case "injury_change": .injuries
            case "signing", "cut": .transactions
            case "good_week": .games
            case "depth_change": .depth
            default: .other
            }
    }

    var title: String {
        switch self {
        case .lineups: "Lineup changes"
        case .trades: "Trades"
        case .records: "Records"
        case .injuries: "Injuries"
        case .transactions: "Signings and cuts"
        case .games: "Big games"
        case .other: "More news"
        case .depth: "Backup moves"
        }
    }

    var symbol: String {
        switch self {
        case .lineups: "person.2.fill"
        case .trades: "arrow.left.arrow.right"
        case .records: "trophy.fill"
        case .injuries: "cross.case.fill"
        case .transactions: "signature"
        case .games: "star.fill"
        case .other: "newspaper.fill"
        case .depth: "list.number"
        }
    }

    /// News a casual fan would want to be told, which gets larger rows.
    var isMajor: Bool {
        switch self {
        case .lineups, .trades, .records: true
        case .injuries, .transactions, .games, .other, .depth: false
        }
    }
}

/// What the reader has asked the feed to be about.
enum FeedTopic: CaseIterable, Hashable, Sendable {
    /// One team's every event. Across several teams this would bury the news in injuries.
    case everything
    case top, lineups, injuries, moves, games

    var title: String {
        switch self {
        case .everything: "All"
        case .top: "Top stories"
        case .lineups: "Lineups"
        case .injuries: "Injuries"
        case .moves: "Moves"
        case .games: "Big games"
        }
    }

    /// Whether it covers everything the tab's dot can be lit by.
    var coversTopStories: Bool { self == .everything || self == .top }

    func kinds(in scope: FeedScope) -> FeedEventKinds {
        switch self {
        case .everything: .all
        // Named by what it leaves out, so a type added later still shows somewhere.
        case .top:
            .except(["injury_change", "signing", "cut", "good_week", "depth_change"])
        case .lineups:
            // Backup moves across several teams bury the starters.
            scope.isOneTeam
                ? .only(["starter_change", "starter_availability", "depth_change"])
                : .lineupChanges
        case .injuries: .only(["injury_change", "starter_availability"])
        case .moves: .only(["trade", "signing", "cut"])
        case .games: .only(["good_week", "historic_week", "record_chase"])
        }
    }
}

/// Which event types a read asks for.
enum FeedEventKinds: Equatable, Sendable {
    case all
    case only([String])
    case except([String])

    static let lineupChanges = only(["starter_change", "starter_availability"])

    func contains(_ event: TeamEvent) -> Bool {
        switch self {
        case .all: true
        case .only(let types): types.contains(event.type)
        case .except(let types): !types.contains(event.type)
        }
    }
}
