// Arranges a league bracket as a two-sided tree: the AFC advances left to right, the NFC
// right to left, and the two meet at the Super Bowl in the middle column.
//
// The NFL reseeds after every round, so which Wild Card game feeds which Divisional game is
// only known from results. Slots and advance lines are derived from who actually moved on,
// never from a fixed tree. Everything is built from arrays so draw order is stable.
struct BracketLayout: Equatable {
    enum Tile: Equatable, Identifiable {
        case matchup(BracketMatchup)
        /// A team resting through the Wild Card round.
        case bye(BracketTeam)

        var id: String {
            switch self {
            case .matchup(let matchup): matchup.id
            case .bye(let team): "bye-\(team.team.id)"
            }
        }
    }

    struct Column: Equatable, Identifiable {
        let round: PostseasonRoundKind
        /// nil for the Super Bowl column.
        let conference: String?
        let tiles: [Tile]

        var id: String { "\(round.rawValue)-\(conference ?? "neutral")" }
    }

    /// A team's path from one tile into the next round's.
    struct Advance: Equatable {
        let fromID: String
        let toID: String
        let team: BracketTeam
        /// True when the line runs right to left.
        let isMirrored: Bool
    }

    let columns: [Column]
    let advances: [Advance]

    init(bracket: PostseasonBracket) {
        let left = Self.side(bracket, conference: "AFC")
        let right = Self.side(bracket, conference: "NFC")
        let superBowl = Column(
            round: .superBowl, conference: nil,
            tiles: Self.matchups(bracket, .superBowl, conference: nil).map(Tile.matchup))
        columns = left + [superBowl] + right.reversed()
        advances =
            Self.advances(through: left + [superBowl], isMirrored: false)
            + Self.advances(through: right + [superBowl], isMirrored: true)
    }

    private static func matchups(
        _ bracket: PostseasonBracket, _ round: PostseasonRoundKind, conference: String?
    ) -> [BracketMatchup] {
        bracket.rounds.first { $0.kind == round }?.matchups
            .filter { $0.conference == conference } ?? []
    }

    /// One conference's columns, outermost (Wild Card) first.
    private static func side(_ bracket: PostseasonBracket, conference: String) -> [Column] {
        let divisional = matchups(bracket, .divisional, conference: conference)
        // Each Wild Card game sits level with the Divisional game its winner reached.
        let wildCard = matchups(bracket, .wildCard, conference: conference)
            .enumerated()
            .sorted { lhs, rhs in
                let left = divisional.firstIndex { $0.includes(lhs.element.winnerId) }
                let right = divisional.firstIndex { $0.includes(rhs.element.winnerId) }
                return (left ?? .max, lhs.offset) < (right ?? .max, rhs.offset)
            }
            .map { Tile.matchup($0.element) }
        let byes = bracket.byes.filter { $0.team.conference == conference }.map(Tile.bye)
        return [
            Column(round: .wildCard, conference: conference, tiles: byes + wildCard),
            Column(
                round: .divisional, conference: conference, tiles: divisional.map(Tile.matchup)),
            Column(
                round: .conference, conference: conference,
                tiles: matchups(bracket, .conference, conference: conference).map(Tile.matchup)),
        ]
    }

    private static func advances(through columns: [Column], isMirrored: Bool) -> [Advance] {
        zip(columns, columns.dropFirst()).flatMap { from, to in
            from.tiles.compactMap { tile -> Advance? in
                let team: BracketTeam? =
                    switch tile {
                    case .bye(let team): team
                    case .matchup(let matchup): matchup.winner
                    }
                guard let team,
                    let next = to.tiles.first(where: {
                        if case .matchup(let matchup) = $0 {
                            return matchup.includes(team.team.id)
                        }
                        return false
                    })
                else { return nil }
                return Advance(fromID: tile.id, toID: next.id, team: team, isMirrored: isMirrored)
            }
        }
    }
}

extension BracketMatchup {
    var winner: BracketTeam? {
        guard let winnerId else { return nil }
        return home?.team.id == winnerId ? home : away
    }

    func includes(_ teamId: String?) -> Bool {
        guard let teamId else { return false }
        return home?.team.id == teamId || away?.team.id == teamId
    }
}
