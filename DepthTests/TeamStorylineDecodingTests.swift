import Foundation
import Testing

@testable import Depth

// `derived.scoring` and `derived.signals` are optional additions to the team file: anything this
// build can't read is skipped, never a decode failure.

private func history(_ derived: String) throws -> TeamStatHistory {
    let json = #"{"seasons":[{"season":2026,"derived":\#(derived)}]}"#
    return TeamStatFilesMapper.map(
        try JSONDecoder().decode(TeamSeasonsFileDTO.self, from: Data(json.utf8)))
}

private let mismatchJSON = """
    {"comparison":{"tier":"top","tier_size":5,"unit":"points_scored",
      "weak_link_unit":"points_allowed"},
     "evidence":["points-for","record","points-against"],"family":"league","games":12,
     "kind":"profile-mismatch","score":1.68,"added_later":true,
     "values":{"losses":7,"rank":1,"value":31.25,"wins":5}}
    """

@Test func teamFileDecodesScoringAndSignals() throws {
    let season = try #require(
        try history(
            """
            {"scoring":{"games":12,"points_allowed_per_game":29.25,"points_allowed_rank":31,
              "points_per_game":31.25,"points_rank":1,"ranked_teams":32},
             "signals":[\(mismatchJSON)]}
            """
        ).season(2026))

    let scoring = try #require(season.scoring)
    #expect(scoring.games == 12)
    #expect(scoring.pointsPerGame == 31.25)
    #expect(scoring.pointsAllowedRank == 31)
    #expect(scoring.rankedTeams == 32)

    let signal = try #require(season.signals.first)
    #expect(signal.kind == .profileMismatch)
    #expect(signal.family == "league")
    #expect(signal.score == 1.68)
    #expect(signal.games == 12)
    #expect(signal.values["value"] == 31.25)
    #expect(signal.terms["weak_link_unit"] == "points_allowed")
    #expect(signal.numbers["tier_size"] == 5)
    #expect(signal.evidence == ["points-for", "record", "points-against"])
}

@Test func teamFileSkipsUnknownAndMalformedSignals() throws {
    let season = try #require(
        try history(
            """
            {"signals":[
              {"kind":"something-new","family":"league","score":9,"games":12,
               "values":{},"comparison":{"nested":{"a":1}},"evidence":[]},
              {"kind":"streak","score":"high"},
              7,
              \(mismatchJSON)]}
            """
        ).season(2026))
    #expect(season.signals.map(\.kind) == [.profileMismatch])
}

@Test func teamFileWithoutSignalsOrWithUnreadableOnesStillDecodes() throws {
    let absent = try #require(try history("{}").season(2026))
    #expect(absent.signals.isEmpty)
    #expect(absent.scoring == nil)

    let wrongShape = try #require(
        try history(#"{"games":3,"scoring":"n/a","signals":{"kind":"streak"}}"#).season(2026))
    #expect(wrongShape.signals.isEmpty)
    #expect(wrongShape.scoring == nil)
}

@Test func decodesFactorsAndScoringAdditions() throws {
    let json = """
        {"seasons":[{"season":2026,"games":[],"derived":{"games":13,
          "scoring":{"games":13,"points_per_game":19.0,"points_rank":24,"points_allowed_per_game":17.1,
            "points_allowed_rank":2,"points_allowed_rank_tied":1,"ranked_teams":32,
            "turnover_margin_per_game":-0.6,"turnover_margin_rank":27,
            "results":[{"week":1,"points_for":20,"points_against":10}]},
          "factors":[
            {"kind":"qb-starts","player":{"espn_id":"1","name":"Drew Lock"},"weeks":[6,7,8],
             "values":{"starts":3,"wins":1,"losses":2,"ties":0,"opponent_wins":10,"opponent_losses":29,"opponent_ties":0}},
            {"kind":"absent-leader","player":{"espn_id":"2","name":"Kenneth Walker III"},"stat":"rushing_yards","values":{"prior_value":1027}},
            {"kind":"coordinator-change","values":{}},
            {"kind":"qb-starts","player":{"espn_id":"3"}}
          ]}}]}
        """
    let file = try JSONDecoder().decode(TeamSeasonsFileDTO.self, from: Data(json.utf8))
    let season = try #require(TeamStatFilesMapper.map(file).season(2026))
    #expect(season.scoring?.turnoverMarginRank == 27)
    #expect(season.scoring?.pointsAllowedRankTied == true)
    #expect(season.scoring?.results == [TeamGameResult(week: 1, pointsFor: 20, pointsAgainst: 10)])
    // The unknown kind and the malformed qb-starts are skipped, not fatal.
    #expect(season.factors.count == 2)
    guard case .quarterbackStarts(let lock) = season.factors[0] else {
        Issue.record("kind"); return
    }
    #expect(lock.starts == 3 && lock.opponentLosses == 29)
}

@Test func decodesAFileWithoutFactors() throws {
    let json = #"{"seasons":[{"season":2024,"games":[],"derived":{"games":17}}]}"#
    let file = try JSONDecoder().decode(TeamSeasonsFileDTO.self, from: Data(json.utf8))
    #expect(TeamStatFilesMapper.map(file).season(2024)?.factors == [])
}
