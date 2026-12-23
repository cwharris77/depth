import Testing

@testable import Depth

@Suite struct FieldPaintingTests {
    @Test func offenseFacesAnEndZoneAndDefenseHasOneBehindTheLine() {
        let offense = FieldPainting(unit: .offense)
        #expect(offense.goalYards == -10)
        #expect(offense.showsEndZone)
        let defense = FieldPainting(unit: .defense)
        #expect(defense.goalYards == 5)
        #expect(defense.showsEndZone)
        #expect(!FieldPainting(unit: .special).showsEndZone)
    }

    @Test func offenseAndSpecialTeamsLineUpOnANumberedLine() {
        #expect(FieldPainting(unit: .offense).number(yardsFromLine: 0) == 10)
        #expect(FieldPainting(unit: .special).number(yardsFromLine: 0) == 30)
    }

    @Test func defenseCountsUpAwayFromTheGoalLineBelowIt() {
        let defense = FieldPainting(unit: .defense)
        // The line of scrimmage is the 5, so the numbers sit five yards behind it and on.
        #expect(defense.number(yardsFromLine: 0) == nil)
        #expect(defense.number(yardsFromLine: -5) == 10)
        #expect(defense.number(yardsFromLine: -15) == 20)
        #expect(defense.arrowPointsUp(yardsFromLine: -5) == false)
        #expect(defense.arrowPointsUp(yardsFromLine: -55) == true)
        #expect(defense.drawsLine(yardsFromLine: 5))
        #expect(!defense.drawsLine(yardsFromLine: 10))
    }

    @Test func numbersAreOnlyOnTheTensCountedFromTheNearerGoalLine() {
        let offense = FieldPainting(unit: .offense)
        // The line of scrimmage is the 10; five yards behind it is the 15, then the 20.
        #expect(offense.number(yardsFromLine: 0) == 10)
        #expect(offense.number(yardsFromLine: 5) == nil)
        #expect(offense.number(yardsFromLine: 10) == 20)
        #expect(offense.number(yardsFromLine: -10) == nil)
        // Past midfield the count comes back down: 60 yards from the goal is the 40.
        #expect(offense.number(yardsFromLine: 50) == 40)
        #expect(offense.number(yardsFromLine: 40) == 50)
    }

    @Test func arrowsPointToTheNearerGoalLine() {
        let offense = FieldPainting(unit: .offense)
        #expect(offense.arrowPointsUp(yardsFromLine: 10) == true)
        #expect(offense.arrowPointsUp(yardsFromLine: 40) == nil)
        #expect(offense.arrowPointsUp(yardsFromLine: 50) == false)
    }

    @Test func linesRunEveryFiveYardsAndStopAtTheGoalLine() {
        let offense = FieldPainting(unit: .offense)
        #expect(offense.drawsLine(yardsFromLine: -10))
        #expect(offense.drawsLine(yardsFromLine: -5))
        #expect(offense.drawsLine(yardsFromLine: 5))
        #expect(!offense.drawsLine(yardsFromLine: 3))
        #expect(!offense.drawsLine(yardsFromLine: -15))
    }
}
