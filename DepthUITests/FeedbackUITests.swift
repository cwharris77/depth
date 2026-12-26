import XCTest

final class FeedbackUITests: XCTestCase {
    @MainActor

    func testSignedOutFanCanPrepareFeedback() {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        app.openSettings()
        let feedback = app.buttons["settings-send-feedback"]
        for _ in 0..<4 where !feedback.isHittable { app.swipeUp() }
        feedback.tap()

        let message = app.descendants(matching: .any)["feedback-message"]
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        message.tap()
        message.typeText("I found my team.")
        let openDraft = app.buttons["Open Email Draft"]
        if !openDraft.isHittable { app.swipeUp() }
        XCTAssertTrue(openDraft.isEnabled)
    }
    @MainActor
    func testUniformReportUsesSharedCloseAndPreservesContext() {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))
        app.tabBars.buttons["Uniforms"].tap()
        let bills = app.buttons["uniforms-team-bills"]
        XCTAssertTrue(bills.waitForExistence(timeout: 15))
        bills.tap()
        let home = app.buttons["uniform-kit-row-bills-home-2011"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        home.tap()
        let report = app.buttons["uniform-report-issue"]
        for _ in 0..<5 where !report.isHittable { app.swipeUp() }
        XCTAssertTrue(report.isHittable)
        app.swipeUp()
        let link = XCTAttachment(screenshot: app.screenshot())
        link.name = "uniform-report-neutral-link"
        link.lifetime = .keepAlways
        add(link)
        report.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.05)).tap()
        let close = app.buttons["feedback-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(close.frame.midX, app.frame.midX)
        XCTAssertTrue(app.staticTexts["Buffalo Bills"].exists)
        XCTAssertTrue(app.staticTexts["Home"].exists)
        let sheet = XCTAttachment(screenshot: app.screenshot())
        sheet.name = "uniform-report-shared-sheet"
        sheet.lifetime = .keepAlways
        add(sheet)
        close.tap()
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        report.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.95)).tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
    }
}
