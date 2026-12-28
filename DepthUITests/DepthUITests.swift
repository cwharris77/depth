import XCTest

// The core journeys, part of the short UI set run before each release. The app launches
// straight into a depth chart rather than a team list, so a journey that needs another team
// opens the switcher sheet (`selectTeam`, UITestHelpers.swift). Runs on the hermetic fixture
// backend (UI_TESTING_FIXTURE_BACKEND), a checked-in snapshot rather than a live database.
@MainActor
final class DepthUITests: XCTestCase {
    func testForcedUpdateAlertIsRepresentedAfterTappingUpdate() throws {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_FORCE_UPDATE_GATE"
            ]
        app.launch()

        let alert = app.alerts["Update is available!"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "a build below the minimum is blocked")
        alert.buttons["Update"].tap()

        // The alert is dismissed by its button and must come straight back.
        XCTAssertTrue(
            alert.waitForExistence(timeout: 5), "the update alert must be re-presented")
        XCTAssertFalse(app.buttons["unit-tab-offense"].exists, "the app must not mount behind it")
    }

    func testLaunchesIntoAChartThenSwitchesTeamAndOpensPlayerDetail() throws {
        switchTeamAndOpenPlayer(extraArguments: [])
    }

    /// Release builds keep unlaunched feature flags off, so the same journey also runs in the
    /// look customers have.
    func testClassicLookSwitchesTeamAndOpensPlayerDetail() throws {
        switchTeamAndOpenPlayer(extraArguments: XCUIApplication.classicLookArguments)
    }

    private func switchTeamAndOpenPlayer(extraArguments: [String]) {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments + extraArguments
        app.launch()

        // No stored preference → the default team's chart is the launch destination.
        XCTAssertTrue(app.waitForDepthChart(), "the app should launch straight into a depth chart")

        app.selectTeam("bills", searching: "Bills", expectedDisplayName: "Buffalo Bills")

        let unitTab = app.buttons["unit-tab-offense"]
        XCTAssertTrue(
            unitTab.waitForExistence(timeout: 10),
            "depth chart should render the unit tab bar once the team snapshot loads")

        let playerSlot = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-slot-'")
        ).firstMatch
        XCTAssertTrue(
            playerSlot.waitForExistence(timeout: 10),
            "at least one filled depth-chart slot should be tappable")
        playerSlot.tap()

        // A field tap pushes the full player profile — there is no
        // card sheet in between.
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(
            profile.waitForExistence(timeout: 5), "tapping a player should push the player profile")
        XCTAssertTrue(
            app.staticTexts["player-profile-full-name"].waitForExistence(timeout: 5),
            "profile should show the player name"
        )
        XCTAssertTrue(
            app.staticTexts["player-profile-full-position"].waitForExistence(timeout: 5),
            "profile should show the full position"
        )
        XCTAssertTrue(
            app.staticTexts["player-profile-full-status"].waitForExistence(timeout: 5),
            "profile should show player status"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-vitals"].waitForExistence(
                timeout: 5),
            "profile should show the vitals strip"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-depth"].waitForExistence(
                timeout: 5),
            "a profile opened from the depth chart should show the position depth list"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-stats"].waitForExistence(
                timeout: 10),
            "profile should resolve a stats state"
        )
        // Historical rosters hide the BIO section, so a live roster must show it.
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-bio"].waitForExistence(timeout: 5),
            "a live-roster profile should show the BIO section"
        )

        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5), "back should pop the profile")
        XCTAssertTrue(
            playerSlot.waitForExistence(timeout: 5), "back should return to the depth chart")
    }

    /// Global search's cross-team player hit must *push* the full
    /// profile, not present the deleted card sheet. This is the one path where
    /// `TeamDetailView.presentRequestedPlayer` runs from inside `.task` on a subtree
    /// `.id(teamId)` has just rebuilt — picking a player on the already-current team goes
    /// through the `onChange` branch instead — so the push it now drives needs its own cover.
    func testCrossTeamPlayerSearchPushesThatPlayersProfile() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        // Sam Darnold is the fixture Seahawks' QB, a different team than the Bills chart on
        // screen, so this hit exercises the team-switch-then-present path.
        app.searchEverything("Darnold")

        let hit = app.descendants(matching: .any)["player-hit-3912547"]
        XCTAssertTrue(
            hit.waitForExistence(timeout: 15),
            "searching \"Darnold\" should surface the Seahawks QB")

        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(
            hit.tapUntil(timeout: 20) { profile.exists },
            "picking a cross-team search hit should push that player's profile"
        )
        let name = app.staticTexts["player-profile-full-name"]
        XCTAssertTrue(
            name.waitForExistence(timeout: 10), "the pushed profile should show the player's name")
        let switcher = app.buttons["team-switcher-button"]
        XCTAssertEqual(
            name.label, "Sam Darnold",
            "the pushed profile should be the player that was searched for")

        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5), "one back tap should pop the profile")
        XCTAssertTrue(app.waitForDepthChart(), "back should land on a field")
        // The team switcher lives in the field's toolbar, which the pushed profile covers —
        // so the "pushed on the hit's own team" half of the assertion waits until back has
        // returned to the field underneath.
        XCTAssertTrue(
            switcher.waitForLabel(containing: "Seattle Seahawks"),
            "the profile should have pushed on the hit's own team, got \"\(switcher.label)\""
        )
    }

    /// The tab bar exists and its two
    /// content tabs (Depth Charts, Compare) plus the Uniforms tab are reachable. Account
    /// is no longer a tab — it's a nav-bar trailing icon on the team page, covered
    /// separately below.
    func testTabBarReachesAllThreeDestinations() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(), "Depth Charts should be the launch tab")

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10), "the app should present a bottom tab bar")

        // the real compare UI renders the two team-slot pickers + the
        // Matchup/By-position switcher, plus the "Pick two teams to compare" prompt
        // (no teams picked on a fresh launch — the placeholder "coming soon" is gone).
        XCTAssertTrue(
            tabs.buttons["Compare"].tapUntil { app.scrollViews["compare-content"].exists },
            "Compare should render its team-slot picker content"
        )
        XCTAssertTrue(
            app.staticTexts["Pick two teams to compare"].waitForExistence(timeout: 5),
            "Compare should prompt to pick two teams on first load"
        )

        XCTAssertTrue(
            tabs.buttons["Uniforms"].tapUntil { app.navigationBars["Uniforms"].exists },
            "Uniforms should render its own content"
        )

        XCTAssertTrue(
            app.fieldTab.tapUntil(timeout: 15) { app.hasDepthChart },
            "returning to Depth Charts should show the chart again"
        )

        // Account is now a nav-bar trailing icon on the team page, opening the
        // settings content as a sheet rather than switching tabs.
        let accountButton = app.buttons["account-button"]
        XCTAssertTrue(
            accountButton.waitForExistence(timeout: 10),
            "Account should be reachable from the nav bar")
        XCTAssertTrue(
            accountButton.tapUntil { app.staticTexts["settings-about-version"].exists },
            "Account should render the settings content"
        )
    }
}
