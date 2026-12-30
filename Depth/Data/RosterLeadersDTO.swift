import Foundation

// The wire shape of `v1/players/leaders/{season}.json`: every player's regular-season
// passing, rushing and receiving totals for one season, keyed by ESPN id (the id a current
// `players` row carries). RosterLeadersMapper filters it to one team's roster.

struct SeasonLeadersFileDTO: Decodable, Equatable {
    let season: Int
    let players: [String: StatLineDTO]
}
