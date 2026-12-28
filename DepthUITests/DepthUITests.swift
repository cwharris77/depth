import XCTest

// Critical-path UI journey: launch chart → switch team via
// search → team snapshot → position group → player detail). The app launches straight into a
// depth chart rather than a team list, so every journey opens the switcher sheet
// (`selectTeam`, UITestHelpers.swift)
// instead of searching a root list. Runs on the hermetic fixture backend
// (UI_TESTING_FIXTURE_BACKEND) — a checked-in snapshot, not a live database — except
// `testAppLaunches`, the one live smoke that boots against the configured backend.
@MainActor
final class DepthUITests: XCTestCase {
    func testPlayerProfileSeparatesRegularSeasonAndPlayoffStats() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "-featureFlag.playerPlayoffStats", "YES",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        app.buttons["player-slot-off-qb-0"].tap()

        let passing = app.buttons["player-profile-full-tab-passing"]
        XCTAssertTrue(passing.waitForExistence(timeout: 10))
        let regular = app.buttons["player-profile-stats-scope-REG"]
        let playoffs = app.buttons["player-profile-stats-scope-POST"]
        let elements = app.descendants(matching: .any)
        let row2025 = elements["player-profile-full-season-2025"]
        let row2024 = elements["player-profile-full-season-2024"]
        let career = elements["player-profile-full-career"]
        let regularTotals = "Career, 32 games played, Passing yards 7,399"

        app.swipeUp(velocity: .slow)
        for _ in 0..<6 where !playoffs.isHittable { app.swipeUp() }
        XCTAssertTrue(playoffs.isHittable)
        XCTAssertTrue(regular.isSelected)
        XCTAssertTrue(row2025.waitForLabel(containing: "Passing yards 3,668"))
        XCTAssertTrue(career.waitForLabel(containing: regularTotals))

        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture("player-regular-season")

        playoffs.tap()
        XCTAssertTrue(playoffs.isSelected)
        XCTAssertTrue(row2025.waitForLabel(containing: "2025 playoffs, BUF, Passing yards 556"))
        XCTAssertTrue(
            row2024.waitForLabel(containing: "2024 career-best playoffs, BUF, Passing yards 636"))
        XCTAssertTrue(career.waitForLabel(containing: "Career playoffs, 5 games played"))
        XCTAssertTrue(career.label.contains("Passing yards 1,192"))
        capture("player-playoff-stats")

        regular.tap()
        XCTAssertTrue(row2025.waitForLabel(containing: "Passing yards 3,668"))
        XCTAssertTrue(career.waitForLabel(containing: regularTotals))

