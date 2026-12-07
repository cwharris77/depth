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
