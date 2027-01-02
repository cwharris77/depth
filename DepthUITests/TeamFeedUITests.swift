import XCTest

// Opening the app from a notification, on the fixture backend.
@MainActor
final class TeamFeedUITests: XCTestCase {
    func testAColdLaunchForOneEventOpensItsDestination() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + XCUIApplication.classicLookArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_ROUTE_TEAM=bills",
                "UI_TESTING_ROUTE_EVENT=fixture-event-starter",
            ]
        app.launch()
        XCTAssertTrue(
            app.buttons["team-switcher-button"].waitForLabel(containing: "Buffalo Bills"))
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "value == 'New starter'")).firstMatch
                .waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "value == 'New starter'")).count, 1)
    }
}

// A Feed row plays on the field, the lit player's name there opens his page, and the rest of the
// field takes no taps.
@MainActor
final class FeedTapUITests: XCTestCase {
    func testARowPlaysTheNameOnTheFieldOpensThePlayerAndTheGrassDoesNothing() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + ["UI_TESTING_FAVORITE_TEAM=bills"]
        app.launch()
        app.buttons["root-tab-feed"].tap()

        let field = app.descendants(matching: .any)["feed-field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        // A row below the one the field opens on.
        let row = app.buttons["feed-row-dolphins-fixture-event-starter"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertFalse(row.isSelected)
        row.tap()
        XCTAssertTrue(
            row.waitForLabel(containing: "now playing"), "the tapped row should play on the field")
        XCTAssertTrue(field.exists)

        field.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.08)).tap()
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected, "a field tap should not leave Feed")
        XCTAssertTrue(row.label.contains("now playing"))

        let name = app.buttons["feed-field-page"]
        XCTAssertTrue(
            name.waitForExistence(timeout: 15), "the lit player's name should be a button")
        name.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-content"].firstMatch
                .waitForExistence(timeout: 15), "the name should open the player page")
    }
}
