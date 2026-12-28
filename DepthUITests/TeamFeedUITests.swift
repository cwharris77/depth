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
