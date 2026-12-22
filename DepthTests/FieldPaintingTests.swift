import Testing

@testable import Depth

@Suite struct FieldPaintingTests {
    @Test func offenseFacesAGoalLineTenYardsAhead() {
        let offense = FieldPainting(unit: .offense)
        #expect(offense.goalYardsAhead == 10)
        #expect(FieldPainting(unit: .defense).goalYardsAhead == 25)
        #expect(FieldPainting(unit: .special).goalYardsAhead == 25)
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
