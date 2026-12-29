import Foundation

struct PostgameStoryDTO: Decodable {
    struct Card: Decodable {
        struct Row: Decodable {
            let label: String
            let value: String
            let highlight: Bool?
        }

        let title: String
        let rows: [Row]
    }

    let gameId: String
    let week: Int
    let teamId: String
    let awayTeamId: String
    let homeTeamId: String
    let awayScore: Int
    let homeScore: Int
    let headline: String
    let body: String
    let card: Card?
    let sourceLine: String
    let publishedAt: String

    static let columns =
        "game_id, week, team_id, away_team_id, home_team_id, away_score, home_score, headline, body, card, source_line, published_at"

    enum CodingKeys: String, CodingKey {
        case week, headline, body, card
        case gameId = "game_id"
        case teamId = "team_id"
        case awayTeamId = "away_team_id"
        case homeTeamId = "home_team_id"
        case awayScore = "away_score"
        case homeScore = "home_score"
        case sourceLine = "source_line"
        case publishedAt = "published_at"
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        gameId = try values.decode(String.self, forKey: .gameId)
        week = try values.decode(Int.self, forKey: .week)
        teamId = try values.decode(String.self, forKey: .teamId)
        awayTeamId = try values.decode(String.self, forKey: .awayTeamId)
        homeTeamId = try values.decode(String.self, forKey: .homeTeamId)
        awayScore = try values.decode(Int.self, forKey: .awayScore)
        homeScore = try values.decode(Int.self, forKey: .homeScore)
        headline = try values.decode(String.self, forKey: .headline)
        body = try values.decode(String.self, forKey: .body)
        // The story still reads without its table.
        card = try? values.decode(Card.self, forKey: .card)
        sourceLine = try values.decode(String.self, forKey: .sourceLine)
        publishedAt = try values.decode(String.self, forKey: .publishedAt)
    }

    /// Nil when the publish time can't be read, which leaves the story out.
    func toDomain() -> PostgameStory? {
        let styles = [
            Date.ISO8601FormatStyle(includingFractionalSeconds: true),
            Date.ISO8601FormatStyle(),
        ]
        guard let date = styles.lazy.compactMap({ try? Date(publishedAt, strategy: $0) }).first
        else { return nil }
        return PostgameStory(
            id: gameId, week: week, teamId: teamId,
            away: .init(teamId: awayTeamId, score: awayScore),
            home: .init(teamId: homeTeamId, score: homeScore),
            headline: headline, body: body,
            card: card.map { card in
                .init(
                    title: card.title,
                    rows: card.rows.map {
                        .init(label: $0.label, value: $0.value, highlight: $0.highlight ?? false)
                    })
            },
            sourceLine: sourceLine, publishedAt: date)
    }
}
