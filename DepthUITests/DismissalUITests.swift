import XCTest

/// Every sheet and pushed screen has an intentional way out: a Close control on each sheet
/// (with the two documented exceptions), a swipe-down dismiss, and an interactive edge swipe
/// that pops each push. The convention is in `Depth/Support/DepthSheet.swift`.
@MainActor
final class DismissalUITests: XCTestCase {
    private struct SheetCase {
        let name: String
        let open: @MainActor (XCUIApplication) -> Void
        let marker: @MainActor (XCUIApplication) -> XCUIElement
        /// A medium-detent sheet leaves the page visible above it, so tapping there dismisses.
        let dismissesFromBackdrop: Bool
    }

    private let sheets: [SheetCase] = [
        SheetCase(
            name: "Settings",
            open: { $0.openSettings() },
            marker: { $0.navigationBars["Settings"] },
            dismissesFromBackdrop: false),
        SheetCase(
            name: "Team switcher",
            open: { $0.buttons["team-switcher-button"].tap() },
            marker: { $0.otherElements["team-switcher-sheet"] },
            dismissesFromBackdrop: false),
        SheetCase(
            name: "Seasons",
            open: {
                $0.buttons["depth-chart-overflow"].tap()
                $0.buttons["history-destination"].tap()
            },
            marker: { $0.navigationBars["Seasons"] },
            dismissesFromBackdrop: false),
        SheetCase(
            name: "Formations",
            open: {
                $0.buttons["depth-chart-overflow"].tap()
                $0.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Formations'"))
                    .firstMatch.tap()
            },
            marker: { $0.navigationBars["Formations"] },
            dismissesFromBackdrop: true),
        SheetCase(
            name: "Team feed",
            open: { $0.buttons["team-feed-button"].tap() },
            marker: { $0.navigationBars["What's new"] },
            dismissesFromBackdrop: false),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    /// The formation sheet and the bell belong to the classic look.
    private func launchBills(classic: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "\(XCUIApplication.uiTestingStartTeamArgPrefix)bills",
                "-featureFlag.proactiveNotifications", "YES",
            ] + (classic ? XCUIApplication.classicLookArguments : [])
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(), "the Bills chart should render")
        return app
    }

    /// The X dismisses, and so does dragging the sheet down from its title bar.
    func testEverySheetClosesWithItsXAndWithASwipeDown() {
        let app = launchBills(classic: true)
        for sheet in sheets {
            sheet.open(app)
            let marker = sheet.marker(app)
            XCTAssertTrue(marker.waitForExistence(timeout: 10), "\(sheet.name) should open")
            let close = app.buttons["Close"].firstMatch
            XCTAssertTrue(close.waitForExistence(timeout: 5), "\(sheet.name) should offer a Close")
            close.tap()
            XCTAssertTrue(marker.waitForAbsence(timeout: 5), "Close should dismiss \(sheet.name)")

            sheet.open(app)
            XCTAssertTrue(marker.waitForExistence(timeout: 10), "\(sheet.name) should reopen")
            app.dragSheetDown(from: app.buttons["Close"].firstMatch)
            XCTAssertTrue(
                marker.waitForAbsence(timeout: 5), "a swipe down should dismiss \(sheet.name)")
        }
    }

    func testMediumSheetsDismissFromTheBackdrop() {
        let app = launchBills(classic: true)
        for sheet in sheets where sheet.dismissesFromBackdrop {
            sheet.open(app)
            XCTAssertTrue(sheet.marker(app).waitForExistence(timeout: 10))
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
            XCTAssertTrue(
                sheet.marker(app).waitForAbsence(timeout: 5),
                "tapping outside \(sheet.name) should dismiss it")
        }
    }

    func testUniformArchiveAboutAndFilterSheetsHaveTheirOwnWayOut() {
        let app = launchBills()
        app.tabBars.buttons["Uniforms"].tap()

        let about = app.buttons["uniforms-about"]
        XCTAssertTrue(about.waitForExistence(timeout: 20))
        about.tap()
        let aboutSheet = app.descendants(matching: .any)["uniforms-about-sheet"]
        XCTAssertTrue(aboutSheet.waitForExistence(timeout: 10))
        app.buttons["uniforms-about-close"].tap()
        XCTAssertTrue(aboutSheet.waitForAbsence(timeout: 5))

        // The filter sheet is the documented exception: no X, a visible grabber, and the
        // bottom apply button as its explicit exit.
        let filter = app.buttons["uniforms-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 10))
        filter.tap()
        let filterSheet = app.descendants(matching: .any)["uniform-filter-sheet"]
        XCTAssertTrue(filterSheet.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Close"].exists, "the filter sheet has no X by design")
        let grab = filterSheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        grab.press(forDuration: 0.05, thenDragTo: grab.withOffset(CGVector(dx: 0, dy: 500)))
        XCTAssertTrue(filterSheet.waitForAbsence(timeout: 5), "the grabber should dismiss it")
    }

    func testStatsLensAndUniformKitPushesPopWithAnEdgeSwipe() {
        let app = launchBills()

        XCTAssertTrue(app.showPage("stats"))
        let recordRow = app.buttons["stats-lens-row-record"]
        for _ in 0..<4 where !recordRow.isHittable { app.scrollViews["stats-content"].swipeUp() }
        recordRow.tap()
        let ledger = app.scrollViews["stats-reference-record"]
        XCTAssertTrue(ledger.waitForExistence(timeout: 10))
        app.popWithEdgeSwipe()
        XCTAssertTrue(ledger.waitForAbsence(timeout: 5), "an edge swipe should pop the lens ledger")

        app.tabBars.buttons["Uniforms"].tap()
        let team = app.buttons["uniforms-team-bills"]
        XCTAssertTrue(team.waitForExistence(timeout: 20))
        team.tap()
        let kit = app.buttons["uniform-kit-row-bills-home-2011"]
        XCTAssertTrue(kit.waitForExistence(timeout: 10))
        kit.tap()
        let detail = app.descendants(matching: .any)["uniform-kit-detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        app.popWithEdgeSwipe()
        XCTAssertTrue(detail.waitForAbsence(timeout: 5), "an edge swipe should pop the kit page")
        XCTAssertTrue(kit.waitForExistence(timeout: 5))
    }
}

extension XCUIApplication {
    /// An interactive back swipe from the left edge.
    func popWithEdgeSwipe() {
        let edge = coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        edge.press(
            forDuration: 0.05,
            thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
    }

    /// Drags down from the sheet's title bar, at the height of its Close control.
    func dragSheetDown(from close: XCUIElement) {
        let origin = coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: frame.width / 2, dy: close.frame.midY))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 500)))
    }
}
