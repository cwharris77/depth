import Foundation

/// What is known about an event beyond its headline and payload, in the few words a feed row
/// has room for. A fact with no source is left out.
enum EventStory {
    static func notes(
        _ event: TeamEvent, report: InjuryReport? = nil, schedule: TeamSchedule? = nil,
        snapshot: TeamSnapshot? = nil, otherTeam: Team? = nil, showsTenure: Bool = false
    ) -> [String] {
        switch event.kind {
        case .injuries, .lineups: injury(event, report: report)
        case .games, .records: [result(event, schedule: schedule)].compactMap { $0 }
        case .trades, .transactions:
            move(event, snapshot: snapshot, otherTeam: otherTeam, showsTenure: showsTenure)
        case .depth, .other: []
        }
    }

    /// "Jan 10", or nil once the day has passed. The estimate was made when the event was.
    static func returnDay(_ payload: TeamEventPayload, now: Date) -> String? {
        guard let text = payload.returnsOn,
            let day = try? Date(text, strategy: .iso8601.year().month().day()), day > now
        else { return nil }
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.timeZone = .gmt
        return day.formatted(style)
    }

    /// The hurt player: a lineup change is about the starter who is out, not his stand-in. Nil
    /// for news that nobody is hurt.
    static func hurtPlayerId(_ event: TeamEvent) -> String? {
        switch event.type {
        case "injury_change":
            event.payload.designation?.isEmpty == false ? event.playerId : nil
        case "starter_availability":
            event.payload.direction == "out" ? event.payload.starterId : nil
        default: nil
        }
    }

    /// Whether the event is about one game, whose result can be shown.
    static func isAboutOneGame(_ event: TeamEvent) -> Bool {
        event.payload.week != nil && ["good_week", "historic_week"].contains(event.type)
    }

    private static func injury(_ event: TeamEvent, report: InjuryReport?) -> [String] {
        guard let hurtId = hurtPlayerId(event), let report, report.freshness == .current,
            let listed = report.players.first(where: { $0.playerId == hurtId })
        else { return [] }
        let practice: String? = listed.practiceStatus.map {
            switch $0 {
            case .didNotParticipate: "Did not practice"
            case .limited: "Limited in practice"
            case .full: "Practiced in full"
            }
        }
        return [event.payload.injury == nil ? listed.primaryInjury : nil, practice]
            .compactMap { $0 }
    }

    private static func result(_ event: TeamEvent, schedule: TeamSchedule?) -> String? {
        let payload = event.payload
        guard isAboutOneGame(event), let schedule,
            payload.season == nil || payload.season == schedule.season,
            let game = schedule.games.first(where: { $0.week == payload.week && !$0.isBye }),
            let opponent = game.opponent, game.result != nil
        else { return nil }
        return "\(game.scoreSummary) \(game.opponentLine(for: opponent))"
    }

    private static func move(
        _ event: TeamEvent, snapshot: TeamSnapshot?, otherTeam: Team?, showsTenure: Bool
    ) -> [String] {
        let payload = event.payload
        let isLeaving = event.isDeparture
        var notes: [String] = []
        if showsTenure, let otherTeam, !isLeaving, let seasons = payload.seasonsThere {
            notes.append("After \(seasons) seasons with the \(otherTeam.name)")
        } else if let otherTeam, !event.headline.contains(otherTeam.name) {
            notes.append("\(isLeaving ? "To" : "From") the \(otherTeam.name)")
        }
        guard let snapshot else { return notes }
        let player = snapshot.players.first { $0.id == event.playerId }
        guard
            let position = (isLeaving ? nil : player?.position)
                ?? payload.position.flatMap(Position.init(chartKey:))
        else { return notes }
        let roster = Roster(
            players: snapshot.players, specialTeams: snapshot.specialTeams,
            depthChart: snapshot.depthChart)
        let listed = getPlayers(in: roster, at: position)
        let spot = position.fullName.lowercased()
        if isLeaving {
            let left = listed.filter { $0.id != event.playerId }
            if let left = names(left.prefix(3)) { notes.append("Left at \(spot): \(left)") }
        } else if let index = listed.firstIndex(where: { $0.id == event.playerId }) {
            notes.append("No. \(index + 1) \(spot)")
        }
        return notes
    }

    private static func names(_ players: ArraySlice<Player>) -> String? {
        let names = players.map(\.name).filter { !$0.isEmpty }
        return names.isEmpty ? nil : names.formatted(.list(type: .and))
    }
}
