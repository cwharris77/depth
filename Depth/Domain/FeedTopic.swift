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

/// The feed's tabs. `all` gathers the bigger news; every event also belongs to exactly one other.
enum FeedTopic: CaseIterable, Hashable, Sendable {
    case all, lineups, moves, injuries, games

    init(_ event: TeamEvent) {
        self =
            switch event.kind {
            case .lineups, .depth: .lineups
            case .trades, .transactions: .moves
            case .injuries: .injuries
            case .records, .games, .other: .games
            }
    }

    var title: String {
        switch self {
        case .all: "All"
        case .lineups: "Lineups"
        case .moves: "Moves"
        case .injuries: "Injuries"
        case .games: "Big games"
        }
    }

    var symbol: String {
        switch self {
        case .all: "list.bullet"
        case .lineups: FeedKind.lineups.symbol
        case .moves: FeedKind.trades.symbol
        case .injuries: FeedKind.injuries.symbol
        case .games: FeedKind.records.symbol
        }
    }

    func kinds(in scope: FeedScope) -> FeedEventKinds {
        switch self {
        // Injury reports and backup moves have tabs of their own.
        case .all: .except(["injury_change", "depth_change"])
        case .lineups:
            // Backup moves across several teams bury the starters.
            scope.isOneTeam
                ? .only(["starter_change", "starter_availability", "depth_change"])
                : .lineupChanges
        case .moves: .only(["trade", "signing", "cut"])
        case .injuries: .only(["injury_change"])
        // Named by what it leaves out, so a type added later still shows somewhere.
        case .games:
            .except([
                "starter_change", "starter_availability", "depth_change", "trade", "signing",
                "cut", "injury_change",
            ])
        }
    }
}

/// Which event types a read asks for.
enum FeedEventKinds: Equatable, Sendable {
    case all
    case only([String])
    case except([String])

    static let lineupChanges = only(["starter_change", "starter_availability"])
    /// News big enough to light the tab's dot.
    static let headlines = except([
        "injury_change", "signing", "cut", "good_week", "depth_change",
    ])

    func contains(_ event: TeamEvent) -> Bool {
        switch self {
        case .all: true
        case .only(let types): types.contains(event.type)
        case .except(let types): !types.contains(event.type)
        }
    }
}
