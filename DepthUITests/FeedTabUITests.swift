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

    private func show(_ choice: String, in app: XCUIApplication) {
        app.buttons["feed-scope"].tap()
        let item = app.collectionViews.buttons[choice]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
    }

    func testItOpensOnEveryTeamWithYoursNamed() {
        let app = launch()
        let tab = app.buttons["root-tab-feed"]
        XCTAssertTrue(tab.waitForLabel(containing: "new updates"))
        openFeed(app)
        XCTAssertFalse(app.buttons["feed-scope"].exists)
        let own = app.buttons["feed-row-fixture-event-next-man-up"]
        XCTAssertTrue(own.waitForLabel(containing: "your team"))
        XCTAssertTrue(own.label.contains("starts at left tackle"))
        let other = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(other.exists)
        XCTAssertFalse(other.label.contains("your team"))
        XCTAssertEqual(tab.label, "Feed")
        keepScreenshot(app, name: "feed-all-teams")
    }

    func testTheFieldPlaysTheStoryTheListIsOnUntilPaused() {
        let app = launch()
        openFeed(app)
        let page = element(app, "feed-page")
        let playing = app.buttons.matching(
            NSPredicate(
                format: "identifier BEGINSWITH 'feed-row-' AND label CONTAINS 'now playing'"))
        XCTAssertTrue(playing.firstMatch.waitForExistence(timeout: 10))
        let first = playing.firstMatch.identifier
        keepScreenshot(app, name: "feed-playing")
        page.swipeUp()
        let moved = expectation(
            for: NSPredicate { _, _ in
                playing.count == 1 && playing.firstMatch.identifier != first
            }, evaluatedWith: nil)
        wait(for: [moved], timeout: 10)
        keepScreenshot(app, name: "feed-playing-after-scroll")
        app.buttons["feed-autoplay"].tap()
        XCTAssertEqual(app.buttons["feed-autoplay"].label, "Resume autoplay")
        let paused = playing.firstMatch.identifier
        page.swipeUp()
        sleep(1)
        XCTAssertFalse(playing.firstMatch.exists && playing.firstMatch.identifier != paused)
    }

    func testTappingALineupChangePlaysItAndTheFieldOpensThatTeam() {
        let app = launch()
        openFeed(app)
        let row = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(row.waitForLabel(containing: "now playing"))
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected)
        XCTAssertEqual(app.buttons["feed-field"].label, "Bills depth chart")
        app.buttons["feed-field"].tap()
        XCTAssertTrue(app.buttons["team-switcher-button"].waitForLabel(containing: "Bills"))
        XCTAssertTrue(marked("Filling in", in: app).waitForExistence(timeout: 10))
        keepScreenshot(app, name: "feed-opened-field")
    }

    func testAPlayerRowOpensInsideTheTabForAnyTeam() {
        let app = launch()
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-topic-games"].waitForExistence(timeout: 10))
        app.buttons["feed-topic-games"].tap()
        let row = app.buttons["feed-row-bills-fixture-event-chase"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element(app, "player-profile-full-content").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected)
    }

    func testTheFieldOpensWithThePlayerLitFromAnyTopic() {
        let app = launch()
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-topic-games"].waitForExistence(timeout: 10))
        app.buttons["feed-topic-games"].tap()
        XCTAssertTrue(
            app.buttons["feed-row-bills-fixture-event-chase"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["feed-autoplay"].exists)
        // The field follows the list onto one of these stories.
        sleep(3)
        keepScreenshot(app, name: "feed-big-games")
        app.buttons["feed-field"].tap()
        XCTAssertTrue(app.buttons["root-tab-depth-charts"].isSelected)
        let lit = app.buttons.matching(
            NSPredicate(format: "value == 'Record chase' OR value BEGINSWITH 'Big game'"))
        XCTAssertTrue(lit.firstMatch.waitForExistence(timeout: 10))
        keepScreenshot(app, name: "feed-big-game-on-field")
        lit.firstMatch.tap()
        let link = element(app, "player-feed-link")
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        keepScreenshot(app, name: "player-feed-link")
        link.tap()
        XCTAssertTrue(app.buttons["root-tab-feed"].isSelected)
        XCTAssertTrue(app.buttons["feed-topic-games"].isSelected)
    }

    func testAPlayerWhoLeftStillHasACard() {
        let app = launch()
        openFeed(app)
        XCTAssertTrue(app.buttons["feed-topic-moves"].waitForExistence(timeout: 10))
        app.buttons["feed-topic-moves"].tap()
        let row = app.buttons["feed-row-fixture-event-departed"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(element(app, "player-profile-full-content").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "team-event-card").exists)
        keepScreenshot(app, name: "feed-departed-player")
    }

    func testTheTitleMenuNarrowsTheFeed() {
        let app = launch(
            extra: ["UI_TESTING_EVERYTHING_EVENTS"] + XCUIApplication.classicSettingsArguments)
        openFeed(app)
        let bills = app.buttons["feed-row-bills-fixture-event-next-man-up"]
        XCTAssertTrue(bills.waitForExistence(timeout: 10))
        show("Seahawks", in: app)
        XCTAssertTrue(bills.waitForNonExistence(timeout: 10))
        let move = app.buttons["feed-row-fixture-event-depth_change"]
        for _ in 0..<4 where !move.exists { element(app, "feed-page").swipeUp() }
        XCTAssertTrue(move.waitForLabel(containing: "moves up to No. 2"))
        keepScreenshot(app, name: "feed-own-team")
        show("Another team…", in: app)
        app.chooseTeamRow("bills", searching: "Bills")
        XCTAssertTrue(app.buttons["feed-scope"].waitForLabel(containing: "Bills"))
        XCTAssertTrue(bills.waitForExistence(timeout: 10))
        show("All teams", in: app)
        XCTAssertTrue(
            app.buttons["feed-row-fixture-event-next-man-up"].waitForExistence(timeout: 10))
    }

    func testTopicsPickTheNewsAndTheFieldStaysPut() {
        let app = launch(extra: ["UI_TESTING_EVERYTHING_EVENTS"])
        openFeed(app)
        let field = app.buttons["feed-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let injury = app.buttons["feed-row-fixture-event-injury_change"]
        let lineup = app.buttons["feed-row-fixture-event-next-man-up"]
        XCTAssertTrue(lineup.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["feed-topic-lineups"].isSelected)
        XCTAssertFalse(injury.exists)
        let top = field.frame.minY
        element(app, "feed-page").swipeUp()
        XCTAssertTrue(field.isHittable)
        XCTAssertEqual(field.frame.minY, top, accuracy: 1)
        app.buttons["feed-topic-injuries"].tap()
        XCTAssertTrue(injury.waitForExistence(timeout: 10))
        XCTAssertFalse(lineup.exists)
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
        XCTAssertTrue(element(app, "feed-page").waitForExistence(timeout: 10))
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
        XCTAssertTrue(app.buttons["feed-pick-team"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(
            app.buttons["feed-row-bills-fixture-event-next-man-up"]
                .waitForLabel(containing: "your team"))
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

    private func marked(_ value: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "value == %@", value)).firstMatch
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
