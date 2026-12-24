import Foundation

/// One card of a player's deck: a stay with a team (or, with no stats yet, just the team).
struct PlayerCardModel: Identifiable {
    let id: String
    let team: Team?
    let teamAbbrev: String
    let jersey: JerseyColors?
    /// The team the player is on now. Its card carries no team strip.
    let isCurrent: Bool
    let stint: PlayerTeamStint?
    /// The photo and number to print. A past stay has only what its own roster gave, since the
    /// player's current photo shows another team's jersey.
    var photoUrl: String? = nil
    var number: Int? = nil

    var teamName: String { team?.name ?? teamAbbrev }

    /// "2024", "2021–22", or nil with no season played there yet.
    var shortYears: String? {
        guard let stint else { return nil }
        return stint.firstSeason == stint.lastSeason
            ? "\(stint.firstSeason)"
            : "\(stint.firstSeason)–\(String(stint.lastSeason).suffix(2))"
    }
}

/// One season of a player on a team's roster, for the photo and number of that stay's card.
struct PlayerRosterSeason: Equatable, Sendable {
    let teamId: String
    let season: Int
    let number: Int?
    let photoUrl: String?
}

enum PlayerDeck {
    /// The current team's card first, then older stays newest first. A player with no team
    /// leads with the stay they last played.
    static func cards(
        player: Player, team: Team?, kitColors: JerseyColors?, standing: PlayerRosterStanding,
        stats: [PlayerSeasonStats], teamsByAbbrev: [String: Team],
        rosterSeasons: [PlayerRosterSeason] = []
    ) -> [PlayerCardModel] {
        var stints = PlayerTeamStint.stints(from: stats)
        var cards: [PlayerCardModel] = []
        if standing != .noTeam, let team {
            let current = stints.first?.teamAbbrev == team.abbrev ? stints.removeFirst() : nil
            cards.append(
                PlayerCardModel(
                    id: "current-\(team.id)", team: team, teamAbbrev: team.abbrev,
                    jersey: kitColors ?? team.colors.jersey, isCurrent: true, stint: current,
                    photoUrl: player.photoUrl, number: player.number))
        }
        for stint in stints {
            let past = teamsByAbbrev[stint.teamAbbrev]
            let printed = rosterSeason(for: stint, team: past, in: rosterSeasons)
            // A player with no team was last photographed with the team they last played for.
            let isLast = cards.isEmpty
            cards.append(
                PlayerCardModel(
                    id: stint.id, team: past, teamAbbrev: stint.teamAbbrev,
                    jersey: past?.colors.jersey, isCurrent: false, stint: stint,
                    photoUrl: printed?.photoUrl ?? (isLast ? player.photoUrl : nil),
                    number: printed?.number ?? (isLast ? player.number : nil)))
        }
        if cards.isEmpty, let team {
            cards.append(
                PlayerCardModel(
                    id: "last-\(team.id)", team: team, teamAbbrev: team.abbrev,
                    jersey: kitColors ?? team.colors.jersey, isCurrent: false, stint: nil,
                    photoUrl: player.photoUrl, number: player.number))
        }
        return cards
    }

    /// The newest season of a stay that has a photo; without one, the newest on the roster,
    /// which still gives the card its number.
    static func rosterSeason(
        for stint: PlayerTeamStint, team: Team?, in seasons: [PlayerRosterSeason]
    ) -> PlayerRosterSeason? {
        guard let team else { return nil }
        let stay = seasons.filter {
            $0.teamId == team.id && (stint.firstSeason...stint.lastSeason).contains($0.season)
        }.sorted { $0.season > $1.season }
        return stay.first { $0.photoUrl != nil } ?? stay.first
    }
}

enum PlayerNameKey {
    /// Matches one player across sources that format a name differently: case, punctuation
    /// and generational suffixes are ignored ("Gardner Minshew II" and "Gardner Minshew",
    /// "D.J. Ivey" and "DJ Ivey").
    static func key(_ name: String) -> String { words(name).joined() }

    private static func words(_ name: String) -> [String] {
        let suffixes: Set<String> = ["jr", "sr", "ii", "iii", "iv"]
        let words = name.lowercased()
            .replacingOccurrences(of: ",", with: " ")
            .split(separator: " ")
            .map { $0.filter(\.isLetter) }
            .filter { !$0.isEmpty }
        return words.count > 1 ? words.filter { !suffixes.contains($0) } : words
    }

    /// A PostgREST `ilike` pattern matching every way this name might be written, and some
    /// others: check the results with `key`. Holds only ASCII letters and `*`, so it is safe
    /// inside an `or` filter. Nil when the name has too few letters to narrow anything.
    static func pattern(_ name: String) -> String? {
        let runs = words(name).flatMap {
            $0.split { !($0.isASCII && $0.isLetter) }.map(String.init)
        }
        guard runs.joined().count >= 4 else { return nil }
        return "*" + runs.joined(separator: "*") + "*"
    }
}
