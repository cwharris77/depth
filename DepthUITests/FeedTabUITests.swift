import XCTest

@MainActor
final class FeedTabUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(favorite: String? = "seahawks", extra: [String] = []) -> XCUIApplication {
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

    func testItOpensOnEveryTeamWithYoursNamed() {
        let app = launch()
        let tab = app.buttons["root-tab-feed"]
        XCTAssertTrue(tab.waitForLabel(containing: "new updates"))
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-scope-all"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["feed-scope-all"].isSelected)
        let own = app.buttons["feed-row-fixture-event-next-man-up"]
        XCTAssertTrue(own.waitForLabel(containing: "your team"))
        XCTAssertTrue(own.label.contains("starts at left tackle"))
        let other = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(other.exists)
        XCTAssertFalse(other.label.contains("your team"))
        XCTAssertEqual(tab.label, "Feed")
        keepScreenshot(app, name: "feed-all-teams")
        own.tap()
        XCTAssertTrue(element(app, "team-event-card").waitForExistence(timeout: 10))
    }

    func testTheFieldPlaysOneTeamAtATimeAndReplays() {
        let app = launch()
        openFeed(app)
        let caption = app.buttons["feed-replay-caption"]
        XCTAssertTrue(caption.waitForLabel(containing: "Your team"))
        XCTAssertTrue(caption.waitForLabel(containing: "3 of 3"), "it plays the team through")
        keepScreenshot(app, name: "feed-replay")
        app.buttons["feed-replay-again"].tap()
        XCTAssertTrue(caption.waitForLabel(containing: "1 of 3"))
        XCTAssertTrue(caption.waitForLabel(containing: "3 of 3"))
        app.buttons["feed-replay-next"].tap()
        XCTAssertTrue(caption.waitForLabel(containing: "1 of 3"))
        XCTAssertFalse(caption.label.contains("Your team"), "next goes on to another team")
        app.buttons["feed-replay-team-bills"].tap()
        XCTAssertTrue(caption.waitForLabel(containing: "Bills"))
        keepScreenshot(app, name: "feed-replay-bills")
        app.buttons["feed-scope-own"].tap()
        XCTAssertTrue(caption.waitForLabel(containing: "Your team"))
        XCTAssertFalse(app.buttons["feed-replay-team-bills"].exists)
    }

    func testAnotherTeamsLineupChangeOpensThatTeamsField() {
        let app = launch()
        openFeed(app)
        let row = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.buttons["team-switcher-button"].waitForLabel(containing: "Bills"))
    }

    func testAPlayerRowOpensInsideTheTabForAnyTeam() {
        let app = launch()
        openFeed(app)
        // Under every team's lineup changes among the top stories.
        XCTAssertTrue(app.buttons["feed-topic-games"].waitForExistence(timeout: 10))
        app.buttons["feed-topic-games"].tap()
        let row = app.buttons["feed-row-bills-fixture-event-chase"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element(app, "player-profile-full-content").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected)
    }

    func testFiltersNarrowTheFeed() {
        let app = launch(extra: ["UI_TESTING_EVERYTHING_EVENTS"])
        openFeed(app)
        let bills = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(bills.waitForExistence(timeout: 10))
        app.buttons["feed-scope-own"].tap()
        XCTAssertTrue(bills.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["feed-topic-everything"].isSelected)
        let move = app.buttons["feed-row-fixture-event-depth_change"]
        for _ in 0..<4 where !move.exists { element(app, "feed-page").swipeUp() }
        XCTAssertTrue(move.waitForLabel(containing: "moves up to No. 2"))
        keepScreenshot(app, name: "feed-own-team")
        app.buttons["feed-scope-other"].tap()
        app.chooseTeamRow("bills", searching: "Bills")
        XCTAssertTrue(app.buttons["feed-scope-other"].waitForLabel(containing: "Bills"))
        XCTAssertTrue(bills.waitForExistence(timeout: 10))
        app.buttons["feed-scope-all"].tap()
        XCTAssertTrue(
            app.buttons["feed-row-fixture-event-next-man-up"].waitForExistence(timeout: 10))
    }

    func testTopicsPickTheNewsAndTheFieldStaysPut() {
        let app = launch(extra: ["UI_TESTING_EVERYTHING_EVENTS"])
        openFeed(app)
        let caption = app.buttons["feed-replay-caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 10))
        let injury = app.buttons["feed-row-fixture-event-injury_change"]
        let trade = app.descendants(matching: .any)["feed-row-fixture-event-departed"].firstMatch
        XCTAssertTrue(app.buttons["feed-topic-top"].isSelected)
        XCTAssertFalse(injury.exists)
        let top = caption.frame.minY
        element(app, "feed-page").swipeUp()
        XCTAssertTrue(caption.isHittable)
        XCTAssertEqual(caption.frame.minY, top, accuracy: 1)
        app.buttons["feed-topic-injuries"].tap()
        XCTAssertTrue(injury.waitForExistence(timeout: 10))
        XCTAssertFalse(trade.exists)
        keepScreenshot(app, name: "feed-injuries")
    }

    func testVisitingTheFeedKeepsTheTeamPickedOnTheField() {
        let app = launch()
        let switcher = app.buttons["team-switcher-button"]
        XCTAssertTrue(switcher.waitForLabel(containing: "Seahawks"))
        switcher.tap()
        app.chooseTeamRow("bills", searching: "Bills")
        XCTAssertTrue(switcher.waitForLabel(containing: "Bills"))
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-scope-all"].waitForExistence(timeout: 10))
        app.buttons["root-tab-depth-charts"].tap()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertFalse(switcher.waitForLabel(containing: "Seahawks", timeout: 3))
        XCTAssertTrue(switcher.label.contains("Bills"))
    }

    func testWithoutAFavoriteItOffersOne() {
        let app = launch(favorite: nil)
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-pick-team"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["root-tab-feed"].label, "Feed")
        app.buttons["feed-pick-team"].tap()
        app.chooseTeamRow("bills", searching: "Bills")
        XCTAssertTrue(app.buttons["feed-scope-own"].waitForLabel(containing: "Bills"))
        XCTAssertFalse(app.buttons["feed-pick-team"].exists)
    }

    func testEmptyAndFailedFeedsSaySo() {
        let empty = launch(extra: ["UI_TESTING_FEED_EMPTY"])
        openFeed(empty)
        XCTAssertTrue(element(empty, "feed-empty").waitForExistence(timeout: 10))
        empty.terminate()
        let offline = launch(extra: ["UI_TESTING_FEED_OFFLINE"])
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
