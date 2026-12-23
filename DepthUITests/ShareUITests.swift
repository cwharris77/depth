import XCTest

// Open a team, share the depth chart, and confirm the native share sheet presents on the
// hermetic fixture backend. Cancelling must leave the team-detail screen unchanged.
final class ShareUITests: XCTestCase {
    @MainActor
    func testShareDepthChartPresentsTheNativeShareSheet() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()

        XCTAssertTrue(app.waitForDepthChart(), "the app should launch straight into a depth chart")

        app.openFieldMenu()

        let shareButton = app.buttons["share-depth-chart"]
        XCTAssertTrue(
            shareButton.waitForExistence(timeout: 5),
            "the field's actions should include Share")
        shareButton.tap()

        let shareSheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(
            shareSheet.waitForExistence(timeout: 10),
            "tapping Share should present the native share sheet")
        let brandedTitle = app.navigationBars.matching(
            NSPredicate(format: "identifier CONTAINS %@", "depth chart · The Sticks")
        ).firstMatch
        XCTAssertTrue(
            brandedTitle.waitForExistence(timeout: 5),
            "the share title should use the current brand")

        // Cancel via the popover's dismiss region; the team-detail screen underneath
        // must be unaffected (still showing the same team, no state change).
        let dismissRegion = app.otherElements["PopoverDismissRegion"]
        XCTAssertTrue(dismissRegion.waitForExistence(timeout: 5))
        dismissRegion.tap()
        XCTAssertTrue(
            shareSheet.waitForAbsence(timeout: 10), "the share sheet should dismiss on cancel")
        if !shareButton.exists { app.openFieldMenu() }
        XCTAssertTrue(
            shareButton.waitForExistence(timeout: 5),
            "Share should still be reachable after cancelling the share sheet")
    }
}
