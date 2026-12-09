import Testing

@testable import Depth

// Lead and thread selection over ingest signals, and the wording of each kind.

private func signal(
    _ kind: TeamSignal.Kind, score: Double, family: String = "league", games: Int = 12,
    values: [String: Double] = [:], terms: [String: String] = [:],
    numbers: [String: Double] = [:], evidence: [String] = []
) -> TeamSignal {
    TeamSignal(
        kind: kind, family: family, score: score, games: games, values: values, terms: terms,
        numbers: numbers, evidence: evidence)
}

private let cowboysMismatch = signal(
    .profileMismatch, score: 1.68,
    values: [
        "wins": 5, "losses": 7, "ties": 0, "rank": 1, "value": 31.25, "win_pct": 0.4167,
        "tier_wins": 36, "tier_losses": 12, "tier_ties": 0, "weak_link_rank": 31,
        "weak_link_value": 29.25,
    ],
    terms: ["tier": "top", "unit": "points_scored", "weak_link_unit": "points_allowed"],
    evidence: ["points-for", "record", "points-against"])

private let cowboysLopsided = signal(
    .lopsided, score: 2.58,
    values: ["best_rank": 1, "best_value": 31.25, "worst_rank": 31, "worst_value": 29.25],
    terms: ["best_unit": "points_scored", "worst_unit": "points_allowed"],
    evidence: ["points-for", "points-against"])

private let oneScore = signal(
    .oneScore, score: 1.6, games: 5,
    values: [
        "wins": 1, "losses": 4, "ties": 0, "win_pct": 0.2, "overall_win_pct": 0.4167,
        "overall_wins": 5, "overall_losses": 7, "overall_ties": 0,
    ],
    numbers: ["margin": 8], evidence: ["one-score", "record"])

private let bigMove = signal(
    .bigMove, score: 1.55, family: "prior-season",
    values: ["rank": 1, "value": 31.25, "prior_rank": 17, "prior_value": 22.1],
    terms: ["metric": "points_scored"], numbers: ["prior_season": 2025],
    evidence: ["points-for"])

private let scoring = TeamScoringSummary(
    games: 12, pointsPerGame: 31.25, pointsRank: 1, pointsAllowedPerGame: 29.25,
    pointsAllowedRank: 31, rankedTeams: 32)

private func build(
    _ signals: [TeamSignal], season: Int = 2026, isFinal: Bool = false,
    scoring: TeamScoringSummary? = scoring, recordRank: TeamStorylineRecordRank? = nil
) -> TeamStoryline? {
    TeamStorylineBuilder.storyline(
        season: season, signals: signals, scoring: scoring, isFinal: isFinal,
        recordRank: recordRank)
}

// MARK: Selection

@Test func storylineLeadsWithTheHighestScore() throws {
    let story = try #require(build([oneScore, bigMove]))
    #expect(story.lead.kind == .oneScore)
    #expect(story.threads.map(\.kind) == [.bigMove])
}

@Test func storylineMismatchTakesTheLeadFromALopsidedOverTheSameUnits() throws {
    let story = try #require(build([cowboysLopsided, cowboysMismatch, oneScore, bigMove]))
    #expect(story.lead.kind == .profileMismatch)
    // Lopsided repeats the lead's two units, so it is not a thread either.
    #expect(story.threads.map(\.kind) == [.oneScore, .bigMove])
}

@Test func storylineMismatchReplacesACoveredLopsidedInTheThreadsToo() throws {
    let leader = signal(
        .oneScore, score: 3, games: 5,
        values: ["wins": 1, "losses": 4, "overall_win_pct": 0.4167])
    let story = try #require(build([leader, cowboysLopsided, cowboysMismatch]))
    #expect(story.lead.kind == .oneScore)
    #expect(story.threads.map(\.kind) == [.profileMismatch])
}

@Test func storylineReplacingMismatchHoldsTheLopsidedsPlace() throws {
    let between = signal(
        .oneScore, score: 2, games: 8,
        values: ["wins": 2, "losses": 6, "overall_win_pct": 0.4167])
    let story = try #require(build([cowboysLopsided, between, cowboysMismatch]))
    #expect(story.lead.kind == .profileMismatch)
    #expect(story.threads.map(\.kind) == [.oneScore])
}

