import XCTest

// Deterministic App Store screenshot capture: a human-triggered release-prep tool, not a
// correctness gate, so the default scheme skips it. Run it with
// scripts/capture-appstore-screenshots.sh, which boots a disposable simulator, pins the status
// bar, runs this test on the Depth-AppStoreScreenshots scheme and exports the PNGs.
//
// Attachment names carry the store listing order. The test visits screens in whatever order
// needs the fewest team switches. Teams are pinned so reruns stay comparable.
@MainActor
final class AppStoreScreenshotsUITests: XCTestCase {
    func testCaptureAppStoreScreenshotSequence() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        // UI_TESTING_APPSTORE_SCREENSHOTS drives the deterministic app state (default team,
        // onboarding seen, signed out, shipped flag values). UI_TESTING_REDUCE_MOTION settles
        // animations. The last two arguments give a signed-out Feed one followed team.
        app.launchArguments = [
            "UI_TESTING_APPSTORE_SCREENSHOTS", "UI_TESTING_REDUCE_MOTION",
            "-preferences.favoriteTeamId", "seahawks", "-preferences.feedShowsAllTeams", "<false/>",
        ]
        app.launch()

        // 1. Offense.
        XCTAssertTrue(app.waitForDepthChart(), "the app should launch straight into a depth chart")
        let switcher = app.buttons["team-switcher-button"]
        XCTAssertTrue(
            switcher.waitForLabel(containing: "Seahawks"),
            "screenshot mode should start on the default team")
        // The true-scale tip sits over the field until dismissed, once for every later shot.
        let tipDismiss = app.buttons["Got it"]
        if tipDismiss.waitForExistence(timeout: 5) { tipDismiss.tap() }
        pickFormation("Shotgun 11", in: app)
        attachScreenshot(name: "01-depth-chart-offense")

        // 2. Defense.
        app.selectTeam("broncos", searching: "Broncos", expectedDisplayName: "Denver Broncos")
        let defenseTab = app.buttons["unit-tab-defense"]
        XCTAssertTrue(defenseTab.waitForExistence(timeout: 15))
        defenseTab.tap()
        XCTAssertTrue(app.waitForDepthChart())
        attachScreenshot(name: "02-depth-chart-defense")

        // 5. Player profile, from the same team's starting quarterback.
        app.buttons["unit-tab-offense"].tap()
        let qbSlot = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(qbSlot.waitForExistence(timeout: 20))
        qbSlot.tap()
        XCTAssertTrue(
            element(app, identifier: "player-profile-full-content").waitForExistence(timeout: 20))
        XCTAssertTrue(
            element(app, identifier: "player-profile-full-stats").waitForExistence(timeout: 20),
            "the profile should load its stats")
        attachScreenshot(name: "05-player-profile")
        let back = app.buttons.matching(
            NSPredicate(format: "identifier IN %@", ["BackButton", "back-to-field"])
        ).firstMatch
        back.tap()
        XCTAssertTrue(qbSlot.waitForExistence(timeout: 15))

        // 8. Team stats.
        app.selectTeam("lions", searching: "Lions", expectedDisplayName: "Detroit Lions")
        XCTAssertTrue(app.showPage("stats"), "the Stats page should render")
        XCTAssertTrue(
            app.staticTexts["Season stats"].waitForExistence(timeout: 30),
            "the season should load, not just its skeleton")
        attachScreenshot(name: "08-team-stats")
        XCTAssertTrue(app.showPage("roster"), "the field should come back")

        // 7. A past season's lineup and formations.
        app.selectTeam("49ers", searching: "49ers", expectedDisplayName: "San Francisco 49ers")
        app.openFieldMenu()
        app.buttons["history-destination"].tap()
        let season = app.buttons["history-season-2019"]
        XCTAssertTrue(app.buttons["history-season-close"].waitForExistence(timeout: 10))
        // A recent season is near the top, so it shows without flinging past it.
        XCTAssertTrue(season.waitForExistence(timeout: 20), "the season list should offer 2019")
        if !season.isHittable { app.swipeUp(velocity: .slow) }
        season.tap()
        XCTAssertTrue(
            app.buttons["roster-history-season-trigger"].waitForExistence(timeout: 20),
            "the past season should load")
        XCTAssertTrue(app.waitForDepthChart(timeout: 30))
        // Two backs, so the field doesn't repeat the first shot's shape.
        pickFormation(" 21,", in: app)
        attachScreenshot(name: "07-formation-history")

