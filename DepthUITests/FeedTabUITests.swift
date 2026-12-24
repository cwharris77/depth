import XCTest

@MainActor
final class FeedTabUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(favorite: String? = "seahawks", _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments
            + (favorite.map { ["-preferences.favoriteTeamId", $0] } ?? []) + extra
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        return app
    }

    private func openFeed(_ app: XCUIApplication) { app.buttons["root-tab-feed"].tap() }
    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testTheLeadPagesAndOpensTheField() {
        let app = launch()
        let tab = app.buttons["root-tab-feed"]
        XCTAssertTrue(tab.waitForLabel(containing: "new updates"))
        openFeed(app)
        let lead = element(app, "feed-lead")
        XCTAssertTrue(lead.waitForExistence(timeout: 10))
        XCTAssertTrue(lead.label.contains("steps in at left tackle"))
        XCTAssertEqual(tab.label, "Feed")
        keepScreenshot(app, name: "feed-field-lead")
        lead.swipeLeft()
        XCTAssertTrue(lead.label.contains("quarterback"))
        lead.tap()
        XCTAssertTrue(element(app, "team-event-card").waitForExistence(timeout: 10))
    }

    func testAChangeOnAnotherTeamOpensThatTeamsField() {
        let app = launch()
        openFeed(app)
        app.buttons["feed-team-picker"].tap()
        app.chooseTeamRow("bills", searching: "Bills")
        let lead = element(app, "feed-lead")
        XCTAssertTrue(lead.waitForLabel(containing: "Dawkins"))
        lead.tap()
        XCTAssertTrue(element(app, "team-event-card").waitForExistence(timeout: 10))
    }

    func testAPlayerRowOpensInsideTheTab() {
        let app = launch()
        openFeed(app)
        let row = app.buttons["feed-row-fixture-event-chase"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(element(app, "player-profile-full-content").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected)
    }

    func testLookingAtAnotherTeamGoesBackToYours() {
        let app = launch()
        openFeed(app)
        app.buttons["feed-team-picker"].tap()
        app.chooseTeamRow("bills", searching: "Bills")
        let back = app.buttons["back-to-sea"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        keepScreenshot(app, name: "feed-other-team")
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
    }

    func testWithoutAFavoriteItAsks() {
        let app = launch(favorite: nil)
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-pick-team"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["root-tab-feed"].label, "Feed")
    }

    func testEmptyAndFailedFeedsSaySo() {
        let empty = launch(["UI_TESTING_FEED_EMPTY"])
        openFeed(empty)
        XCTAssertTrue(element(empty, "feed-empty").waitForExistence(timeout: 10))
        empty.terminate()
        let offline = launch(["UI_TESTING_FEED_OFFLINE"])
        openFeed(offline)
        XCTAssertTrue(offline.buttons["feed-retry"].waitForExistence(timeout: 10))
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
