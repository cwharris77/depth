import Foundation

/// Where a depth-chart field's painted goal line sits and which yard lines carry numbers.
/// Pure geometry so it can be tested without a view, and shared by the chart and the
/// true-scale field so both show the same piece of the field.
///
/// `yards` is always measured from the line of scrimmage, positive down the card (the
/// offense's side).
struct FieldPainting: Equatable, Sendable {
    /// Yards from the line of scrimmage to the goal line this field is framed on. Always a
    /// multiple of ten, so the line of scrimmage itself carries a number.
    let lineOfScrimmage: Int
    /// True when that goal line is up the card, false when it is down the card.
    let goalIsAbove: Bool
    /// Whether the end zone past that goal line is part of the picture.
    let showsEndZone: Bool

    /// Yards from the goal line to the back of the end zone.
    static let endZoneYards = 10

    /// The offense is ten yards from scoring. The defense has the other offense backed up on
    /// its own ten, so the end zone is behind the line it is pushing back. Special teams
    /// lines up on the 30, with both goal lines out of frame.
    init(unit: Unit) {
        switch unit {
        case .offense: (lineOfScrimmage, goalIsAbove, showsEndZone) = (10, true, true)
        case .defense: (lineOfScrimmage, goalIsAbove, showsEndZone) = (10, false, true)
        case .special: (lineOfScrimmage, goalIsAbove, showsEndZone) = (30, true, false)
        }
    }

    /// Where the goal line is, in yards from the line of scrimmage.
    var goalYards: Int { goalIsAbove ? -lineOfScrimmage : lineOfScrimmage }

    /// Yards from the goal line to a line `yards` from the line of scrimmage. Negative is in
    /// the end zone.
    func yardsFromGoal(yardsFromLine yards: Int) -> Int {
        goalIsAbove ? lineOfScrimmage + yards : lineOfScrimmage - yards
    }

    /// The painted number on a line: 10 through 50, only on the tens, counted from the nearer
    /// goal line. Nil on every other line.
    func number(yardsFromLine yards: Int) -> Int? {
        let d = yardsFromGoal(yardsFromLine: yards)
        guard d >= 10, d <= 90, d % 10 == 0 else { return nil }
        return min(d, 100 - d)
    }

    /// True when the nearer goal line is up the card, false when it is down the card, nil at
    /// midfield.
    func arrowPointsUp(yardsFromLine yards: Int) -> Bool? {
        let d = yardsFromGoal(yardsFromLine: yards)
        if d == 50 { return nil }
        return (d < 50) == goalIsAbove
    }

    /// Whether a line (full width, every five yards) is drawn: on the field, not in the end
    /// zone.
    func drawsLine(yardsFromLine yards: Int) -> Bool {
        let d = yardsFromGoal(yardsFromLine: yards)
        return d >= 0 && d % 5 == 0
    }
}
