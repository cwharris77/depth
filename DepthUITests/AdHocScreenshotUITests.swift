import XCTest

final class AdHocScreenshotUITests: XCTestCase {
    @MainActor
    func testDraftLine() {
        for (flag, name) in [("NO", "before"), ("YES", "after")] {
            capture(flag: flag, row: 0, name: "\(name)-drafted")
        }
        capture(flag: "YES", row: 1, name: "after-backup")
    }

    @MainActor
    private func capture(flag: String, row: Int, name: String) {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments
            + ["UI_TESTING_START_TEAM=bills", "-featureFlag.draftHistory", flag]
        app.launch()
        let qb = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Josh Allen'"))
            .firstMatch
        XCTAssertTrue(qb.waitForExistence(timeout: 20), app.debugDescription)
        qb.tap()
        XCTAssertTrue(app.staticTexts["player-profile-full-name"].waitForExistence(timeout: 10))
        if row > 0 {
            let rows = app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH 'player-profile-full-depth-row-'"))
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
            rows.firstMatch.tap()
        }
        let line = app.staticTexts["player-profile-full-draft"]
        XCTAssertEqual(line.waitForExistence(timeout: 5), flag == "YES")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