@Test(arguments: [
    ("top", "points_scored", 1.0, "The league’s top-scoring offense"),
    ("top", "points_scored", 4.0, "A top-five scoring offense"),
    ("top", "points_allowed", 1.0, "The league’s top scoring defense"),
    ("top", "turnover_margin", 1.0, "The league’s top turnover margin"),
    ("bottom", "points_allowed", 32.0, "The league’s worst scoring defense"),
    ("bottom", "points_allowed", 29.0, "A bottom-five scoring defense"),
    ("bottom", "offensive_epa", 32.0, "The league’s worst offense by EPA"),
])
func storylineMismatchSubjectNamesTheEndOfTheLeague(
    tier: String, unit: String, rank: Double, subject: String
) throws {
    let mismatch = signal(
        .profileMismatch, score: 2,
        values: [
            "wins": 6, "losses": 6, "rank": rank, "value": 20, "win_pct": 0.5, "tier_wins": 30,
            "tier_losses": 18,
        ],
        terms: ["tier": tier, "unit": unit])
    let story = try #require(build([mismatch]))
    #expect(story.lead.headline == "\(subject) with an even record.")
}

@Test func storylineKeepsALopsidedAboutOtherUnits() throws {
    let turnovers = signal(
        .lopsided, score: 2.4,
        values: ["best_rank": 2, "best_value": 1.2, "worst_rank": 31, "worst_value": 29.25],
        terms: ["best_unit": "turnover_margin", "worst_unit": "points_allowed"])
    let story = try #require(build([turnovers, cowboysMismatch]))
    #expect(story.lead.kind == .lopsided)
    #expect(story.threads.map(\.kind) == [.profileMismatch])
}

@Test func storylineTakesOneThreadPerFamilyAndAtMostTwo() throws {
    let streak = signal(
        .streak, score: 1.52, family: "early-season", values: ["length": 4],
        terms: ["result": "loss"])
    let expected = signal(
        .recordVsScoring, score: 1.58,
        values: [
            "wins": 5, "losses": 7, "ties": 0, "expected_wins": 6.4, "points_for": 375,
            "points_against": 351,
        ])
    let story = try #require(build([cowboysMismatch, oneScore, expected, bigMove, streak]))
    #expect(story.threads.map(\.kind) == [.oneScore, .bigMove])
}

@Test func storylineDropsATurnoverThreadTheLeadAlreadyCites() throws {
    let mismatch = signal(
        .profileMismatch, score: 2,
        values: [
            "wins": 4, "losses": 8, "rank": 2, "value": 1.1, "win_pct": 0.33, "tier_wins": 35,
            "tier_losses": 13,
        ],
        terms: ["tier": "top", "unit": "turnover_margin"])
    let turnovers = signal(
        .turnoverExtreme, score: 1.9, values: ["margin": 13, "per_game": 1.1, "rank": 2],
        terms: ["tier": "top", "unit": "turnover_margin"])
    let story = try #require(build([mismatch, turnovers]))
    #expect(story.threads.isEmpty)
}

@Test func storylineSkipsASignalMissingTheNumbersItsSentenceNeeds() throws {
    let broken = signal(.profileMismatch, score: 5, terms: ["unit": "points_scored"])
    let story = try #require(build([broken, oneScore]))
    #expect(story.lead.kind == .oneScore)
    #expect(build([broken]) == nil)
    #expect(build([]) == nil)
}

// MARK: Wording

@Test func storylineReadsTheCowboys() throws {
    let story = try #require(
        build(
            [cowboysLopsided, cowboysMismatch, oneScore, bigMove],
            recordRank: TeamStorylineRecordRank(rank: 20, tied: true, games: 12)))
    #expect(story.lead.headline == "The league’s top-scoring offense with a losing record.")
    #expect(
        story.lead.rows == [
            TeamStorylineRow(label: "Points scored", value: "31.2 / game", rank: "1st"),
            TeamStorylineRow(label: "Points allowed", value: "29.2 / game", rank: "31st"),
            TeamStorylineRow(label: "Record", value: "5-7", rank: "T-20th"),
        ])
    #expect(story.lead.note == "Other top-five offenses: 36-12 combined")
    #expect(
        story.threads.map(\.line) == [
            "1-4 in one-score games, 4-3 in the rest", "Scoring offense up from 17th in 2025",
        ])
    #expect(story.scope == "Through 12 games · ranked among 32 teams")
    #expect(story.metricIds.isSuperset(of: ["points-for", "points-against"]))
}

@Test func storylineDropsARecordRankThatCoversOtherGames() throws {
    let story = try #require(
        build(
            [cowboysMismatch], recordRank: TeamStorylineRecordRank(rank: 20, tied: true, games: 13))
    )
    #expect(story.lead.rows.last == TeamStorylineRow(label: "Record", value: "5-7", rank: nil))
}

