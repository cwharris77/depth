import XCTest

final class AuthUITests: XCTestCase {
    @MainActor
    func testSignInAndResendCooldownWithFixture() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + XCUIApplication.classicSettingsArguments + [
                "UI_TESTING_AUTH_CODE=135790"
            ]
        app.launch()
        let code = app.textFields["auth-code"]
        openSignIn(in: app).typeTextAfterFocusing("fixture@example.com", in: app)
        XCTAssertTrue(
            app.buttons["auth-send-code"].tapUntil { code.exists },
            "Sending a fixture code should open the verification step"
        )
        XCTAssertTrue(resendCountdown(in: app).exists)
        XCTAssertFalse(app.buttons["Send a new code"].exists)
        capture(app, named: "auth-resend-countdown")

        code.typeTextAfterFocusing("13579", in: app)
        code.typeText("0")
        let manageAccount = app.buttons["auth-success-manage-account"]
        XCTAssertTrue(manageAccount.waitForExistence(timeout: 10))
        capture(app, named: "auth-signed-in")
        XCTAssertTrue(manageAccount.tapUntil { app.buttons["Sign Out"].exists })
    }

    @MainActor
    func testRateLimitedSendShowsCountdown() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + XCUIApplication.classicSettingsArguments + [
                "UI_TESTING_AUTH_ERROR=rateLimited"
            ]
        app.launch()
        openSignIn(in: app).typeTextAfterFocusing("fixture@example.com", in: app)
        let send = app.buttons["auth-send-code"]
        XCTAssertTrue(send.tapUntil { self.resendCountdown(in: app).exists })
        XCTAssertFalse(app.buttons["Send a new code"].exists)
        XCTAssertTrue(app.buttons["Use a different email"].tapUntil { send.exists })
        XCTAssertTrue(send.label.hasPrefix("Email me a code in "))
        XCTAssertFalse(send.isEnabled)
        capture(app, named: "auth-rate-limited-send-disabled")
    }

    @MainActor
    private func resendCountdown(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(
            NSPredicate(format: "label MATCHES %@", "Send a new code in [1-9][0-9]*s")
        ).firstMatch
    }

    @MainActor
    private func openSignIn(in app: XCUIApplication) -> XCUIElement {
        app.openSettings()
        let email = app.textFields["auth-email"]
        XCTAssertTrue(app.buttons["Sign In"].tapUntil { email.exists })
        return email
    }

    @MainActor
    private func capture(_ app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testAnonymousUserCanOpenNativeSignIn() throws {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + XCUIApplication.classicSettingsArguments
        app.launch()

        app.openSettings()
        let version = app.staticTexts["settings-about-version"]
        XCTAssertTrue(
            version.waitForExistence(timeout: 15),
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
            app.descendants(matching: .any)["settings-about-privacy"].waitForExistence(timeout: 15),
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
