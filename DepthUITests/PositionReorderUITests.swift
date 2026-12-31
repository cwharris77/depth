import XCTest

// Reorder persistence, reached through edit mode in the
// PositionReorderSheet: "Edit Depth Chart" on → tap a wiggling player → drag rows, CUSTOM
// tag, Reset. Outside edit mode the same tap pushes the player profile. All writes go
// through the local-first override cache, so the order survives a relaunch with no
// account. Runs on the hermetic fixture backend (UI_TESTING_FIXTURE_BACKEND).
@MainActor
final class PositionReorderUITests: XCTestCase {

    func testSignedInReorderSurvivesSignOutAndRelaunchSeparatelyFromTeam() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_AUTH_SIGNED_IN",
                "-preferences.depthOverrideSyncEnabled", "NO",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(quarterback.waitForExistence(timeout: 5))
        let defaultLabel = quarterback.label

        openQuarterbackReorderSheet(app)
        let rows = reorderRows(app)
        rows.element(boundBy: 1).press(
            forDuration: 0.6, thenDragTo: rows.firstMatch,
            withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(app.staticTexts["player-profile-depth-custom"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        let customLabel = quarterback.label
        XCTAssertNotEqual(customLabel, defaultLabel)

        app.openSettings()
        app.buttons["settings-account"].tap()
        let signOut = app.buttons["settings-sign-out"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 5))
        XCTAssertTrue(signOut.tapUntil { app.buttons["settings-sign-in"].exists })
        app.buttons["account-close-button"].tap()
        XCTAssertTrue(quarterback.waitForExistence(timeout: 5))
        XCTAssertEqual(quarterback.label, customLabel)
        attachScreenshot(app, named: "custom-order-after-sign-out")

        app.terminate()
        app.launchArguments = XCUIApplication.hermeticRelaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertEqual(quarterback.label, defaultLabel)
        attachScreenshot(app, named: "team-after-relaunch")
        selectChart("depth-chart-mine", in: app)
        XCTAssertEqual(quarterback.label, customLabel)
        attachScreenshot(app, named: "custom-order-after-relaunch")
        app.buttons["depth-chart-team"].tap()
        XCTAssertEqual(quarterback.label, defaultLabel)
    }

    func testFieldExplainsReplacementAndKeepsListedStarterAccessible() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_QB_OUT",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        let dismiss = app.buttons["moved-up-key-dismiss"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
        attachScreenshot(app, named: "moved-up-key")
        dismiss.tap()
        let qb = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue((qb.value as? String)?.contains("Moved up") == true)
        attachScreenshot(app, named: "team-availability")
        app.openFieldMenu()
        app.buttons["wristband-injuries"].tap()
        let listed = app.buttons["listed-off-qb-0"]
        XCTAssertTrue(listed.waitForExistence(timeout: 5))
        XCTAssertTrue(listed.label.contains("#17 Allen"))
        XCTAssertTrue(listed.label.contains("Out"))
        XCTAssertTrue(app.buttons["next-off-qb-0"].label.contains("#11 Allen"))
        XCTAssertTrue(app.buttons["next-off-qb-0"].label.contains("Moved up"))
        attachScreenshot(app, named: "injury-report")
        listed.tap()
        let injury = app.staticTexts["player-profile-full-injury"]
        XCTAssertTrue(injury.waitForExistence(timeout: 5))
        XCTAssertEqual(injury.label.lowercased(), "out")
        attachScreenshot(app, named: "listed-profile")
    }

    /// Turns on "Edit Depth Chart" from the overflow menu and taps the Bills QB, which in
    /// edit mode opens the position's reorder sheet rather than the player profile.
    private func openQuarterbackReorderSheet(
        _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        app.openFieldMenu(file: file, line: line)
        let chartCell = app.buttons["wristband-my-chart"]
        if chartCell.waitForExistence(timeout: 2) { chartCell.tap() }
        let editToggle = app.buttons["edit-depth-order"]
        XCTAssertTrue(editToggle.waitForExistence(timeout: 5), file: file, line: line)
        editToggle.tap()
        XCTAssertTrue(
            app.buttons["depth-chart-editing-active"].waitForExistence(timeout: 5),
            "edit mode should be active", file: file, line: line
        )
        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(
            quarterback.waitForExistence(timeout: 10), "the Bills field should render its QB",
            file: file, line: line)
        quarterback.tap()
        XCTAssertTrue(
            app.scrollViews["position-reorder-sheet"].waitForExistence(timeout: 5),
            "an edit-mode tap should open the reorder sheet", file: file, line: line
        )
    }

    private func selectChart(_ segment: String, in app: XCUIApplication) {
        app.openFieldMenu()
        app.buttons["wristband-my-chart"].tap()
        let choice = app.buttons[segment]
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
    }

    private func reorderRows(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-profile-depth-reorder-row-'")
        )
    }

    private func attachScreenshot(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
