import Foundation
import Testing

@testable import Depth

@MainActor
struct OnboardingControllerTests {
    private func freshPreferences() -> UserPreferences {
        let suiteName = "OnboardingControllerTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return UserPreferences(defaults: defaults)
    }

    /// Setup steps whose answers a test can change as the flow goes on.
    @MainActor
    private final class SetupState {
        var hasFavoriteTeam = false
        var canAskForNotifications = true

        var setup: OnboardingSetup {
            OnboardingSetup(
                hasFavoriteTeam: { self.hasFavoriteTeam },
                canAskForNotifications: { self.canAskForNotifications })
        }
    }

    @Test func returningUserGetsOneNotificationOfferAfterTheWalkthrough() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        let setup = OnboardingSetup(
            hasFavoriteTeam: { false }, canAskForNotifications: { true },
            followsTeams: { true })
        let controller = OnboardingController(
            preferences: preferences, setup: setup, isNewLook: { true })

        controller.startIfNeeded()
        #expect(controller.phase == .coachmark(0))
        while controller.currentStep != nil { controller.advance() }
        #expect(controller.phase == .notifications)

        controller.notificationStepDidAppear()
        controller.continueFromNotifications()
        #expect(controller.isIdle)
        let relaunched = OnboardingController(
            preferences: preferences, setup: setup, isNewLook: { true })
        relaunched.startIfNeeded()
        #expect(relaunched.isIdle)
    }

    @Test(arguments: [NotificationAuthorization.denied, .authorized])
    func returningUserWithADecisionGetsNoNotificationOffer(_ permission: NotificationAuthorization)
    {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        preferences.markNewLookSeen()
        let controller = OnboardingController(
            preferences: preferences,
            setup: OnboardingSetup(
                hasFavoriteTeam: { true },
                canAskForNotifications: { permission == .notDetermined },
                followsTeams: { true }))

        controller.startIfNeeded()
        #expect(controller.isIdle)
    }

    @Test func returningUserWithoutFollowsGetsNoNotificationOffer() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        let controller = OnboardingController(
            preferences: preferences,
            setup: OnboardingSetup(
                hasFavoriteTeam: { false }, canAskForNotifications: { true },
                followsTeams: { false }))

        controller.startIfNeeded()
        #expect(controller.isIdle)
    }

    @Test func notNowAlsoRetiresTheBigMomentPrompt() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        let controller = OnboardingController(
            preferences: preferences,
            setup: OnboardingSetup(
                hasFavoriteTeam: { true }, canAskForNotifications: { true },
                followsTeams: { true }))

        controller.startIfNeeded()
        controller.declineNotifications()

        #expect(controller.isIdle)
        #expect(preferences.bigMomentPromptShown)
    }

    @Test func isIdleOnlyWhileNoWelcomeOrCoachmarkIsUp() {
        let controller = OnboardingController(preferences: freshPreferences())
        #expect(controller.isIdle)

        controller.startIfNeeded()
        #expect(controller.phase == .welcome)
        #expect(controller.isIdle == false)

        controller.continueFromWelcome()
        #expect(controller.activeTutorial != nil)
        #expect(controller.isIdle == false)

        controller.skipCoachmarks()
        #expect(controller.isIdle)
    }

    @Test func firstLaunchShowsWelcomeAndSeenLaunchDoesNot() {
        let firstLaunch = OnboardingController(preferences: freshPreferences())
        firstLaunch.startIfNeeded()
        #expect(firstLaunch.phase == .welcome)
        #expect(firstLaunch.currentStep == nil)

        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        let laterLaunch = OnboardingController(preferences: preferences)
        laterLaunch.startIfNeeded()
        #expect(laterLaunch.phase == .hidden)
        #expect(laterLaunch.currentStep == nil)
    }

    @Test func theWelcomeTourIsTheTwoRosterStepsAndNothingElse() {
        let preferences = freshPreferences()
        let controller = OnboardingController(preferences: preferences)
        controller.startIfNeeded()
        controller.continueFromWelcome()

        #expect(controller.activeTutorial == .roster)
        #expect(controller.currentStep?.id == .playerDot)
        #expect(controller.stepNumber == 1)
        #expect(controller.totalStepCount == 2)
        controller.advance()
        #expect(controller.currentStep?.id == .overflowMenu)
        #expect(controller.isLastStep)
        controller.advance()

        #expect(controller.isIdle)
        #expect(preferences.hasSeenOnboarding)
        #expect(preferences.hasSeenTutorial(TutorialID.roster.id))
        // The other pages keep their hint for the first visit.
        #expect(!preferences.hasSeenTutorial(TutorialID.schedule.id))
        #expect(!preferences.hasSeenTutorial(TutorialID.compare.id))
    }

    @Test func aPageHintShowsOnItsFirstVisitAfterTheTour() {
        let preferences = freshPreferences()
        let controller = OnboardingController(preferences: preferences)
        controller.startIfNeeded()
        controller.continueFromWelcome()
        controller.advance()
        controller.advance()

        controller.pageDidAppear(.compare)
        #expect(controller.activeTutorial == .compare)
        #expect(controller.currentStep?.id == .compareSwitcher)
        #expect(controller.totalStepCount == 1)
        controller.advance()
        #expect(controller.isIdle)

        controller.pageDidAppear(.compare)
        #expect(controller.isIdle)
    }

    @Test func aPageHintDoesNotInterruptTheWelcomeTour() {
        let controller = OnboardingController(preferences: freshPreferences())
        controller.startIfNeeded()
        controller.pageDidAppear(.schedule)
        #expect(controller.phase == .welcome)
        controller.continueFromWelcome()
        controller.pageDidAppear(.schedule)
        #expect(controller.activeTutorial == .roster)
    }

    @Test func skippingTheWelcomeTourSuppressesEveryPageHint() {
        let preferences = freshPreferences()
        let controller = OnboardingController(preferences: preferences)
        controller.startIfNeeded()
        controller.continueFromWelcome()
        controller.skipCoachmarks()

        #expect(preferences.hasSeenOnboarding)
        for tutorial in TutorialID.allCases {
            #expect(preferences.hasSeenTutorial(tutorial.id))
        }
        controller.pageDidAppear(.schedule)
        #expect(controller.isIdle)
    }

    @Test func skippingWelcomeSuppressesEveryPageHint() {
        let preferences = freshPreferences()
        let controller = OnboardingController(preferences: preferences)
        controller.startIfNeeded()
        controller.skipWelcome()

        #expect(controller.isIdle)
        #expect(preferences.hasSeenOnboarding)
        for tutorial in TutorialID.allCases {
            #expect(preferences.hasSeenTutorial(tutorial.id))
        }
    }

    @Test func usersFromBeforePageHintsStillSeeThemOnce() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        let controller = OnboardingController(preferences: preferences)
        controller.startIfNeeded()
        #expect(preferences.hasSeenTutorial(TutorialID.roster.id))

        controller.pageDidAppear(.roster)
        #expect(controller.isIdle)
        controller.pageDidAppear(.schedule)
        #expect(controller.activeTutorial == .schedule)
        controller.skipCoachmarks()
        #expect(preferences.hasSeenTutorial(TutorialID.schedule.id))
        #expect(!preferences.hasSeenTutorial(TutorialID.compare.id))
    }

    @Test func pageAppearanceBeforeLaunchGateDoesNotRaceWelcome() {
        let controller = OnboardingController(preferences: freshPreferences())
        controller.pageDidAppear(.roster)
        #expect(controller.isIdle)
    }

    @Test func replayGoesStraightToTheTourAndBringsPageHintsBack() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        preferences.markAllTutorialsSeen()
        let state = SetupState()
        let controller = OnboardingController(preferences: preferences, setup: state.setup)
        controller.startIfNeeded()

        controller.replay()
        #expect(controller.phase == .welcome)
        #expect(!controller.offersSetup)
        #expect(controller.consumeTeamPageRequest() == .roster)
        controller.continueFromWelcome()
        #expect(controller.activeTutorial == .roster)
        controller.advance()
        controller.advance()

        controller.pageDidAppear(.schedule)
        #expect(controller.activeTutorial == .schedule)
    }

    @Test func replayFirstLaunchRunsTheSetupStepsAndBringsPageHintsBack() {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        preferences.markAllTutorialsSeen()
        preferences.markNewLookSeen()
        let state = SetupState()
        let controller = OnboardingController(preferences: preferences, setup: state.setup)
        controller.startIfNeeded()

        controller.replayFirstLaunch()
        #expect(controller.phase == .welcome)
        #expect(controller.offersSetup)
        #expect(!preferences.hasSeenOnboarding)
        #expect(!preferences.hasSeenNewLook)
        #expect(controller.consumeTeamPageRequest() == .roster)

        controller.continueFromWelcome()
        #expect(controller.phase == .pickTeam)

        controller.continueFromTeam()
        controller.advance()
        controller.advance()

        controller.pageDidAppear(.schedule)
        #expect(controller.activeTutorial == .schedule)
    }

    // MARK: - Setup steps

    @Test func firstRunAsksForATeamThenNotificationsThenTours() {
        let state = SetupState()
        let controller = OnboardingController(preferences: freshPreferences(), setup: state.setup)
        controller.startIfNeeded()
        #expect(controller.offersSetup)

        controller.continueFromWelcome()
        #expect(controller.phase == .pickTeam)
        #expect(controller.phase.isFullScreen)
        #expect(!controller.isIdle)

        state.hasFavoriteTeam = true
        controller.continueFromTeam()
        #expect(controller.phase == .notifications)

        controller.continueFromNotifications()
        #expect(controller.activeTutorial == .roster)
        #expect(controller.phase == .coachmark(0))
    }

    @Test func skippingTheTeamSkipsNotificationsToo() {
        let state = SetupState()
        let controller = OnboardingController(preferences: freshPreferences(), setup: state.setup)
        controller.startIfNeeded()
        controller.continueFromWelcome()

        controller.continueFromTeam()
        #expect(controller.phase == .coachmark(0))
    }

    @Test func aKnownFavoriteSkipsTheTeamStep() {
        let state = SetupState()
        state.hasFavoriteTeam = true
        let controller = OnboardingController(preferences: freshPreferences(), setup: state.setup)
        controller.startIfNeeded()

        controller.continueFromWelcome()
        #expect(controller.phase == .notifications)
    }

    @Test func anAnsweredPermissionSkipsTheNotificationStep() {
        let state = SetupState()
        state.hasFavoriteTeam = true
        state.canAskForNotifications = false
        let controller = OnboardingController(preferences: freshPreferences(), setup: state.setup)
        controller.startIfNeeded()

        controller.continueFromWelcome()
        #expect(controller.phase == .coachmark(0))
    }

    @Test func withoutTheSetupStepsWelcomeLeadsToTheTour() {
        let controller = OnboardingController(preferences: freshPreferences())
        controller.startIfNeeded()
        #expect(!controller.offersSetup)

        controller.continueFromWelcome()
        #expect(controller.phase == .coachmark(0))
    }
}

