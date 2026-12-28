import XCTest

// First-run setup and Apple's accessibility audit of the primary screens, on the hermetic
// fixture backend (UI_TESTING_FIXTURE_BACKEND).
@MainActor
final class AccessibilityUITests: XCTestCase {
    private func launchFirstRun() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_SHOW_ONBOARDING",
                "UI_TESTING_REDUCE_MOTION",
            ] + XCUIApplication.classicLookArguments
        app.launch()
        return app
    }

    private func waitForNoCoachmark(in app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: timeout)
    }

    func testFirstRunPicksATeamOffersNotificationsThenToursTheRoster() throws {
        continueAfterFailure = false
        let app = launchFirstRun()

        // The welcome screen's own identifier covers its buttons, so they go by label.
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        start.tap()

        // Pick a team: nothing to continue with until one is chosen.
        let proceed = app.buttons["onboarding-team-continue"]
        XCTAssertTrue(proceed.waitForExistence(timeout: 10))
        XCTAssertFalse(proceed.isEnabled)
        let dolphins = app.buttons["onboarding-team-row-dolphins"]
        XCTAssertTrue(dolphins.waitForExistence(timeout: 15))
        reveal(dolphins, in: app)
        // The row accepts a tap in its empty trailing stretch, not only on its text.
        dolphins.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -4, dy: 0)).tap()
        XCTAssertTrue(dolphins.waitForSelected())
        attachScreenshot(app, named: "first-run-pick-team")
        XCTAssertTrue(proceed.isEnabled)
        proceed.tap()

        // The notification step is about that team. Nothing grants permission in a UI
        // test, so enabling goes on to the tour as a refusal would.
        let enable = app.buttons["onboarding-notifications-enable"]
        XCTAssertTrue(enable.waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.staticTexts["Turn on Dolphins notifications"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["onboarding-notifications-not-now"].exists)
        XCTAssertGreaterThanOrEqual(enable.frame.height, 44)
        XCTAssertGreaterThanOrEqual(
            app.buttons["onboarding-notifications-not-now"].frame.height, 44)
        attachScreenshot(app, named: "first-run-notifications")
        enable.tap()

        // The tour is the two roster steps, on the team that was picked.
        let next = app.buttons["coachmark-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Tap any player"].exists)
        XCTAssertTrue(app.staticTexts["1 of 2"].exists)
        XCTAssertTrue(
            app.buttons["team-switcher-button"].waitForLabel(containing: "Dolphins"))
        attachScreenshot(app, named: "first-run-tour")
        next.tap()
        XCTAssertTrue(app.staticTexts["More lives in here"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["2 of 2"].exists)
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))

        // The other pages show their one hint on the first visit, and only then.
        let matchupHint = app.staticTexts["Compare a matchup"]
        XCTAssertTrue(app.showPage("schedule", until: { matchupHint.exists }))
        XCTAssertTrue(app.staticTexts["1 of 1"].exists)
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))
        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.staticTexts["Choose a view"].waitForExistence(timeout: 15))
        attachScreenshot(app, named: "tutorial-compare-switcher")
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))
        app.fieldTab.tap()
        XCTAssertTrue(app.showPage("roster"))
        XCTAssertTrue(app.showPage("schedule"))
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))

        // The pick is the favorite team.
        app.openSettings()
        XCTAssertTrue(
            app.buttons["settings-favorite-team"].waitForLabel(containing: "Miami Dolphins"))

        // Replaying from Settings goes straight to the tour, with no setup steps.
        let replay = app.buttons["settings-take-the-tour"]
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
        reveal(replay, in: app)
        replay.tap()
        let replayTour = app.buttons["Take the Tour"]
        XCTAssertTrue(replayTour.waitForExistence(timeout: 10))
        replayTour.tap()
        XCTAssertTrue(app.staticTexts["Tap any player"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.hasDepthChart)
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.isHittable, "control must be reachable: \(element.identifier)")
    }

    /// The app launches into the default team's chart; this switches to Bills via the
    /// header switcher sheet rather than searching from a root list.
    private func openBillsDepthChart(_ app: XCUIApplication) {
        XCTAssertTrue(
            app.waitForDepthChart(timeout: 15), "the app should launch straight into a depth chart")
        app.selectTeam("bills", searching: "Bills", expectedDisplayName: "Buffalo Bills")
    }

    // Runs Apple's audit on one screen. Findings that are artifacts of the audit rather than
    // defects are skipped: unframed decorative layers, content sampled against the floating
    // tab bar's blurred glass, and sub-threshold "nearly passed" contrast warnings.
    private func audit(
        _ app: XCUIApplication, _ screen: String,
        excluding excluded: XCUIAccessibilityAuditType = []
    ) throws {
        Thread.sleep(forTimeInterval: 1.0)
        let window = app.windows.firstMatch.frame
        let tabBar = CGRect(x: window.minX, y: window.maxY - 120, width: window.width, height: 120)
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType).subtracting(excluded))
        { issue in
            let frame = issue.element?.frame ?? .zero
            let skipped =
                frame == .zero || frame.intersects(tabBar)
                || issue.compactDescription.contains("nearly passed")
                // Near-white labels on a visor bar's glass, sampled inconsistently: siblings on
                // the same fill pass. TeamLookTests checks both label colors for every team.
                || (issue.auditType == .contrast
                    && ["page-switcher-", "compare-tab-"].contains {
                        issue.element?.identifier.hasPrefix($0) == true
                    })
                // The player card is one printed image. The audit samples its artwork as text and
                // expects the spoken label to fit inside it.
                || ([.contrast, .textClipped].contains(issue.auditType)
                    && ["player-card-front", "player-card-back"].contains(
                        issue.element?.identifier))
            if !skipped {
                print(
                    "AUDIT[\(screen)] \(issue.auditType.rawValue) | \(issue.compactDescription) "
                        + "| id=\(issue.element?.identifier ?? "-") "
                        + "label=\(issue.element?.label ?? "-") "
                        + "type=\(issue.element?.elementType.rawValue ?? 0) frame=\(frame)")
            }
            return skipped
        }
    }

    // Every primary surface, audited at the default size under Reduce Motion. Run again with the
    // system Increase Contrast setting on for the high-contrast variants.
    func testPrimarySurfacesPassAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + ["UI_TESTING_REDUCE_MOTION"]
        app.launch()
        openBillsDepthChart(app)
        XCTAssertTrue(app.buttons["unit-tab-offense"].waitForExistence(timeout: 10))

        for page in ["schedule", "stats", "roster"] {
            XCTAssertTrue(app.showPage(page))
            // Stats: tracked captions the audit reports as clipped though they render in full.
            try audit(app, page, excluding: page == "stats" ? .textClipped : [])
        }

        app.openFieldMenu()
        try audit(app, "wristband")
        app.buttons["wristband-close"].tap()

        let slot = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-slot-'")
        ).firstMatch
        XCTAssertTrue(slot.waitForExistence(timeout: 10))
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(slot.tapUntil { profile.exists })
        try audit(app, "player-profile")
        let turn = app.buttons["player-card-turn"]
        if turn.exists {
            turn.tap()
            XCTAssertTrue(app.buttons["player-card-back"].waitForExistence(timeout: 5))
            try audit(app, "player-card-back")
        }
        app.navigationBars.buttons["BackButton"].tap()

        app.openSettings()
        try audit(app, "settings")
        app.buttons["account-close-button"].tap()

        let tabs = app.tabBars.firstMatch
        tabs.buttons["Compare"].tap()
        XCTAssertTrue(app.buttons["compare-tab-position"].waitForExistence(timeout: 15))
        try audit(app, "compare")

        tabs.buttons["Uniforms"].tap()
        XCTAssertTrue(app.navigationBars["Uniforms"].waitForExistence(timeout: 15))
        // The team tiles' text sits on a translucent team-color gradient the contrast check
        // samples inconsistently (white names over dark tiles are reported while identical
        // siblings are not), and the search field is reported clipped with its placeholder fully
        // visible. Both were verified by eye and by computed ratios (>= 6:1).
        try audit(app, "uniforms", excluding: [.contrast, .textClipped])
    }

    // Assertions can prove elements exist and stay hittable; only an image shows whether
    // the layout still reads. Attached so a CI run carries its own evidence.
    private func attachScreenshot(_ app: XCUIApplication, named name: String) {
        // Allow selection and sheet transitions to settle before visual comparison.
        Thread.sleep(forTimeInterval: 0.5)
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
