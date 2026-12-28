import Foundation

/// One team's place in its conference for a season.
struct PlayoffStanding: Equatable, Sendable, Identifiable {
    enum Status: String, Sendable {
        case bye, division, playoffs, eliminated
    }

    let team: Team
    /// Rank in the conference. A playoff seed only up to the season's playoff spots.
    let seed: Int
    let wins: Int
    let losses: Int
    let ties: Int
    /// Nil while the team can still get in or miss out.
    let status: Status?

    var id: String { team.id }
    var isEliminated: Bool { status == .eliminated }
    var hasClinched: Bool { status != nil && !isEliminated }
    var record: String { ties > 0 ? "\(wins)-\(losses)-\(ties)" : "\(wins)-\(losses)" }
}

/// A season's bracket with everything known about it. Before the field is set, the first round
/// is what today's standings would give.
struct PlayoffPicture: Equatable, Sendable {
    let season: Int
    let bracket: PostseasonBracket
    let isProjected: Bool
    /// By conference, then seed.
    let standings: [PlayoffStanding]

    init(bracket: PostseasonBracket, standings: [PlayoffStanding]) {
        season = bracket.season
        self.standings = standings.sorted {
            ($0.team.conference, $0.seed) < ($1.team.conference, $1.seed)
        }
        isProjected = bracket.isEmpty
        self.bracket = Self.projected(bracket, from: standings).placingKnownTeams()
    }

    /// False when there is neither a playoff game nor enough standings to project one.
    var hasField: Bool { !bracket.isEmpty }

    func standing(of teamId: String) -> PlayoffStanding? {
        standings.first { $0.id == teamId }
    }

    /// Teams outside the field that can still get in.
    func inTheRace(_ conference: String) -> [PlayoffStanding] {
        outside(conference).filter { !$0.isEliminated }
    }

    func eliminated(_ conference: String) -> [PlayoffStanding] {
        outside(conference).filter(\.isEliminated)
    }

    private func outside(_ conference: String) -> [PlayoffStanding] {
        standings.filter {
            $0.team.conference == conference && !isPlayoffSeed($0.seed, season: season)
        }
    }

    /// The team's latest game, or the next one on its path.
    func latestGame(of teamId: String) -> (round: PostseasonRoundKind, matchup: BracketMatchup)? {
        for round in bracket.rounds.reversed() {
            if let matchup = round.matchups.first(where: { $0.includes(teamId) }) {
                return (round.kind, matchup)
            }
        }
        return nil
    }

    /// The first round with a game still to be decided; nil once there is a champion.
    var currentRound: PostseasonRoundKind? {
        bracket.rounds.first { $0.matchups.contains { $0.winnerId == nil } }?.kind
    }

    var champion: BracketTeam? {
        bracket.rounds.first { $0.kind == .superBowl }?.matchups.first?.winner
    }

    /// Fills first-round slots the league has not published from the standings.
    private static func projected(
        _ bracket: PostseasonBracket, from standings: [PlayoffStanding]
    ) -> PostseasonBracket {
        let spots = playoffSpotsPerConference(season: bracket.season)
        var byes: [BracketTeam] = []
        var firstRound = bracket.rounds.first { $0.kind == .wildCard }?.matchups ?? []
        for conference in ["AFC", "NFC"] {
            let field = (1...spots).compactMap { seed in
                standings.first { $0.team.conference == conference && $0.seed == seed }
                    .map { BracketTeam(team: $0.team, seed: seed) }
            }
            // Half a field would pair the wrong teams.
            guard field.count == spots else { return bracket }
            let resting = field.filter {
                earnsFirstRoundBye(seed: $0.seed ?? 0, season: bracket.season)
            }
            byes += resting
            let slots = firstRound.indices.filter { firstRound[$0].conference == conference }
            let open = slots.filter { firstRound[$0].gameId == nil }
            let waiting = field.dropFirst(resting.count).filter { team in
                !slots.contains { firstRound[$0].includes(team.team.id) }
            }
            guard waiting.count == open.count * 2 else { continue }
            for (index, pair) in zip(open, zip(waiting, waiting.reversed())) {
                firstRound[index].home = pair.0
                firstRound[index].away = pair.1
            }
        }
        return PostseasonBracket(
            season: bracket.season,
            rounds: bracket.rounds.map {
                $0.kind == .wildCard
                    ? PostseasonBracketRound(kind: .wildCard, matchups: firstRound) : $0
            },
            byes: bracket.byes.isEmpty ? byes : bracket.byes)
    }
}