@MainActor
struct OnboardingWalkthroughTests {
    private func freshPreferences() -> UserPreferences {
        let suiteName = "OnboardingWalkthroughTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return UserPreferences(defaults: defaults)
    }

    private func controller(_ preferences: UserPreferences) -> OnboardingController {
        OnboardingController(preferences: preferences, isNewLook: { true })
    }

    private func upgraded() -> UserPreferences {
        let preferences = freshPreferences()
        preferences.markOnboardingSeen()
        return preferences
    }

    @Test func anEarlierUserSeesWhatChangedOnce() {
        let preferences = upgraded()
        let first = controller(preferences)
        first.startIfNeeded()
        #expect(first.currentStep?.title == "The Sticks has a new look")
        #expect(first.currentStep?.id == nil)
        #expect(!first.canGoBack)
        first.skipCoachmarks()
        #expect(first.isIdle)
        // Skipping what changed leaves the other pages' hints.
        #expect(!preferences.hasSeenTutorial(TutorialID.compare.id))

        let next = controller(preferences)
        next.startIfNeeded()
        #expect(next.isIdle)
    }

    @Test func replayingTheTourReturnsTheFieldTabToItsRoot() {
        var resets = 0
        let replayed = OnboardingController(
            preferences: freshPreferences(), resetFieldTab: { resets += 1 })
        replayed.replay()
        #expect(resets == 1)
    }

