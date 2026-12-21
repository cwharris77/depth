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
    /// The player's headshot from this stay, when one was found; the card falls back to the
    /// player's current photo.
    var photoUrl: String? = nil

    var teamName: String { team?.name ?? teamAbbrev }

    /// "Vikings 2024", the strip's text and the season row's text.
    var stripText: String {
        guard let stint else { return teamName }
        return "\(teamName) \(stint.yearsLabel)"
    }
}

enum PlayerDeck {
    /// The current team's card first, then older stays newest first. A player with no team
    /// leads with the stay they last played.
    static func cards(
        player: Player, team: Team?, kitColors: JerseyColors?, standing: PlayerRosterStanding,
        stats: [PlayerSeasonStats], teamsByAbbrev: [String: Team],
        photosByStint: [String: String] = [:]
    ) -> [PlayerCardModel] {
        var stints = PlayerTeamStint.stints(from: stats)
        var cards: [PlayerCardModel] = []
        if standing != .noTeam, let team {
            let current = stints.first?.teamAbbrev == team.abbrev ? stints.removeFirst() : nil
            cards.append(
                PlayerCardModel(
                    id: "current-\(team.id)", team: team, teamAbbrev: team.abbrev,
                    jersey: kitColors ?? team.colors.jersey, isCurrent: true, stint: current))
        }
        for stint in stints {
            let past = teamsByAbbrev[stint.teamAbbrev]
            cards.append(
                PlayerCardModel(
                    id: stint.id, team: past, teamAbbrev: stint.teamAbbrev,
                    jersey: past?.colors.jersey, isCurrent: false, stint: stint,
                    photoUrl: photosByStint[stint.id]))
        }
        if cards.isEmpty, let team {
            cards.append(
                PlayerCardModel(
                    id: "last-\(team.id)", team: team, teamAbbrev: team.abbrev,
                    jersey: kitColors ?? team.colors.jersey, isCurrent: false, stint: nil))
        }
        return cards
    }
}
