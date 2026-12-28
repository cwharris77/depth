import XCTest

@MainActor
final class PlayoffPictureUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments
            + [
                XCUIApplication.uiTestingStartTeamArgPrefix + "seahawks",
                "-preferences.favoriteTeamId", "seahawks", "UI_TESTING_PLAYOFFS",
            ] + extra
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        return app
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testTheFeedCardOpensTheProjectedBracketAndAMatchup() {
        let app = launch()
        app.buttons["root-tab-feed"].tap()
        let card = app.buttons["feed-playoff-card"]
        XCTAssertTrue(card.waitForLabel(containing: "you’d play at the Bears"))
        keepScreenshot(app, name: "playoffs-feed-card")
        card.tap()

        XCTAssertTrue(app.buttons["bracket-part-nfc"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["bracket-part-nfc"].isSelected)
        keepScreenshot(app, name: "playoffs-nfc")

        app.buttons["playoff-game-wildCard-NFC-0"].tap()
        XCTAssertTrue(
            app.staticTexts.matching(
                NSPredicate(format: "label CONTAINS 'Bears 34, Seahawks 17'")
            ).firstMatch.waitForExistence(timeout: 5))
        keepScreenshot(app, name: "playoffs-matchup")
        app.buttons["playoff-matchup-close"].tap()

        app.buttons["bracket-title-NFC"].tap()
        let finals = app.buttons["bracket-part-final"]
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: finals)
        waitForExpectations(timeout: 5)
        keepScreenshot(app, name: "playoffs-finals")
        app.buttons["bracket-close"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
    }

    func testTheScheduleCardFollowsTheGames() {
        let app = launch(["UI_TESTING_PLAYOFFS_UNDERWAY"])
        app.openFieldMenu()
        app.buttons["page-switcher-schedule"].tap()
        let card = app.buttons["schedule-playoff-card"]
        XCTAssertTrue(card.waitForLabel(containing: "At the 49ers"))
        keepScreenshot(app, name: "playoffs-schedule-card")
        card.tap()
        let next = app.buttons["playoff-game-divisional-NFC-0"]
        XCTAssertTrue(next.waitForLabel(containing: "Seahawks at seed 1 49ers"))
        keepScreenshot(app, name: "playoffs-underway")
    }
}
