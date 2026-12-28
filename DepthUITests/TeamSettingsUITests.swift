import XCTest

/// Settings led by the favorite team, the wall of followed teams, and email sign-in.
@MainActor
final class TeamSettingsUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(favorite: String? = "seahawks", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments
            + (favorite.map { ["UI_TESTING_FAVORITE_TEAM=\($0)"] } ?? []) + extra
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !element.isHittable { app.swipeUp() }
    }

    private func keepScreenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testFollowingTeamsNarrowsTheFeedAndStaysAfterRelaunch() {
        let app = launch()
        app.openSettings()
        let entry = app.buttons["settings-followed-teams"]
        XCTAssertEqual(entry.value as? String, "All teams")
        entry.tap()
        let all = app.buttons["followed-teams-all"]
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        XCTAssertTrue(all.isSelected)
        XCTAssertTrue(app.buttons["followed-team-seahawks"].isSelected)
        all.tap()
        XCTAssertTrue(
            element(app, "followed-teams-summary").waitForLabel(containing: "only the Seahawks"))
        let cardinals = app.buttons["followed-team-cardinals"]
        cardinals.tap()
        XCTAssertTrue(cardinals.waitForSelected())
        XCTAssertFalse(all.isSelected)
        XCTAssertTrue(
            element(app, "followed-teams-summary").waitForLabel(containing: "these 2 teams"))
        keepScreenshot(app, "followed-teams")
        app.buttons["BackButton"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCTAssertEqual(entry.value as? String, "2 teams")
        app.terminate()

        app.launchArguments = XCUIApplication.hermeticRelaunchArguments
        app.launch()
        app.buttons["root-tab-feed"].tap()
        let own = app.buttons["feed-row-fixture-event-next-man-up"]
        XCTAssertTrue(own.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["feed-row-bills-fixture-event-next-man-up"].exists)
        let change = app.buttons["feed-change-teams"]
        // The list runs on under the tab bar, where a covered button still reads as hittable.
        for _ in 0..<4 { element(app, "feed-page").swipeUp() }
        keepScreenshot(app, "feed-followed-teams")
        change.tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
    }

    func testTheFavoritesCardOpensItsNotifications() {
        let app = launch(extra: ["UI_TESTING_NOTIFICATIONS_AUTHORIZED"])
        app.openSettings()
        app.buttons["settings-followed-teams"].tap()
        let favorite = app.buttons["followed-team-seahawks"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 5))
        favorite.tap()
        let everything = app.buttons["settings-notifications-tier-everything"]
        XCTAssertTrue(everything.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings-notifications-tier-big_moments"].isSelected)
        everything.tap()
        XCTAssertTrue(everything.waitForSelected())
        keepScreenshot(app, "team-notifications")
        XCTAssertFalse(app.buttons["team-unfollow"].exists)
    }

    func testAFollowedTeamHasItsOwnLevelUntilUnfollowed() {
        let app = launch(extra: ["UI_TESTING_NOTIFICATIONS_AUTHORIZED"])
        app.openSettings()
        app.buttons["settings-followed-teams"].tap()
        let cardinals = app.buttons["followed-team-cardinals"]
        XCTAssertTrue(cardinals.waitForExistence(timeout: 5))
        cardinals.tap()
        XCTAssertTrue(cardinals.waitForSelected())
        XCTAssertEqual(cardinals.value as? String, "Following, notifications: Big moments")
        cardinals.tap()
        let off = app.buttons["settings-notifications-tier-off"]
        XCTAssertTrue(off.waitForExistence(timeout: 5))
        keepScreenshot(app, "followed-team-sheet")
        off.tap()
        XCTAssertTrue(off.waitForSelected())
        app.buttons["team-notifications-close"].tap()
        XCTAssertTrue(off.waitForNonExistence(timeout: 5))
        XCTAssertEqual(cardinals.value as? String, "Following, notifications: Off")
        XCTAssertEqual(
            app.buttons["followed-team-seahawks"].value as? String,
            "Your team, notifications: Big moments")
        XCTAssertTrue(
            element(app, "followed-teams-summary").waitForLabel(
                containing: "Notifications from 1 team."))
        keepScreenshot(app, "followed-team-muted")

        cardinals.tap()
        app.buttons["team-unfollow"].tap()
        XCTAssertTrue(off.waitForNonExistence(timeout: 5))
        XCTAssertFalse(cardinals.isSelected)
        cardinals.tap()
        XCTAssertTrue(cardinals.waitForSelected())
        XCTAssertEqual(cardinals.value as? String, "Following, notifications: Big moments")
    }

    func testARefusalOnTheFirstFollowPointsToIOSSettings() {
        let app = launch()
        app.openSettings()
        app.buttons["settings-followed-teams"].tap()
        let notice = app.buttons["followed-teams-system-settings"]
        let cardinals = app.buttons["followed-team-cardinals"]
        XCTAssertTrue(cardinals.waitForExistence(timeout: 5))
        XCTAssertFalse(notice.exists)
        cardinals.tap()
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        XCTAssertTrue(cardinals.isSelected)
        keepScreenshot(app, "followed-teams-refused")
    }

    func testARefusedPermissionLeadsToIOSSettings() {
        let app = launch()
        app.openSettings()
        app.buttons["settings-followed-teams"].tap()
        app.buttons["followed-team-seahawks"].tap()
        let bigMoments = app.buttons["settings-notifications-tier-big_moments"]
        XCTAssertTrue(bigMoments.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings-notifications-tier-off"].isSelected)
        // Nothing grants permission in a UI test, so asking is refused.
        bigMoments.tap()
        XCTAssertTrue(
            app.buttons["settings-notifications-system-settings"].waitForExistence(timeout: 5))
    }

    func testANewReaderSignsInThenOut() {
        let app = launch()
        app.openSettings()
        signIn(app, expecting: "Account created")
        let account = app.buttons["settings-account"]
        XCTAssertTrue(account.waitForExistence(timeout: 10))
        XCTAssertTrue(account.label.contains("fan@example.com"))
        account.tap()
        let signOut = app.buttons["settings-sign-out"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 5))
        keepScreenshot(app, "account")
        signOut.tap()
        XCTAssertTrue(app.buttons["settings-sign-in"].waitForExistence(timeout: 5))
        // Another code has to wait, and the button says how long.
        app.buttons["settings-sign-in"].tap()
        let send = app.buttons["auth-send-code"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertTrue(send.label.hasPrefix("Email me a code in "), "got \"\(send.label)\"")
    }

    func testAReturningReaderIsWelcomedBack() {
        let app = launch(extra: ["UI_TESTING_AUTH_SIGNED_IN"])
        app.openSettings()
        app.buttons["settings-account"].tap()
        let signOut = app.buttons["settings-sign-out"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 5))
        signOut.tap()
        XCTAssertTrue(app.buttons["settings-sign-in"].waitForExistence(timeout: 5))
        signIn(app, email: "fixture@example.com", expecting: "Welcome back")
        XCTAssertTrue(app.buttons["settings-account"].waitForExistence(timeout: 10))
    }

    func testGoingBackFromTheCodeFixesTheAddress() {
        let app = launch()
        app.openSettings()
        app.buttons["settings-sign-in"].tap()
        let email = app.textFields["auth-email"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.typeTextAfterFocusing("fan@typo.example.com", in: app)
        app.buttons["auth-send-code"].tap()
        let code = app.textFields["auth-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        code.typeTextAfterFocusing("111111", in: app)
        XCTAssertTrue(element(app, "auth-error").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["auth-verify-code"].exists)
        keepScreenshot(app, "code-refused")
        app.buttons["BackButton"].tap()
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["auth-send-code"].label, "Enter the code we sent")
        app.buttons["auth-send-code"].tap()
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["auth-verify-code"].exists, "the typed code can still be sent")
    }

    func testWithoutAFavoriteTheHeaderPicksOne() {
        let app = launch(favorite: nil)
        app.openSettings()
        XCTAssertFalse(app.switches["settings-start-on-favorite"].exists)
        keepScreenshot(app, "settings-no-favorite")
        app.buttons["settings-favorite-team"].tap()
        app.chooseTeamRow("bills", searching: "Bills")
        XCTAssertTrue(
            app.buttons["settings-favorite-team"].waitForLabel(containing: "Buffalo Bills"))
        let toggle = app.switches["settings-start-on-favorite"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        scroll(to: app.buttons["settings-field-name-mode-inlineOnly"], in: app)
        app.buttons["settings-field-name-mode-inlineOnly"].tap()
        XCTAssertTrue(
            element(app, "settings-field-name-caption").waitForLabel(containing: "left off"))
    }

    private func signIn(
        _ app: XCUIApplication, email address: String = "fan@example.com",
        expecting outcome: String
    ) {
        app.buttons["settings-sign-in"].tap()
        let email = app.textFields["auth-email"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.typeTextAfterFocusing(address, in: app)
        app.buttons["auth-send-code"].tap()
        let code = app.textFields["auth-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        code.typeTextAfterFocusing("246802", in: app)
        XCTAssertTrue(element(app, "auth-outcome").waitForLabel(containing: outcome))
    }
}