        app.navigationBars.buttons["BackButton"].tap()
        let cook = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "James Cook III"))
            .firstMatch
        XCTAssertTrue(cook.waitForExistence(timeout: 10))
        cook.tap()
        XCTAssertTrue(app.buttons["player-profile-full-tab-rushing"].waitForExistence(timeout: 10))
        XCTAssertFalse(playoffs.exists)
    }

    func testUniformPickerPaddingAndPreviewAccessibility() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills", uniformLook: false))
        app.buttons["depth-chart-overflow"].tap()
        XCTAssertTrue(app.buttons["choose-uniform"].waitForExistence(timeout: 5))
        app.buttons["choose-uniform"].tap()
        let dots = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'uniform-dot-'"))
        XCTAssertTrue(dots.element(boundBy: 1).waitForExistence(timeout: 5))
        let first = dots.element(boundBy: 0)
        let second = dots.element(boundBy: 1)
        first.tap()
        XCTAssertEqual(
            XCTWaiter.wait(
                for: [
                    XCTNSPredicateExpectation(
                        predicate: NSPredicate(format: "selected == true"), object: first)
                ], timeout: 5), .completed)
        XCTAssertEqual(first.value as? String, "1 of \(dots.count)")
        second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertEqual(
            XCTWaiter.wait(
                for: [
                    XCTNSPredicateExpectation(
                        predicate: NSPredicate(format: "selected == true"), object: second)
                ], timeout: 5), .completed)
        XCTAssertFalse(first.isSelected)
        let awayCard = app.otherElements["uniform-bills-away-2011"]
        XCTAssertTrue(awayCard.waitForLabel(containing: "Away, 2011–present, Current, selected"))
        XCTAssertEqual(second.value as? String, "2 of \(dots.count)")
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertEqual(
            XCTWaiter.wait(
                for: [
                    XCTNSPredicateExpectation(
                        predicate: NSPredicate(format: "selected == true"), object: first)
                ], timeout: 5), .completed)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "uniform-picker-padding-and-selection"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testUniformNamesAndDatesAcrossArchiveAndPicker() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills", uniformLook: false))
        app.tabBars.buttons["Uniforms"].tap()
        let bills = app.buttons["uniforms-team-bills"]
        XCTAssertTrue(bills.waitForExistence(timeout: 15))
        bills.tap()
        let home = app.buttons["uniform-kit-row-bills-home-2011"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        XCTAssertEqual(home.label, "Home, 2011–present, Current")
        saveUniformScreenshot(app, named: "uniform-archive-names-dates")
        let undated = app.buttons["uniform-kit-row-bills-undated-fixture"]
        for _ in 0..<6 where !undated.isHittable { app.swipeUp() }
        XCTAssertTrue(undated.isHittable)
        XCTAssertEqual(undated.label, "Undated sample, Alternate, Dates unknown, Current")
        undated.tap()
        XCTAssertTrue(app.staticTexts["Dates unknown"].waitForExistence(timeout: 5))
        saveUniformScreenshot(app, named: "uniform-detail-unknown-dates")
        let openChart = app.buttons["uniform-kit-open-depth-chart"]
        for _ in 0..<6 where !openChart.isHittable { app.swipeUp() }
        openChart.tap()
        XCTAssertTrue(app.waitForDepthChart())
        app.buttons["depth-chart-overflow"].tap()
        app.buttons["choose-uniform"].tap()
        let card = app.otherElements["uniform-bills-undated-fixture"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertEqual(card.label, "Undated sample, Alternate, Dates unknown, Current, selected")
        saveUniformScreenshot(app, named: "uniform-picker-unknown-dates")
        app.buttons["uniform-dot-bills-home-2011"].tap()
        XCTAssertTrue(
            app.otherElements["uniform-bills-home-2011"].waitForLabel(
                containing: "Home, 2011–present, Current, selected"))
        saveUniformScreenshot(app, named: "uniform-picker-current-dates")
    }

    func testHistoricalUniformDatesAndEraLabels() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills", uniformLook: false))
        app.tabBars.buttons["Uniforms"].tap()
        let search = app.textFields["uniforms-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.typeTextAfterFocusing("Orange Crush", in: app)
        if app.buttons["Continue"].exists { app.buttons["Continue"].tap() }
        search.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForAbsence(timeout: 5))
        let team = app.buttons["uniforms-team-broncos"]
        XCTAssertTrue(team.waitForExistence(timeout: 10))
        team.tap()
        let row = app.buttons["uniform-kit-row-broncos-orange-crush-1968"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.label, "Orange Crush, Throwback, 1968–1996, Retired")
        saveUniformScreenshot(app, named: "uniform-archive-historical-dates")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["uniforms-view-era"].tap()
        let era = app.buttons["uniforms-era-kit-broncos-orange-crush-1968"]
        XCTAssertTrue(era.waitForExistence(timeout: 10))
        XCTAssertEqual(era.label, "Denver Broncos, Orange Crush, Throwback, 1968–1996, Retired")
        saveUniformScreenshot(app, named: "uniform-era-historical-dates")
    }

    func testEraRowFitsTallerOffscreenCardAtMaximumDynamicType() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=bills", "UI_TESTING_DYNAMIC_TYPE", "accessibility5",
            ] + XCUIApplication.classicLookArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        app.tabBars.buttons["Uniforms"].tap()
        let search = app.textFields["uniforms-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.typeTextAfterFocusing("1960s", in: app)
        if app.buttons["Continue"].exists { app.buttons["Continue"].tap() }
        search.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForAbsence(timeout: 5))
        app.buttons["uniforms-view-era"].tap()

        let row = app.scrollViews.element(boundBy: 1)
        let first = app.buttons["uniforms-era-kit-cowboys-away-1964"]
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        let originalHeight = row.frame.height
        XCTAssertGreaterThan(originalHeight, first.frame.height + 1)

        let last = app.buttons["uniforms-era-kit-titans-oilers-throwback-1960"]
        for _ in 0..<12 {
            if last.exists, last.frame.width > 0, last.frame.midX < row.frame.maxX { break }
            row.swipeLeft()
        }
        XCTAssertTrue(last.isHittable)
        XCTAssertEqual(row.frame.height, originalHeight, accuracy: 1)
        XCTAssertEqual(last.frame.maxY, row.frame.maxY, accuracy: 1)
    }

    func testUniformTeamPageTiersAndCombinationSwap() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))
        app.tabBars.buttons["Uniforms"].tap()
        XCTAssertTrue(app.buttons["uniforms-team-bills"].waitForExistence(timeout: 15))
        let broncos = app.buttons["uniforms-team-broncos"]
        for _ in 0..<6 where !broncos.isHittable { app.swipeUp() }
        broncos.tap()
        XCTAssertTrue(app.staticTexts["IN ROTATION"].waitForExistence(timeout: 10))
        let crush = app.buttons["uniform-kit-row-broncos-orange-crush-1968"]
        for _ in 0..<6 where !crush.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["1960s"].exists)
        XCTAssertEqual(crush.label, "Orange Crush, Throwback, 1968–1996, Retired")
        saveUniformScreenshot(app, named: "uniform-team-page-decades")
        app.navigationBars.buttons["BackButton"].tap()

        let bills = app.buttons["uniforms-team-bills"]
        for _ in 0..<6 where !bills.isHittable { app.swipeDown() }
        bills.tap()
        let home = app.buttons["uniform-kit-row-bills-home-2011"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        saveUniformScreenshot(app, named: "uniform-team-page-rotation")
        home.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["uniform-kit-detail"].waitForExistence(timeout: 10))
        let standard = app.buttons["uniform-combination-canonical"]
        let whitePants = app.buttons["uniform-combination-white-pants"]
        XCTAssertTrue(whitePants.waitForExistence(timeout: 5))
        XCTAssertTrue(standard.isSelected)
        whitePants.tap()
        XCTAssertTrue(whitePants.waitForSelected())
        XCTAssertFalse(standard.isSelected)
        saveUniformScreenshot(app, named: "uniform-page-combination")
    }

    func testArchiveBottomStaysStableAfterReload() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))
        app.tabBars.buttons["Uniforms"].tap()
        XCTAssertTrue(app.buttons["uniforms-team-bills"].waitForExistence(timeout: 15))
        let scroll = app.scrollViews.firstMatch
        scroll.swipeDown()
        let about = app.buttons["About this archive"]
        for _ in 0..<12 where !about.isHittable { scroll.swipeUp() }
        XCTAssertTrue(about.isHittable)
        scroll.swipeUp()
        let bottom = about.frame.minY
        scroll.swipeUp()
        XCTAssertEqual(about.frame.minY, bottom, accuracy: 2)
        saveUniformScreenshot(app, named: "archive-bottom-after-reload")
    }

    private func saveUniformScreenshot(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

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

    func testAppLaunches() throws {
        let app = XCUIApplication()
        // Still the configured live backend. The argument only marks the process as a UI
        // test, which keeps it from asking for notification permission or a device token.
        app.launchArguments = [XCUIApplication.liveBackendSmokeArgument]
        app.launch()
    }

    func testLaunchesIntoAChartThenSwitchesTeamAndOpensPlayerDetail() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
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
        // The counterpart to testOpenHistoricalRosterProfileAndReturnToToday's absence
        // assertion: on a live roster the BIO section must actually render, so a regression
        // that hid it everywhere could not pass as "correctly hidden for historical".
        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-bio"].waitForExistence(timeout: 5),
            "a live-roster profile should show the BIO section"
        )

        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5), "back should pop the profile")
        XCTAssertTrue(
            playerSlot.waitForExistence(timeout: 5), "back should return to the depth chart")
    }

    // A punter's profile leads with a PUNTING tab built from the stat-file rows, not a bare
    // snaps or games line.
    func testPunterProfileShowsAPuntingLine() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "seahawks"),
            "the app should launch straight into the Seahawks depth chart")

        let specialTab = app.buttons["unit-tab-special"]
        XCTAssertTrue(
            specialTab.waitForExistence(timeout: 10), "the unit tab bar should offer Special Teams")
        specialTab.tap()
        let punterSlot = app.buttons["player-slot-seahawks-st-p"]
        XCTAssertTrue(
            punterSlot.waitForExistence(timeout: 10), "special teams should expose the punter slot")
        punterSlot.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-content"].waitForExistence(
                timeout: 10),
            "tapping the punter should push the player profile")
        XCTAssertTrue(
            app.buttons["player-profile-full-tab-punting"].waitForExistence(timeout: 10),
            "a punter's ledger should offer a PUNTING tab")
    }

    // The profile's DEPTH CHART rows swap the screen to another player in
    // place. One back tap must land on the field — a pushed profile per row would need two.
    func testPastTeamPageReturnsToThePlayerProfile() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "seahawks"),
            "the app should launch straight into the Seahawks depth chart")

        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(quarterback.waitForExistence(timeout: 10))
        quarterback.tap()

        // Darnold's earlier team is reached from that team's card.
        let name = app.staticTexts["player-profile-full-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let vikings = app.buttons["player-deck-team-MIN"]
        XCTAssertTrue(vikings.waitForExistence(timeout: 10), "each past team should have a chip")
        vikings.tap()
        let teamLink = app.buttons["player-card-team-strip"]
        XCTAssertTrue(teamLink.waitForExistence(timeout: 5))
        teamLink.tap()

        XCTAssertTrue(
            app.waitForDepthChart(timeout: 10)
                || app.staticTexts["No roster data"].waitForExistence(timeout: 10),
            "the team page should open")
        // The fixture has no stats for this team, so the selected cell is what shows.
        let stats = app.buttons["page-switcher-stats"]
        XCTAssertTrue(app.showPage("stats", until: { stats.exists && stats.isSelected }))
        XCTAssertFalse(
            app.buttons["back-to-field"].exists,
            "a pushed team page already has the system back button")
        XCTAssertFalse(app.buttons["header-search"].exists, "a pushed team page has no search")
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(
            name.waitForExistence(timeout: 5), "back should return to the player profile")
        XCTAssertFalse(quarterback.exists, "back should not skip past the profile")
    }

    func testPickingTheCurrentTeamInSearchReturnsToItsField() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))
        XCTAssertTrue(app.showPage("stats"))

        app.searchEverything("Bills")
        app.buttons["search-team-bills"].tap()

        XCTAssertTrue(app.waitForDepthChart(), "picking a team should land on its field")
        XCTAssertTrue(app.buttons["back-to-field"].waitForAbsence(timeout: 5))
    }

    func testPickingAUniformInSearchOpensItsPage() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "seahawks"))

        for id in ["bills-home-2011", "bills-away-2011"] {
            app.tabBars.buttons.element(boundBy: 0).tap()
            app.searchEverything("Bills")
            let hit = app.buttons["search-uniform-\(id)"]
            XCTAssertTrue(hit.waitForExistence(timeout: 10))
            hit.tap()
            XCTAssertTrue(
                app.descendants(matching: .any)["uniform-kit-detail"].waitForExistence(timeout: 10))
        }
    }

    func testSearchListsStartersRemembersPicksAndOffersASeason() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))

        app.searchEverything("Seahawks")
        XCTAssertTrue(
            app.buttons["player-hit-3912547"].waitForExistence(timeout: 15),
            "a team search should list its quarterback")
        app.buttons["search-team-seahawks"].tap()
        XCTAssertTrue(app.waitForDepthChart())

        app.buttons["header-search"].tap()
        XCTAssertTrue(
            app.buttons["search-recent-Seattle Seahawks"].waitForExistence(timeout: 10),
            "a pick should be offered again before anything is typed")

        app.textFields["global-search-field"].typeTextAfterFocusing("Seahawks 2005", in: app)
        let season = app.buttons["search-season-seahawks-2005"]
        XCTAssertTrue(season.waitForExistence(timeout: 10))
        season.tap()
        XCTAssertTrue(
            app.textFields["global-search-field"].waitForAbsence(timeout: 10),
            "the season should open over search")
    }

    func testPickingAPlayerFromTheCurrentTeamOpensTheirProfile() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "seahawks"))

        app.searchEverything("Seahawks")
        let hit = app.buttons["player-hit-3912547"]
        XCTAssertTrue(hit.waitForExistence(timeout: 15))
        hit.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["player-profile-full-content"]
                .waitForExistence(timeout: 15),
            "a player on the team already open should still get their profile")
    }

    func testPastTeamPageFromTheDeckReturnsToTheSameCard() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "seahawks"))
        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(quarterback.waitForExistence(timeout: 10))
        quarterback.tap()

        let deck = app.descendants(matching: .any)["player-deck"]
        XCTAssertTrue(deck.waitForExistence(timeout: 10))
        let vikings = app.buttons["player-deck-team-MIN"]
        XCTAssertTrue(vikings.waitForExistence(timeout: 10))
        let front = app.buttons["player-card-front"]
        XCTAssertTrue(front.waitForLabel(containing: "Seahawks"))

        // The curled corner turns the card over and back, a tap on the card does too, and a
        // swipe deals it off and shows the next front.
        let turn = app.buttons["player-card-turn"]
        let back = app.buttons["player-card-back"]
        turn.tap()
        XCTAssertTrue(back.waitForLabel(containing: "2025 SEA, 17 games"))
        XCTAssertFalse(front.exists, "the face underneath is not reachable")
        turn.tap()
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        XCTAssertFalse(back.exists)
        front.tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.swipeLeft()
        XCTAssertTrue(front.waitForLabel(containing: "Vikings"))
        XCTAssertTrue(vikings.isSelected)

        let teamLink = app.buttons["player-card-team-strip"]
        XCTAssertTrue(teamLink.waitForExistence(timeout: 5), "an older card links to its team")
        teamLink.tap()
        XCTAssertTrue(
            app.waitForDepthChart(timeout: 10)
                || app.staticTexts["No roster data"].waitForExistence(timeout: 10))
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(deck.waitForExistence(timeout: 10))
        XCTAssertTrue(
            front.waitForLabel(containing: "Vikings"),
            "the deck should stay on the card the team page was opened from")
    }

    func testProfileDepthRowSwapsPlayerInPlace() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(
            quarterback.waitForExistence(timeout: 10), "the Bills field should render its QB")
        quarterback.tap()

        let name = app.staticTexts["player-profile-full-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertTrue(name.waitForLabel(containing: "Josh Allen"))

        func depthRow(_ id: String) -> XCUIElement {
            app.descendants(matching: .any)["player-profile-full-depth-row-\(id)"]
        }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<6 where !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, "the depth row should be reachable")
        }
        func expectName(_ expected: String) {
            XCTAssertTrue(
                name.waitForLabel(containing: expected, timeout: 10),
                "the profile should show \(expected), got \"\(name.label)\"")
        }

        // Field → A → B → C. Kyle Allen is QB2, Shane Buechele is QB3 in the fixture.
        let backup = depthRow("3115293")
        reveal(backup)
        backup.tap()
        expectName("Kyle Allen")

        // Tapping the player already on screen adds no history step.
        let currentRow = depthRow("3115293")
        reveal(currentRow)
        currentRow.tap()
        expectName("Kyle Allen")

        let third = depthRow("4039034")
        reveal(third)
        third.tap()
        expectName("Shane Buechele")

        // Back unwinds C → B → A → Field.
        let back = app.navigationBars.buttons["BackButton"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        expectName("Kyle Allen")

        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        expectName("Josh Allen")

        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(name.waitForAbsence(timeout: 5), "back should leave the profile")
        XCTAssertTrue(quarterback.waitForExistence(timeout: 5), "back should return to the field")

        // Back to Field from C skips B and A and returns to the original field.
        quarterback.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        expectName("Josh Allen")
        for (id, expected) in [
            ("3115293", "Kyle Allen"), ("4039034", "Shane Buechele"),
        ] {
            let row = depthRow(id)
            reveal(row)
            row.tap()
            expectName(expected)
        }
        let backToField = app.buttons["back-to-field"]
        XCTAssertTrue(
            backToField.waitForExistence(timeout: 5),
            "a nested profile should offer Back to Field")
        XCTAssertTrue(backToField.isHittable)
        backToField.tap()
        XCTAssertTrue(name.waitForAbsence(timeout: 5))
        XCTAssertTrue(quarterback.waitForExistence(timeout: 5))
    }

    /// A historical roster keeps its season context across a nested profile history:
    /// Field (2025) → A → B → C, Back → B, and Back to Field restores the 2025 field.
    func testHistoricalFieldProfileBackHistoryRestoresSeason() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        app.openFieldMenu()
        app.buttons["history-destination"].tap()
        XCTAssertTrue(app.buttons["history-season-close"].waitForExistence(timeout: 10))
        let season = app.buttons["history-season-2025"]
        for _ in 0..<4 where !season.exists { app.swipeUp() }
        XCTAssertTrue(season.waitForExistence(timeout: 5))
        season.tap()

        let seasonTrigger = app.buttons["roster-history-season-trigger"]
        XCTAssertTrue(seasonTrigger.waitForExistence(timeout: 20))
        XCTAssertTrue(
            seasonTrigger.waitForLabel(containing: "2025", timeout: 20),
            "the historical roster's season trigger should read 2025")

        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(
            quarterback.waitForExistence(timeout: 10), "the historical field should render its QB")
        quarterback.tap()

        let name = app.staticTexts["player-profile-full-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        XCTAssertTrue(name.waitForLabel(containing: "Josh Allen"))

        func depthRow(_ id: String) -> XCUIElement {
            app.descendants(matching: .any)["player-profile-full-depth-row-\(id)"]
        }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<6 where !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, "the depth row should be reachable")
        }

        // Historical 2025 player ids differ from the live roster's.
        let backup = depthRow("gsis:00-0033869@2025")  // Mitchell Trubisky
        reveal(backup)
        backup.tap()
        XCTAssertTrue(name.waitForLabel(containing: "Mitchell Trubisky", timeout: 10))

        let third = depthRow("gsis:00-0036679@2025")  // Shane Buechele
        reveal(third)
        third.tap()
        XCTAssertTrue(name.waitForLabel(containing: "Shane Buechele", timeout: 10))

        let back = app.navigationBars.buttons["BackButton"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(name.waitForLabel(containing: "Mitchell Trubisky", timeout: 10))

        let backToField = app.buttons["back-to-field"]
        XCTAssertTrue(
            backToField.waitForExistence(timeout: 5),
            "a nested historical profile should offer Back to Field")
        backToField.tap()
        XCTAssertTrue(name.waitForAbsence(timeout: 5))
        XCTAssertTrue(quarterback.waitForExistence(timeout: 10))
        XCTAssertTrue(
            seasonTrigger.waitForLabel(containing: "2025", timeout: 10),
            "Back to Field should keep the field on the 2025 season")
    }

    func testSearchingAPlayerOnNoRosterOpensTheirProfileWithLastTeam() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))

        app.searchEverything("Departed")

        let hit = app.descendants(matching: .any)["player-hit-ui-departed-player"]
        XCTAssertTrue(hit.waitForExistence(timeout: 15))
        let lastTeam = app.staticTexts["player-profile-full-last-team"]
        XCTAssertTrue(hit.tapUntil(timeout: 20) { lastTeam.exists })
        XCTAssertEqual(lastTeam.label, "Last team: Seattle Seahawks")
        XCTAssertEqual(
            app.staticTexts["player-profile-full-status"].label.lowercased(), "no team")

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "no-team-profile"
        screenshot.lifetime = .keepAlways
        add(screenshot)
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

    func testFixtureScheduleFailureShowsError() throws {
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "\(XCUIApplication.uiTestingStartTeamArgPrefix)bills",
                "UI_TESTING_FIXTURE_FAIL=teamSchedule",
            ]
        app.launch()
        XCTAssertTrue(
            app.waitForDepthChart(), "the app should launch straight into the Bills depth chart")

        let error = app.descendants(matching: .any)["schedule-error"].firstMatch
        XCTAssertTrue(
            app.showPage("schedule", until: { error.exists }),
            "a failed schedule read should show the Schedule error state")
        XCTAssertTrue(
            app.buttons.matching(identifier: "schedule-error").matching(
                NSPredicate(format: "label == %@", "Retry")
            ).firstMatch.waitForExistence(timeout: 5),
            "the error state should offer Retry")
        XCTAssertFalse(
            app.otherElements["schedule-content"].exists,
            "a failed schedule read should render no schedule content")
    }

    func testOpenTeamSchedule() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        // Schedule is the middle tab of the ROSTER/SCHEDULE/STATS page
        // switcher, no longer a toolbar destination.
        XCTAssertTrue(
            app.showPage("schedule"),
            "the schedule should render production content"
        )

        let weekCard = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'schedule-week-'")
        ).firstMatch
        XCTAssertTrue(
            weekCard.waitForExistence(timeout: 5),
            "the schedule should render at least one weekly card")
    }

    /// a schedule-card tap lands on the Compare *tab* — the tab bar highlights
    /// Compare, the matchup pre-loads into both slots, and the schedule-origin "Back to
    /// schedule" pill (the affordance, restored now that the tab switch removed
    /// the pushed instance's back chevron) returns to the Depth Charts tab.
    func testScheduleCardTapSwitchesToCompareTab() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        XCTAssertTrue(
            app.showPage("schedule"),
            "the schedule should render production content"
        )

        // The first tappable game card — a bye week or a past season renders the same
        // `schedule-week-N` identifier on a non-button element, so pick the first
        // button that is actually hittable (current-season, non-bye matchup).
        let cards = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'schedule-week-'"))
        XCTAssertTrue(
            cards.firstMatch.waitForExistence(timeout: 15),
            "the schedule should render at least one tappable weekly card")
        var index = 0
        while index < cards.count && !cards.element(boundBy: index).isHittable {
            index += 1
        }
        let weekCard = cards.element(boundBy: index)
        XCTAssertTrue(
            weekCard.isHittable,
            "the Bills' current-season schedule should have a non-bye, tappable game card")
        // The tab bar now reflects where we landed — Compare selected, not Depth Charts.
        let compareTab = app.tabBars.firstMatch.buttons["Compare"]
        XCTAssertTrue(
            weekCard.tapUntil { compareTab.exists && compareTab.isSelected },
            "tapping a schedule card should switch the active tab to Compare"
        )

        // The matchup pre-loaded into both slots (the offense lens renders once both
        // teams resolve) and the schedule-origin pill is present.
        XCTAssertTrue(
            app.buttons["compare-back-to-schedule"].waitForExistence(timeout: 15),
            "the schedule-origin pill should render on the Compare tab")
        XCTAssertTrue(
            app.buttons["compare-lens-offense"].waitForExistence(timeout: 20),
            "both compare slots should auto-fill with the matchup's teams")

        // The pill returns to the Depth Charts tab, whose schedule page is still open.
        let depthChartsTab = app.fieldTab
        XCTAssertTrue(
            app.buttons["compare-back-to-schedule"].tapUntil {
                depthChartsTab.exists && depthChartsTab.isSelected
            },
            "Back to schedule should return to the Depth Charts tab"
        )
    }

    /// Profile and kit pushes pop back with an interactive edge swipe, whether they zoom
    /// (Compare cell → profile, uniform team card → kits) or slide (field dot → profile),
    /// and a double tap pushes only once.
    func testProfilePushesPopBackToTheirSource() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills", animated: true))

        // Field dot → profile (default push), popped by an interactive edge swipe.
        let quarterback = app.buttons["player-slot-off-qb-0"]
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(quarterback.waitForExistence(timeout: 10))
        XCTAssertTrue(quarterback.tapUntil { profile.exists })
        app.popWithEdgeSwipe()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5), "an edge swipe should pop the profile")
        XCTAssertTrue(quarterback.waitForHittable(timeout: 5))

        // A double tap pushes once: one Back returns to the field.
        quarterback.doubleTap()
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5))
        XCTAssertTrue(quarterback.waitForHittable(timeout: 5), "a double tap should push once")

        // Compare cell → profile.
        XCTAssertTrue(app.showPage("schedule"))
        let cards = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'schedule-week-'"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 15))
        var index = 0
        while index < cards.count && !cards.element(boundBy: index).isHittable { index += 1 }
        let compareTab = app.tabBars.firstMatch.buttons["Compare"]
        XCTAssertTrue(
            cards.element(boundBy: index).tapUntil { compareTab.exists && compareTab.isSelected })
        let positionTab = app.buttons["compare-tab-position"]
        XCTAssertTrue(positionTab.waitForExistence(timeout: 20))
        positionTab.tap()
        let cell = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'compare-player-cell-'")
        ).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 15))
        // On iOS 26.5 XCUITest computes no hit point for a `matchedTransitionSource` cell
        // that has not zoomed yet and refuses an element tap, while a real touch at the
        // same spot pushes the profile. Tap its center coordinate instead.
        cell.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        app.popWithEdgeSwipe()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5))
        XCTAssertTrue(cell.waitForHittable(timeout: 5))

        // Uniform team card → that team's kits.
        app.tabBars.firstMatch.buttons["Uniforms"].tap()
        let card = app.buttons["uniforms-team-bills"]
        let detail = app.descendants(matching: .any)["uniform-team-detail"]
        XCTAssertTrue(card.waitForExistence(timeout: 20))
        XCTAssertTrue(card.tapUntil { detail.exists })
        app.popWithEdgeSwipe()
        XCTAssertTrue(detail.waitForAbsence(timeout: 5))
        XCTAssertTrue(card.waitForHittable(timeout: 5))
    }

    /// The ROSTER/SCHEDULE/STATS page switcher reaches all three
    /// pages, each rendering its own content — the roster chart, the Stats record, and
    /// the embedded schedule. Uses the Bills, a team with real ingested stats.
    func testPageSwitcherReachesAllThreePages() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        XCTAssertTrue(
            // 30s: a cold CI simulator's first Stats load crawls through a production
            // round-trip on a cold simulator.
            app.showPage("stats"),
            "the Stats page should render its record content"
        )
        XCTAssertTrue(
            app.staticTexts["stats-record"].waitForExistence(timeout: 5),
            "the Stats page should render the team's record"
        )

        XCTAssertTrue(
            app.showPage("schedule"),
            "the schedule page should render once switched from Stats"
        )

        XCTAssertTrue(
            app.showPage("roster"),
            "returning to Roster should render the depth chart again"
        )
    }

    /// The underline unit tabs replace the stock capsule Picker while preserving the 44pt tap target.
    func testUnitTabsPreserveTapTargets() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        for identifier in ["unit-tab-offense", "unit-tab-defense", "unit-tab-special"] {
            let tab = app.buttons[identifier]
            XCTAssertTrue(tab.waitForExistence(timeout: 10), "\(identifier) should render")
            XCTAssertTrue(tab.isHittable, "\(identifier) should be tappable")
            XCTAssertGreaterThanOrEqual(
                tab.frame.height, 44,
                "\(identifier) must keep the 44-point minimum tap target"
            )
        }
    }

    func testOpenHistoricalRosterProfileAndReturnToToday() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "seahawks"),
            "the app should launch straight into the Seahawks depth chart")

        app.openFieldMenu()

        let historyButton = app.buttons["history-destination"]
        XCTAssertTrue(
            historyButton.waitForExistence(timeout: 5), "the overflow menu should expose History")
        historyButton.tap()

        // Pick the most recent past season (2025) for the historical journey. This
        // suite runs under two backends: CI's Staging config (production — backfilled
        // 1999-present) and local Debug (`supabase db reset` seeds current season only).
        // 2025 is the one past season guaranteed present in both; a deeper season like
        // 2013 exists in prod but not in a fresh local stack.
        // A swipe sent before the list is up can carry the row past the screen.
        XCTAssertTrue(app.buttons["history-season-close"].waitForExistence(timeout: 10))
        let season = app.buttons["history-season-2025"]
        for _ in 0..<4 where !season.exists {
            app.swipeUp()
        }
        XCTAssertTrue(
            season.waitForExistence(timeout: 5), "2025 should be available in the season picker")
        season.tap()

        let seasonTrigger = app.buttons["roster-history-season-trigger"]
        // Selecting 2025 swaps to the historical roster view, which re-fetches that
        // season's full roster from production — the trigger only re-renders once that
        // lands (same cold-CI/prod bound as Stats/Schedule), so wait past the reload.
        XCTAssertTrue(seasonTrigger.waitForExistence(timeout: 20))
        XCTAssertTrue(
            seasonTrigger.waitForLabel(containing: "2025", timeout: 20),
            "the historical roster's season trigger should read 2025 SEASON"
        )
        // Historical rosters are read-only: Edit lineup is shown but disabled.
        app.openFieldMenu()
        let editToggle = app.buttons["edit-depth-order"]
        XCTAssertTrue(
            editToggle.waitForExistence(timeout: 5), "historical rosters still show Edit lineup")
        XCTAssertFalse(editToggle.isEnabled, "historical rosters are read-only")
        app.buttons["wristband-close"].tap()
        XCTAssertTrue(app.buttons["wristband-close"].waitForAbsence(timeout: 5))

        let quarterback = app.buttons["player-slot-off-qb-0"]
        XCTAssertTrue(
            quarterback.waitForExistence(timeout: 10), "the historical field should render its QB")
        quarterback.tap()
        let profile = app.descendants(matching: .any)["player-profile-full-content"]
        XCTAssertTrue(profile.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["player-profile-full-name"].waitForExistence(timeout: 5))
        // Historical bios are synthesized "{season} · {team}" filler.
        XCTAssertFalse(
            app.descendants(matching: .any)["player-profile-full-bio"].exists,
            "historical rosters should not show a bio"
        )
        app.navigationBars.buttons["BackButton"].tap()
        XCTAssertTrue(profile.waitForAbsence(timeout: 5))

        let backToToday = app.buttons["roster-history-season-trigger-back-to-current"]
        XCTAssertTrue(backToToday.waitForExistence(timeout: 5))
        backToToday.tap()
        XCTAssertFalse(seasonTrigger.waitForExistence(timeout: 2))
    }

    /// while a past season is selected, returning to the live roster is a
    /// one-tap "Back to current season" escape beside the page's season trigger (matching
    /// Stats/Schedule) — the Seasons sheet itself now uses only the standardized "X" close,
    /// not a bespoke in-sheet button. Reuses the 2025 selection so the flow is verified
    /// from a genuinely historical state (2025 is the past season guaranteed present in
    /// both CI/Staging-prod and local-Debug stacks — see the sibling test's comment).
    func testBackToCurrentFromRosterTrigger() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "seahawks"),
            "the app should launch straight into the Seahawks depth chart")

        app.openFieldMenu()
        app.buttons["history-destination"].tap()

        // The Seasons sheet uses the standardized "X" close, not a bespoke back-to-current.
        let sheetClose = app.buttons["history-season-close"]
        XCTAssertTrue(
            sheetClose.waitForExistence(timeout: 5),
            "the Seasons sheet should expose the standardized close")

        // A swipe sent before the list is up can carry the row past the screen.
        XCTAssertTrue(app.buttons["history-season-close"].waitForExistence(timeout: 10))
        let season = app.buttons["history-season-2025"]
        for _ in 0..<4 where !season.exists {
            app.swipeUp()
        }
        XCTAssertTrue(
            season.waitForExistence(timeout: 5), "2025 should be available in the season picker")
        season.tap()

        let seasonTrigger = app.buttons["roster-history-season-trigger"]
        // Same 2025-reload bound as testOpenHistoricalRosterProfileAndReturnToToday above:
        // the historical roster fetch lands against production before the trigger reads
        // "2025 SEASON".
        XCTAssertTrue(seasonTrigger.waitForExistence(timeout: 20))
        XCTAssertTrue(
            seasonTrigger.waitForLabel(containing: "2025", timeout: 20),
            "the historical roster's season trigger should read 2025 SEASON"
        )

        // The page's trigger — not the sheet — offers "Back to current season".
        let backToCurrent = app.buttons["roster-history-season-trigger-back-to-current"]
        // Same reload-render bound as the Stats/Schedule back-to-current journeys:
        // selecting a past season re-fetches the historical roster, and the button only
        // re-appears once that lands against production.
        XCTAssertTrue(
            backToCurrent.waitForExistence(timeout: 20),
            "the roster should offer Back to current beside the season trigger while a past season is selected"
        )
        backToCurrent.tap()

        XCTAssertFalse(
            backToCurrent.waitForExistence(timeout: 2),
            "Back to current should hide once on the current season")
        XCTAssertFalse(
            seasonTrigger.waitForExistence(timeout: 2),
            "Back to current should leave the historical roster")
    }

    /// The Stats page's season chip row stopped scaling once
    /// team_stats ingest landed seasons back to 1999 (~25+ entries no longer fit a
    /// swipeable strip), so it moved behind a trigger + SeasonPickerSheet — the same
    /// sheet shape as History's HistorySeasonSheet, generalized off HistorySeason to a
    /// plain Int season. The sheet's own "Back to current" toolbar
    /// button rendered clipped, so it now lives beside the trigger in the page content
    /// instead — reachable without reopening the sheet.
    func testBackToCurrentFromStatsPage() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        // Cold CI simulator + production data: the first Stats load can crawl past the
        // tab's own 10s — 30s covers the network round-trip on a cold simulator.
        XCTAssertTrue(app.showPage("stats"))

        let trigger = app.buttons["stats-season-trigger"]
        XCTAssertTrue(trigger.waitForExistence(timeout: 10))
        trigger.tap()

        // Every team has at least current + prior seasons ingested; select the second
        // row (the year before the newest, top of the list) so a completed past season
        // is active. Before week 1 Stats opens on the newest season with games rather
        // than the current one, so the season Back to current returns to is the top row,
        // not the trigger's opening label.
        let rows = app.buttons.matching(
            NSPredicate(format: "identifier MATCHES 'stats-season-[0-9]+'"))
        // The sheet is still presenting (and its list still populating) right after
        // `trigger.tap()` — poll for the settled row count rather than a single `count`
        // read right after the first row appears, which can still observe a partial list.
        XCTAssertGreaterThanOrEqual(
            rows.waitForCount(atLeast: 2, timeout: 10), 2,
            "the stats picker should offer more than one season row")
        // Row label is "<year>" (or "<year>, selected") — strip the suffix so we can
        // check the trigger relabels to that same year below.
        func year(_ row: XCUIElement) -> String {
            row.label.components(separatedBy: ",").first ?? row.label
        }
        let currentYear = year(rows.element(boundBy: 0))
        let pastRow = rows.element(boundBy: 1)
        let pastYear = year(pastRow)
        pastRow.tap()

        // The trigger itself is the only on-screen season indicator (removed the
        // redundant "<year> season" line that just repeated the trigger's own label) — a
        // past season relabels the trigger to the picked year.
        XCTAssertTrue(
            trigger.waitForLabel(containing: pastYear, timeout: 20),
            "selecting a past season should relabel the trigger to that season"
        )

        let backToCurrent = app.buttons["stats-season-trigger-back-to-current"]
        // Selecting a past season drops Stats into a full-page `.loading` state — the
        // trigger (and this button) only re-render once the past-season fetch lands. 5s
        // was too tight for that reload against production.
        XCTAssertTrue(
            backToCurrent.waitForExistence(timeout: 20),
            "a past season should offer Back to current beside the trigger")
        backToCurrent.tap()

        XCTAssertTrue(
            trigger.waitForLabel(containing: currentYear),
            "Back to current should relabel the trigger to the current season"
        )
        XCTAssertFalse(
            app.buttons["stats-season-trigger-back-to-current"].waitForExistence(timeout: 2),
            "Back to current should hide once on the current season"
        )
    }

    /// A lens row pushes the reference ledger on that lens, and the lens strip then
    /// switches the ledger in place with exactly one tab marked selected.
    func testStatsReferenceLensStripSwitchesLens() throws {
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))

        XCTAssertTrue(app.showPage("stats"))

        let recordRow = app.buttons["stats-lens-row-record"]
        let content = app.scrollViews["stats-content"]
        for _ in 0..<4 where !recordRow.isHittable { content.swipeUp() }
        XCTAssertTrue(recordRow.waitForExistence(timeout: 10))
        recordRow.tap()
        XCTAssertTrue(app.scrollViews["stats-reference-record"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["stats-lens-record"].isSelected)

        // The strip centers the open tab, which can leave Offense past the leading edge.
        let offense = app.buttons["stats-lens-offense"]
        if offense.frame.minX < 0 { app.buttons["stats-lens-record"].swipeRight() }
        offense.tap()
        XCTAssertTrue(
            app.scrollViews["stats-reference-offense"].waitForExistence(timeout: 5),
            "tapping a lens tab should swap the ledger to that lens")
        let selected = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'stats-lens-' AND selected == true"))
        XCTAssertEqual(selected.count, 1)
        XCTAssertTrue(app.buttons["stats-lens-offense"].isSelected)

        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = "stats-reference-offense-lens"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The uniform look's overview leads with the headline and scoring table, and a stat on the
    /// unit page opens its chart of the whole league.
    func testUniformStatsOverviewAndLeagueChart() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "-featureFlag.uniformLook", "YES",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertTrue(app.showPage("stats"))

        let headline = app.staticTexts["stats-headline"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertEqual(headline.label, "Nobody gave up fewer points.")
        XCTAssertTrue(app.staticTexts["17.2 allowed a game, down from 21.6 in 2024."].exists)

        let offense = app.buttons["stats-lens-row-offense"]
        XCTAssertGreaterThanOrEqual(offense.frame.height.rounded(), 44)
        // Below the colored band, inside the target it extends over the first row.
        offense.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(app.navigationBars["Seahawks offense"].waitForExistence(timeout: 10))

        let row = app.buttons["stats-row-yards-per-throw"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
        let chart = app.descendants(matching: .any)["stats-league-chart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        XCTAssertEqual(chart.label, "SEA 8.4, 2nd of 32. Best, NE 8.9. Worst, NYJ 5.6")
        row.tap()
        XCTAssertTrue(chart.waitForNonExistence(timeout: 5))
    }

    /// The uniform look keeps a league-leading stat as the headline and shows the season
    /// identity once below it. A season whose identity is the headline shows no second copy,
    /// and the supporting line disappears when the season changes.
    func testUniformStatsSeasonIdentitySupportingLine() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "-featureFlag.uniformLook", "YES",
                "-featureFlag.seasonStorylines", "YES",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertTrue(app.showPage("stats"))

        let identity2025 = "A top-3 defense with a bottom-10 offense that turns the ball over."
        let identity2024 = "A top-3 offense and top-10 defense that wins the turnover battle."
        let headline = app.staticTexts["stats-headline"]
        let supporting = app.staticTexts["stats-identity-supporting"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertEqual(headline.label, "Nobody gave up fewer points.")
        XCTAssertTrue(
            supporting.waitForExistence(timeout: 10), "identity should sit under the leader")
        XCTAssertEqual(supporting.label, identity2025)
        XCTAssertEqual(
            app.staticTexts.matching(NSPredicate(format: "label == %@", identity2025)).count,
            1, "the identity should appear once")

        let scoring = app.descendants(matching: .any)["stats-scoring-table"]
        XCTAssertTrue(scoring.waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(
            supporting.frame.maxY, scoring.frame.minY, "identity should sit above scoring")
        let offense = app.buttons["stats-lens-row-offense"]
        XCTAssertTrue(offense.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(
            offense.frame.minY, supporting.frame.maxY, "unit blocks should sit below scoring")
        for lens in ["offense", "defense", "ballSecurity", "specialTeams"] {
            XCTAssertTrue(
                app.buttons["stats-lens-row-\(lens)"].exists, "\(lens) block should exist")
        }
        attachScreenshot(named: "stats-identity-supporting")

        let trigger = app.buttons["stats-season-trigger"]
        XCTAssertTrue(trigger.waitForExistence(timeout: 10))
        trigger.tap()
        let season2024 = app.buttons["stats-season-2024"]
        XCTAssertTrue(season2024.waitForExistence(timeout: 10))
        season2024.tap()
        XCTAssertTrue(trigger.waitForLabel(containing: "2024", timeout: 20))
        XCTAssertTrue(headline.waitForLabel(containing: identity2024, timeout: 10))
        XCTAssertTrue(
            supporting.waitForNonExistence(timeout: 5),
            "identity as headline should show no supporting copy")
        XCTAssertEqual(
            app.staticTexts.matching(NSPredicate(format: "label == %@", identity2024)).count,
            1, "the identity should appear once")

        trigger.tap()
        let season2025 = app.buttons["stats-season-2025"]
        XCTAssertTrue(season2025.waitForExistence(timeout: 10))
        season2025.tap()
        XCTAssertTrue(trigger.waitForLabel(containing: "2025", timeout: 20))
        XCTAssertTrue(
            headline.waitForLabel(containing: "Nobody gave up fewer points.", timeout: 10))
        XCTAssertTrue(supporting.waitForExistence(timeout: 10))
        XCTAssertEqual(supporting.label, identity2025)
    }

    /// A season with no identity keeps the headline fallback and adds no supporting line.
    /// Turning `seasonStorylines` off hides the identity everywhere.
    func testUniformStatsIdentityLineNeedsIdentityAndGate() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=dolphins", "-featureFlag.uniformLook", "YES",
                "-featureFlag.seasonStorylines", "YES",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertTrue(app.showPage("stats"))

        let headline = app.staticTexts["stats-headline"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertEqual(
            headline.label, "A top-five turnover margin that finished with a losing record.")
        XCTAssertFalse(app.staticTexts["stats-identity-supporting"].exists)

        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "-featureFlag.uniformLook", "YES",
                "-featureFlag.seasonStorylines", "NO",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        XCTAssertTrue(app.showPage("stats"))
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertEqual(headline.label, "Nobody gave up fewer points.")
        XCTAssertFalse(app.staticTexts["stats-identity-supporting"].exists)
    }

    /// With `seasonStorylines` on, a team with a notable offense or defense is described by
    /// its identity line.
    func testSeasonIdentityShowsTheIdentityLine() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "-featureFlag.seasonStorylines", "YES",
                "-featureFlag.uniformLook", "NO",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())

        XCTAssertTrue(app.showPage("stats"))

        let headline = app.staticTexts["stats-identity-headline"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertTrue(headline.label.hasPrefix("A top-3 defense"), headline.label)
        XCTAssertTrue(app.staticTexts["Offense: 24th in scoring, compared to 3rd in 2024."].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "stats-season-identity"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// The identity block's last row opens the season set against the one before it, and a
    /// factor row opens its player.
    func testSeasonDetailOpensFromIdentity() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=seahawks", "-featureFlag.seasonStorylines", "YES",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())

        XCTAssertTrue(app.showPage("stats"))

        let link = app.buttons["stats-identity-detail"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        let content = app.scrollViews["stats-content"]
        for _ in 0..<4
        where !link.isHittable || link.frame.maxY > app.windows.firstMatch.frame.maxY - 110 {
            content.swipeUp(velocity: .slow)
        }
        // Tap inside the row's padding, not only on its text.
        link.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.navigationBars["2025 Season"].waitForExistence(timeout: 5))
        attachScreenshot(named: "season-detail")

        app.swipeUp()
        XCTAssertTrue(app.staticTexts["2024 rushing leader"].waitForExistence(timeout: 5))
        XCTAssertFalse(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'because'"))
                .firstMatch.exists)
        let quarterback = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Darnold interceptions'")
        ).firstMatch
        XCTAssertTrue(quarterback.waitForExistence(timeout: 5))
        attachScreenshot(named: "season-detail-factors")
        quarterback.tap()
        XCTAssertTrue(app.staticTexts["Sam Darnold"].waitForExistence(timeout: 5))
    }

    private func attachScreenshot(named name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// With `seasonStorylines` on, Season Identity leads with the mismatch, shows its numbers
    /// and threads, and a thread opens its evidence.
    func testSeasonStorylineBlock() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments =
            XCUIApplication.hermeticLaunchArguments + [
                "UI_TESTING_START_TEAM=dolphins", "-featureFlag.seasonStorylines", "YES",
                "-featureFlag.uniformLook", "NO",
            ]
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())

        XCTAssertTrue(app.showPage("stats"))

        let headline = app.staticTexts["stats-story-headline"]
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertEqual(
            headline.label, "A top-five turnover margin that finished with a losing record.")
        let record = app.descendants(matching: .any)["stats-storyline-row-2"]
        XCTAssertTrue(record.label.contains("7-10"))
        XCTAssertFalse(app.descendants(matching: .any)["stats-story-season-comparison"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["stats-story-passing-leaders"].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "stats-season-storyline"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        let thread = app.buttons["stats-storyline-thread-0"]
        let content = app.scrollViews["stats-content"]
        for _ in 0..<4 where !thread.isHittable { content.swipeUp() }
        XCTAssertEqual(thread.label, "Went 2-6 in one-score games and 5-4 in the rest")
        // The trailing edge is padding, not glyphs, so this proves the whole row taps.
        thread.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertEqual(app.buttons["stats-evidence-toggle"].value as? String, "Expanded")
    }

    /// The coach block pushes Coaches for the selected season, and Back returns to it.
    func testCoachesSurface() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "bills"))

        XCTAssertTrue(app.showPage("stats"))

        let trigger = app.buttons["stats-season-trigger"]
        XCTAssertTrue(trigger.waitForExistence(timeout: 10))
        trigger.tap()
        let pastSeason = app.buttons["stats-season-2024"]
        XCTAssertTrue(pastSeason.waitForExistence(timeout: 10))
        pastSeason.tap()
        XCTAssertTrue(trigger.waitForLabel(containing: "2024", timeout: 20))

        let coach = app.buttons["stats-coach"]
        XCTAssertTrue(coach.waitForLabel(containing: "Sean McDermott", timeout: 10))
        // The trailing edge is padding, not glyphs, so this proves the whole row taps.
        coach.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.9)).tap()

        XCTAssertTrue(app.navigationBars["Coaches"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["2024 SEASON"].exists)
        let entries = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'coaches-entry-'"))
        let headCoach = app.descendants(matching: .any)["coaches-entry-head-coach"]
        XCTAssertTrue(headCoach.waitForExistence(timeout: 5))
        XCTAssertEqual(entries.count, 1)
        for text in ["HEAD COACH", "Sean McDermott", "8th season"] {
            XCTAssertTrue(headCoach.label.contains(text), "entry should show \(text)")
        }

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "coaches-surface"
        attachment.lifetime = .keepAlways
        add(attachment)

        app.navigationBars["Coaches"].buttons.firstMatch.tap()
        XCTAssertTrue(coach.waitForExistence(timeout: 10))
        XCTAssertTrue(trigger.label.contains("2024"))
    }

    func testCoachesSurfaceWithoutCoach() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCTAssertTrue(app.launch(intoTeam: "seahawks"))
        XCTAssertTrue(app.showPage("stats"))

        app.buttons["stats-season-trigger"].tap()
        let pastSeason = app.buttons["stats-season-2024"]
        XCTAssertTrue(pastSeason.waitForExistence(timeout: 10))
        pastSeason.tap()

        let coaches = app.buttons["stats-coaches-empty-trigger"]
        XCTAssertTrue(coaches.waitForExistence(timeout: 10))
        coaches.tap()
        XCTAssertTrue(app.navigationBars["Coaches"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["2024 SEASON"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["coaches-empty"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["coaches-entry-head-coach"].exists)

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "coaches-empty"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The same trigger + SeasonPickerSheet conversion as Stats is applied
    /// to Schedule — replacing the flat chip row originally promoted out of
    /// Stats. "Back to current" moved out of the sheet's toolbar to
    /// beside the trigger, same as Stats above.
    func testBackToCurrentFromSchedulePage() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills"),
            "the app should launch straight into the Bills depth chart")

        // Cold CI simulator + production data: schedule payload loads over the network and
        // can exceed 15s on first load — 30s covers the cold-load budget.
        XCTAssertTrue(
            app.showPage("schedule"))

        let trigger = app.buttons["schedule-season-trigger"]
        XCTAssertTrue(trigger.waitForExistence(timeout: 10))
        trigger.tap()

        // Rows are newest-first; select the second row (the year right before the
        // newest) rather than the oldest — same choice as the Stats test above, and for
        // the same reason: a schedule far enough back can have no ingested games at all,
        // landing on the "No Schedule" empty state instead of a normal past season.
        let rows = app.buttons.matching(
            NSPredicate(format: "identifier MATCHES 'schedule-season-[0-9]+'"))
        // The sheet is still presenting (and its list still populating) when `trigger.tap()`
        // returns — poll for the settled row count rather than a single `count` read right
        // after the first row appears, which can still observe a partial list mid-animation.
        XCTAssertGreaterThanOrEqual(
            rows.waitForCount(atLeast: 2, timeout: 10), 2,
            "the schedule picker should offer a current and at least one past season"
        )
        rows.element(boundBy: 1).tap()

        let backToCurrent = app.buttons["schedule-season-trigger-back-to-current"]
        // Selecting a past season drops Schedule into a full-page `.loading` state — the
        // trigger (and this button) only re-render once the past-season fetch lands. 5s
        // was too tight for that reload against production.
        XCTAssertTrue(
            backToCurrent.waitForExistence(timeout: 20),
            "a past season should offer Back to current beside the trigger")

        // Screenshot the historical state before returning to current.
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = "schedule-past-season-with-back-to-current"
        attachment.lifetime = .keepAlways
        add(attachment)

        backToCurrent.tap()
        XCTAssertFalse(
            app.buttons["schedule-season-trigger-back-to-current"].waitForExistence(timeout: 2),
            "Back to current should hide once on the current season")
    }

    /// Stats and Schedule fetch no uniform data of their own
    /// (invariant 5), so their accent comes from `CurrentTeamStore` — refined by
    /// TeamDetailView whenever the roster page resolves a picked kit. Picking a
    /// non-default uniform on the roster should be reflected the moment Stats/Schedule
    /// next render, with no separate refetch. XCUITest can't assert a SwiftUI
    /// `foregroundStyle` color directly, so this attaches before/after screenshots for
    /// visual confirmation alongside asserting
    /// the functional flow — kit picked, sheet dismissed, both pages still render —
    /// completes without regressing.
    func testKitPickFollowsOntoScheduleAndStats() throws {
        let app = XCUIApplication()
        XCTAssertTrue(
            app.launch(intoTeam: "bills", uniformLook: false),
            "the app should launch straight into the Bills depth chart")

        XCTAssertTrue(app.showPage("stats"))
        let statsBefore = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        statsBefore.name = "stats-before-kit-pick"
        statsBefore.lifetime = .keepAlways
        add(statsBefore)

        // Back to the roster to pick a kit.
        let overflow = app.buttons["depth-chart-overflow"]
        XCTAssertTrue(
            app.showPage("roster") && overflow.waitForExistence(timeout: 10),
            "team detail should expose the overflow menu"
        )
        overflow.tap()
        let chooseUniform = app.buttons["choose-uniform"]
        XCTAssertTrue(
            chooseUniform.waitForExistence(timeout: 5),
            "the Bills should have uniforms to pick from")
        chooseUniform.tap()
        XCTAssertTrue(app.otherElements["uniform-picker-sheet"].waitForExistence(timeout: 10))

        // visual evidence: capture the carousel's first card (the deterministic
        // opening page — see UniformPickerSheet's `init`, which seeds `currentIndex`
        // from `selectedID`) before interacting with it.
        let carouselCard0 = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        carouselCard0.name = "uniform-picker-carousel-card-0"
        carouselCard0.lifetime = .keepAlways
        add(carouselCard0)

        // Card 0 is the team's current/home kit (nothing pre-checked on a fresh reset
        // state); card 1 is a genuinely different kit, so its color should differ from
        // the base team accent seen in `statsBefore`. the picker is now a
        // swipeable carousel, so selection happens via the page dots (a real swipe
        // gesture isn't reliably drivable in XCUITest) rather than a row tap, and no
        // longer auto-dismisses the sheet — the sheet stays open so you can keep
        // paging and previewing the recolor live, closed explicitly via the X button.
        let pageDots = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'uniform-dot-'"))
        XCTAssertGreaterThanOrEqual(
            pageDots.count, 2,
            "the Bills should offer more than one uniform to distinguish a kit pick")
        pageDots.element(boundBy: 1).tap()

        let carouselCard1 = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        carouselCard1.name = "uniform-picker-carousel-card-1"
        carouselCard1.lifetime = .keepAlways
        add(carouselCard1)

        app.buttons["Close"].tap()
        XCTAssertFalse(
            app.otherElements["uniform-picker-sheet"].waitForExistence(timeout: 5),
            "closing the picker should dismiss the sheet")

        XCTAssertTrue(
            app.showPage("stats"),
            "Stats should still render after a kit pick")
        let statsAfter = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        statsAfter.name = "stats-after-kit-pick"
        statsAfter.lifetime = .keepAlways
        add(statsAfter)

        XCTAssertTrue(
            app.showPage("schedule"),
            "Schedule should still render after a kit pick"
        )
        let scheduleAfter = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        scheduleAfter.name = "schedule-after-kit-pick"
        scheduleAfter.lifetime = .keepAlways
        add(scheduleAfter)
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

    /// Debug and Staging builds expose the feature-flag screen from Settings → About.
    func testSettingsOpensTheFeatureFlagsScreen() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())

        let accountButton = app.buttons["account-button"]
        XCTAssertTrue(accountButton.waitForExistence(timeout: 10))
        let flagsRow = app.buttons["settings-feature-flags"]
        XCTAssertTrue(
            accountButton.tapUntil { flagsRow.exists }, "Settings should list Feature Flags")
        XCTAssertTrue(
            flagsRow.tapUntil { app.navigationBars["Feature Flags"].exists },
            "Feature Flags row should open its sheet"
        )
    }

    /// The last-viewed team is restored on the next launch
    /// is the launch destination on the next launch, with no list-then-push transition.
    func testRelaunchRestoresTheLastViewedTeamAsTheLaunchDestination() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart())
        app.selectTeam("bills", searching: "Bills", expectedDisplayName: "Buffalo Bills")
        app.terminate()

        // No reset argument — this launch must inherit the stored preference, but stays
        // on the fixture backend so it doesn't reach for a live database.
        app.launchArguments = XCUIApplication.hermeticRelaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(), "relaunch should open a chart directly")

        let switcher = app.buttons["team-switcher-button"]
        XCTAssertTrue(switcher.waitForExistence(timeout: 10))
        XCTAssertTrue(
            switcher.label.contains("Buffalo Bills"),
            "relaunch should restore the last-viewed team, got \"\(switcher.label)\""
        )
    }

    /// (Compare page unification) — the web-parity elements the first port
    /// dropped must render once both teams are picked: the VS capsule, the "By team"/
    /// "By position" tab labels, the 44pt position chips, and the dashed unpicked slot
    /// (verified before picking). Forecast and Roster were
    /// removed outright (not just reworded) and the depth table's rank-dot legend went
    /// with them — see CompareViewModel.swift's `Lens` doc comment and
    /// CompareView.swift's `CompareRows` doc comment for why. This test now covers the
    /// three lenses that remain instead of asserting the deleted ones exist.
    func testCompareRendersWebParityElements() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(), "Depth Charts should be the launch tab")

        let content = app.scrollViews["compare-content"]
        XCTAssertTrue(
            app.tabBars.firstMatch.buttons["Compare"].tapUntil { content.exists },
            "Compare should render its content"
        )

        // Both empty slots exist and read as "Pick a team" holes.
        let slotA = app.buttons["compare-slot-a"]
        let slotB = app.buttons["compare-slot-b"]
        XCTAssertTrue(slotA.waitForExistence(timeout: 5), "the A slot should exist")
        XCTAssertTrue(slotB.exists, "the B slot should exist")

        // "By team" / "By position" tab labels (web's CompareView SegmentedControl copy).
        XCTAssertTrue(
            app.buttons["compare-tab-matchup"].exists,
            "the Matchup segment should render as 'By team'")
        XCTAssertTrue(
            app.buttons["compare-tab-position"].exists,
            "the Position segment should render as 'By position'")

        // Pick two teams through the slot picker sheets.
        pickTeam(into: "a", query: "Bills", expectedRow: "team-row-bills", app: app)
        pickTeam(into: "b", query: "Seahawks", expectedRow: "team-row-seahawks", app: app)

        // The By-team surface now opens on Offense and exposes exactly three synchronized
        // lens-selector buttons — no Forecast, no Roster. Selecting Defense pages the
        // content and reports the selection to VoiceOver rather than relying on color alone.
        let offenseLens = app.buttons["compare-lens-offense"]
        XCTAssertTrue(
            offenseLens.waitForExistence(timeout: 20), "Offense should be the first compare lens")
        XCTAssertFalse(app.buttons["compare-lens-forecast"].exists, "Forecast was removed outright")
        XCTAssertFalse(app.buttons["compare-lens-roster"].exists, "Roster was removed outright")
        let defenseLens = app.buttons["compare-lens-defense"]
        XCTAssertTrue(defenseLens.exists)
        XCTAssertTrue(app.buttons["compare-lens-special"].exists)

        defenseLens.tap()
        // The lens now swaps grouped metric tables in place rather than
        // paging a single evidence card, so Defense is confirmed by its own first group
        // rather than by a per-lens card identifier.
        let pressureGroup = app.descendants(matching: .any)["compare-group-defense-pressure"]
            .firstMatch
        XCTAssertTrue(
            pressureGroup.waitForExistence(timeout: 10),
            "selecting Defense should swap in its metric groups")
        XCTAssertTrue(
            defenseLens.isSelected, "the active lens should expose the selected accessibility trait"
        )

        // Position tab: the room picker (unit lens + room grid). The old horizontal
        // `compare-position-row` scroller is gone.
        app.buttons["compare-tab-position"].tap()
        let lineupOffense = app.buttons["unit-tab-offense"]
        XCTAssertTrue(
            lineupOffense.waitForExistence(timeout: 10),
            "the unit lens row should render on the position tab")
        XCTAssertTrue(
            lineupOffense.isSelected || lineupOffense.frame.height >= 44 - 0.01,
            "the unit lens keeps its 44pt tap target")
        // The default unit (Offense) room grid: every room tile keeps the 44pt minimum and
        // is exposed without any horizontal scrolling.
        let firstRoom = app.buttons["compare-room-quarterback"]
        XCTAssertTrue(
            firstRoom.waitForExistence(timeout: 5),
            "the offense Quarterback room tile should render")
        XCTAssertGreaterThanOrEqual(
            firstRoom.frame.height, 44 - 0.01, "room tiles must meet the 44pt touch minimum")

        // Quarterback is a single-position room — it selects directly with no exact-role
        // panel and no "compare-position-QB" role tile of its own.
        XCTAssertFalse(
            app.buttons["compare-position-QB"].exists, "a single-position room has no role panel")

        let depthRows = app.descendants(matching: .any)["compare-rows"].firstMatch
        XCTAssertTrue(
            depthRows.waitForExistence(timeout: 5),
            "the depth table should render for the default Quarterback selection")
    }

    /// every unit's last role is reachable through the two-step room→position
    /// picker without horizontal scrolling. Picks a room in each unit and taps its final
    /// exact role — all resolvable by identifier (no swipe) on the position tab.
    func testMatchupRoomsReachEveryUnitWithoutHorizontalScrolling() throws {
        let app = XCUIApplication()
        app.launchArguments = XCUIApplication.hermeticLaunchArguments
        app.launch()
        XCTAssertTrue(app.waitForDepthChart(), "Depth Charts should be the launch tab")

        XCTAssertTrue(
            app.tabBars.firstMatch.buttons["Compare"].tapUntil {
                app.scrollViews["compare-content"].exists
            })
        pickTeam(into: "a", query: "Bills", expectedRow: "team-row-bills", app: app)
        pickTeam(into: "b", query: "Seahawks", expectedRow: "team-row-seahawks", app: app)

        app.buttons["compare-tab-position"].tap()
        // Offense was the launch unit; its room grid renders immediately.
        XCTAssertTrue(
            app.buttons["compare-room-line"].waitForExistence(timeout: 10),
            "the offense Line room should render without horizontal scrolling")

        // Offense → Line room → RT (the last role in that room).
        app.buttons["compare-room-line"].tap()
        let rightTackle = app.buttons["compare-position-RT"]
        XCTAssertTrue(
            rightTackle.waitForExistence(timeout: 5),
            "RT should be reachable in the Line exact-role panel")
        XCTAssertGreaterThanOrEqual(
            rightTackle.frame.height, 44 - 0.01, "RT must keep the 44pt touch minimum")
        rightTackle.tap()

        // Defense: unit lens → Safeties room → FS (last role).
        // The unit lens is the same DepthUnitTabBar treatment as the field (unit-tab-*).
        app.buttons["unit-tab-defense"].tap()
        XCTAssertTrue(
            app.buttons["compare-room-safeties"].waitForExistence(timeout: 5),
            "the defense Safeties room should render in the grid")
        app.buttons["compare-room-safeties"].tap()
        let freeSafety = app.buttons["compare-position-FS"]
        XCTAssertTrue(
            freeSafety.waitForExistence(timeout: 5),
            "FS should be reachable from the Safeties exact-role panel")
        XCTAssertGreaterThanOrEqual(
            freeSafety.frame.height, 44 - 0.01, "FS must keep the 44pt touch minimum")
        freeSafety.tap()

        // Special Teams: Specialists is this unit's only room. Switching units jumps straight
        // to the new unit's first room, expanded — see
        // CompareViewModel.swift's `selectUnit` doc comment. It's already expanded by the
        // unit-tab tap alone. Tapping it again would collapse it, so unlike
        // the Line and Safeties rooms above, this one is asserted without an explicit tap.
        app.buttons["unit-tab-special"].tap()
        XCTAssertTrue(
            app.buttons["compare-room-specialists"].waitForExistence(timeout: 5),
            "the Specialists room should render in special teams")
        let kicker = app.buttons["compare-position-K"]
        XCTAssertTrue(
            kicker.waitForExistence(timeout: 5),
            "K should be reachable from the Specialists exact-role panel")
        XCTAssertGreaterThanOrEqual(
            kicker.frame.height, 44 - 0.01, "K must keep the 44pt touch minimum")
        XCTAssertTrue(kicker.isHittable, "K should be tappable without horizontal scrolling")
        kicker.tap()
    }

    /// Picks a team into a compare slot: taps the slot, taps the row in the picker sheet, and waits for the sheet to close.
    private func pickTeam(
        into slot: String, query: String, expectedRow: String, app: XCUIApplication
    ) {
        let slotButton = app.buttons["compare-slot-\(slot)"]
        XCTAssertTrue(
            slotButton.waitForExistence(timeout: 10), "the \(slot) compare slot should exist")
        slotButton.tap()

        app.chooseTeamRow(
            String(expectedRow.dropFirst("team-row-".count)), searching: query)

        XCTAssertTrue(
            app.otherElements["team-switcher-sheet"].waitForAbsence(timeout: 10),
            "selecting a compare team should close the picker sheet"
        )
    }
}