    @Test func aFirstRunOnTheNewLookIsNeverShownWhatChanged() {
        let preferences = freshPreferences()
        let first = controller(preferences)
        first.startIfNeeded()
        first.skipWelcome()

        let next = controller(preferences)
        next.startIfNeeded()
        #expect(next.isIdle)
    }

    @Test func theOldLookShowsNoWhatChangedAndKeepsItDue() {
        let preferences = upgraded()
        let classic = OnboardingController(preferences: preferences)
        classic.startIfNeeded()
        #expect(classic.isIdle)
        #expect(!preferences.hasSeenNewLook)
    }

    @Test func theTourAndWhatChangedShareEveryStepAfterTheFirst() {
        let tour = CoachmarkStep.walkthrough(.tour)
        let changed = CoachmarkStep.walkthrough(.whatChanged)
        #expect(tour.count == changed.count)
        #expect(tour.first?.id == .playerDot)
        #expect(tour.dropFirst().map(\.id) == changed.dropFirst().map(\.id))
        #expect(tour.dropFirst().map(\.advancesOnTap) == changed.dropFirst().map(\.advancesOnTap))
    }

    @Test func tapStepsAdvanceOnlyOnTheirOwnControlAndBackReturns() {
        let walkthrough = controller(upgraded())
        walkthrough.startIfNeeded()
        walkthrough.advance()
        #expect(walkthrough.currentStep?.id == .overflowMenu)

        walkthrough.didTap(.wristbandUniforms)
        #expect(walkthrough.currentStep?.id == .overflowMenu)
        walkthrough.didTap(.overflowMenu)
        #expect(walkthrough.currentStep?.id == .wristbandPages)

        walkthrough.goBack()
        #expect(walkthrough.currentStep?.id == .overflowMenu)
    }

