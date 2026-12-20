/// Where a player was drafted. `pick` is the overall pick number.
struct DraftPick: Codable, Hashable, Sendable {
    let season: Int
    let round: Int?
    let pick: Int?
    let teamAbbrev: String?

    enum CodingKeys: String, CodingKey {
        case season, round, pick
        case teamAbbrev = "team_abbrev"
    }
}
