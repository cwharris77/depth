import XCTest

final class AuthUITests: XCTestCase {
    @MainActor
    func testAnonymousUserCanOpenNativeSignIn() throws {
        let app = XCUIApplication()
        app.launchArguments = ["UI_TESTING_RESET_STATE"]
        app.launch()

        // Account moved out of the tab bar into a nav-bar trailing icon that
        // opens the settings content as a sheet. This journey deliberately waits on the
        // account affordance itself rather than a live roster response; Settings remains
        // reachable when the public-data request is slow or offline. 15s budgets
        // throughout: the first launch on a
        // cold CI simulator warms up slowly and each sheet presentation below adds
        // animation and idle-wait time add to each query's snapshot cost, so these waits allow
        // the sheet boundaries to settle on a cold simulator.
        let accountButton = app.buttons["account-button"]
        XCTAssertTrue(
            accountButton.waitForExistence(timeout: 15),
            "Account should be reachable from the nav bar")
        let version = app.staticTexts["settings-about-version"]
        XCTAssertTrue(
            accountButton.tapUntil(timeout: 15) { version.exists },
            "About should show the app version"
        )
        XCTAssertFalse(
            version.label.contains("("),
            "About should hide the internal build number from customers"
        )
        XCTAssertTrue(
            app.staticTexts["settings-about-disclaimer"].waitForExistence(timeout: 15),
            "About should show the non-affiliation disclaimer"
        )
        XCTAssertTrue(
            app.buttons["settings-about-privacy"].waitForExistence(timeout: 15),
            "About should link to the privacy policy (DEP-160 — reachable from within the app)"
        )

        let signInButton = app.buttons["Sign In"]
        XCTAssertTrue(
            signInButton.waitForExistence(timeout: 15),
            "anonymous settings should offer native sign-in"
        )
        XCTAssertTrue(
            signInButton.tapUntil(timeout: 15) { app.textFields["auth-email"].exists },
            "sign-in should present the native email OTP flow"
        )
        XCTAssertTrue(
            app.links["Terms of Service"].waitForExistence(timeout: 5),
            "the pre-submit disclosure should expose a separate Terms link"
        )
        XCTAssertTrue(
            app.links["Privacy Policy"].waitForExistence(timeout: 5),
            "the pre-submit disclosure should expose a separate Privacy link"
        )
        XCTAssertTrue(app.buttons["auth-send-code"].waitForExistence(timeout: 15))
        XCTAssertTrue(
            app.staticTexts["auth-signup-copy"].waitForExistence(timeout: 5),
            "the magic-code flow should explain that new users create an account here"
        )
    }
}