@Test func storylineReadsTheVikingsInThePastTense() throws {
    let vikings = signal(
        .recordVsScoring, score: 2.4, games: 17,
        values: [
            "wins": 13, "losses": 4, "ties": 0, "expected_wins": 8.3, "points_for": 424,
            "points_against": 427,
        ],
        evidence: ["record", "points-for", "points-against"])
    let story = try #require(
        build([vikings], season: 2022, isFinal: true, scoring: nil))
    #expect(story.lead.headline == "Finished with a winning record despite being outscored.")
    #expect(
        story.lead.rows == [
            TeamStorylineRow(label: "Record", value: "13-4", rank: nil),
            TeamStorylineRow(label: "Points scored", value: "424", rank: nil),
            TeamStorylineRow(label: "Points allowed", value: "427", rank: nil),
            TeamStorylineRow(label: "Wins the scoring pointed to", value: "8.3", rank: nil),
        ])
    #expect(story.scope == "2022 regular season, final · ranked among 32 teams")
}

@Test(arguments: [
    (false, "The league’s top-scoring offense with a losing record."),
    (true, "The league’s top-scoring offense that finished with a losing record."),
])
func storylineMismatchTense(isFinal: Bool, headline: String) throws {
    let story = try #require(build([cowboysMismatch], isFinal: isFinal))
    #expect(story.lead.headline == headline)
}

@Test func storylineNamesABottomUnitThatWins() throws {
    let mismatch = signal(
        .profileMismatch, score: 2,
        values: [
            "wins": 8, "losses": 4, "rank": 30, "value": 27.5, "win_pct": 0.667, "tier_wins": 14,
            "tier_losses": 34,
        ],
        terms: ["tier": "bottom", "unit": "points_allowed"])
    let story = try #require(build([mismatch]))
    #expect(story.lead.headline == "A bottom-five scoring defense with a winning record.")
    #expect(story.lead.note == "Other bottom-five defenses: 14-34 combined")
}

@Test func storylineDoesNotCallAWinningRecordLosing() throws {
    let mismatch = signal(
        .profileMismatch, score: 2,
        values: [
            "wins": 7, "losses": 5, "rank": 2, "value": 30, "win_pct": 0.583, "tier_wins": 44,
            "tier_losses": 4,
        ],
        terms: ["tier": "top", "unit": "points_scored"])
    let story = try #require(build([mismatch]))
    #expect(story.lead.headline == "A top-five scoring offense, but only 7-5.")
}

private let headlineCases: [(TeamSignal, String, String)] = [
    (
        signal(
            .lopsided, score: 2,
            values: ["best_rank": 1, "best_value": 31, "worst_rank": 31, "worst_value": 29],
            terms: ["best_unit": "points_scored", "worst_unit": "points_allowed"]),
        "Ranks 1st in points scored and 31st in points allowed.",
        "Ranked 1st in points scored and 31st in points allowed."
    ),
    (
        oneScore, "1-4 in one-score games, 4-3 in the rest.",
        "Went 1-4 in one-score games and 4-3 in the rest."
    ),
    (
        signal(
            .oneScore, score: 2, games: 5,
            values: ["wins": 1, "losses": 4, "ties": 0, "overall_win_pct": 0.4167]),
        "1-4 in one-score games.", "Went 1-4 in one-score games."
    ),
    (
        signal(
            .turnoverExtreme, score: 2, values: ["margin": -14, "per_game": -1.2, "rank": 31],
            terms: ["tier": "bottom"]),
        "A bottom-three turnover margin.", "Finished with a bottom-three turnover margin."
    ),
    (
        bigMove, "Scoring offense up from 17th in 2025 to 1st.",
        "Scoring offense rose from 17th in 2025 to 1st."
    ),
    (
        signal(
            .bigMove, score: 2,
            values: [
                "rank": 31, "tied": 1, "value": 0.083, "prior_rank": 9, "prior_tied": 0,
                "prior_value": 0.647, "wins": 1, "losses": 11, "ties": 0, "prior_wins": 11,
                "prior_losses": 6, "prior_ties": 0,
            ],
            terms: ["metric": "win_pct"], numbers: ["prior_season": 2025]),
        "1-11, down from 11-6 in 2025.", "Finished 1-11, down from 11-6 in 2025."
    ),
    (
        signal(
            .bigMove, score: 2,
            values: ["rank": 28, "value": 27, "prior_rank": 4, "prior_value": 18],
            terms: ["metric": "points_allowed"], numbers: ["prior_season": 2025]),
        "Scoring defense down from 4th in 2025 to 28th.",
        "Scoring defense fell from 4th in 2025 to 28th."
    ),
    (
        signal(
            .trajectory, score: 2,
            values: [
                "early_wins": 7, "early_losses": 2, "early_point_diff_per_game": 6,
                "recent_wins": 0, "recent_losses": 3, "recent_point_diff_per_game": -11,
            ],
            numbers: ["recent_games": 3]),
        "7-2 early, 0-3 over the last 3 games.", "Started 7-2 and closed 0-3."
    ),
    (
        signal(.streak, score: 2, values: ["length": 5], terms: ["result": "win"]),
        "5 straight wins.", "Ended with 5 straight wins."
    ),
]

