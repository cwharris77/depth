import Foundation

/// What is known about an event beyond its headline. A fact with no source is left out.
struct EventStory: Equatable, Sendable {
    struct Fact: Equatable, Identifiable, Sendable {
        let label: String
        let value: String
        var id: String { label }
    }

    var facts: [Fact] = []
    /// Set when a fact comes from somewhere other than the event's own source.
    var credit: String?

    static func make(
        event: TeamEvent, snapshot: TeamSnapshot? = nil, schedule: TeamSchedule? = nil,
        report: InjuryReport? = nil, otherTeam: Team? = nil, now: Date = .now
    ) -> EventStory {
        switch event.kind {
        case .injuries, .lineups: injury(event, report: report, now: now)
        case .games, .records: game(event, schedule: schedule)
        case .trades, .transactions: move(event, snapshot: snapshot, otherTeam: otherTeam)
        case .depth, .other: EventStory()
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

    // MARK: - Injuries

    private static func injury(_ event: TeamEvent, report: InjuryReport?, now: Date) -> EventStory {
        var story = EventStory()
        let payload = event.payload
        // A lineup change is about the starter who is out, not the player filling in.
        let hurtId = event.type == "starter_availability" ? payload.starterId : event.playerId
        let isBack = payload.direction == "back" || payload.designation?.isEmpty == true
        guard event.type != "starter_change", !isBack else { return story }
        let listed =
            report?.freshness == .current
            ? report?.players.first { $0.playerId == hurtId } : nil
        story.add("Injury", payload.injury ?? listed?.primaryInjury)
        story.add("Expected back", returnDay(payload, now: now))
        story.add(
            "Practice",
            listed?.practiceStatus.map {
                switch $0 {
                case .didNotParticipate: "Did not practice"
                case .limited: "Limited"
                case .full: "Full"
                }
            })
        if listed?.practiceStatus != nil || (payload.injury == nil && listed?.primaryInjury != nil)
        {
            story.credit = "Practice report from \(InjuryReport.attribution)"
        }
        story.add("Next up", payload.replacementName)
        return story
    }

    // MARK: - Big games

    private static func game(_ event: TeamEvent, schedule: TeamSchedule?) -> EventStory {
        var story = EventStory()
        // A season total belongs to no one game.
        guard event.kind == .games || event.type == "historic_week" else { return story }
        let payload = event.payload
        if let schedule, payload.season == nil || payload.season == schedule.season,
            let game = schedule.games.first(where: { $0.week == payload.week && !$0.isBye }),
            let opponent = game.opponent, game.result != nil
        {
            story.add(game.weekTitle, "\(game.scoreSummary) \(game.opponentLine(for: opponent))")
        }
        story.add("Stat line", payload.statLine)
        return story
    }

    // MARK: - Trades, signings and cuts

    private static func move(_ event: TeamEvent, snapshot: TeamSnapshot?, otherTeam: Team?)
        -> EventStory
    {
        var story = EventStory()
        let payload = event.payload
        let isLeaving = event.type == "cut" || payload.direction == "out"
        if event.type == "trade" {
            story.add(
                isLeaving ? "Traded to" : "Came from",
                otherTeam.map { "\($0.city) \($0.name)" })
            story.add("Got", payload.received)
            story.add("Gave up", payload.sent)
        }
        guard let snapshot else { return story }
        let player = snapshot.players.first { $0.id == event.playerId }
        guard
            let position = isLeaving
                ? payload.position.flatMap(Position.init(chartKey:))
                : player?.position ?? payload.position.flatMap(Position.init(chartKey:))
        else { return story }
        let roster = Roster(
            players: snapshot.players, specialTeams: snapshot.specialTeams,
            depthChart: snapshot.depthChart)
        let listed = getPlayers(in: roster, at: position)
        let spot = position.fullName.lowercased()
        if isLeaving {
            let left = listed.filter { $0.id != event.playerId }.prefix(3)
            story.add("Left at \(spot)", names(left))
        } else if let index = listed.firstIndex(where: { $0.id == event.playerId }) {
            let ahead = listed[..<index]
            story.add(
                "Where he fits",
                "No. \(index + 1) \(spot)" + (names(ahead).map { ", behind \($0)" } ?? ""))
            let hurt = listed.filter { $0.id != event.playerId && $0.availability == .out }
            story.add("Out at \(spot)", names(hurt[...]))
        } else {
            story.add("Already at \(spot)", names(listed.prefix(3)))
        }
        return story
    }

    private static func names(_ players: ArraySlice<Player>) -> String? {
        let names = players.map(\.name).filter { !$0.isEmpty }
        return names.isEmpty ? nil : names.formatted(.list(type: .and))
    }

    private mutating func add(_ label: String, _ value: String?) {
        guard let value, !value.isEmpty else { return }
        facts.append(Fact(label: label, value: value))
    }
}
