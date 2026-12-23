import XCTest

/// The uniform look's team page: one header row, and the wristband that carries the pages and
/// the field's actions.
@MainActor
final class WristbandUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(team: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "\(XCUIApplication.uiTestingStartTeamArgPrefix)\(team)",
                "-featureFlag.uniformLook", "YES", "-trueScaleTipDismissed", "YES",
            ] + extra
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        return app
    }

    private func openBand(_ app: XCUIApplication, line: UInt = #line) {
        let tab = app.buttons["wristband-tab"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), line: line)
        tab.tap()
        XCTAssertTrue(app.buttons["wristband-close"].waitForExistence(timeout: 5), line: line)
    }

    private func waitForClosed(_ app: XCUIApplication, line: UInt = #line) {
        XCTAssertTrue(app.buttons["wristband-close"].waitForAbsence(timeout: 5), line: line)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testBandClosesByButtonAndTapOutsideButNeverDrags() {
        let app = launch(team: "seahawks")
        XCTAssertFalse(app.buttons["depth-chart-overflow"].exists)
        XCTAssertFalse(app.buttons["page-switcher-stats"].exists)

        openBand(app)
        // Blank elastic beside the X is part of the band, so a tap there keeps it open.
        app.buttons["wristband-close"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5))
            .tap()
        XCTAssertFalse(app.buttons["wristband-close"].waitForAbsence(timeout: 2))
        app.buttons["wristband-close"].tap()
        waitForClosed(app)

        openBand(app)
        // Drags that leave a cell, sideways or up, must neither move the band nor count as taps.
        let cell = app.buttons["history-destination"]
        let frame = cell.frame
        let start = cell.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        for offset in [CGVector(dx: -200, dy: 0), CGVector(dx: 0, dy: -200)] {
            start.press(
                forDuration: 0.05, thenDragTo: start.withOffset(offset),
                withVelocity: .fast, thenHoldForDuration: 0)
        }
        XCTAssertFalse(app.buttons["history-season-close"].waitForExistence(timeout: 2))
        XCTAssertEqual(cell.frame, frame)
        app.buttons["wristband-close"].tap()
        waitForClosed(app)

        openBand(app)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        waitForClosed(app)
        XCTAssertTrue(app.buttons["wristband-tab"].isHittable)
    }

    func testFormationClosesTheBandAndMovesPlayers() {
        let app = launch(team: "seahawks")
        let tab = app.buttons["wristband-tab"]
        XCTAssertEqual(tab.label, "Wristband, Shotgun 11")
        let quarterback = app.buttons["player-slot-off-qb-0"]
        let before = quarterback.frame

        openBand(app)
        capture(app, "band-offense")
        app.buttons["Under center 12, 1 back, 2 tight ends, 23% of snaps"].tap()
        waitForClosed(app)
        XCTAssertTrue(tab.waitForLabel(containing: "Under center 12"))
        let moved = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in quarterback.frame.midY < before.midY - 5 },
            object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 5), .completed)
        capture(app, "offense-under-center")
    }

    func testJerseyChangesTheKitAndKeepsTheBandOpen() {
        let app = launch(team: "seahawks")
        openBand(app)
        app.buttons["choose-uniform"].tap()
        let away = app.buttons["wristband-uniform-seahawks-away-2012"]
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        away.tap()
        XCTAssertTrue(away.waitForSelected())
        app.buttons["Next uniform"].tap()
        XCTAssertFalse(away.isSelected)
        app.buttons["Previous uniform"].tap()
        XCTAssertTrue(away.waitForSelected())
        XCTAssertTrue(app.buttons["wristband-close"].exists)
        capture(app, "band-uniforms")

        // Reopened, the rack starts turned to the jersey being worn.
        app.buttons["wristband-close"].tap()
        waitForClosed(app)
        openBand(app)
        app.buttons["choose-uniform"].tap()
        XCTAssertTrue(away.waitForExistence(timeout: 5))
        let middle =
            (app.buttons["Previous uniform"].frame.midX + app.buttons["Next uniform"].frame.midX)
            / 2
        XCTAssertEqual(away.frame.midX, middle, accuracy: 2)
        capture(app, "band-uniforms-reopened")
    }

    func testPagesOpenFromTheBandAndReturnToTheField() {
        let app = launch(team: "seahawks")
        openBand(app)
        app.buttons["page-switcher-schedule"].tap()
        waitForClosed(app)
        let back = app.buttons["back-to-field"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["wristband-tab"].label, "Wristband, Schedule")
        XCTAssertTrue(app.buttons["team-switcher-button"].isHittable)
        capture(app, "schedule")

        openBand(app)
        XCTAssertFalse(app.buttons["edit-depth-order"].exists)
        app.buttons["page-switcher-stats"].tap()
        waitForClosed(app)
        XCTAssertTrue(app.buttons["wristband-tab"].waitForLabel(containing: "Stats"))
        capture(app, "stats")
        openBand(app)
        capture(app, "band-stats")
        app.buttons["wristband-close"].tap()
        waitForClosed(app)

        back.tap()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertFalse(back.exists)
    }

    func testActionsOpenTheirDestinations() {
        let app = launch(team: "seahawks")
        openBand(app)
        app.buttons["team-feed-button"].tap()
        XCTAssertTrue(app.staticTexts["What's new"].waitForExistence(timeout: 5))
        app.swipeDown(velocity: .fast)

        openBand(app)
        app.buttons["report-lineup-issue"].tap()
        XCTAssertTrue(app.staticTexts["Report a Lineup Issue"].waitForExistence(timeout: 5))
    }

    func testEditingShowsTheEditBarInPlaceOfTheTab() {
        let app = launch(team: "seahawks")
        openBand(app)
        app.buttons["edit-depth-order"].tap()
        let done = app.buttons["depth-chart-editing-active"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["wristband-tab"].exists)
        capture(app, "editing")
        done.tap()
        XCTAssertTrue(app.buttons["wristband-tab"].waitForExistence(timeout: 5))
    }

    func testEditBarResetsTheCustomOrder() {
        let app = launch(team: "bills")
        openBand(app)
        app.buttons["edit-depth-order"].tap()
        XCTAssertTrue(
            app.buttons["depth-chart-editing-active"].waitForExistence(timeout: 5))
        let reset = app.buttons["reset-custom-order"]
        XCTAssertFalse(reset.exists)

        let quarterback = app.buttons["player-slot-off-qb-0"]
        let starter = quarterback.label
        quarterback.tap()
        let rows = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-profile-depth-reorder-row-'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        rows.firstMatch.press(
            forDuration: 0.6, thenDragTo: rows.element(boundBy: rows.count - 1),
            withVelocity: .slow, thenHoldForDuration: 0.5)
        app.buttons["Close"].tap()

        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertNotEqual(quarterback.label, starter)
        capture(app, "editing-custom")
        reset.tap()
        app.alerts.buttons["Reset"].tap()
        XCTAssertTrue(quarterback.waitForLabel(containing: starter))
        XCTAssertTrue(reset.waitForAbsence(timeout: 5))
    }

    func testPastSeasonKeepsTheBandAndLocksEditing() {
        let app = launch(team: "seahawks")
        openBand(app)
        app.buttons["history-destination"].tap()
        let season = app.buttons["history-season-2025"]
        XCTAssertTrue(season.waitForExistence(timeout: 5))
        season.tap()
        XCTAssertTrue(app.buttons["roster-history-season-trigger"].waitForExistence(timeout: 10))
        openBand(app)
        XCTAssertFalse(app.buttons["edit-depth-order"].isEnabled)
        XCTAssertFalse(app.buttons["share-depth-chart"].exists)
        capture(app, "band-past-season")
    }

    func testDefenseSpecialTeamsAndSearch() {
        let app = launch(team: "bills")
        capture(app, "bills-offense")
        app.buttons["unit-tab-defense"].tap()
        // Lets the field finish sliding between units before the picture.
        Thread.sleep(forTimeInterval: 1)
        capture(app, "bills-defense")
        openBand(app)
        capture(app, "band-defense")
        app.buttons["wristband-close"].tap()
        waitForClosed(app)
        app.buttons["unit-tab-special"].tap()
        capture(app, "bills-special")
        openBand(app)
        XCTAssertTrue(app.buttons["wristband-uniform-bills-away-2011"].exists)
        capture(app, "band-special")
        app.buttons["wristband-close"].tap()
        waitForClosed(app)

        app.buttons["header-search"].tap()
        XCTAssertTrue(app.textFields["global-search-field"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        capture(app, "search")
    }

    /// The closed tab sits low at the trailing edge, off every player's tap target.
    func testClosedTabCoversNoPlayer() {
        for team in ["seahawks", "bills", "dolphins"] {
            let app = launch(team: team)
            for unit in ["offense", "defense", "special"] {
                app.buttons["unit-tab-\(unit)"].tap()
                XCTAssertTrue(app.waitForDepthChart())
                let tab = app.buttons["wristband-tab"].frame
                let slots = app.buttons.matching(
                    NSPredicate(format: "identifier BEGINSWITH 'player-slot-'"))
                for slot in slots.allElementsBoundByIndex {
                    XCTAssertFalse(
                        slot.frame.intersects(tab),
                        "\(team) \(unit): \(slot.label) \(slot.frame) is under \(tab)")
                }
            }
        }
    }

    /// Accessibility text sizes keep the page switcher and the ••• menu.
    func testAccessibilitySizesKeepTheMenu() {
        let app = launch(
            team: "seahawks", extra: ["UI_TESTING_DYNAMIC_TYPE", "accessibility5"])
        XCTAssertTrue(app.buttons["depth-chart-overflow"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["page-switcher-stats"].exists)
        XCTAssertFalse(app.buttons["wristband-tab"].exists)
        XCTAssertTrue(app.tabBars.buttons["Field"].exists)
    }
}
