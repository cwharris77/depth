import Foundation

/// Where a depth-chart field's painted goal line sits and which yard lines carry numbers.
/// Pure geometry so it can be tested without a view.
struct FieldPainting: Equatable, Sendable {
    /// Yards from the line of scrimmage to the goal line the unit is facing. The offense is
    /// shown at the 10 so the end zone is in frame; the defense and special teams are shown
    /// at the 25, where their windows stay on the field.
    let goalYardsAhead: Int

    init(unit: Unit) {
        goalYardsAhead = unit == .offense ? 10 : 25
    }

    /// Yards from the goal line to a line `yards` from the line of scrimmage (positive is the
    /// offense's side, which is down the card).
    func yardsFromGoal(yardsFromLine yards: Int) -> Int { goalYardsAhead + yards }

    /// The painted number on a line: 10 through 50, only on the tens, counted from the nearer
    /// goal line. Nil on every other line.
    func number(yardsFromLine yards: Int) -> Int? {
        let d = yardsFromGoal(yardsFromLine: yards)
        guard d >= 10, d <= 90, d % 10 == 0 else { return nil }
        return min(d, 100 - d)
    }

    /// True when the nearer goal line is the one at the top of the card, false when it is the
    /// bottom one, nil at midfield.
    func arrowPointsUp(yardsFromLine yards: Int) -> Bool? {
        let d = yardsFromGoal(yardsFromLine: yards)
        if d == 50 { return nil }
        return d < 50
    }

    /// Whether a line (full width, every five yards) is drawn: on the field, not in the end
    /// zone.
    func drawsLine(yardsFromLine yards: Int) -> Bool {
        let d = yardsFromGoal(yardsFromLine: yards)
        return d >= 0 && d % 5 == 0
    }
}
