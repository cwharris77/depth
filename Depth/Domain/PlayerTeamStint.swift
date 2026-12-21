import Foundation

/// One uninterrupted stay with a team, built from a player's regular-season rows. A return to
/// a team after time elsewhere is a separate stint, so a long stay is never split.
struct PlayerTeamStint: Hashable, Identifiable {
    let teamAbbrev: String
    let firstSeason: Int
    let lastSeason: Int
    /// The stint's regular-season rows, oldest first.
    let seasons: [PlayerSeasonStats]

    var id: String { "\(teamAbbrev)-\(firstSeason)" }

    /// "2024" for a single year, "2019–2021" for a longer stay.
    var yearsLabel: String {
        firstSeason == lastSeason ? "\(firstSeason)" : "\(firstSeason)–\(lastSeason)"
    }

    /// Stints newest first, the order the deck shows them. Seasons with no games and rows
    /// without a team are skipped; a midseason trade puts that season on both teams' stays.
    static func stints(from stats: [PlayerSeasonStats]) -> [PlayerTeamStint] {
        let played = stats.filter {
            $0.seasonType == .regular && $0.hasPlayedGames && ($0.teamAbbrev?.isEmpty == false)
        }
        let bySeason = Dictionary(grouping: played, by: \.season)
        var runs: [(abbrev: String, rows: [PlayerSeasonStats])] = []
        for season in bySeason.keys.sorted() {
            let rows = bySeason[season] ?? []
            for row in rows {
                guard let abbrev = row.teamAbbrev else { continue }
                if let last = runs.last, last.abbrev == abbrev {
                    runs[runs.count - 1].rows.append(row)
                } else {
                    runs.append((abbrev, [row]))
                }
            }
        }
        return runs.reversed().compactMap { run in
            guard let first = run.rows.first, let last = run.rows.last else { return nil }
            return PlayerTeamStint(
                teamAbbrev: run.abbrev, firstSeason: first.season, lastSeason: last.season,
                seasons: run.rows)
        }
    }
}