@Test(arguments: headlineCases)
func storylineHeadlinePerKind(signal: TeamSignal, current: String, final: String) throws {
    #expect(try #require(build([signal])).lead.headline == current)
    #expect(try #require(build([signal], isFinal: true)).lead.headline == final)
}

@Test func storylineScopeTakesGamesFromScoringNotTheOneScoreSample() throws {
    #expect(
        try #require(build([oneScore])).scope == "Through 12 games · ranked among 32 teams")
    #expect(
        try #require(build([cowboysMismatch], scoring: nil)).scope
            == "Through 12 games · ranked among 32 teams")
    #expect(
        try #require(build([oneScore], scoring: nil)).scope == "Ranked among 32 teams")
}

@Test func storylineRecordMoveShowsRecordsAndSharedRanks() throws {
    let move = signal(
        .bigMove, score: 2, family: "prior-season",
        values: [
            "rank": 31, "tied": 1, "value": 0.083, "prior_rank": 9, "prior_tied": 0,
            "prior_value": 0.647, "wins": 1, "losses": 11, "ties": 0, "prior_wins": 11,
            "prior_losses": 6, "prior_ties": 0,
        ],
        terms: ["metric": "win_pct"], numbers: ["prior_season": 2025])
    let story = try #require(build([move]))
    #expect(
        story.lead.rows == [
            TeamStorylineRow(label: "Record, 2026", value: "1-11", rank: "T-31st"),
            TeamStorylineRow(label: "Record, 2025", value: "11-6", rank: "9th"),
        ])
    #expect(story.threads.isEmpty)
}

@Test func storylineDropsARecordMoveWithoutRecords() {
    let move = signal(
        .bigMove, score: 2,
        values: ["rank": 31, "value": 0.083, "prior_rank": 9, "prior_value": 0.647],
        terms: ["metric": "win_pct"], numbers: ["prior_season": 2025])
    #expect(build([move]) == nil)
}

@Test func storylineSkipsAThreadThatRestatesTheLeadsRank() throws {
    let move = signal(
        .bigMove, score: 2.08, family: "prior-season",
        values: ["rank": 1, "value": 0.92, "prior_rank": 31, "prior_value": -0.71],
        terms: ["metric": "turnover_margin"], numbers: ["prior_season": 2025])
    let extreme = signal(
        .turnoverExtreme, score: 1.88, values: ["margin": 11, "per_game": 0.92, "rank": 1],
        terms: ["tier": "top", "unit": "turnover_margin"])
    let moveLed = try #require(build([move, extreme]))
    #expect(moveLed.lead.headline == "Turnover margin up from 31st in 2025 to 1st.")
    #expect(moveLed.threads.isEmpty)

    // Led by the extreme instead, the move still adds last season's rank.
    let leading = signal(
        .turnoverExtreme, score: 3, values: ["margin": 11, "per_game": 0.92, "rank": 1],
        terms: ["tier": "top", "unit": "turnover_margin"])
    #expect(
        try #require(build([leading, move])).threads.map(\.line)
            == ["Turnover margin up from 31st in 2025"])
}

@Test func storylineWordingNeverClaimsACause() {
    let recordVsScoring = [(8, 4, 250, 290), (4, 8, 290, 250), (9, 3, 300, 250), (3, 9, 250, 300)]
        .map { wins, losses, scored, allowed in
            signal(
                .recordVsScoring, score: 2,
                values: [
                    "wins": Double(wins), "losses": Double(losses), "expected_wins": 6,
                    "points_for": Double(scored), "points_against": Double(allowed),
                ])
        }
    let signals =
        headlineCases.map(\.0) + recordVsScoring + [
            cowboysMismatch, cowboysLopsided, oneScore, bigMove,
        ]
    for signal in signals {
        for isFinal in [false, true] {
            guard let story = build([signal], isFinal: isFinal) else { continue }
            let phrases = [story.lead] + story.threads
            for phrase in phrases {
                assertNeutral(phrase.headline, "headline")
                assertNeutral(phrase.line, "line")
                phrase.note.map { assertNeutral($0, "note") }
                for row in phrase.rows { assertNeutral(row.label, "row") }
            }
        }
    }
}