        // 3. Feed.
        app.buttons["root-tab-feed"].tap()
        let feedRow = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'feed-row-'")
        ).firstMatch
        XCTAssertTrue(feedRow.waitForExistence(timeout: 30), "the feed should have items")
        let playoffCard = app.buttons["feed-playoff-card"]
        XCTAssertTrue(
            playoffCard.waitForExistence(timeout: 20),
            "the feed should offer the bracket (the app shows it November 15 through February)")
        XCTAssertFalse(
            playoffCard.label.contains("Out of the playoffs"),
            "follow a team still in the playoffs before capturing")
        attachScreenshot(name: "03-team-feed")

        // 4. Playoff bracket.
        playoffCard.tap()
        let game = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'playoff-game-'")
        ).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 30), "the bracket should list games")
        attachScreenshot(name: "04-playoff-bracket")
        app.buttons["bracket-close"].tap()

        // 6. Compare, by team.
        app.buttons["root-tab-compare"].tap()
        pickCompareTeam(into: "a", teamId: "seahawks", query: "Seahawks", app: app)
        pickCompareTeam(into: "b", teamId: "bills", query: "Bills", app: app)
        let byTeamTab = app.buttons["compare-tab-matchup"]
        XCTAssertTrue(byTeamTab.waitForExistence(timeout: 10))
        byTeamTab.tap()
        XCTAssertTrue(element(app, identifier: "compare-content").waitForExistence(timeout: 20))
        attachScreenshot(name: "06-compare")

        // 9. Uniform archive.
        app.buttons["root-tab-uniforms"].tap()
        let uniformTeam = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'uniforms-team-'")
        ).firstMatch
        XCTAssertTrue(uniformTeam.waitForExistence(timeout: 20))
        attachScreenshot(name: "09-uniform-archive")

        // 10. One kit. The grid is lazy, so scroll until the team exists.
        let packers = element(app, identifier: "uniforms-team-packers")
        var scrolls = 0
        while !(packers.exists && packers.isHittable) && scrolls < 12 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(packers.waitForExistence(timeout: 5))
        packers.tap()
        XCTAssertTrue(element(app, identifier: "uniform-team-detail").waitForExistence(timeout: 20))
        let kitRow = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'uniform-kit-row-'")
        ).firstMatch
        XCTAssertTrue(kitRow.waitForExistence(timeout: 15))
        kitRow.tap()
        XCTAssertTrue(element(app, identifier: "uniform-kit-detail").waitForExistence(timeout: 15))
        attachScreenshot(name: "10-uniform-kit-detail")
    }

    // MARK: - Helpers

    /// Look an element up by identifier without committing to an element *type*.
    /// `stats-content` and `compare-content` both sit on ScrollViews, so querying
    /// `app.otherElements` for them silently never resolves — the query is valid, it just
    /// matches nothing, and the failure reads as "the page never rendered" rather than
    /// "you asked the wrong collection". Type-agnostic lookup also survives one of these
    /// containers changing from a ScrollView to something else.
    private func element(_ app: XCUIApplication, identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Puts the field in `name` through the wristband, so the frame doesn't depend on which
    /// formation the backend ranks first.
    private func pickFormation(_ name: String, in app: XCUIApplication) {
        app.openFieldMenu()
        let formation = app.buttons.matching(
            NSPredicate(format: "identifier == 'formation-row' AND label CONTAINS %@", name)
        ).firstMatch
        XCTAssertTrue(formation.waitForExistence(timeout: 10), "the wristband should list \(name)")
        formation.tap()
        XCTAssertTrue(formation.waitForNonExistence(timeout: 10), "the wristband should close")
        XCTAssertTrue(app.waitForDepthChart())
    }

    private func pickCompareTeam(
        into slot: String, teamId: String, query: String, app: XCUIApplication
    ) {
        let slotButton = app.buttons["compare-slot-\(slot)"]
        XCTAssertTrue(slotButton.waitForExistence(timeout: 15))
        slotButton.tap()
        app.chooseTeamRow(teamId, searching: query)
    }

    /// `XCUIScreen.main.screenshot()` captures the simulator's full physical framebuffer
    /// at native device resolution (no simulator bezel/chrome — that's rendered by the
    /// Simulator.app window, never part of the captured buffer) rather than
    /// `XCUIApplication.screenshot()`, which is scoped to the app's own window frame.
    /// The capture script checks the pixel size, so only the full-screen API will do.
    private func attachScreenshot(name: String) {
        // Page transitions and artwork outlast the elements the waits above look for.
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
