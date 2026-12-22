import Testing

@testable import Depth

struct UniformStatsTests {
    @Test func lensesShowBallSecurityOnlyInTheUniformLook() {
        #expect(!TeamStatsLens.visible(uniformLook: false).contains(.ballSecurity))
        #expect(TeamStatsLens.visible(uniformLook: true).contains(.ballSecurity))
        #expect(TeamStatsLens.visible(uniformLook: true).count == TeamStatsLens.allCases.count)
    }

    @Test func labelsReadInSentenceCaseWithAcronymsKept() {
        #expect(UniformStatRow.sentenceCase("PASS EPA") == "Pass EPA")
        #expect(UniformStatRow.sentenceCase("QB HITS / GM") == "QB hits a game")
        #expect(UniformStatRow.sentenceCase("INTS THROWN") == "INTs thrown")
        #expect(UniformStatRow.sentenceCase("OFFENSIVE LINE") == "Offensive line")
    }

    @Test func wholeNumbersGetThousandsSeparators() {
        #expect(UniformStatRow.grouped("4063") == "4,063")
        #expect(UniformStatRow.grouped("483") == "483")
        #expect(UniformStatRow.grouped("+68.3") == "+68.3")
        #expect(UniformStatRow.grouped("41/48") == "41/48")
    }
}
