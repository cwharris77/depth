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
    private func resendCountdown(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(
            NSPredicate(format: "label MATCHES %@", "Send a new code in [1-9][0-9]*s")
        ).firstMatch
    }

    @MainActor
    private func openSignIn(in app: XCUIApplication) -> XCUIElement {
        app.openSettings()
        XCTAssertTrue(
            app.descendants(matching: .any)["settings-about-privacy"].waitForExistence(timeout: 15),
            "About should link to the privacy policy")
        let email = app.textFields["auth-email"]
        XCTAssertTrue(app.buttons["Sign In"].tapUntil { email.exists })
        for link in ["Terms of Service", "Privacy Policy"] {
            XCTAssertTrue(
                app.links[link].waitForExistence(timeout: 5), "sign-in should link to \(link)")
        }
        return email
    }

    @MainActor
    private func capture(_ app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
