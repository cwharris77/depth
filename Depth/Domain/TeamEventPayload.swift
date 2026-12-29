import Foundation

/// The structured facts behind an event's text. Every field is optional and decoded on
/// its own, so a missing key, a value of an unexpected type, or a payload written by a
/// newer server leaves the other fields intact instead of failing the whole event.
struct TeamEventPayload: Sendable, Equatable, Decodable {
    var position: String?
    var direction: String?
    var stat: String?
    var value: Double?
    var record: Double?
    var broken: Bool?
    var rank: Int?
    var season: Int?
    var week: Int?
    var fromSeason: Int?
    var playerName: String?
    var designation: String?
    /// The starter a `starter_availability` event is about.
    var starterId: String?
    var replacementId: String?
    var replacementName: String?
    /// Who held the spot before a `starter_change`.
    var previousPlayerId: String?
    var previousPlayerName: String?
    /// Where a `depth_change` put the player and where he was. Nil when he wasn't listed.
    var depthRank: Int?
    var previousDepthRank: Int?
    /// What is hurt, "Knee", and the day ESPN expects the player back, "2027-01-10".
    var injury: String?
    var returnsOn: String?
    /// The other club in a trade, and what the event's own team got and gave up.
    var otherTeamId: String?
    var received: String?
    var sent: String?
    /// "4× Pro Bowl" or "All-Pro", on a star's absence.
    var honor: String?
    /// Seasons a traded player spent with the other club.
    var seasonsThere: Int?
    /// Whether the player is a star, which ranks league news.
    var isStar: Bool?
    /// The rest of a signing or cut's sentence, "to the practice squad".
    var scope: String?

    static let empty = TeamEventPayload()

    enum CodingKeys: String, CodingKey {
        case position, direction, stat, value, record, broken, rank, season, week
        case designation
        case fromSeason = "from_season"
        case playerName = "player_name"
        case starterId = "starter_id"
        case replacementId = "replacement_id"
        case replacementName = "replacement_name"
        case previousPlayerId = "previous_player_id"
        case previousPlayerName = "previous_player_name"
        case depthRank = "depth_rank"
        case previousDepthRank = "previous_depth_rank"
        case injury, received, sent, honor, scope
        case isStar = "star"
        case seasonsThere = "seasons_there"
        case returnsOn = "returns_on"
        case otherTeamId = "other_team_id"
    }

    init() {}

    init(from decoder: any Decoder) throws {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else { return }
        position = try? container.decode(String.self, forKey: .position)
        direction = try? container.decode(String.self, forKey: .direction)
        stat = try? container.decode(String.self, forKey: .stat)
        value = try? container.decode(Double.self, forKey: .value)
        record = try? container.decode(Double.self, forKey: .record)
        broken = try? container.decode(Bool.self, forKey: .broken)
        rank = try? container.decode(Int.self, forKey: .rank)
        season = try? container.decode(Int.self, forKey: .season)
        week = try? container.decode(Int.self, forKey: .week)
        fromSeason = try? container.decode(Int.self, forKey: .fromSeason)
        playerName = try? container.decode(String.self, forKey: .playerName)
        designation = try? container.decode(String.self, forKey: .designation)
        starterId = try? container.decode(String.self, forKey: .starterId)
        replacementId = try? container.decode(String.self, forKey: .replacementId)
        replacementName = try? container.decode(String.self, forKey: .replacementName)
        previousPlayerId = try? container.decode(String.self, forKey: .previousPlayerId)
        previousPlayerName = try? container.decode(String.self, forKey: .previousPlayerName)
        depthRank = try? container.decode(Int.self, forKey: .depthRank)
        previousDepthRank = try? container.decode(Int.self, forKey: .previousDepthRank)
        injury = try? container.decode(String.self, forKey: .injury)
        returnsOn = try? container.decode(String.self, forKey: .returnsOn)
        otherTeamId = try? container.decode(String.self, forKey: .otherTeamId)
        received = try? container.decode(String.self, forKey: .received)
        sent = try? container.decode(String.self, forKey: .sent)
        honor = try? container.decode(String.self, forKey: .honor)
        seasonsThere = try? container.decode(Int.self, forKey: .seasonsThere)
        isStar = try? container.decode(Bool.self, forKey: .isStar)
        scope = try? container.decode(String.self, forKey: .scope)
    }
}