extension PostseasonBracket {
    /// Puts each team that has reached a round into it before the league's own game row exists.
    /// The field is reseeded after the first round, so an opponent is named only once every
    /// result that decides it is in.
    fileprivate func placingKnownTeams() -> PostseasonBracket {
        var matchups = Dictionary(uniqueKeysWithValues: rounds.map { ($0.kind, $0.matchups) })
        func indices(_ round: PostseasonRoundKind, _ conference: String?) -> [Int] {
            (matchups[round] ?? []).indices.filter {
                matchups[round]?[$0].conference == conference
            }
        }
        func place(
            _ round: PostseasonRoundKind, at index: Int, home: BracketTeam?, away: BracketTeam?
        ) {
            matchups[round]?[index].home = home
            matchups[round]?[index].away = away
        }
        func isOpen(_ round: PostseasonRoundKind, _ slots: [Int]) -> Bool {
            slots.allSatisfy { matchups[round]?[$0].gameId == nil }
        }
        func winners(_ round: PostseasonRoundKind, _ conference: String) -> [BracketTeam] {
            indices(round, conference).compactMap { matchups[round]?[$0].winner }
                .sorted { ($0.seed ?? .max) < ($1.seed ?? .max) }
        }

        for conference in ["AFC", "NFC"] {
            let slots = indices(.divisional, conference)
            let open = slots.filter { matchups[.divisional]?[$0].gameId == nil }
            func isWaiting(_ team: BracketTeam) -> Bool {
                !slots.contains { matchups[.divisional]?[$0].includes(team.team.id) == true }
            }
            let resting = byes.filter { $0.team.conference == conference && isWaiting($0) }
            let field = resting + winners(.wildCard, conference).filter(isWaiting)
            let isDecided = field.count == open.count * 2
            for (offset, index) in open.enumerated() {
                if isDecided {
                    place(
                        .divisional, at: index, home: field[offset],
                        away: field[field.count - 1 - offset])
                } else if offset < resting.count {
                    place(.divisional, at: index, home: resting[offset], away: nil)
                }
            }
            let title = indices(.conference, conference)
            if let index = title.first, isOpen(.conference, title) {
                let finalists = winners(.divisional, conference)
                place(
                    .conference, at: index, home: finalists.first,
                    away: finalists.count > 1 ? finalists[1] : nil)
            }
        }
        let superBowl = indices(.superBowl, nil)
        if let index = superBowl.first, isOpen(.superBowl, superBowl) {
            place(
                .superBowl, at: index, home: winners(.conference, "NFC").first,
                away: winners(.conference, "AFC").first)
        }
        return PostseasonBracket(
            season: season,
            rounds: rounds.map {
                PostseasonBracketRound(kind: $0.kind, matchups: matchups[$0.kind] ?? [])
            },
            byes: byes)
    }
}

/// When the postseason is played.
enum PostseasonCalendar {
    /// The season whose playoffs are on or next: January and February belong to the year before.
    static func season(at date: Date, calendar: Calendar = .init(identifier: .gregorian)) -> Int {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return (parts.year ?? 0) - ((parts.month ?? 12) <= 2 ? 1 : 0)
    }

    /// Mid-November, when a projection starts to mean something, through February.
    static func isActive(at date: Date, calendar: Calendar = .init(identifier: .gregorian)) -> Bool
    {
        let parts = calendar.dateComponents([.month, .day], from: date)
        return switch parts.month {
        case 12, 1, 2: true
        case 11: (parts.day ?? 0) >= 15
        default: false
        }
    }

    /// The days a round is played on, "Jan 23–24", counted back from the Super Bowl on the
    /// second Sunday of February. Nil before 2021, when the season was a week shorter.
    static func dates(of round: PostseasonRoundKind, season: Int) -> String? {
        guard season >= 2021 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard
            let superBowl = calendar.date(
                from: DateComponents(
                    year: season + 1, month: 2, weekday: 1, weekdayOrdinal: 2))
        else { return nil }
        let (first, last) =
            switch round {
            case .wildCard: (-29, -27)
            case .divisional: (-22, -21)
            case .conference: (-14, -14)
            case .superBowl: (0, 0)
            }
        let days = [first, last].compactMap {
            calendar.date(byAdding: .day, value: $0, to: superBowl)
        }.map { calendar.dateComponents([.month, .day], from: $0) }
        guard days.count == 2, let from = days[0].day, let to = days[1].day else { return nil }
        let month = days[0].month == 1 ? "Jan" : "Feb"
        return from == to ? "\(month) \(from)" : "\(month) \(from)–\(to)"
    }
}

/// What two teams' seasons say about a matchup between them.
struct PlayoffMatchupHistory: Equatable, Sendable {
    /// Their latest regular-season meeting, from the visitor's side.
    let lastMeeting: ScheduleGame?
    let awayRemaining: [ScheduleGame]
    let homeRemaining: [ScheduleGame]

    init(away: TeamSchedule, home: TeamSchedule, homeId: String) {
        lastMeeting = away.games.last { $0.opponent?.id == homeId && $0.result != nil }
        awayRemaining = Self.remaining(away)
        homeRemaining = Self.remaining(home)
    }

    private static func remaining(_ schedule: TeamSchedule) -> [ScheduleGame] {
        schedule.games.filter { !$0.isBye && $0.opponent != nil && $0.result == nil }
    }
}
