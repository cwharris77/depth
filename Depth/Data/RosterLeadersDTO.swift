import Foundation

// The wire shape of `v1/players/season-totals/{season}.json`: every player's regular-season
// passing, rushing and receiving totals for one season, keyed by ESPN id (the id a current
// `players` row carries). Each player is an array in `fields` order, which keeps the file
// small. RosterLeadersMapper filters it to one team's roster.

struct SeasonLeadersFileDTO: Decodable, Equatable {
    let season: Int
    let fields: [String]
    let players: [String: [Double]]

    /// A player's total for one field, or nil when the file doesn't carry that field.
    func total(_ field: String, in line: [Double]) -> Int? {
        guard let index = fields.firstIndex(of: field), line.indices.contains(index) else {
            return nil
        }
        return Int(line[index].rounded())
    }
}
