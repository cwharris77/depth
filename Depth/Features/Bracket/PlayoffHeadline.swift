import Foundation

/// Where one team stands in the playoffs, in two short lines.
struct PlayoffHeadline: Equatable {
    let title: String
    let detail: String

    init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    /// `isOwn` speaks to the reader; another team is spoken about.
    @MainActor init(picture: PlayoffPicture, teamId: String?, isOwn: Bool, now: Date = Date()) {
        guard let teamId, let standing = picture.standing(of: teamId) else {
            self.init(title: "Playoff picture", detail: "See who’s in")
            return
        }
        self =
            picture.isProjected
            ? Self.projected(picture, standing, who: isOwn ? "you’d" : "they’d")
            : Self.underway(picture, standing, now: now)
    }

    private static func projected(
        _ picture: PlayoffPicture, _ standing: PlayoffStanding, who: String
    ) -> PlayoffHeadline {
        if standing.isEliminated {
            return PlayoffHeadline(title: "Out of the playoffs", detail: "See who’s in")
        }
        let title = "\(ordinal(standing.seed)) in the \(standing.team.conference)"
        guard isPlayoffSeed(standing.seed, season: picture.season) else {
            return PlayoffHeadline(title: title, detail: "Outside the field, still alive")
        }
        guard
            let game = picture.bracket.rounds.first?.matchups.first(where: {
                $0.includes(standing.id)
            }), let home = game.home, let away = game.away
        else {
            return PlayoffHeadline(title: title, detail: "Right now, \(who) get the bye")
        }
        let detail =
            home.team.id == standing.id
            ? "host the \(away.team.name)" : "play at the \(home.team.name)"
        return PlayoffHeadline(title: title, detail: "Right now, \(who) \(detail)")
    }

    @MainActor private static func underway(
        _ picture: PlayoffPicture, _ standing: PlayoffStanding, now: Date
    ) -> PlayoffHeadline {
        let teamId = standing.id
        guard let (round, game) = picture.latestGame(of: teamId) else {
            if isPlayoffSeed(standing.seed, season: picture.season), !standing.isEliminated {
                return PlayoffHeadline(
                    title: "\(ordinal(standing.seed)) in the \(standing.team.conference)",
                    detail: "Opponent to come")
            }
            return PlayoffHeadline(title: "Out of the playoffs", detail: "See who’s left")
        }
        let name = round.name(season: picture.season)
        if let winnerId = game.winnerId, let score = game.scoreline {
            let won = winnerId == teamId
            let title =
                won
                ? round == .superBowl ? "Won \(name)" : "Won the \(name)"
                : round == .superBowl ? "Lost \(name)" : "Lost the \(name)"
            return PlayoffHeadline(title: title, detail: score)
        }
        let opponent = game.home?.team.id == teamId ? game.away : game.home
        let when =
            game.whenLabel(now: now)
            ?? PostseasonCalendar.dates(
                of: round, season: picture.season)
        guard let opponent else {
            return PlayoffHeadline(
                title: "On to the \(name)",
                detail: [when, "Opponent to come"]
                    .compactMap { $0 }.joined(separator: " · "))
        }
        let isHost = game.home?.team.id == teamId || game.isNeutralSite || round == .superBowl
        return PlayoffHeadline(
            title: "\(isHost ? "vs" : "At") the \(opponent.team.name)",
            detail: [name.replacingOccurrences(of: " round", with: "").capitalizedFirst, when]
                .compactMap { $0 }.joined(separator: " · "))
    }

    private static func ordinal(_ value: Int) -> String {
        let suffix =
            switch (value % 100, value % 10) {
            case (11...13, _): "th"
            case (_, 1): "st"
            case (_, 2): "nd"
            case (_, 3): "rd"
            default: "th"
            }
        return "\(value)\(suffix)"
    }
}

extension String {
    fileprivate var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

extension PostseasonRoundKind {
    /// The round in a sentence: "Wild Card round", "conference championship", "Super Bowl LXI".
    func name(season: Int) -> String {
        switch self {
        case .wildCard: "Wild Card round"
        case .divisional: "Divisional round"
        case .conference: "conference championship"
        case .superBowl:
            title(season: season).replacingOccurrences(of: "SUPER BOWL", with: "Super Bowl")
        }
    }
}

extension BracketMatchup {
    /// "Seahawks 24, Bears 20", winner first; nil until the game is decided.
    var scoreline: String? {
        guard let winner, let home, let away, let homeScore, let awayScore else { return nil }
        let isHome = winner.team.id == home.team.id
        let loser = isHome ? away : home
        return "\(winner.team.name) \(max(homeScore, awayScore)), "
            + "\(loser.team.name) \(min(homeScore, awayScore))"
    }

    /// True from kickoff until a score is stored, for as long as a game can last.
    @MainActor func isBeingPlayed(now: Date) -> Bool {
        guard homeScore == nil, let date,
            let kickoff = ScheduleKickoffFormatter.kickoff(date: date, time: kickoffTime)
        else { return false }
        return (0..<4 * 3600).contains(now.timeIntervalSince(kickoff))
    }

    /// When a game without a score is on.
    @MainActor func whenLabel(now: Date) -> String? {
        guard homeScore == nil, let date else { return nil }
        if isBeingPlayed(now: now) { return "Playing now" }
        return ScheduleKickoffFormatter.dateLabel(
            date: date, kickoffTime: kickoffTime, isPlayed: false, now: now)
    }
}