    @Test func closingTheBandReturnsToTheStepThatOpensIt() {
        let walkthrough = controller(upgraded())
        walkthrough.startIfNeeded()
        walkthrough.advance()
        walkthrough.didTap(.overflowMenu)
        walkthrough.advance()

        walkthrough.wristbandDidClose()
        #expect(walkthrough.currentStep?.id == .overflowMenu)
    }

    @Test func finishingTheWalkthroughMarksItSeen() {
        let preferences = upgraded()
        let walkthrough = controller(preferences)
        walkthrough.startIfNeeded()
        while !walkthrough.isIdle { walkthrough.advance() }
        #expect(preferences.hasSeenNewLook)
    }

    @Test func replayRunsTheTourWithItsOwnWords() {
        let preferences = upgraded()
        preferences.markNewLookSeen()
        let walkthrough = controller(preferences)
        walkthrough.startIfNeeded()
        walkthrough.replay()
        walkthrough.continueFromWelcome()
        #expect(walkthrough.isWalkthrough)
        #expect(walkthrough.currentStep?.title == "Tap any player")
    }

    @Test func accessibilityTextSizesKeepTheShortTourAndSkipWhatChanged() {
        let returning = controller(upgraded())
        returning.isAccessibilitySize = true
        returning.startIfNeeded()
        #expect(returning.isIdle)

        let new = controller(freshPreferences())
        new.isAccessibilitySize = true
        new.startIfNeeded()
        new.continueFromWelcome()
        #expect(!new.isWalkthrough)
        #expect(new.totalStepCount == 2)
    }

    @Test func theFeedStepsFollowTheSelectedTabThroughBackAndNext() {
        let walkthrough = OnboardingController(
            preferences: upgraded(), isNewLook: { true }, hasFeedTab: { true })
        walkthrough.startIfNeeded()
        while walkthrough.currentStep?.id != .feedTab { walkthrough.advance() }
        #expect(walkthrough.activeTab == .depthCharts)

        walkthrough.didTap(.feedTab)
        #expect(walkthrough.currentStep?.id == .feedField)
        #expect(walkthrough.activeTab == .feed)

        walkthrough.goBack()
        #expect(walkthrough.activeTab == .depthCharts)

        // Next stands in for the tap when the tab can't be highlighted.
        walkthrough.advance()
        walkthrough.advance()
        #expect(walkthrough.activeTab == .feed)
        walkthrough.advance()
        #expect(walkthrough.isLastStep)
        #expect(walkthrough.activeTab == .depthCharts)
    }

    @Test func withoutTheFeedTabTheWalkthroughHasNoFeedSteps() {
        let ids = CoachmarkStep.walkthrough(.tour).compactMap(\.id)
        #expect(!ids.contains(.feedTab))
        #expect(
            CoachmarkStep.walkthrough(.tour, includesFeed: true).count == CoachmarkStep.walkthrough(
                .tour
            ).count + 3)
    }

    @Test func backToABandStepLeavesTheFeedSomethingElseSelected() {
        let walkthrough = OnboardingController(
            preferences: upgraded(), isNewLook: { true }, hasFeedTab: { true })
        walkthrough.startIfNeeded()
        while walkthrough.currentStep?.id != .feedTab { walkthrough.advance() }
        // A notification can select the tab without the walkthrough's tap.
        walkthrough.activeTab = .feed

        walkthrough.goBack()
        #expect(walkthrough.currentStep?.needsWristband == true)
        #expect(walkthrough.activeTab == .depthCharts)
    }
}
