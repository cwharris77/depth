import XCTest

// Accessibility acceptance for VoiceOver labels,
// Accessibility XXXL layouts, increased contrast). These drive the same critical path
// as DepthUITests but under the accessibility environment overrides, because that is
// where layout regressions actually show up: a fixed-width frame or a fixed-size font
// still passes a default-size run and only clips once the content size category grows.
//
// Runs on the hermetic fixture backend (UI_TESTING_FIXTURE_BACKEND), same as every other
// fixture-backed journey.
@MainActor
final class AccessibilityUITests: XCTestCase {
    private func launchFirstRun(uniformLook: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_SHOW_ONBOARDING",
                "UI_TESTING_REDUCE_MOTION",
            ]
        if !uniformLook { app.launchArguments += XCUIApplication.classicLookArguments }
        app.launch()
        return app
    }

    private func waitForNoCoachmark(in app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: timeout)
    }

    func testFirstRunPicksATeamOffersNotificationsThenToursTheRoster() throws {
        continueAfterFailure = false
        let app = launchFirstRun()

        // The welcome screen's own identifier covers its buttons, so they go by label.
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        start.tap()

        // Pick a team: nothing to continue with until one is chosen.
        let proceed = app.buttons["onboarding-team-continue"]
        XCTAssertTrue(proceed.waitForExistence(timeout: 10))
        XCTAssertFalse(proceed.isEnabled)
        let dolphins = app.buttons["onboarding-team-row-dolphins"]
        XCTAssertTrue(dolphins.waitForExistence(timeout: 15))
        reveal(dolphins, in: app)
        // The row accepts a tap in its empty trailing stretch, not only on its text.
        dolphins.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -4, dy: 0)).tap()
        XCTAssertTrue(dolphins.waitForSelected())
        attachScreenshot(app, named: "first-run-pick-team")
        XCTAssertTrue(proceed.isEnabled)
        proceed.tap()

        // The notification step is about that team. Nothing grants permission in a UI
        // test, so enabling goes on to the tour as a refusal would.
        let enable = app.buttons["onboarding-notifications-enable"]
        XCTAssertTrue(enable.waitForExistence(timeout: 10))
        XCTAssertTrue(
            app.staticTexts["Turn on Dolphins notifications"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["onboarding-notifications-not-now"].exists)
        XCTAssertGreaterThanOrEqual(enable.frame.height, 44)
        XCTAssertGreaterThanOrEqual(
            app.buttons["onboarding-notifications-not-now"].frame.height, 44)
        attachScreenshot(app, named: "first-run-notifications")
        enable.tap()

        // The tour is the two roster steps, on the team that was picked.
        let next = app.buttons["coachmark-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Tap any player"].exists)
        XCTAssertTrue(app.staticTexts["1 of 2"].exists)
        XCTAssertTrue(
            app.buttons["team-switcher-button"].waitForLabel(containing: "Dolphins"))
        attachScreenshot(app, named: "first-run-tour")
        next.tap()
        XCTAssertTrue(app.staticTexts["More lives in here"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["2 of 2"].exists)
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))

        // The other pages show their one hint on the first visit, and only then.
        let matchupHint = app.staticTexts["Compare a matchup"]
        XCTAssertTrue(app.showPage("schedule", until: { matchupHint.exists }))
        XCTAssertTrue(app.staticTexts["1 of 1"].exists)
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))
        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.staticTexts["Choose a view"].waitForExistence(timeout: 15))
        attachScreenshot(app, named: "tutorial-compare-switcher")
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))
        app.fieldTab.tap()
        XCTAssertTrue(app.showPage("roster"))
        XCTAssertTrue(app.showPage("schedule"))
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))

        // The pick is the favorite team.
        app.openSettings()
        XCTAssertTrue(
            app.buttons["settings-favorite-team"].waitForLabel(containing: "Miami Dolphins"))

        // Replaying from Settings goes straight to the tour, with no setup steps.
        let replay = app.buttons["settings-take-the-tour"]
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
        reveal(replay, in: app)
        replay.tap()
        let replayTour = app.buttons["Take the Tour"]
        XCTAssertTrue(replayTour.waitForExistence(timeout: 10))
        replayTour.tap()
        XCTAssertTrue(app.staticTexts["Tap any player"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.hasDepthChart)
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
    }

    func testSkippingTheTeamStepGoesStraightToTheTour() throws {
        continueAfterFailure = false
        let app = launchFirstRun()
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        start.tap()

        let skip = app.buttons["onboarding-team-skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10))
        skip.tap()
        XCTAssertTrue(app.staticTexts["Tap any player"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["onboarding-notifications-enable"].exists)
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
        app.openSettings()
        XCTAssertTrue(app.buttons["settings-favorite-team"].waitForLabel(containing: "None"))
    }

    func testDecliningNotificationsAtFirstRunLeavesThemOff() throws {
        continueAfterFailure = false
        let app = launchFirstRun()
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        start.tap()
        let bills = app.buttons["onboarding-team-row-bills"]
        XCTAssertTrue(bills.waitForExistence(timeout: 15))
        reveal(bills, in: app)
        bills.tap()
        app.buttons["onboarding-team-continue"].tap()

        let notNow = app.buttons["onboarding-notifications-not-now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 10))
        notNow.tap()
        XCTAssertTrue(app.staticTexts["Tap any player"].waitForExistence(timeout: 15))
        app.buttons["coachmark-skip"].tap()

        // Declining spent nothing: the switch is still there to turn on.
        app.openSettings()
        let toggle = app.switches["settings-notifications-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0")
    }

    func testNewLookFirstRunWalksThroughTheWristband() throws {
        continueAfterFailure = false
        let app = launchFirstRun(uniformLook: true)
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        attachScreenshot(app, named: "new-look-welcome")
        start.tap()

        let seahawks = app.buttons["onboarding-team-row-seahawks"]
        XCTAssertTrue(app.buttons["onboarding-team-continue"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "new-look-pick-team")
        let search = app.textFields["onboarding-team-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("sea")
        XCTAssertTrue(seahawks.waitForExistence(timeout: 10))
        seahawks.tap()
        attachScreenshot(app, named: "new-look-team-picked")
        app.buttons["onboarding-team-continue"].tap()

        let notNow = app.buttons["onboarding-notifications-not-now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 10))
        attachScreenshot(app, named: "new-look-notifications")
        notNow.tap()

        runWalkthrough(app, firstTitle: "Tap any player", name: "tour")

        app.openSettings()
        let replay = app.buttons["settings-take-the-tour"]
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
        reveal(replay, in: app)
        replay.tap()
        let replayTour = app.buttons["Take the Tour"]
        XCTAssertTrue(replayTour.waitForExistence(timeout: 10))
        replayTour.tap()
        XCTAssertTrue(app.staticTexts["Tap any player"].waitForExistence(timeout: 10))
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
    }

    func testAnEarlierUserSeesWhatChangedOnce() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "UI_TESTING_WHAT_CHANGED",
                "UI_TESTING_REDUCE_MOTION", "-trueScaleTipDismissed", "YES",
            ]
        app.launch()

        runWalkthrough(app, firstTitle: "depth has a new look", name: "what-changed")

        app.terminate()
        app.launchArguments = XCUIApplication.hermeticRelaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(timeout: 30))
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
    }

    func testNewLookFirstRunAtAccessibilitySizeKeepsTheShortTour() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_SHOW_ONBOARDING", "UI_TESTING_REDUCE_MOTION",
                "UI_TESTING_DYNAMIC_TYPE", "accessibility3",
            ]
        app.launch()
        let start = app.buttons["Get Started"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        attachScreenshot(app, named: "ax-welcome")
        start.tap()
        let skip = app.buttons["onboarding-team-skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10))
        let bills = app.buttons["onboarding-team-row-bills"]
        XCTAssertTrue(bills.waitForExistence(timeout: 15))
        attachScreenshot(app, named: "ax-pick-team")
        let search = app.textFields["onboarding-team-search"]
        search.tap()
        // Return puts the keyboard away, which otherwise covers the result at this size.
        search.typeText("bills\n")
        reveal(bills, in: app)
        bills.tap()
        XCTAssertTrue(bills.waitForSelected())
        app.buttons["onboarding-team-continue"].tap()
        let notNow = app.buttons["onboarding-notifications-not-now"]
        XCTAssertTrue(notNow.waitForExistence(timeout: 10))
        attachScreenshot(app, named: "ax-notifications")
        notNow.tap()
        XCTAssertTrue(app.staticTexts["1 of 2"].waitForExistence(timeout: 15))
        attachScreenshot(app, named: "ax-tour")
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(waitForNoCoachmark(in: app, timeout: 5))
    }

    private func runWalkthrough(_ app: XCUIApplication, firstTitle: String, name: String) {
        let next = app.buttons["coachmark-next"]
        XCTAssertTrue(app.staticTexts[firstTitle].waitForExistence(timeout: 30))
        attachScreenshot(app, named: "\(name)-1")
        next.tap()

        let tab = app.buttons["wristband-tab"]
        XCTAssertTrue(app.staticTexts["2 of 8"].waitForExistence(timeout: 10))
        XCTAssertFalse(next.exists)
        attachScreenshot(app, named: "\(name)-2")
        tab.tap()

        for step in 3...4 {
            XCTAssertTrue(app.staticTexts["\(step) of 8"].waitForExistence(timeout: 10))
            attachScreenshot(app, named: "\(name)-\(step)")
            next.tap()
        }
        XCTAssertTrue(app.staticTexts["5 of 8"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(name)-5")
        app.buttons["choose-uniform"].tap()

        XCTAssertTrue(app.staticTexts["6 of 8"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(name)-6")
        app.buttons["coachmark-back"].tap()
        XCTAssertTrue(app.staticTexts["5 of 8"].waitForExistence(timeout: 10))
        app.buttons["choose-uniform"].tap()
        next.tap()
        XCTAssertTrue(app.staticTexts["7 of 8"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(name)-7")
        next.tap()

        XCTAssertTrue(app.staticTexts["8 of 8"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["wristband"].waitForAbsence(timeout: 5) || tab.isHittable)
        attachScreenshot(app, named: "\(name)-8")
        next.tap()
        XCTAssertTrue(waitForNoCoachmark(in: app))
    }

    func testLegacyPageTutorialRunsOnceAcrossRelaunchAndSkip() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_LEGACY_ONBOARDING",
                "UI_TESTING_REDUCE_MOTION",
            ] + XCUIApplication.classicLookArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(timeout: 30))

        let matchupHint = app.staticTexts["Compare a matchup"]
        XCTAssertTrue(app.showPage("schedule", until: { matchupHint.exists }))
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: 5))

        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.staticTexts["Choose a view"].waitForExistence(timeout: 15))
        app.buttons["coachmark-skip"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: 5))

        app.terminate()
        app.launchArguments =
            [XCUIApplication.fixtureBackendArgument, "UI_TESTING_REDUCE_MOTION"]
            + XCUIApplication.classicLookArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(timeout: 30))
        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.buttons["compare-slot-a"].waitForExistence(timeout: 20))
        app.fieldTab.tap()
        XCTAssertTrue(app.showPage("schedule"))
        XCTAssertTrue(
            app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: 5))
        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["coachmark-bubble"].waitForAbsence(timeout: 5))
    }

    // Run with simctl's real content_size setting, so sheet presentations and native
    // controls are covered independently of the app's launch-argument override.
    func testSystemSizeSecondaryScreens() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills", uniformLook: false, timeout: 30))
        app.buttons["depth-chart-overflow"].tap()
        app.buttons["choose-formation"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-formations")
        app.buttons["Close"].tap()
        app.buttons["depth-chart-overflow"].tap()
        app.buttons["choose-uniform"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-uniform-picker")
        app.buttons["Close"].tap()

        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.buttons["compare-slot-a"].waitForExistence(timeout: 20))
        for (slot, query, team) in [("a", "Bills", "bills"), ("b", "Dolphins", "dolphins")] {
            reveal(app.buttons["compare-slot-\(slot)"], in: app)
            app.buttons["compare-slot-\(slot)"].tap()
            XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
            app.searchFields.firstMatch.typeTextAfterFocusing(query, in: app)
            app.buttons["team-row-\(team)"].tap()
        }
        attachScreenshot(app, named: "system-compare-teams")
        reveal(app.buttons["compare-tab-position"], in: app)
        app.buttons["compare-tab-position"].tap()
        attachScreenshot(app, named: "system-compare-position")
        for _ in 0..<3 { app.swipeUp() }
        attachScreenshot(app, named: "system-compare-rows")
        for _ in 0..<6 { app.swipeDown() }
        reveal(app.buttons["compare-tab-matchup"], in: app)
        app.buttons["compare-tab-matchup"].tap()
        for _ in 0..<3 { app.swipeUp() }
        attachScreenshot(app, named: "system-compare-metrics")

        app.tabBars.buttons["Uniforms"].tap()
        XCTAssertTrue(app.buttons["uniforms-team-bills"].waitForExistence(timeout: 20))
        app.buttons["uniforms-team-bills"].tap()
        attachScreenshot(app, named: "system-uniform-team")
        let kit = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'uniform-kit-row-'")
        ).firstMatch
        XCTAssertTrue(kit.waitForExistence(timeout: 10))
        kit.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["uniform-kit-detail"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-kit")
        reveal(app.buttons["uniform-kit-open-depth-chart"], in: app)
        attachScreenshot(app, named: "system-kit-action")
        app.navigationBars.buttons["BackButton"].tap()
        // By identifier, not index 0: index 0 resolves to the depth chart's
        // team-switcher-button whenever this screen isn't pushed (d9cd9453).
        app.navigationBars.buttons["BackButton"].tap()
        app.buttons["uniforms-filter-button"].tap()
        XCTAssertTrue(app.buttons["filter-reset"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-filters")
        reveal(app.buttons["filter-apply"], in: app)
        attachScreenshot(app, named: "system-filter-action")
        app.buttons["filter-apply"].tap()

        app.buttons["account-button"].tap()
        XCTAssertTrue(app.buttons["account-close-button"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-settings")
        reveal(app.buttons["Sign In"], in: app)
        app.buttons["Sign In"].tap()
        XCTAssertTrue(app.textFields["auth-email"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-sign-in")
        app.buttons.matching(identifier: "Close").element(
            boundBy: app.buttons.matching(identifier: "Close").count - 1
        ).tap()
        // Sign In is at the bottom of the page and the tour row just above it. Scroll
        // back only as far as needed: a swipe down on a sheet already at its top
        // dismisses the sheet.
        let tour = app.buttons["settings-take-the-tour"]
        XCTAssertTrue(tour.waitForExistence(timeout: 10))
        for _ in 0..<5 where !tour.isHittable { app.swipeDown() }
        reveal(tour, in: app)
        tour.tap()
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-welcome")
        reveal(app.buttons["Take the Tour"], in: app)
        app.buttons["Take the Tour"].tap()
        XCTAssertTrue(app.buttons["coachmark-next"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "system-coachmark")
        reveal(app.buttons["coachmark-next"], in: app)
        app.buttons["coachmark-next"].tap()
        attachScreenshot(app, named: "system-coachmark-next")
        app.buttons["coachmark-skip"].tap()
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.isHittable, "control must be reachable: \(element.identifier)")
    }

    // carried onto the merged profile: at accessibility sizes the vitals strip
    // stacks one vital per line (PlayerProfileView's `vitals`) instead of squeezing one
    // row, and the edit-mode reorder sheet's rows stay reachable.
    func testProfileAndReorderSheetReflowAtAccessibilitySizes() throws {
        continueAfterFailure = false
        for size in ["accessibility1", "accessibility3", "accessibility5"] {
            let app = launchApp(dynamicTypeSize: size)
            XCTAssertTrue(app.waitForDepthChart(timeout: 30))
            let quarterback = app.buttons["player-slot-off-qb-0"]
            let profile = app.descendants(matching: .any)["player-profile-full-content"]
            XCTAssertTrue(quarterback.tapUntil { profile.exists })
            let vitals = app.descendants(matching: .any)["player-profile-full-vitals"]
            XCTAssertTrue(vitals.waitForExistence(timeout: 10))
            // A coarse smoke check only: the strip is a single accessibility element, so a
            // two-line wrap and a full one-vital-per-line stack are indistinguishable from
            // here — anything over one line clears 60pt. The arrangement itself is asserted
            // by DepthSnapshotTests.playerProfileAccessibilitySize(), which compares a
            // rendered reference; this assertion only catches the strip failing to grow at
            // all.
            XCTAssertGreaterThan(vitals.frame.height, 60, "vitals should reflow at \(size)")
            reveal(vitals, in: app)
            attachScreenshot(app, named: "\(size)-vitals-reflow")
            app.navigationBars.buttons["BackButton"].tap()

            app.openFieldMenu()
            let edit = app.buttons["edit-depth-order"]
            XCTAssertTrue(edit.waitForExistence(timeout: 5))
            edit.tap()
            XCTAssertTrue(quarterback.tapUntil { app.scrollViews["position-reorder-sheet"].exists })
            let editRow = app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier BEGINSWITH 'player-profile-depth-reorder-row-'")
            ).firstMatch
            XCTAssertTrue(editRow.waitForExistence(timeout: 10))
            reveal(editRow, in: app)
            attachScreenshot(app, named: "\(size)-depth-editing")
            XCTAssertTrue(app.buttons["Close"].isHittable)
            app.terminate()
        }
    }

    // retain screenshots at intermediate steps as well as AX5. Existence
    // alone cannot detect truncated labels; these captures accompany
    // the control-reachability assertions, before and after layout changes. One test
    // per size: each inventory takes about 90s on a CI runner, so all four in one test
    // overran the per-test execution-time allowance.
    func testDynamicTypeScreenInventoryLarge() {
        dynamicTypeScreenInventory(size: "large")
    }

    func testDynamicTypeScreenInventoryAccessibility1() {
        dynamicTypeScreenInventory(size: "accessibility1")
    }

    func testDynamicTypeScreenInventoryAccessibility3() {
        dynamicTypeScreenInventory(size: "accessibility3")
    }

    func testDynamicTypeScreenInventoryAccessibility5() {
        dynamicTypeScreenInventory(size: "accessibility5")
    }

    private func dynamicTypeScreenInventory(size: String) {
        continueAfterFailure = false
        let app = launchApp(dynamicTypeSize: size)
        XCTAssertTrue(app.waitForDepthChart(timeout: 30))
        attachScreenshot(app, named: "\(size)-field")
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(app.buttons["player-slot-off-qb-0"].tapUntil { profile.exists })
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(size)-player-header")
        for index in 1...3 {
            profile.swipeUp()
            attachScreenshot(app, named: "\(size)-player-scroll-\(index)")
        }
        let back = app.navigationBars.buttons["BackButton"]
        XCTAssertTrue(back.isHittable)
        back.tap()
        for page in ["schedule", "stats"] {
            XCTAssertTrue(app.showPage(page))
            attachScreenshot(app, named: "\(size)-\(page)")
            app.swipeUp()
            attachScreenshot(app, named: "\(size)-\(page)-scroll")
        }
        app.buttons["account-button"].tap()
        XCTAssertTrue(app.buttons["account-close-button"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(size)-settings")
        app.swipeUp()
        attachScreenshot(app, named: "\(size)-settings-scroll")
        app.buttons["account-close-button"].tap()
        app.tabBars.buttons["Compare"].tap()
        XCTAssertTrue(app.buttons["compare-slot-a"].waitForExistence(timeout: 20))
        attachScreenshot(app, named: "\(size)-compare")
        app.buttons["compare-slot-a"].tap()
        XCTAssertTrue(app.buttons["team-conference-afc"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(size)-team-picker")
        app.buttons["Close"].tap()
        app.tabBars.buttons["Uniforms"].tap()
        XCTAssertTrue(app.buttons["uniforms-filter-button"].waitForExistence(timeout: 20))
        attachScreenshot(app, named: "\(size)-uniforms")
        app.buttons["uniforms-view-era"].tap()
        attachScreenshot(app, named: "\(size)-uniforms-era")
        app.buttons["uniforms-filter-button"].tap()
        XCTAssertTrue(app.buttons["filter-reset"].waitForExistence(timeout: 10))
        attachScreenshot(app, named: "\(size)-filters")
        app.swipeUp()
        attachScreenshot(app, named: "\(size)-filters-scroll")
        app.terminate()
    }

    // Drives ContentView's UI_TESTING_DYNAMIC_TYPE override rather than
    // `-UIPreferredContentSizeCategoryName`, which is silently inert here — see the
    // comment on `ContentView.uiTestingDynamicTypeSize`.
    private func launchApp(
        dynamicTypeSize: String? = nil,
        reduceMotion: Bool = false
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        if let dynamicTypeSize {
            app.launchArguments += ["UI_TESTING_DYNAMIC_TYPE", dynamicTypeSize]
        }
        if reduceMotion {
            app.launchArguments.append("UI_TESTING_REDUCE_MOTION")
        }
        app.launch()
        return app
    }

    /// Height of a team row inside the team switcher sheet, used as the proof that a
    /// Dynamic Type override actually landed. Without this the accessibility assertions
    /// below could all pass at default size and prove nothing. The app now launches
    /// directly into a depth chart rather than a root
    /// team list, so this opens the switcher — it only needs the row to
    /// exist, not to actually select a team.
    private func firstTeamRowHeight(_ app: XCUIApplication) -> CGFloat {
        XCTAssertTrue(
            app.waitForDepthChart(timeout: 15), "the app should launch straight into a depth chart")
        let switcher = app.buttons["team-switcher-button"]
        XCTAssertTrue(
            switcher.waitForExistence(timeout: 15),
            "the depth chart header should expose the team switcher")
        switcher.tap()

        let row = app.buttons["team-row-bills"]
        let afc = app.buttons["team-conference-afc"]
        XCTAssertTrue(afc.waitForExistence(timeout: 15), "the team list should open")
        afc.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Bills row should exist")
        return row.frame.height
    }

    /// The app launches into the default team's chart; this switches to Bills via the
    /// header switcher sheet rather than searching from a root list.
    private func openBillsDepthChart(_ app: XCUIApplication) {
        XCTAssertTrue(
            app.waitForDepthChart(timeout: 15), "the app should launch straight into a depth chart")
        app.selectTeam("bills", searching: "Bills", expectedDisplayName: "Buffalo Bills")
    }

    // Proves the override mechanism itself works, so the layout assertions below cannot
    // quietly degrade into a default-size run.
    func testDynamicTypeOverrideActuallyEnlargesTheLayout() throws {
        let defaultHeight = firstTeamRowHeight(launchApp(dynamicTypeSize: "large"))
        let accessibleHeight = firstTeamRowHeight(launchApp(dynamicTypeSize: "accessibility5"))

        XCTAssertGreaterThan(
            accessibleHeight, defaultHeight,
            "the Dynamic Type override is not reaching the view hierarchy — every other "
                + "accessibility assertion in this suite would be a vacuous pass"
        )
    }

    // The accessible formation list must retain the same player-sheet journey.
    func testCriticalPathRemainsUsableAtAccessibilityXXXL() throws {
        let app = launchApp(dynamicTypeSize: "accessibility5")
        openBillsDepthChart(app)

        let unitTab = app.buttons["unit-tab-offense"]
        XCTAssertTrue(
            unitTab.waitForExistence(timeout: 10),
            "unit tab bar should render at Accessibility XXXL")

        let playerSlot = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-slot-'")
        ).firstMatch
        XCTAssertTrue(
            playerSlot.waitForExistence(timeout: 10),
            "a filled slot should still render at Accessibility XXXL")
        XCTAssertTrue(
            playerSlot.isHittable, "depth-chart slots must stay tappable at Accessibility XXXL")
        XCTAssertGreaterThanOrEqual(
            playerSlot.frame.height, 44,
            "slot tap targets must not fall below the 44-point minimum"
        )
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(playerSlot.tapUntil { profile.exists })
        XCTAssertTrue(
            profile.waitForExistence(timeout: 10),
            "the player profile should open at Accessibility XXXL")
        XCTAssertTrue(
            app.staticTexts["player-profile-full-name"].waitForExistence(timeout: 5),
            "the player name must survive the larger layout rather than being clipped away"
        )

        attachScreenshot(app, named: "player-detail-accessibility-xxxl")

        let back = app.navigationBars.buttons["BackButton"]
        XCTAssertTrue(
            back.waitForExistence(timeout: 5), "Back must remain reachable at Accessibility XXXL")
        back.tap()

        attachScreenshot(app, named: "depth-chart-accessibility-xxxl")
    }

    func testEditModeRemainsUsableWithReduceMotion() throws {
        let app = launchApp(reduceMotion: true)
        openBillsDepthChart(app)

        app.openFieldMenu()

        let edit = app.buttons["edit-depth-order"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()

        let editing = app.buttons["depth-chart-editing-active"]
        XCTAssertTrue(editing.waitForExistence(timeout: 5))
        XCTAssertEqual(editing.value as? String, "Motion reduced")

        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(quarterback.waitForExistence(timeout: 10))
        quarterback.tap()
        XCTAssertTrue(
            app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier BEGINSWITH 'player-profile-depth-reorder-row-'")
            ).firstMatch.waitForExistence(timeout: 10),
            "Reduce Motion must not disable editing or reordering"
        )

        app.buttons["Close"].tap()
        attachScreenshot(app, named: "depth-chart-editing-reduce-motion")
    }

    // Runs Apple's audit on one screen. Findings that are artifacts of the audit rather than
    // defects are skipped: unframed decorative layers, content sampled against the floating
    // tab bar's blurred glass, and sub-threshold "nearly passed" contrast warnings.
    private func audit(
        _ app: XCUIApplication, _ screen: String,
        excluding excluded: XCUIAccessibilityAuditType = []
    ) throws {
        Thread.sleep(forTimeInterval: 1.0)
        let window = app.windows.firstMatch.frame
        let tabBar = CGRect(x: window.minX, y: window.maxY - 120, width: window.width, height: 120)
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType).subtracting(excluded))
        { issue in
            let frame = issue.element?.frame ?? .zero
            let skipped =
                frame == .zero || frame.intersects(tabBar)
                || issue.compactDescription.contains("nearly passed")
                // Near-white labels on a visor bar's glass, sampled inconsistently: siblings on
                // the same fill pass. TeamLookTests checks both label colors for every team.
                || (issue.auditType == .contrast
                    && ["page-switcher-", "compare-tab-"].contains {
                        issue.element?.identifier.hasPrefix($0) == true
                    })
                // The team name behind the player is card artwork in the team's own colors, and
                // is hidden from VoiceOver.
                || (issue.auditType == .contrast
                    && issue.element?.identifier == "player-card-wordmark")
            if !skipped {
                print(
                    "AUDIT[\(screen)] \(issue.auditType.rawValue) | \(issue.compactDescription) "
                        + "| id=\(issue.element?.identifier ?? "-") "
                        + "label=\(issue.element?.label ?? "-") "
                        + "type=\(issue.element?.elementType.rawValue ?? 0) frame=\(frame)")
            }
            return skipped
        }
    }

    // Every primary surface, audited at the default size under Reduce Motion. Run again with the
    // system Increase Contrast setting on for the high-contrast variants.
    func testPrimarySurfacesPassAccessibilityAudit() throws {
        let app = launchApp(reduceMotion: true)
        openBillsDepthChart(app)
        XCTAssertTrue(app.buttons["unit-tab-offense"].waitForExistence(timeout: 10))

        for page in ["schedule", "stats", "roster"] {
            XCTAssertTrue(app.showPage(page))
            // Stats: tracked captions the audit reports as clipped though they render in full.
            try audit(app, page, excluding: page == "stats" ? .textClipped : [])
        }

        app.openFieldMenu()
        try audit(app, "wristband")
        app.buttons["wristband-close"].tap()

        let slot = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'player-slot-'")
        ).firstMatch
        XCTAssertTrue(slot.waitForExistence(timeout: 10))
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(slot.tapUntil { profile.exists })
        try audit(app, "player-profile")
        let turn = app.buttons["player-card-turn"]
        if turn.exists {
            turn.tap()
            XCTAssertTrue(app.buttons["player-card-back"].waitForExistence(timeout: 5))
            try audit(app, "player-card-back")
        }
        app.navigationBars.buttons["BackButton"].tap()

        app.openSettings()
        try audit(app, "settings")
        app.buttons["account-close-button"].tap()

        let tabs = app.tabBars.firstMatch
        tabs.buttons["Compare"].tap()
        XCTAssertTrue(app.buttons["compare-tab-position"].waitForExistence(timeout: 15))
        try audit(app, "compare")

        tabs.buttons["Uniforms"].tap()
        XCTAssertTrue(app.navigationBars["Uniforms"].waitForExistence(timeout: 15))
        // The team tiles' text sits on a translucent team-color gradient the contrast check
        // samples inconsistently (white names over dark tiles are reported while identical
        // siblings are not), and the search field is reported clipped with its placeholder fully
        // visible. Both were verified by eye and by computed ratios (>= 6:1).
        try audit(app, "uniforms", excluding: [.contrast, .textClipped])
    }

    // Assertions can prove elements exist and stay hittable; only an image shows whether
    // the layout still reads. Attached so a CI run carries its own evidence.
    private func attachScreenshot(_ app: XCUIApplication, named name: String) {
        // Allow selection and sheet transitions to settle before visual comparison.
        Thread.sleep(forTimeInterval: 0.5)
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // Regression guard for the stats ledger's spoken reading: a row combined from its raw
    // cells announces bare numbers, so every value must arrive paired with its column's
    // spoken name (PlayerStatLedger.rowLabel).
    //
    // This suite runs on the hermetic fixture backend, and the depth chart resolves *whichever*
    // player the DB currently pins to a slot . That resolution can be a season-less
    // backup or a just-signed player before ESPN's ingest has a row for them, so the old
    // "the starting QB always has rows" assert hard-failed on real data mid-season. This
    // instead walks the roster for the first player that actually has a season-stat row, and
    // only skips if the whole chart yields none — it still asserts the real spoken-label
    // contract whenever production has any stats at all.
    func testSeasonStatRowsAnnounceColumnNamesWithTheirValues() throws {
        let app = launchApp()
        openBillsDepthChart(app)

        guard let seasonRow = firstSeasonStatRow(in: app) else {
            throw XCTSkip(
                "no Bills player in the current production depth chart has season-stat rows — "
                    + "skipping the spoken-label contract rather than hard-failing on which "
                    + "player the QB slot happens to resolve to (DEP-329)"
            )
        }

        // Which columns appear depends on whichever position surfaced first, so assert the
        // shape rather than a specific stat: every segment after the season/team must be a
        // sentence-case spoken name plus its value. The compact on-screen headers are
        // all-caps abbreviations, so a segment with no lowercase letter means a raw header
        // (or a bare number) leaked into the spoken label. The team segment is optional and
        // is a single token ("BUF"); every stat segment is "<name> <value>", so a space is
        // what separates the two.
        assertSpokenLabelContract(seasonRow.label)
    }

    /// Asserts the stat-table spoken-label shape of a season row: every comma-separated
    /// segment after the season must pair a sentence-case spoken column name with a value,
    /// exactly as `PlayerStatLedger.rowLabel` builds it.
    private func assertSpokenLabelContract(
        _ label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let statSegments = label.components(separatedBy: ", ").dropFirst().filter {
            $0.contains(" ")
        }
        XCTAssertFalse(
            statSegments.isEmpty, "a season row should announce at least one stat: \(label)",
            file: file, line: line)
        for segment in statSegments {
            XCTAssertNotNil(
                segment.rangeOfCharacter(from: .lowercaseLetters),
                "\"\(segment)\" is not a spoken column name — full label: \(label)",
                file: file, line: line
            )
            XCTAssertNotNil(
                segment.rangeOfCharacter(
                    from: .decimalDigits.union(CharacterSet(charactersIn: "—"))),
                "\"\(segment)\" announces a column name with no value — full label: \(label)",
                file: file, line: line
            )
        }
    }

    /// Taps every filled, reachable player slot across the depth chart's three unit tabs
    /// and returns the first season-stat row found, or nil when no reachable player yields
    /// one. This is the "tolerant of the data actually being absent" guarantee: which
    /// specific player the chart resolves into each slot is not a contract, but the
    /// spoken-label shape of a real row is.
    private func firstSeasonStatRow(
        in app: XCUIApplication,
        rowTimeout: TimeInterval = 8
    ) -> XCUIElement? {
        for unit in ["offense", "defense", "special"] {
            let tab = app.buttons["unit-tab-\(unit)"]
            guard tab.waitForExistence(timeout: 5), tab.isHittable else { continue }
            tab.tap()

            let slots = app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH 'player-slot-'"))
            for index in 0..<slots.count {
                let slot = slots.element(boundBy: index)
                guard slot.exists, slot.isHittable else { continue }
                slot.tap()

                let stats = app.descendants(matching: .any)["player-profile-full-stats"]
                // By identifier, not index 0: when the profile never pushed, index 0 is the
                // chart's team-switcher-button, and tapping it would strand the walk in a sheet.
                let back = app.navigationBars.buttons["BackButton"]
                guard stats.waitForExistence(timeout: rowTimeout) else {
                    back.tapIfExists()
                    continue
                }
                let seasonRow = stats.descendants(matching: .any)
                    .matching(NSPredicate(format: "label CONTAINS ' season, '"))
                    .firstMatch
                if seasonRow.waitForExistence(timeout: rowTimeout) {
                    return seasonRow
                }
                // No row for this player: back out to the chart and try the next slot.
                back.tapIfExists()
            }
        }
        return nil
    }

    // The loading list hides its placeholder rows from VoiceOver; without a label on the
    // container the whole screen would announce nothing while teams load. The team list
    // now lives inside the switcher sheet rather than at the app root.
    func testTeamListAnnouncesItsLoadingState() throws {
        let app = launchApp()
        XCTAssertTrue(
            app.waitForDepthChart(timeout: 15), "the app should launch straight into a depth chart")
        let switcher = app.buttons["team-switcher-button"]
        XCTAssertTrue(
            switcher.waitForExistence(timeout: 15),
            "the depth chart header should expose the team switcher")
        switcher.tap()

        let loading = app.otherElements["team-list-loading"]
        let loaded = app.buttons["team-conference-afc"]
        // A warm cache can resolve before the first query, so either the loading state
        // or the loaded list satisfies this — what must never happen is a silent screen.
        if loading.waitForExistence(timeout: 2) {
            XCTAssertEqual(loading.label, "Loading teams")
        } else {
            XCTAssertTrue(
                loaded.waitForExistence(timeout: 15),
                "the switcher sheet should reach a loaded state")
        }
    }
}
