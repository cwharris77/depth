import Foundation

/// One event as the feed says it: a short line, and a few words on what kind of news it is.
/// The line is built from the event's facts; an event without them keeps the server's text.
struct FeedLine: Equatable, Sendable {
    let text: String
    let kind: String?
    /// The position, or what a number is measured against.
    var note: String?

    init(_ event: TeamEvent, teamName: String?, isHighlight: Bool = false, now: Date = .now) {
        let payload = event.payload
        let spot = payload.position.map(Self.spot)
        var text: String?
        switch event.type {
        case "starter_change":
            kind = "Lineup"
            if let name = payload.playerName, let spot {
                text = "\(name) is now listed first at \(spot)"
            }
        case "starter_availability":
            kind = "Lineup"
            if let name = payload.playerName, let spot {
                if payload.direction == "back" {
                    text = "\(name) is no longer listed out at \(spot)"
                } else if payload.direction == "out", let next = payload.replacementName,
                    let designation = payload.designation,
                    ["out", "injured reserve"].contains(designation.lowercased()),
                    let reason = Self.injury(designation)
                {
                    text =
                        "\(next) is next on the chart at \(spot). \(formatLastName(name)) \(reason)."
                    note = EventStory.returnDay(payload, now: now).map {
                        "\(formatLastName(name)) expected back \($0)"
                    }
                }
            }
        case "injury_change":
            kind = "Injury"
            let back = EventStory.returnDay(payload, now: now).map { "Expected back \($0)" }
            var injury = payload.injury
            if let name = payload.playerName, let designation = payload.designation,
                let phrase = Self.injury(designation)
            {
                text = "\(name) \(phrase)"
                if !designation.isEmpty, let ailment = injury.flatMap(Self.ailment) {
                    let status = designation.lowercased()
                    let isGameStatus = ["questionable", "doubtful", "probable"].contains(status)
                    let said = isGameStatus ? "marked \(status)" : phrase
                    text = "\(name) \(said) with \(ailment)"
                    injury = nil
                }
            }
            var known = [spot.map(Self.capitalized), injury, back].compactMap { $0 }
            // Cleared: what he is back from says more than where he plays.
            if payload.designation == "", let injury {
                let ailment = Self.ailment(injury) ?? "\(injury.lowercased()) injury"
                known = ["Back from \(ailment)", spot.map(Self.capitalized)].compactMap { $0 }
            }
            note = known.isEmpty ? nil : known.joined(separator: " · ")
        case "depth_change":
            kind = "Depth chart"
            let left = event.leftSpot.map { Self.spot($0.position) }
            text = Self.move(payload, spot: spot, from: left)
        case "record_chase":
            kind = "Season total"
            if let total = Self.total(payload), let name = payload.playerName {
                text = "\(name) has \(total)"
                note = Self.chase(payload)
            }
        case "historic_week":
            kind = payload.week.map { "Week \($0)" }
            if let total = Self.total(payload), let name = payload.playerName {
                text = "\(name) had \(total)"
                if let rank = payload.rank, let since = payload.fromSeason {
                    let place = rank == 1 ? "Most" : "\(Self.ordinal(rank))-most"
                    note = "\(place) in a game since \(since)"
                }
            }
        case "good_week": kind = "Big game"
        case "trade":
            kind = "Trade"
            note =
                payload.direction == "out"
                ? payload.received.map { "For \($0)" } : payload.sent.map { "Gave up \($0)" }
        case "signing", "cut":
            kind = event.type == "cut" ? "Cut" : "Signing"
            note =
                Self.squadMove(event)
                // "To the active roster."
                ?? event.detail.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }
        default: kind = nil
        }
        // Another team's star is news for who he is, not for who replaces him.
        if isHighlight, event.type == "starter_availability", payload.direction != "back",
            payload.honor != nil, let name = payload.playerName, let spot,
            let designation = payload.designation, let reason = Self.injury(designation)
        {
            text = "\(Self.capitalized(spot)) \(name) \(reason)"
            note = payload.injury.map(Self.capitalized)
        }
        self.text = text ?? Self.withoutTeam(event.headline, teamName: teamName)
    }

    private static func spot(_ position: String) -> String {
        Position(chartKey: position)?.fullName.lowercased() ?? position
    }

    /// What follows the player's name. Nil for a list of designations, which has no one phrase.
    private static func injury(_ designation: String) -> String? {
        switch designation.lowercased() {
        case "": "is off the injury report"
        case "out", "questionable", "doubtful", "probable": "is \(designation.lowercased())"
        case "injured reserve": "is on injured reserve"
        case "physically unable to perform": "is on the physically unable to perform list"
        case "non-football injury": "is on the non-football injury list"
        default: nil
        }
    }

    /// "an elbow injury". Nil for a reason that doesn't read as one in a sentence.
    private static func ailment(_ injury: String) -> String? {
        let word = injury.lowercased()
        return switch word {
        case "concussion": "a concussion"
        case "illness": "an illness"
        case "achilles": "an Achilles injury"
        case "ribs": "a rib injury"
        case "abdomen", "ankle", "elbow", "oblique": "an \(word) injury"
        case "back", "biceps", "calf", "chest", "finger", "foot", "forearm", "groin", "hamstring",
            "hand", "heel", "hip", "knee", "neck", "pectoral", "quadricep", "quadriceps", "shin",
            "shoulder", "thigh", "thumb", "toe", "triceps", "wrist":
            "a \(word) injury"
        default: nil
        }
    }

    private static func squadMove(_ event: TeamEvent) -> String? {
        if FeedRetention.isPracticeSquad(event) {
            return event.type == "cut" ? "Practice squad release" : "Practice squad signing"
        }
        let scope = event.payload.scope?.lowercased() ?? ""
        return event.type == "signing" && scope.hasPrefix("from the practice squad")
            ? "Practice squad promotion" : nil
    }

    private static func move(_ payload: TeamEventPayload, spot: String?, from left: String?)
        -> String?
    {
        guard let name = payload.playerName, let spot else { return nil }
        if let left, left != spot, let new = payload.depthRank {
            return "\(name) moves from \(left) to No. \(new) \(spot)"
        }
        switch (payload.previousDepthRank, payload.depthRank) {
        case (let old?, let new?):
            return "\(name) \(new < old ? "moves up" : "drops") to No. \(new) \(spot)"
        case (nil, let new?): return "\(name) is now No. \(new) \(spot)"
        case (_?, nil): return "\(name) is no longer listed at \(spot)"
        case (nil, nil): return nil
        }
    }

    private static func total(_ payload: TeamEventPayload) -> String? {
        let words = [
            "passing_tds": "passing touchdowns", "passing_yards": "passing yards",
            "receiving_tds": "receiving touchdowns", "receiving_yards": "receiving yards",
            "rushing_tds": "rushing touchdowns", "rushing_yards": "rushing yards",
        ]
        guard let stat = payload.stat.flatMap({ words[$0] }), let value = payload.value
        else { return nil }
        return "\(count(value)) \(stat)"
    }

    /// The claim is only as wide as the seasons it was checked against.
    private static func chase(_ payload: TeamEventPayload) -> String? {
        guard let value = payload.value, let record = payload.record,
            let since = payload.fromSeason
        else { return nil }
        let scope = "most in a season since \(since)"
        if value > record { return capitalized(scope) }
        return value == record ? "Tied for \(scope)" : "\(count(record - value)) short of \(scope)"
    }

    private static func withoutTeam(_ headline: String, teamName: String?) -> String {
        guard let teamName, headline.hasPrefix("\(teamName): ") else { return headline }
        return String(headline.dropFirst(teamName.count + 2))
    }

    private static func count(_ value: Double) -> String {
        Int(value).formatted(.number.locale(Locale(identifier: "en_US")))
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func ordinal(_ n: Int) -> String {
        if (11...13).contains(n % 100) { return "\(n)th" }
        return switch n % 10 {
        case 1: "\(n)st"
        case 2: "\(n)nd"
        case 3: "\(n)rd"
        default: "\(n)th"
        }
    }
}
